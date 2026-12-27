class_name SetKit
extends Node3D
## Base of the scenery of every arena: far and near layers, supports, lights and what moves.
## No collision here: platforms and hazard stay in fight_test.gd.
## Rule for every set: nothing taller than LOW in front of FRONT, so no prop ever covers a fighter. tools/visual/checks.gd
## measures it vertex by vertex. Only what holds a platform may break it: see add_deck().

const RIDGE := preload("res://scripts/visual/shaders/ridge.gdshader")
const SKYLINE := preload("res://scripts/visual/shaders/skyline.gdshader")
const WATER := preload("res://scripts/visual/shaders/water.gdshader")
const FRONT := -1.8
const LOW := 0.5

var weather := 0
var sun := Vector3.FORWARD  ## Towards the sun of the arena
var _cloths: Array[Array] = []    # [node, metres of sway]
var _spinners: Array[Array] = []  # [node, axis, radians per second]
var _blinkers: Array[Array] = []  # [node, energy, seconds per turn, start]
var _far_pieces: Array[MeshInstance3D] = []
var _crowds: Array[MultiMeshInstance3D] = []

func setup(new_weather: int, sun_direction: Vector3) -> SetKit:
	name = "Set"
	add_to_group("visual_quality")
	weather = new_weather
	sun = sun_direction
	_build()
	apply_quality()
	return self

## Each arena builds its scenery here
func _build() -> void:
	pass

## Runs again when the player changes the quality in the middle of a fight
func apply_quality() -> void:
	for cloth in _cloths:
		cloth[0].set_instance_shader_parameter("sway", cloth[1] if VisualQuality.on("cloth") else 0.0)
	for piece in _far_pieces:
		piece.material_override = Surfaces.plain_material() if VisualQuality.level == VisualQuality.LOW else Surfaces.material()
	for crowd in _crowds:
		crowd.multimesh.visible_instance_count = int(crowd.multimesh.instance_count * VisualQuality.value("particles"))

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for spinner in _spinners:
		spinner[0].rotate_object_local(spinner[1], spinner[2] * delta)
	for blinker in _blinkers:
		var surf: Vector4 = blinker[0].get_instance_shader_parameter("surf")
		surf.w = blinker[1] if fmod(t + blinker[3], blinker[2]) < blinker[2] * 0.5 else blinker[1] * 0.08
		blinker[0].set_instance_shader_parameter("surf", surf)
	_animate(t)

func _animate(_t: float) -> void:
	pass

## One value for each weather: normal, night and storm
func by_weather(day: float, night: float, storm: float) -> float:
	return [day, night, storm][weather]

## A color of the day as it looks in this weather. For wide surfaces, that would stay bright at night
func tone(day: Color) -> Color:
	if weather == 1:
		return day.lerp(Color("#16244E"), 0.62)
	if weather == 2:
		return day.lerp(Color("#5E6B78"), 0.45).darkened(0.18)
	return day

# ─── Pieces ─────────────────────────────────────────────────────────────

static func at(position: Vector3, degrees := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(degrees * PI / 180.0), position)

## Everything in the kit becomes one mesh and one draw
func add(kit: MeshKit, tiles := 0.4) -> MeshInstance3D:
	var node := kit.node(tiles)
	add_child(node)
	return node

## Behind the fight: the low quality draws it without texture
func add_back(kit: MeshKit, tiles := 0.4) -> MeshInstance3D:
	var node := add(kit, tiles)
	_far_pieces.append(node)
	return node

## Far pieces: also out of the shadow map
func add_far(kit: MeshKit, tiles := 0.3) -> MeshInstance3D:
	var node := add_back(kit, tiles)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Lamps, neon and windows. `period` makes them blink
func add_glow(kit: MeshKit, energy: float, period := 0.0, start := 0.0) -> MeshInstance3D:
	var node := add_far(kit)
	Surfaces.dress(node, Color.WHITE, 0, 0.0, 0.4, energy)
	if period > 0.0:
		_blinkers.append([node, energy, period, start])
	return node

## Moves with the wind. The third value of kit.use() is how much each piece moves, from 0 to 1
func add_cloth(kit: MeshKit, sway: float, tiles := 0.8) -> MeshInstance3D:
	var node := add_back(kit, tiles)
	_cloths.append([node, sway])
	return node

## What holds a platform: legs, beams and the trim of its four edges. One mesh each per platform, so they fade with it
## when it covers a fighter (see _find_occluders in fight_test.gd). The only thing allowed in front of FRONT.
## The trim is light and never fades away: it says where to land. `energy` keeps it visible at night, or makes it neon.
## `more` adds pieces to the support.
func add_deck(center: Vector3, size: Vector2, frame: Color, thickness: float, trim: Color, energy := 0.45,
		surface := MeshKit.METAL, more := Callable()) -> void:
	var kit := MeshKit.new().use(frame, surface)
	legs(kit, center, size, thickness)
	if more.is_valid():
		more.call(kit)
	add(kit, 0.5).set_meta("deck", center)
	var x := size.x / 2.0 + 0.02
	var z := size.y / 2.0 + 0.02
	var edge := MeshKit.new()
	for line: Array in [[trim, 0.14, 0.06], [Color("#1C1420"), 0.09, 0.04]]:  # A dark line below: one of them shows on any background
		edge.use(line[0], MeshKit.PLASTIC)
		for side: float in [-1.0, 1.0]:  # A hair over the top, or it would hide the two far edges
			edge.box(Vector3(size.x, line[2], 0.04), at(center + Vector3(0, line[1], side * z)), 0.0)
			edge.box(Vector3(0.04, line[2], size.y), at(center + Vector3(side * x, line[1], 0)), 0.0)
	var node := add_glow(edge, energy)
	node.set_meta("deck", center)
	node.set_meta("edge", true)

func spin(node: Node3D, axis: Vector3, speed: float) -> void:
	_spinners.append([node, axis, speed])

# ─── Layers ─────────────────────────────────────────────────────────────

func add_ridge(z: float, width: float, depth: float, y: float, profile: Callable, low: String, high: String, lights: float,
		noise: int, columns := 90) -> MeshInstance3D:
	var ridge := MeshInstance3D.new()
	ridge.mesh = MeshKit.ridge(width, depth, profile, columns, 9, 1.0, noise)
	ridge.position = Vector3(0, y, z)
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = RIDGE
	material.set_shader_parameter("maps", Surfaces.MAPS)
	material.set_shader_parameter("low", Color(low))
	material.set_shader_parameter("high", Color(high))
	material.set_shader_parameter("lights_amount", lights)
	ridge.material_override = material
	add_child(ridge)
	return ridge

## One hill of a ridge profile: center and width from 0 to 1, height in metres
static func hump(t: float, center: float, width: float, height: float) -> float:
	return height * exp(-pow((t - center) / width, 2.0))

func add_ground(y: float, color: Color, layer: int, tiles := 0.08, size := Vector2(420, 260), z := -60.0) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	ground.mesh = plane
	ground.position = Vector3(0, y, z)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Surfaces.dress(ground, color, layer, 0.0, tiles)
	_far_pieces.append(ground)
	add_child(ground)

func add_water(y: float, near: Color, far: Color, glitter: Color, size: Vector2, center: Vector2, waves := 1.0) -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	water.mesh = plane
	water.position = Vector3(center.x, y, center.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("maps", Surfaces.MAPS)
	material.set_shader_parameter("near", near)
	material.set_shader_parameter("far", far)
	material.set_shader_parameter("glitter", glitter)
	material.set_shader_parameter("sun", sun)
	material.set_shader_parameter("waves", waves)
	water.material_override = material
	add_child(water)

## Boxes with lit windows, all in one draw. boxes: [center, size]; the color of each one comes from `tones`
func add_buildings(boxes: Array[Array], tones: Array, lit: float, rng: RandomNumberGenerator, warm := Color("#FFB85A"),
		cool := Color("#73D9FF"), energy := 0.75) -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = boxes.size()
	var places: Array[Transform3D] = []
	for i in boxes.size():
		places.append(Transform3D(Basis.from_scale(boxes[i][1]), boxes[i][0]))
		mesh.set_instance_transform(i, places[i])
		mesh.set_instance_color(i, Surfaces.copy_color(Color(tones[rng.randi() % tones.size()])))
		mesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	_add_skyline(mesh, places, lit, warm, cool, energy)

func _add_skyline(mesh: MultiMesh, places: Array[Transform3D], lit: float, warm: Color, cool: Color, energy: float) -> void:
	var skyline := MultiMeshInstance3D.new()
	skyline.multimesh = mesh
	skyline.set_meta("places", places)  # For the rule of the height: without a window the engine does not keep them
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SKYLINE
	material.set_shader_parameter("lit_amount", lit)
	material.set_shader_parameter("lit_a", warm)
	material.set_shader_parameter("lit_b", cool)
	material.set_shader_parameter("lit_energy", energy)
	skyline.material_override = material
	add_child(skyline)

## Rows of a city towards the horizon. rows: [z, count, lowest, highest, width]. base: height of the street.
## shape(x, z) multiplies the height, and leaves the place empty with 0
func add_city(rows: Array[Array], base: float, tones: Array, lit: float, seed_number: int, shape: Callable, warm := Color("#FFB85A"),
		cool := Color("#73D9FF"), energy := 0.75) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var boxes: Array[Array] = []
	for row in rows:
		for i in row[1]:
			var x: float = (i + rng.randf_range(-0.3, 0.3) - row[1] / 2.0 + 0.5) * row[4] * 2.05
			var z: float = row[0] + rng.randf_range(-0.08, 0.08) * absf(row[0])
			var height: float = rng.randf_range(row[2], row[3]) * shape.call(x, z)
			var width: float = rng.randf_range(0.75, 1.15) * row[4]
			if height <= 0.0:
				continue
			boxes.append([Vector3(x, base + height / 2.0, z), Vector3(width, height, width * rng.randf_range(0.8, 1.2))])
			if rng.randf() < 0.5:  # Set-back top
				var top := rng.randf_range(0.5, 1.8)
				boxes.append([Vector3(x + width * 0.12, base + height + top / 2.0, z), Vector3(width * 0.5, top, width * 0.5)])
	add_buildings(boxes, tones, lit, rng, warm, cool, energy)

## Many copies of a small mesh: grass, leaves, puffs. The low quality draws fewer; `fixed` keeps them all
func add_crowd(mesh: Mesh, places: Array[Transform3D], colors: Array[Color], material: Material, fixed := false) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
		multimesh.set_instance_color(i, Surfaces.copy_color(colors[i % colors.size()]))
	var crowd := MultiMeshInstance3D.new()
	crowd.multimesh = multimesh
	crowd.set_meta("places", places)
	crowd.material_override = material
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crowd)
	if not fixed:
		_crowds.append(crowd)
	return crowd

# ─── Props that several arenas use ──────────────────────────────────────

## Antenna tower with sector panels, two microwave drums and a red beacon
func add_tower(base: Vector3, height: float, wide := 0.34, turn := 0.0, color := Color("#E23A2E"), other := Color("#F2EEE6")) -> void:
	var kit := MeshKit.new().lattice(base, height, wide, wide * 0.38, color, other)
	kit.use(Color("#F4F4F0"), MeshKit.PLASTIC)
	for q in 3:
		var a: float = TAU * q / 3.0 + PI / 2.0 + turn
		kit.box(Vector3(0.20, 0.95, 0.09),
			Transform3D(Basis(Vector3.UP, -a + PI / 2.0), base + Vector3(cos(a) * 0.34, height - 0.55, sin(a) * 0.34)), 0.03)
	kit.use(Color("#8A9096"), MeshKit.METAL).cyl(0.03, 0.9, at(base + Vector3(0, height + 0.4, 0)), 5)
	for drum: Array in [[height * 0.56, 0.30, 0.6], [height * 0.40, 0.22, -0.7]]:
		var way := Basis(Vector3.UP, drum[2]) * Basis(Vector3.RIGHT, PI / 2.0)
		var place := base + Vector3(sin(drum[2]) * 0.42, drum[0], cos(drum[2]) * 0.42)
		kit.use(Color("#E9ECEA"), MeshKit.PLASTIC).cyl(drum[1], 0.2, Transform3D(way, place), 10)
		kit.use(Color("#FF7A1A"), MeshKit.PLASTIC).cyl(drum[1] * 0.35, 0.22, Transform3D(way, place), 8)
	add(kit, 0.8)
	add_glow(MeshKit.new().use(Color("#FF2A1E"), MeshKit.PLASTIC).ball(0.085, base + Vector3(0, height + 0.9, 0), 8), 6.0, 1.6, turn)

## Two legs with a cross behind a platform, and a beam under its front edge
static func legs(kit: MeshKit, center: Vector3, size: Vector2, thickness := 0.12, floor_y := 0.0) -> void:
	var top := center.y - 0.15
	var x := size.x / 2.0 - 0.15
	var z := center.z - size.y / 2.0 + 0.12
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(thickness, top - floor_y, thickness), at(Vector3(center.x + side * x, (top + floor_y) / 2.0, z)), 0.02)
		kit.tube([Vector3(center.x - side * x, floor_y + 0.1, z), Vector3(center.x + side * x, top - 0.1, z)], [thickness * 0.29], 4)
	kit.box(Vector3(size.x, 0.12, 0.10), at(Vector3(center.x, top - 0.06, center.z + size.y / 2.0 - 0.08)), 0.02)

## Leaves for palms, plants and trees: a bent strip that hangs. Weight for add_cloth grows to the tip
static func frond(kit: MeshKit, base: Vector3, way: Vector3, length: float, width: float, drop: float, color: Color, steps := 5) -> void:
	var side := way.cross(Vector3.UP).normalized()
	var last := base
	var last_width := width * 0.25
	for i in steps:
		var k := (i + 1) / float(steps)
		var next := base + way * length * k + Vector3.UP * (length * 0.32 * sin(k * PI * 0.55) - drop * k * k)
		var next_width := width * sin(PI * clampf(k * 0.86 + 0.14, 0.0, 1.0))
		kit.use(color.darkened(0.14 * (i % 2)), MeshKit.FOLIAGE, k).strip(last, next, side * last_width, side * next_width)
		last = next
		last_width = next_width
