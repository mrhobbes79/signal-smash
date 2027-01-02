class_name SpecialFx
extends Node3D
## The FULL SIGNAL effect of each fighter and the mark of the equipment specials. Everything is built when the fight loads.
## Nothing here covers a fighter: the big shapes stay behind the bodies or are erased around them.

const WAVE := preload("res://scripts/visual/shaders/fx_wave.gdshader")
const TOWER_START := 0.25  ## Seconds of the special before the tower falls...
const TOWER_FALL := 0.35   ## ...and what it takes to come down
const TOWER_HEIGHT := 12.0
const CUBES := 60
const BLOW := 1.0  ## Second of the special when the rival is hit
const MARK_MINIMUM := 0.6  ## Seconds on screen of the specials that act at once

signal tower_landed(at: Vector3)

var _rng := RandomNumberGenerator.new()
var _kind := ""
var _t := 0.0
var _from: Node3D
var _to: Node3D
var _color := Color.WHITE
var _arc: MeshInstance3D
var _arc_next := 0.0
var _waves: Array[MeshInstance3D] = []
var _wave_mat: ShaderMaterial
var _tower: MeshInstance3D
var _tower_side := 1.0
var _spot := Vector3.ZERO  ## Where the rival is hit
var _cubes: MultiMeshInstance3D
var _seeds: Array[Vector4] = []
var _marks: Array[Dictionary] = []

func _init() -> void:
	name = "SpecialFx"
	_rng.seed = 60

## Builds only what these two fighters need
func setup(fighters: Array, characters: Array[Dictionary]) -> void:
	var names: Array = characters.map(func(c: Dictionary) -> String: return c["name"])
	if "RICO" in names:
		_build_arc()
	if "ING. VERO" in names:
		_build_waves()
	if "DON AURELIO" in names:
		_build_tower()
	if "MORXEL" in names:
		_build_cubes()
	for i in fighters.size():
		_marks.append(_build_mark(fighters[i], _special_color(fighters[i], characters[i])))

func play(kind: String, from: Node3D, to: Node3D, color: Color) -> void:
	_kind = kind
	_t = 0.0
	_from = from
	_to = to
	_color = color
	_arc_next = 0.0
	_tower_side = signf(to.global_position.x - from.global_position.x)
	if _tower:
		_tower.scale = Vector3.ONE

## The cable has no shape until Rico throws it: gives it one for the loading
func build_all(fighters: Array) -> void:
	if _arc:
		play("RICO", fighters[0], fighters[1], Color.WHITE)
		_update_arc(1.0)
		_kind = ""

## The hit landed
func finish(at: Vector3) -> void:
	_t = maxf(_t, BLOW)
	_spot = at

func _process(delta: float) -> void:
	_t += delta
	if _arc:
		_update_arc(delta)
	if _waves:
		_update_waves()
	if _tower:
		_update_tower(delta)
	if _cubes:
		_update_cubes()
	for mark in _marks:
		_update_mark(mark, delta)

func _is_on(kind: String, seconds: float) -> bool:
	return _kind == kind and _t < seconds

# ─── Rico: a cable and two arcs ─────────────────────────────────────────

func _build_arc() -> void:
	_arc = MeshInstance3D.new()
	_arc.mesh = ImmediateMesh.new()
	_arc.material_override = _light_material(2.6)
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arc)

func _update_arc(delta: float) -> void:
	_arc.visible = _is_on("RICO", 1.0)
	_arc_next -= delta
	if not _arc.visible or _arc_next > 0.0:
		return
	_arc_next = 0.066 if not VisualQuality.reduced_motion else 0.35
	const STEPS := 18
	var mesh: ImmediateMesh = _arc.mesh
	mesh.clear_surfaces()
	var start := _from.global_position + Vector3(0, 0.95, 0.1)
	var end := _to.global_position + Vector3(0, 0.9, 0.1)
	for strand in 3:
		var width: float = [0.07, 0.03, 0.022][strand]
		var color: Color = [_color, Color(0.80, 0.95, 1.0), _color.lerp(Color.WHITE, 0.4)][strand]
		var phase := _rng.randf() * TAU
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in STEPS + 1:
			var k := i / float(STEPS)
			var swell := sin(k * PI)
			var at := start.lerp(end, k) + Vector3(0, sin(k * 15.0 + phase), cos(k * 15.0 + phase)) * 0.34 * swell
			at.y += _rng.randf_range(-1, 1) * 0.13 * swell * (strand + 0.6)
			for side: float in [width, -width]:
				mesh.surface_set_color(color)
				mesh.surface_add_vertex(at + Vector3(0, side, 0))
		mesh.surface_end()

# ─── Vero: three octagonal waves that scan the whole set ────────────────

func _build_waves() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 8.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1.5) / 8.0)
		for corner: Array in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
			mesh.set_uv(Vector2(0, corner[1]))
			mesh.add_vertex(corner[0] + Vector3(0, corner[1], 0))
	var wall := mesh.commit()
	_wave_mat = ShaderMaterial.new()
	_wave_mat.shader = WAVE
	for i in 3:
		var wave := MeshInstance3D.new()
		wave.mesh = wall
		wave.material_override = _wave_mat
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wave.visible = false
		add_child(wave)
		_waves.append(wave)

func _update_waves() -> void:
	for i in 3:
		var k := (_t - i * 0.2) / 0.6
		var wave := _waves[i]
		wave.visible = _is_on("ING. VERO", 1.05) and k > 0.0 and k < 1.0
		if not wave.visible:
			continue
		var radius := lerpf(0.5, 11.0, 1.0 - pow(1.0 - k, 1.7))
		wave.global_position = _from.global_position + Vector3(0, 0.12 + i * 0.55, 0)
		wave.scale = Vector3(radius, 0.42, radius)
		wave.set_instance_shader_parameter("col", _color)
		wave.set_instance_shader_parameter("progress", k)
	_wave_mat.set_shader_parameter("body_a", _from.global_position if _from else Vector3.DOWN * 99.0)
	_wave_mat.set_shader_parameter("body_b", _to.global_position if _to else Vector3.DOWN * 99.0)
	_wave_mat.set_shader_parameter("bend", 0.0 if VisualQuality.reduced_motion else 0.010)

# ─── Don Aurelio: a tower falls from the sky ────────────────────────────

func _build_tower() -> void:
	var kit := MeshKit.new().lattice(Vector3.ZERO, 4.6, 0.62, 0.24, Color("#FFB020"), Color("#FFE9B8"))
	kit.use(Color("#F4F4F0"), MeshKit.PLASTIC)
	for q in 3:
		var turn := Basis(Vector3.UP, TAU * q / 3.0)
		kit.box(Vector3(0.26, 1.05, 0.12), Transform3D(turn, turn * Vector3(0, 4.1, 0.42)), 0.03)
	kit.use(Color("#FFB347"), MeshKit.PLASTIC).ball(0.12, Vector3(0, 4.85, 0), 8)
	kit.use(Color("#8A9096"), MeshKit.METAL, 0.6).box(Vector3(1.5, 0.16, 1.5), Transform3D(Basis(), Vector3(0, 0.08, 0)), 0.03)
	_tower = kit.node(0.8)
	_tower.layers = 3  # Also takes the light of the fighters: the set is dark during the special
	_tower.visible = false
	add_child(_tower)

func _update_tower(delta: float) -> void:
	_tower.visible = _is_on("DON AURELIO", 1.6) and _t >= TOWER_START
	if not _tower.visible:
		return
	var fall := clampf((_t - TOWER_START) / TOWER_FALL, 0.0, 1.0)
	if _t < BLOW:  # Beside and behind the rival, so it never covers it
		var at := _to.global_position + Vector3(_tower_side * 0.55, TOWER_HEIGHT * (1.0 - fall * fall), -1.15)
		_tower.global_position = at
		var since := maxf(_t - TOWER_START - TOWER_FALL, 0.0)
		_tower.rotation = Vector3(0, 0.4, 0.05 * sin(since * 34.0) * exp(-since * 7.0) if fall >= 1.0 else 0.0)
		if fall >= 1.0 and since <= delta:
			tower_landed.emit(at)
	else:  # The blow knocks it down towards the back
		var k := (_t - BLOW) / 0.6
		_tower.rotation = Vector3(-1.5 * k * k, 0.4, 0)
		_tower.scale = Vector3.ONE * (1.0 - smoothstep(0.7, 1.0, k))

# ─── MorXel: his data takes the rival apart ─────────────────────────────

func _build_cubes() -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = CUBES
	for i in CUBES:
		_seeds.append(Vector4(_rng.randf_range(-1, 1), _rng.randf(), _rng.randf(), _rng.randf()))
		mesh.set_instance_color(i, Color("#3CFFA6").lerp(Color("#0E7A4E"), _rng.randf()))
	_cubes = MultiMeshInstance3D.new()
	_cubes.multimesh = mesh
	_cubes.material_override = _light_material(1.25)
	_cubes.material_override.vertex_color_is_srgb = true
	_cubes.material_override.cull_mode = BaseMaterial3D.CULL_BACK
	_cubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cubes.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	_cubes.visible = false
	add_child(_cubes)

func _update_cubes() -> void:
	_cubes.visible = _is_on("MORXEL", BLOW + 0.7)
	if not _cubes.visible:
		return
	if _t >= BLOW:
		_burst_cubes((_t - BLOW) / 0.7)
		return
	var start := _from.global_position + Vector3(0, 0.95, 0)
	var end := _to.global_position + Vector3(0, 0.9, 0)
	for i in CUBES:
		var r := _seeds[i]
		# Out of the body to a cloud behind him, then one by one to the rival
		var angle := r.x * PI * 0.62
		var cloud := start + Vector3(sin(angle) * (0.9 + r.y * 0.9), 0.35 + cos(angle) * (0.8 + r.y * 0.7), -0.7 - r.z * 0.9)
		var out := ease(clampf(_t / 0.32, 0.0, 1.0), 0.35)
		var go := clampf((_t - 0.34 - r.w * 0.36) / 0.28, 0.0, 1.0)
		var at := start.lerp(cloud, out)
		var bend := Vector3(0, 0.7 * r.x, -0.5) * sin(go * PI)
		at = at.lerp(end + Vector3(r.x * 0.35, (r.y - 0.5) * 1.3, -0.55), go * go) + bend
		var size := (0.09 + r.z * 0.13) * out * (1.0 - smoothstep(0.88, 1.0, go))
		var turn := Basis.from_euler(Vector3(_t * 7.0 * r.x, _t * 6.0 + r.w * 6.0, 0)).scaled(Vector3.ONE * maxf(size, 0.0001))
		_cubes.multimesh.set_instance_transform(i, Transform3D(turn, at))

## They leave the rival in every direction, always behind it
func _burst_cubes(k: float) -> void:
	for i in CUBES:
		var r := _seeds[i]
		var way := Vector3(sin(r.w * TAU), cos(r.w * TAU), -0.25 - r.z * 0.4) * (1.2 + r.y * 2.6)
		var at := _spot + Vector3(0, 0, -0.5) + way * ease(k, 0.35) + Vector3(0, -1.6 * k * k, 0)
		var size := (0.08 + r.z * 0.14) * (1.0 - k * k)
		var turn := Basis.from_euler(Vector3(k * 9.0 * r.x, k * 7.0, 0)).scaled(Vector3.ONE * maxf(size, 0.0001))
		_cubes.multimesh.set_instance_transform(i, Transform3D(turn, at))

# ─── Equipment specials ─────────────────────────────────────────────────

func _special_color(fighter: Node3D, character: Dictionary) -> Color:
	var equipment: Dictionary = GameMgr.p1_equipment if fighter.player_id == 1 else GameMgr.p2_equipment
	if not fighter.equip_specials.is_empty():
		for piece in equipment.values():
			if piece and piece.special_passive == fighter.equip_specials[0]:
				return piece.color
	return character["accent"]

## An octagon at the feet, and another one in front of the body for the shield
func _build_mark(fighter: Node3D, color: Color) -> Dictionary:
	var material := _light_material(1.7)
	material.albedo_color = Color(color.lightened(0.15) * 1.7, 1.0)
	material.vertex_color_use_as_albedo = false
	var ring := _octagon(0.72, 0.035, material)
	ring.rotation.x = PI / 2.0
	var shield := _octagon(0.86, 0.045, material)
	shield.add_child(_octagon(0.70, 0.014, material))
	return {"fighter": fighter, "ring": ring, "shield": shield, "cooldown": 0.0, "left": 0.0}

func _octagon(radius: float, thickness: float, material: Material) -> MeshInstance3D:
	var points := PackedVector3Array()
	for i in 9:
		points.append(Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 0.5) / 8.0) * radius)
	var octagon := MeshInstance3D.new()
	octagon.mesh = MeshKit.new().tube(points, [thickness], 4).mesh()
	octagon.material_override = material
	octagon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	octagon.visible = false
	if radius != 0.70:
		add_child(octagon)
	else:
		octagon.visible = true
	return octagon

func _update_mark(mark: Dictionary, delta: float) -> void:
	var fighter: CharacterBody3D = mark.fighter
	if fighter.special_cooldown > mark.cooldown:
		mark.left = MARK_MINIMUM
	mark.cooldown = fighter.special_cooldown
	mark.left -= delta
	var pulse := 1.0 + sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.03
	mark.ring.visible = fighter.special_active_timer > 0.0 or mark.left > 0.0
	mark.ring.global_position = fighter.global_position + Vector3(0, 0.07, 0)
	mark.ring.scale = Vector3.ONE * pulse
	mark.shield.visible = fighter.special_shield_active
	var side := 1.0 if fighter.facing_right else -1.0
	mark.shield.global_position = fighter.global_position + Vector3(side * 0.72, 0.85, 0)
	mark.shield.rotation.y = side * deg_to_rad(62.0)
	mark.shield.scale = Vector3.ONE * pulse

func _light_material(energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	material.albedo_color = Color(energy, energy, energy)
	return material
