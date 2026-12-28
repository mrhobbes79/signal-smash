class_name FightLoading
extends CanvasLayer
## Loading screen of a fight, that continues the versus card. The graphics driver compiles each material the first time it is
## drawn, which freezes the game: here everything the fight can show is drawn once, one material per frame, so the bar moves.
## The tree is paused meanwhile: nothing of the fight has started.

const VersusCard := preload("res://scenes/main/versus_card.gd")
const EVERYWHERE := 1000.0  ## Metres of cull margin: what the camera does not see yet is drawn too
const BLUR_RECTS: Array[Rect2i] = [Rect2i(0, 0, 64, 64)]  ## A corner of the screen
const BLUR_TRAVEL: Array[Vector2] = [Vector2(20, 0)]
const BLUR_BODY: Array[Vector3] = [Vector3(32, 32, 32)]
## In every fight, one by one before it is built. The rest compile with the piece that brings them
const SHADERS: Array[Shader] = [Surfaces.SHADER, FighterRig.FIGHTER, FighterRig.OUTLINE, FxPool.BURST, FxPool.CHUNK]
const PIECE_PART := 0.1  ## Of the bar, for each piece of the fight; the rest is for draw_all()
const STEADY_FRAMES := 8    ## Frames without new compilations that end the loading...
const STEADY_LIMIT := 180   ## ...or this many, if they never stop
const COMPILATIONS: Array[Performance.Monitor] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

var _card: Control
var _was_paused := false
var _blank := StandardMaterial3D.new()  # Of every piece until its turn: hidden ones would be compiled anyway, all in one frame
var _samples: SubViewport
var _loaded: Array[Material] = []
var _bursts: Array[GPUParticles3D] = []

func _init() -> void:
	layer = 40  # Over the pause menu, where the quality can change
	process_mode = PROCESS_MODE_ALWAYS
	_card = Control.new()
	_card.set_script(VersusCard)
	_card.progress = 0.0
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_card)

## Null without a window: there is nothing to draw
static func open(fight: Node3D) -> FightLoading:
	if DisplayServer.get_name() == "headless":
		return null
	var loading := FightLoading.new()
	fight.add_child(loading)
	loading._was_paused = fight.get_tree().paused
	fight.get_tree().paused = true
	return loading

func _exit_tree() -> void:
	get_viewport().disable_3d = false

## Nobody can press anything during the loading. What was held before can be let go
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		get_viewport().set_input_as_handled()

## Before the fight is built. A tiny world, with one box for each material of the fight
func start() -> void:
	get_viewport().disable_3d = true  # Until draw_all()
	_samples = SubViewport.new()
	_samples.size = Vector2i(64, 64)
	_samples.own_world_3d = true
	_samples.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_samples)
	VisualQuality.apply(_samples)
	var camera := Camera3D.new()
	camera.position.z = 3.0
	_samples.add_child(camera)
	camera.make_current()
	# With motion blur every material has another version, and it is the slowest one
	var blur: FighterMotionBlur = FighterMotionBlur.create() if VisualQuality.on("motion_blur") else null
	if blur:
		camera.compositor = Compositor.new()
		camera.compositor.compositor_effects = [blur]
		blur.push(BLUR_RECTS, BLUR_TRAVEL, BLUR_BODY)
	await _load_material(_blank, PIECE_PART)
	for shader in SHADERS:
		var material := ShaderMaterial.new()
		material.shader = shader
		await _load_material(material, PIECE_PART / SHADERS.size())

## Compiles the materials of what was added to the fight since the last time. Built all at once, they would share one frame.
## `loading` is null without a window
static func load_new_pieces(loading: FightLoading) -> void:
	if loading == null:
		return
	var added: Array[Material] = []
	for shape: GeometryInstance3D in loading.get_parent().find_children("*", "GeometryInstance3D", true, false):
		var material := loading._material_of(shape)
		if material and material not in loading._loaded and material not in added:
			added.append(material)
	for material in added:
		await loading._load_material(material, PIECE_PART / added.size())
	if added.is_empty():
		await loading._step(PIECE_PART)

func _load_material(material: Material, part: float) -> void:
	_loaded.append(material)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.material_override = material
	_samples.add_child(box)
	await _step(part)
	box.free()  # The fight looks among its meshes for what covers the fighters

## Draws everything once and closes the screen
func draw_all(director: VisualDirector) -> void:
	var fight := director.fight
	var texts: Array[Array] = []
	if _samples:  # The fight has just been built
		_samples.free()
		texts = fight.get_announcements()
		director.specials.build_all([fight._fighter1, fight._fighter2])
	var shapes: Array = fight.find_children("*", "GeometryInstance3D", true, false)
	get_viewport().disable_3d = false
	var before: Array[Dictionary] = []
	var groups := {}  # Material: indexes of what is drawn with it
	for i in shapes.size():
		var shape: GeometryInstance3D = shapes[i]
		before.append({"material": shape.material_override, "visible": shape.visible, "margin": shape.extra_cull_margin})
		groups.get_or_add(_material_of(shape), []).append(i)
		shape.material_override = _blank
		shape.visible = true
		shape.extra_cull_margin = EVERYWHERE
		if shape is GPUParticles3D:
			shape.process_mode = PROCESS_MODE_ALWAYS
			if shape.one_shot:
				_bursts.append(shape)

	var has_blur: bool = director.blur != null and VisualQuality.on("motion_blur")
	var part: float = (1.0 - _card.progress) / (groups.size() + texts.size() + 3.0)
	if has_blur:
		director.blur.push(BLUR_RECTS, BLUR_TRAVEL, BLUR_BODY)
	await _step(part)
	for group: Array in groups.values():
		for i: int in group:
			shapes[i].material_override = before[i].material
		await _step(part)
	if has_blur:  # Also without it, as most of the fight
		director.blur.push([], [], [])
	await _step(part)

	# What covers a fighter turns translucent
	for occluder: Array in fight._occluders:
		fight.fade_occluder(occluder, 0.5)
	await _step(part)
	for occluder: Array in fight._occluders:
		fight.fade_occluder(occluder, occluder[2])

	for line in texts:
		fight.place_text(line[0], line[1], Color.WHITE, 500.0)
		await _step(part)

	for i in shapes.size():
		var shape: GeometryInstance3D = shapes[i]
		shape.visible = before[i].visible
		shape.extra_cull_margin = before[i].margin
		if shape is GPUParticles3D:
			shape.process_mode = PROCESS_MODE_INHERIT
			if shape.one_shot:
				shape.restart()
				shape.emitting = false
	await _wait_until_steady()
	get_tree().paused = _was_paused
	queue_free()

## One frame drawn. The bar moves with the work that is done
func _step(part: float) -> void:
	for burst in _bursts:  # A step can last longer than them
		burst.restart()
	await _next_frame()
	_card.progress += part

## If the fight leaves the screen meanwhile, the loading stops here and is freed with it: outside the tree there is no
## viewport, and using it closes the exported game
func _next_frame() -> void:
	if is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		await tree_entered

## The driver goes on with the last ones in the background
func _wait_until_steady() -> void:
	var last := -1.0
	var steady := 0
	for i in STEADY_LIMIT:
		await _next_frame()
		var total := 0.0
		for monitor in COMPILATIONS:
			total += Performance.get_monitor(monitor)
		steady = steady + 1 if total == last else 0
		last = total
		if steady >= STEADY_FRAMES:
			return

func _material_of(shape: GeometryInstance3D) -> Material:
	if shape.material_override:
		return shape.material_override
	var mesh: Mesh = null
	if shape is MeshInstance3D:
		mesh = shape.mesh
	elif shape is MultiMeshInstance3D:
		mesh = shape.multimesh.mesh
	elif shape is GPUParticles3D:
		mesh = shape.draw_pass_1
	return mesh.surface_get_material(0) if mesh and mesh.get_surface_count() > 0 else null
