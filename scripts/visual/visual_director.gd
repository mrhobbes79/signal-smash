class_name VisualDirector
extends Node3D
## Single entry point of the fight visuals: fight_test.gd calls attach() once, when the fighters and the camera exist.
## It watches the fight and draws; it never changes the rules.

const UI := preload("res://scenes/ui/ui_kit.gd")
## Color of the dust of each arena
const DUST: Array[String] = ["#F7D3B0", "#D8CDBB", "#F6E3B0", "#6FA8C4", "#CFE3C8", "#EBD9A0", "#FFE3C0", "#A9BEEA", "#D8B8F0", "#F0B8A0"]
const BLUR_SPEED := 11.0  ## Runs and jumps stay sharp; only launches and dashes leave a trail
const CHEST := Vector3(0, 0.9, 0)
## More saturated than the colors of the HUD, that wash out in a thin line
const EDGES: Array[Color] = [Color("#1CD3FF"), Color("#FF3FAF")]
const SLOW_FRAME_MS := 15.0

var fight: Node3D
var look: ArenaLook
var fx: FxPool
var specials: SpecialFx
var rigs: Array[FighterRig] = []
var blur: FighterMotionBlur
var _fighters: Array[CharacterBody3D] = []
var _shadows: Array[MeshInstance3D] = []
var _ambient: GPUParticles3D
var _counter: Label
var _dim := 0.0
var _phase := -1
var _dust_color := Color.WHITE
var _step := 0.0
var _last_frame_us := 0
var _frames: PackedFloat32Array = []  # Last milliseconds per frame, on the clock of the wall
var _countdown_frames: PackedFloat32Array = []

static func attach(fight_scene: Node3D) -> VisualDirector:
	var director := VisualDirector.new()
	director.name = "VisualDirector"
	director.fight = fight_scene
	fight_scene.add_child(director)
	director._setup()
	return director

func _setup() -> void:
	add_to_group("visual_quality")
	look = fight._look
	fx = FxPool.new()
	add_child(fx)
	_dust_color = Color(DUST[clampi(GameMgr.selected_arena, 0, 9)])
	_fighters = [fight._fighter1, fight._fighter2]
	var characters: Array[Dictionary] = [GameMgr.get_p1(), GameMgr.get_p2()]
	var rim := Color(look.look.sc).lerp(Color.WHITE, 0.15)
	for i in 2:
		var fighter := _fighters[i]
		var rig := FighterRig.attach(fighter, CrewModels.kits(characters[i]), characters[i]["accent"], rim, EDGES[i], characters[i]["name"])
		rig.landed.connect(_on_landed.bind(fighter))
		rig.state_changed.connect(_on_state_changed.bind(fighter, rig))
		rigs.append(rig)
		_shadows.append(_build_shadow())
	specials = SpecialFx.new()
	add_child(specials)
	specials.setup(_fighters, characters)
	specials.tower_landed.connect(_on_tower_landed)
	_ambient = FxPool.ambient(look.look.p, Color(look.look.pc))
	add_child(_ambient)
	if RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_rendering_device():
		blur = FighterMotionBlur.new()
	_build_counter()
	apply_quality()

## Runs again when the player changes the options in the middle of a fight
func apply_quality() -> void:
	VisualQuality.apply(get_viewport())
	look.apply_quality()
	_ambient.amount_ratio = VisualQuality.value("particles")
	_counter.visible = VisualQuality.frame_counter
	var compositor: Compositor = null
	if blur and VisualQuality.on("motion_blur"):
		compositor = Compositor.new()
		compositor.compositor_effects = [blur]
	fight._camera.compositor = compositor

## Soft dark spot under a fighter: says where it will land
func _build_shadow() -> MeshInstance3D:
	var gradient := GradientTexture2D.new()
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(1.0, 0.5)
	gradient.width = 64
	gradient.height = 64
	gradient.gradient = Gradient.new()
	gradient.gradient.set_color(0, Color(0.02, 0.0, 0.05, 0.72))
	gradient.gradient.set_color(1, Color(0.02, 0.0, 0.05, 0.0))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = gradient
	material.render_priority = -1
	var shadow := MeshInstance3D.new()
	shadow.mesh = PlaneMesh.new()
	shadow.mesh.size = Vector2(1.5, 1.1)
	shadow.material_override = material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	return shadow

func _name_of(fighter: Node3D) -> String:
	return (GameMgr.get_p1() if fighter == fight._fighter1 else GameMgr.get_p2())["name"]

func _rig_of(fighter: Node3D) -> FighterRig:
	return rigs[0 if fighter == fight._fighter1 else 1]

func _on_landed(speed: float, fighter: CharacterBody3D) -> void:
	if speed > 4.0:
		fx.dust(fighter.global_position, _dust_color, clampf(speed / 20.0, 0.25, 1.0))

func _on_state_changed(state: String, fighter: CharacterBody3D, rig: FighterRig) -> void:
	match state:
		"Jump":
			fx.dust(fighter.global_position, _dust_color, 0.35)
		"Hit":
			if FxPool.claim_flash() == 0:
				rig.flash()
		"KO":
			if fight._combo_attacker == null:  # A special brings its own ending
				fx.ko(fighter.global_position + CHEST, rig.accent)

func _on_tower_landed(at: Vector3) -> void:
	fx.dust(at, _dust_color, 1.0)
	fx.dust(at + Vector3(0, 0, 0.5), _dust_color, 1.0)
	fx.debris(at + Vector3(0, 0.4, 0), Color("#C98A3A"))
	fight._trigger_shake(0.22)

## Strength follows the damage already taken, like the knockback does
func hit(at: Vector3, attacker: CharacterBody3D) -> void:
	var target: CharacterBody3D = attacker.rival
	fx.hit(at, (target.global_position - attacker.global_position).normalized(), _rig_of(attacker).accent,
		clampf(0.3 + target.damage_accumulated / 120.0, 0.3, 1.0))

func _process(delta: float) -> void:
	_measure()
	fx.bodies(_fighters[0].global_position, _fighters[1].global_position)
	for i in 2:
		_update_shadow(i)
		_update_steps(_fighters[i], delta)
		_update_readability(_fighters[i])
	_update_combo(delta)
	if blur and VisualQuality.on("motion_blur"):
		_feed_blur(delta)

func _update_shadow(i: int) -> void:
	var feet := _fighters[i].global_position
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.4, 0), feet + Vector3(0, -9, 0), 1 | (1 << 8))
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	_shadows[i].visible = not ground.is_empty()
	if ground:
		_shadows[i].global_position = ground.position + Vector3(0, 0.022 + i * 0.004, 0)
		_shadows[i].scale = Vector3.ONE * clampf(1.0 - (feet.y - ground.position.y) * 0.09, 0.45, 1.0)

func _update_steps(fighter: CharacterBody3D, delta: float) -> void:
	if fighter.state_machine.current_state.name == "Run":
		_step -= delta * fighter.velocity.length()
		if _step < 0.0:
			_step = 2.6
			fx.dust(fighter.global_position, _dust_color, 0.0)

## The slash fades over the rival it hits, and the names leave the screen while the winner is announced
func _update_readability(fighter: CharacterBody3D) -> void:
	var slash: MeshInstance3D = fighter.get_node("Model/Body/Slash")
	var is_over_rival: bool = fighter.global_position.distance_to(fighter.rival.global_position) < 2.2
	slash.material_override.albedo_color.a = 0.3 if is_over_rival else 1.0
	fighter.get_node("Model/Label").visible = not fight._round_over

## FULL SIGNAL: the set goes dark and the two fighters keep their own light
func _update_combo(delta: float) -> void:
	var attacker: CharacterBody3D = fight._combo_attacker
	var phase: int = fight._combo_phase if attacker else -1
	if phase != _phase:
		_phase = phase
		for rig in rigs:
			rig.hold = "" if phase != 1 else ("Cast" if attacker == rig.fighter else "Hit")
		if phase == 1:
			specials.play(_name_of(attacker), attacker, fight._combo_target, _rig_of(attacker).accent)
		elif phase == 2:
			# The rival is launched now; its body is drawn in place for an instant, so the blow is seen
			var spot: Vector3 = fight._combo_target.global_position
			_rig_of(fight._combo_target).hold_at(spot)
			specials.finish(spot + CHEST)
			fx.finish(_name_of(attacker), spot + CHEST, (spot - attacker.global_position).normalized())
	_dim = move_toward(_dim, 1.0 if phase == 0 or phase == 1 else 0.0, delta * 4.0)
	if _dim > 0.0 or _phase != -1:
		look.dim(_dim)

func _feed_blur(delta: float) -> void:
	var camera: Camera3D = fight._camera
	# From the units of the camera to the pixels of the 3D image, that depend on the window
	var viewport := get_viewport()
	var scale_3d: float = viewport.size.y / viewport.get_visible_rect().size.y * viewport.scaling_3d_scale
	var rects: Array[Rect2i] = []
	var velocities: Array[Vector2] = []
	var bodies: Array[Vector3] = []
	for fighter in _fighters:
		if fighter.velocity.length() < BLUR_SPEED or _rig_of(fighter).is_held():
			continue
		var at := fighter.global_position + CHEST
		var now := camera.unproject_position(at) * scale_3d
		var travel := now - camera.unproject_position(at - fighter.velocity * minf(delta, 0.02)) * scale_3d
		if travel.length() < 4.0 * scale_3d:
			continue
		travel = travel.limit_length(60.0 * scale_3d)
		var radius := now.distance_to(camera.unproject_position(at + Vector3(0, 1.4, 0)) * scale_3d) * 1.15
		var margin := Vector2(radius, radius)
		var tail := now - travel * 3.2
		rects.append(Rect2i(Rect2(now - margin, margin * 2.0).expand(tail - margin).expand(tail + margin)))
		velocities.append(travel)
		bodies.append(Vector3(now.x, now.y, radius * 0.95))
	blur.push(rects, velocities, bodies)

# ─── Frame time: automatic quality and the counter ──────────────────────

func _build_counter() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 25
	add_child(canvas)
	_counter = Label.new()
	_counter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_counter.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_counter.grow_vertical = Control.GROW_DIRECTION_BEGIN
	UI.style_label(_counter, 26, UI.TEXT)
	canvas.add_child(_counter)

func _measure() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_frame_us) / 1000.0
	var is_first := _last_frame_us == 0
	_last_frame_us = now
	if is_first or ms > 500.0:  # The pause menu stops this node
		return
	_frames.append(ms)
	if _frames.size() > 240:
		_frames = _frames.slice(120)
	if _counter.visible and Engine.get_process_frames() % 20 == 0:
		_counter.text = "%d FPS   %.1f ms   p95 %.1f ms   %s" % [Engine.get_frames_per_second(), percentile(_frames, 0.5),
			percentile(_frames, 0.95), LocaleManager.t("QUALITY_%d" % VisualQuality.level)]
	if fight._countdown_active:
		if fight._countdown_step > 0:  # The first second still loads shaders
			_countdown_frames.append(ms)
	elif not _countdown_frames.is_empty():
		_check_speed()
		_countdown_frames.clear()

## Lowers the quality one level when the countdown was slow, unless the player chose the level.
## On a 60 Hz screen every frame takes 16.7 ms however fast the machine is, so the limit depends on the screen.
func _check_speed() -> void:
	var slow := percentile(_countdown_frames, 0.95)
	print("[VISUAL] %s | quality %d | frame p50 %.1f ms, p95 %.1f ms" % [RenderingServer.get_video_adapter_name(), VisualQuality.level,
		percentile(_countdown_frames, 0.5), slow])
	if should_lower(slow, DisplayServer.screen_get_refresh_rate()) and get_window().has_focus():
		VisualQuality.level -= 1
		VisualQuality.commit(get_tree())

static func should_lower(p95_ms: float, refresh_rate: float) -> bool:
	var screen_ms := 1000.0 / (refresh_rate if refresh_rate > 0.0 else 60.0)
	return VisualQuality.is_auto and VisualQuality.level > VisualQuality.LOW and p95_ms > maxf(SLOW_FRAME_MS, screen_ms * 1.25)

static func percentile(values: PackedFloat32Array, part: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * part)]
