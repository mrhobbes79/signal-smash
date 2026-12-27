class_name MonterreySet
extends Node3D
## Everything visual of the Monterrey rooftop. No collision here: platforms and hazard stay in fight_test.gd.
## Rule for every set: nothing taller than 0.5 m in front of z = -1.8, so no prop ever covers a fighter.

const RIDGE := preload("res://scripts/visual/shaders/ridge.gdshader")
const SKYLINE := preload("res://scripts/visual/shaders/skyline.gdshader")
var _beacons: Array[MeshInstance3D] = []
var _laser: Node3D
var _cloths: Array[MeshInstance3D] = []
var _windows := 0.40

func setup(weather: int) -> MonterreySet:
	name = "MonterreySet"
	add_to_group("visual_quality")
	_windows = [0.40, 0.62, 0.5][weather]
	_far()
	_city()
	_building()
	_roof()
	_towers()
	_washing()
	return self

func _kit(n: MeshKit, tiles := 0.4) -> void:
	add_child(n.node(tiles))

## Runs again when the player changes the quality in the middle of a fight
func apply_quality() -> void:
	for cloth in _cloths:
		cloth.set_instance_shader_parameter("sway", 0.16 if VisualQuality.on("cloth") else 0.0)

func _ridge(z: float, w: float, d: float, y: float, prof: Callable, lo: String, hi: String, lights: float, sd: int,
	cols := 90) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.ridge(w, d, prof, cols, 9, 1.0, sd)
	mi.position = Vector3(0, y, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = RIDGE
	m.set_shader_parameter("maps", Surfaces.MAPS)
	m.set_shader_parameter("low", Color(lo))
	m.set_shader_parameter("high", Color(hi))
	m.set_shader_parameter("lights_amount", lights)
	mi.material_override = m
	add_child(mi)

static func _g(t: float, c: float, w: float, h: float) -> float:
	return h * exp(-pow((t - c) / w, 2.0))

func _far() -> void:
	# Cerro de la Silla: two peaks and the saddle, sun setting in the dip
	var silla := func(t: float) -> float: return 7.0 + _g(t, 0.345, 0.034, 15.5) + _g(t, 0.30, 0.05, 6.0) + _g(t, 0.425, 0.030,
		13.0) + _g(t, 0.465, 0.05, 7.5) + _g(t, 0.56, 0.06, 5.0) + _g(t, 0.22, 0.07, 3.5)
	var sierra := func(t: float) -> float: return 14.0 + 7.0 * sin(t * 9.0 + 0.6) + 4.0 * sin(t * 23.0) + _g(t, 0.80, 0.09,
		13.0) + _g(t, 0.06, 0.09, 12.0)
	_ridge(-190.0, 420.0, 30.0, -8.0, sierra, "#4A2F66", "#6A3F74", 0.0, 5, 110)
	_ridge(-125.0, 230.0, 34.0, -8.0, silla, "#3A1E3E", "#7A3440", 0.05, 3, 120)
	var hills := func(t: float) -> float: return 5.5 + 2.4 * sin(t * 13.0) + 1.5 * sin(t * 31.0 + 1.0)
	_ridge(-88.0, 190.0, 16.0, -10.0, hills, "#2E1A30", "#54303A", 0.30, 9, 90)

func _city() -> void:
	var g := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(420, 260)
	g.mesh = gp
	g.position = Vector3(0, -12.0, -60.0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Surfaces.dress(g, Color("#3A2238"), MeshKit.CONCRETE, 0.0, 0.08)
	add_child(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	var xf: Array[Transform3D] = []
	var co: PackedColorArray = []
	var cu: PackedColorArray = []
	var tones := ["#4A3658", "#5C3F5C", "#744656", "#3A3050", "#84505A", "#322A48"]
	for ring: Array in [[-6.0, 9, 3.0, 5.5, 2.6], [-17.0, 13, 5.0, 9.0, 1.7], [-26.0, 18, 6.0, 12.5, 2.6],
		[-40.0, 26, 7.0, 15.0, 4.2], [-60.0, 34, 7.0, 16.0, 6.0]]:
		for k in ring[1]:
			var z: float = ring[0] + rng.randf_range(-3, 3)
			var x: float = (k + rng.randf_range(-0.3, 0.3) - ring[1] / 2.0 + 0.5) * ring[4] * 2.05
			# neighbours on both sides only
			if ring[0] == -6.0 and absf(x) < 11.5:
				continue
			# view corridor to the saddle
			var az := rad_to_deg(atan2(x, -z + 11.0))
			var open := clampf(absf(az + 11.0) / 13.0, 0.0, 1.0)
			var h: float = rng.randf_range(ring[2], ring[3]) * lerpf(0.62, 1.0, open)
			var w: float = rng.randf_range(0.7, 1.15) * ring[4]
			var t := Transform3D(Basis.from_scale(Vector3(w, h, w * rng.randf_range(0.8, 1.2))),
				Vector3(x, -12.0 + h / 2.0 + absf(z) * 0.05, z))
			xf.append(t)
			co.append(Color(tones[rng.randi() % 6]))
			cu.append(Color(rng.randf(), rng.randf(), rng.randf(), 0))
			if rng.randf() < 0.55:  # set-back top or stair tower
				var h2 := rng.randf_range(0.5, 1.6)
				xf.append(Transform3D(Basis.from_scale(Vector3(w * 0.5, h2, w * 0.5)), Vector3(x + w * 0.12, t.origin.y + h / 2.0 + h2 / 2.0, z)))
				co.append(co[-1])
				cu.append(Color(0.9, 1, 1, 0))
	for side: float in [-1.0, 1.0]:  # low neighbours beside and in front, seen when the camera pulls back
		for q in 9:
			var w2 := rng.randf_range(2.6, 4.4)
			var h3 := rng.randf_range(3.0, 6.8)
			xf.append(Transform3D(Basis.from_scale(Vector3(w2, h3, w2)), Vector3(side * (11.8 + (q % 3) * 5.0 + rng.randf()), -12.0 + h3 / 2.0, 6.0 - (q / 3) * 5.2)))
			co.append(Color(tones[rng.randi() % 6]))
			cu.append(Color(rng.randf(), rng.randf(), rng.randf(), 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var bm := BoxMesh.new()
	mm.mesh = bm
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
		mm.set_instance_color(k, co[k].srgb_to_linear())
		mm.set_instance_custom_data(k, cu[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = SKYLINE
	m.set_shader_parameter("lit_amount", _windows)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# the plaza monument, a tall slab with a laser, and two smokestacks
	var k := MeshKit.new().use(Color("#D9541E"), MeshKit.CONCRETE)
	k.box(Vector3(2.4, 19.0, 0.9), Transform3D(Basis(), Vector3(17.5, -1.6, -38.0)), 0.05)
	k.use(Color("#B9A6A0"), MeshKit.CONCRETE).cyl(0.75, 20.0, Transform3D(Basis(), Vector3(-31.0, -3.0, -48.0)), 8, 0.5)
	k.cyl(0.75, 17.0, Transform3D(Basis(), Vector3(-34.5, -4.0, -50.0)), 8, 0.5)
	k.use(Color("#C8322B"), MeshKit.PAINT).cyl(0.62, 1.4, Transform3D(Basis(), Vector3(-31.0, 5.6, -48.0)), 8)
	k.cyl(0.62, 1.4, Transform3D(Basis(), Vector3(-34.5, 3.0, -50.0)), 8)
	_kit(k, 0.3)
	_laser = Node3D.new()
	_laser.position = Vector3(17.5, 8.1, -38.0)
	add_child(_laser)
	var beam := MeshInstance3D.new()
	var bq := BoxMesh.new()
	bq.size = Vector3(90, 0.10, 0.10)
	beam.mesh = bq
	beam.position.x = -45.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmt := StandardMaterial3D.new()
	bmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmt.albedo_color = Color(0.25, 1.3, 0.55, 0.5)
	bmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmt.disable_fog = true
	beam.material_override = bmt
	_laser.add_child(beam)

func _building() -> void:
	# The building you are standing on: the lower fifth of the screen used to be an empty void
	var k := MeshKit.new().use(Color("#6E4B45"), MeshKit.BRICK)
	k.box(Vector3(15.7, 11.0, 7.7), Transform3D(Basis(), Vector3(0, -6.1, 0)), 0.0)
	k.use(Color("#B08E7C"), MeshKit.CONCRETE)
	k.box(Vector3(16.06, 0.52, 0.10), Transform3D(Basis(), Vector3(0, -0.27, 3.98)), 0.02)  # Band over the edge of the roof
	k.box(Vector3(16.3, 0.34, 8.3), Transform3D(Basis(), Vector3(0, -0.70, 0)), 0.07)
	k.box(Vector3(16.0, 0.16, 8.0), Transform3D(Basis(), Vector3(0, -4.05, 0)), 0.04)
	for x in [-7.75, -3.9, 0.0, 3.9, 7.75]:
		k.box(Vector3(0.42, 10.6, 0.3), Transform3D(Basis(), Vector3(x, -6.1, 3.86)), 0.05)
	k.use(Color("#3A2A33"), MeshKit.METAL, 0.5)
	for x in [-6.6, -5.05, -2.7, -1.2, 1.2, 2.7, 5.05, 6.6]:
		k.box(Vector3(1.06, 1.6, 0.12), Transform3D(Basis(), Vector3(x, -2.45, 3.9)), 0.03)
	k.use(Color("#C9CDD2"), MeshKit.METAL, 0.6)
	for x in [-5.05, 2.7]:
		k.box(Vector3(0.7, 0.44, 0.5), Transform3D(Basis(), Vector3(x, -3.5, 4.1)))
	_kit(k, 0.5)
	for w: Array in [[-6.6, "#FFC46B", 1.5], [-5.05, "#FFC46B", 0.9], [-2.7, "#5B4A6A", 0.0], [-1.2, "#FFD79A", 1.3],
		[1.2, "#7FE3FF", 1.2], [2.7, "#5B4A6A", 0.0], [5.05, "#FFC46B", 1.5], [6.6, "#FF9A5C", 1.0]]:
		var g := MeshInstance3D.new()
		g.mesh = MeshKit.bevel_box(Vector3(0.86, 1.38, 0.06))
		g.position = Vector3(w[0], -2.45, 3.95)
		Surfaces.dress(g, Color(w[1]).darkened(0.25), MeshKit.FABRIC, 0.0, 0.5, w[2] * 0.42)
		add_child(g)
	# striped awnings
	var aw := MeshKit.new()
	for x0: float in [-5.85, 5.85]:
		for s in 7:
			aw.use(Color("#C9B8AC") if s % 2 else Color("#9C4846"), MeshKit.FABRIC)
			aw.box(Vector3(0.44, 0.05, 0.9), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x0 + (s - 3) * 0.44, -1.42, 4.25)),
				0.0)
	_kit(aw)

func _roof() -> void:
	var k := MeshKit.new()
	# parapet at the back and stub returns, coping in light concrete
	k.use(Color("#C8683C"), MeshKit.BRICK).box(Vector3(16.0, 0.55, 0.28), Transform3D(Basis(), Vector3(0, 0.27, -3.86)), 0.0)
	k.use(Color("#EAD2B0"), MeshKit.CONCRETE).box(Vector3(16.3, 0.12, 0.42), Transform3D(Basis(), Vector3(0, 0.60, -3.86)))
	# rebar left on the corners for the next floor
	for x: float in [-7.7, 7.7]:
		k.use(Color("#CBB59C"), MeshKit.CONCRETE).box(Vector3(0.42, 0.9, 0.42), Transform3D(Basis(), Vector3(x, 0.45, -3.7)))
		for r in 4:
			k.use(Color("#8A4A2C"), MeshKit.METAL, 0.5)
			k.tube([Vector3(x + (r % 2) * 0.2 - 0.1, 0.9, -3.8 + (r / 2) * 0.2), Vector3(x + (r % 2) * 0.24 - 0.12, 1.55 + r * 0.07, -3.82 + (r / 2) * 0.24)],
				[0.016], 4)
	# stairwell with corrugated roof and lamp
	k.use(Color("#E2A15A"), MeshKit.CONCRETE).box(Vector3(1.5, 2.0, 1.4), Transform3D(Basis(), Vector3(-7.0, 1.0, -2.9)), 0.04)
	k.use(Color("#9FB0B8"), MeshKit.CORRUGATED, 0.4)
	k.box(Vector3(1.9, 0.08, 1.8), Transform3D(Basis(Vector3.BACK, 0.10), Vector3(-7.0, 2.1, -2.85)), 0.02)
	k.use(Color("#2F6F73"), MeshKit.PAINT)
	k.box(Vector3(0.72, 1.45, 0.08), Transform3D(Basis(), Vector3(-6.9, 0.74, -2.18)), 0.03)
	k.use(Color("#E8D9B8"), MeshKit.METAL, 0.6).ball(0.04, Vector3(-6.62, 0.72, -2.12), 6)
	# AC units, ducts and gas tank along the back
	for p: Vector3 in [Vector3(-4.6, 0.36, -3.1), Vector3(3.4, 0.36, -3.15), Vector3(4.5, 0.36, -3.1)]:
		k.use(Color("#D5D8D6"), MeshKit.METAL, 0.3).box(Vector3(0.9, 0.66, 0.7), Transform3D(Basis(), p))
		k.use(Color("#30343C"), MeshKit.METAL, 0.4)
		k.cyl(0.26, 0.04, Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(-0.12, 0.0, 0.36)), 8)
		k.use(Color("#8A9096"), MeshKit.METAL, 0.6)
		for f in 3:
			k.box(Vector3(0.5, 0.02, 0.03), Transform3D(Basis(), p + Vector3(-0.12, -0.12 + f * 0.12, 0.385)), 0.0)
	k.use(Color("#C9CCCB"), MeshKit.METAL, 0.7)
	k.tube([Vector3(-4.1, 0.30, -3.3), Vector3(-2.2, 0.30, -3.3), Vector3(-1.9, 0.34, -3.35), Vector3(3.0, 0.34, -3.35)], [0.10],
		6)
	k.use(Color("#E8E4DA"), MeshKit.PAINT).cyl(0.36, 1.5, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(6.3, 0.62, -3.0)), 8)
	k.use(Color("#6B7280"), MeshKit.METAL, 0.5).box(Vector3(0.1, 0.4, 0.5), Transform3D(Basis(), Vector3(5.8, 0.2, -3.0)))
	k.box(Vector3(0.1, 0.4, 0.5), Transform3D(Basis(), Vector3(6.8, 0.2, -3.0)))
	# cable spool, blocks and plant pots: installer's rooftop
	k.use(Color("#C58B4E"), MeshKit.WOOD)
	k.cyl(0.42, 0.07, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-2.6, 0.42, -2.85)), 10)
	k.cyl(0.42, 0.07, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-2.6, 0.42, -3.25)), 10)
	k.use(Color("#1E8FE0"), MeshKit.PLASTIC)
	k.cyl(0.28, 0.34, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-2.6, 0.42, -3.05)), 10)
	k.use(Color("#B8AFA6"), MeshKit.CONCRETE)
	for b: Vector3 in [Vector3(1.6, 0.13, -3.2), Vector3(2.05, 0.13, -3.2), Vector3(1.8, 0.38, -3.2)]:
		k.box(Vector3(0.42, 0.24, 0.24), Transform3D(Basis(Vector3.UP, b.x), b))
	for p: float in [-5.6, 0.7, 7.1]:
		k.use(Color("#C4532D"), MeshKit.PLASTIC).cyl(0.15, 0.3, Transform3D(Basis(), Vector3(p, 0.15, -3.35)), 8, 0.2)
		k.use(Color("#3F8F4A"), MeshKit.FOLIAGE)
		for l in 5:
			k.box(Vector3(0.07, 0.62, 0.03),
				Transform3D(Basis(Vector3.UP, l * 1.26) * Basis(Vector3.RIGHT, 0.42), Vector3(p + sin(l * 1.26) * 0.12, 0.55, -3.35 + cos(l * 1.26) * 0.12)),
				0.0, 0.15)
	_kit(k, 0.55)
	# water tanks on the side platforms, ribbed, at the back edge
	for tx: float in [-5.7, 5.7]:
		var t := MeshKit.new().use(Color("#2B2F38"), MeshKit.PLASTIC)
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for s: Array in [[0.0, 0.50], [0.10, 0.54], [0.26, 0.50], [0.36, 0.54], [0.52, 0.50], [0.62, 0.54], [0.80, 0.48],
			[0.98, 0.26], [1.02, 0.20]]:
			pts.append(Vector3(tx, 2.42 + s[0], -0.95))
			rr.append(s[1])
		t.tube(pts, rr, 12)
		t.use(Color("#1D86D8"), MeshKit.PLASTIC).cyl(0.22, 0.09, Transform3D(Basis(), Vector3(tx, 3.48, -0.95)), 10)
		t.use(Color("#8C5A3A"), MeshKit.METAL, 0.4)
		for l: Vector2 in [Vector2(-0.34, -0.34), Vector2(0.34, -0.34), Vector2(-0.34, 0.34), Vector2(0.34, 0.34)]:
			t.box(Vector3(0.06, 0.3, 0.06), Transform3D(Basis(), Vector3(tx + l.x, 2.28, -0.95 + l.y)), 0.0)
		t.use(Color("#E8E4DA"), MeshKit.PLASTIC)
		t.tube([Vector3(tx + 0.5, 2.5, -0.9), Vector3(tx + 0.75, 2.5, -0.9), Vector3(tx + 0.75, 0.3, -1.3), Vector3(tx + 0.75, 0.1, -3.2)],
			[0.035], 5)
		_kit(t, 0.6)
	# steel legs and braces under the side platforms, so they stop floating
	var s := MeshKit.new().use(Color("#7A4A38"), MeshKit.METAL, 0.5)
	for px: float in [-5.0, 5.0]:
		for q: Vector2 in [Vector2(-1.6, -1.35), Vector2(1.6, -1.35)]:
			s.box(Vector3(0.12, 1.86, 0.12), Transform3D(Basis(), Vector3(px + q.x, 0.93, q.y)), 0.02)
		s.tube([Vector3(px - 1.6, 0.1, -1.35), Vector3(px + 1.6, 1.8, -1.35)], [0.035], 4)
		s.tube([Vector3(px + 1.6, 0.1, -1.35), Vector3(px - 1.6, 1.8, -1.35)], [0.035], 4)
		s.box(Vector3(3.5, 0.14, 0.10), Transform3D(Basis(), Vector3(px, 1.78, 1.42)), 0.02)
	_kit(s)

func _towers() -> void:
	for d: Array in [[Vector3(-6.0, 0, -3.3), 6.4, 0], [Vector3(6.0, 0, -3.3), 5.0, 3]]:
		var b: Vector3 = d[0]
		var h: float = d[1]
		var k := MeshKit.new()
		k.lattice(b, h, 0.34, 0.13)
		k.use(Color("#F4F4F0"), MeshKit.PLASTIC)  # sector panels
		for q in 3:
			var an: float = TAU * q / 3.0 + PI / 2.0 + d[2]
			k.box(Vector3(0.20, 0.95, 0.09),
				Transform3D(Basis(Vector3.UP, -an + PI / 2.0), b + Vector3(cos(an) * 0.34, h - 0.55, sin(an) * 0.34)),
				0.03)
		k.use(Color("#8A9096"), MeshKit.METAL, 0.6).cyl(0.03, 0.9, Transform3D(Basis(), b + Vector3(0, h + 0.4, 0)), 5)
		for o: Array in [[h * 0.56, 0.30, 0.6], [h * 0.40, 0.22, -0.7]]:  # microwave drums
			var bs := Basis(Vector3.UP, o[2]) * Basis(Vector3.RIGHT, PI / 2.0)
			var at := b + Vector3(sin(o[2]) * 0.42, o[0], cos(o[2]) * 0.42)
			k.use(Color("#E9ECEA"), MeshKit.PLASTIC).cyl(o[1], 0.2, Transform3D(bs, at), 10)
			k.use(Color("#FF7A1A"), MeshKit.PLASTIC).cyl(o[1] * 0.35, 0.22, Transform3D(bs, at), 8)
		_kit(k, 0.8)
		var l := MeshInstance3D.new()
		l.mesh = MeshKit.new().ball(0.085, Vector3.ZERO, 8).mesh()
		l.position = b + Vector3(0, h + 0.9, 0)
		Surfaces.dress(l, Color("#FF2A1E"), MeshKit.PLASTIC, 0.0, 0.4, 5.0)
		add_child(l)
		_beacons.append(l)
	var c := MeshKit.new().use(Color("#17131C"), MeshKit.PLASTIC)
	for i in 3:
		c.cable(Vector3(-6.0, 5.9 - i * 0.55, -3.3), Vector3(6.0, 4.7 - i * 0.5, -3.3), 0.65 + i * 0.12, 0.018)
	for i in 3:
		c.cable(Vector3(-6.0, 5.8 - i * 0.6, -3.3), Vector3(-19.0, 5.2 - i * 0.5, -15.0), 1.1, 0.02, 10)
		c.cable(Vector3(6.0, 4.7 - i * 0.5, -3.3), Vector3(20.0, 6.0 - i * 0.5, -17.0), 1.2, 0.02, 10)
	_kit(c)

func _washing() -> void:
	# behind the fight: the old line hung at z = 1.5, in front of jumping fighters
	var line := MeshKit.new()
	line.use(Color("#E6E0D4"), MeshKit.FABRIC).cable(Vector3(-4.2, 2.25, -2.7), Vector3(4.2, 2.35, -2.7), 0.28, 0.010, 12)
	line.use(Color("#7A7F86"), MeshKit.METAL, 0.5).cyl(0.035, 2.4, Transform3D(Basis(), Vector3(-4.2, 1.2, -2.7)), 6)
	line.cyl(0.035, 2.4, Transform3D(Basis(), Vector3(4.2, 1.2, -2.7)), 6)
	_kit(line)
	for d: Array in [[-3.2, "#E8433A", 0.55, 0.62], [-2.3, "#F4F0E6", 0.7, 0.8], [-1.2, "#2F7FE8", 0.5, 0.6],
		[1.3, "#FFC93C", 0.6, 0.66], [2.2, "#F4F0E6", 0.45, 0.7], [3.1, "#8E4BE0", 0.6, 0.62]]:
		var sag: float = 0.28 * 4.0 * ((d[0] + 4.2) / 8.4) * (1.0 - (d[0] + 4.2) / 8.4)
		var q := PlaneMesh.new()
		q.size = Vector2(d[2], d[3])
		q.subdivide_width = 3
		q.subdivide_depth = 4
		q.orientation = PlaneMesh.FACE_Z
		var k := MeshKit.new().append_mesh(q, Transform3D(), Color.WHITE, MeshKit.FABRIC)
		# sway weight: 0 at the pegs, 1 at the hem
		for v in k._u.size():
			k._u[v].y = 0.5 - k._v[v].y / d[3]
		var back := k._i.duplicate()
		back.reverse()
		k._i.append_array(back)
		var mi := k.node(1.2)
		mi.position = Vector3(d[0], 2.27 - sag - d[3] / 2.0 + 0.02, -2.7)
		mi.set_instance_shader_parameter("tint", Color(d[1]))
		add_child(mi)
		_cloths.append(mi)
	apply_quality()

func _process(_d: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for k in _beacons.size():
		_beacons[k].set_instance_shader_parameter("surf",
			Vector4(MeshKit.PLASTIC, 0, 0.4, 6.0 if fmod(t + k * 0.7, 1.6) < 0.8 else 0.4))
	_laser.rotation.y = 0.35 * sin(t * 0.22) - 0.25
