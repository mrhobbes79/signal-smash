class_name BogotaSet
extends SetKit
## A stone terrace in the cloud forest, at a cold dawn: a sea of clouds below, three ranges of mountains, a waterfall
## and a white sanctuary on the crest.

const PUFF := preload("res://scripts/visual/shaders/puff.gdshader")
const MOSS: Array[Color] = [Color("#3C8038"), Color("#5FA83A"), Color("#8CC242"), Color("#2A6236")]
const FLOWERS: Array[Color] = [Color("#E858A8"), Color("#B06BE8"), Color("#FF9A3C"), Color("#FFE06A"), Color("#FFFFFF")]

var _clouds: Array[MultiMeshInstance3D] = []

func _build() -> void:
	_mountains()
	_cloud_sea()
	_sanctuary()
	_waterfall()
	_forest()
	_terrace()
	_plants()
	_lookouts()

func _mountains() -> void:
	var back := func(t: float) -> float: return 15.0 + 5.0 * sin(t * 8.0 + 1.0) + 3.0 * sin(t * 21.0) + hump(t, 0.18, 0.08, 9.0) + hump(t, 0.70, 0.06, 12.0)
	var middle := func(t: float) -> float: return 9.0 + 4.0 * sin(t * 7.0 + 4.0) + 2.4 * sin(t * 19.0 + 2.0) + hump(t, 0.34, 0.07, 9.0) + hump(t, 0.86, 0.10, 8.0)
	add_ridge(-190.0, 440.0, 26.0, -9.0, back, "#5E86A0", "#8FB0BE", 0.0, 21, 110)
	add_ridge(-125.0, 300.0, 26.0, -10.0, middle, "#3E6E70", "#6E9A8A", 0.03, 22, 110)
	# The near slope rises at both sides and leaves the sun in the middle
	var near := func(t: float) -> float: return 1.5 + 13.0 * pow(absf(t - 0.52) * 2.0, 1.5) + 1.4 * sin(t * 37.0)
	add_ridge(-58.0, 130.0, 22.0, -11.0, near, "#2F5A40", "#5E8A4E", by_weather(0.05, 0.12, 0.10), 23, 100)

func _cloud_sea() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var material := ShaderMaterial.new()
	material.shader = PUFF
	var tones: Array[Color] = [Color("#F0F9FB"), Color("#D8EFF5"), Color("#C2E3ED"), Color("#ACD7E4")]
	var shade := Color("#5FA3BC")
	var base := Color("#C6E2EA")
	if weather == 1:
		tones = [Color("#7F9BD2"), Color("#6A86C2"), Color("#93ACDC"), Color("#5C76AE")]
		shade = Color("#2C4078")
		base = Color("#1E2E5E")
	elif weather == 2:
		tones = [Color("#93A0AC"), Color("#808D9A"), Color("#A4AFB8"), Color("#6E7B88")]
		shade = Color("#454F5C")
		base = Color("#3E4854")
	material.set_shader_parameter("shade", shade)
	material.set_shader_parameter("base", base)
	var puff := MeshKit.new().ball(1.0, Vector3.ZERO, 8).mesh()
	for layer: Array in [[-12.0, -4.6, 46, 3.1, 26.0], [-30.0, -5.2, 64, 4.8, 46.0], [-62.0, -5.6, 54, 9.0, 90.0], [7.0, -5.2, 34, 2.7, 22.0]]:
		var places: Array[Transform3D] = []
		for i in layer[2]:
			var size: float = layer[3] * rng.randf_range(0.6, 1.35)
			var place := Vector3(rng.randf_range(-layer[4], layer[4]), layer[1] + rng.randf_range(-0.5, 0.5), layer[0] + rng.randf_range(-1.0, 1.0) * absf(layer[0]) * 0.34)
			places.append(Transform3D(Basis.from_scale(Vector3(size * 1.6, size * 0.85, size * 1.15)), place))
		_clouds.append(add_crowd(puff, places, tones, material, true))
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(420, 260)
	floor_.position = Vector3(0, -6.6, -60.0)
	floor_.material_override = material
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_)

func _sanctuary() -> void:
	# White church with one bell tower, alone on a peak to the left, and the cable that climbs to it
	var peak := func(t: float) -> float: return 1.0 + hump(t, 0.5, 0.17, 15.0) + hump(t, 0.32, 0.12, 5.0)
	add_ridge(-74.0, 46.0, 14.0, -9.0, peak, "#2E5640", "#54804C", 0.0, 24, 60).position.x = -25.0
	var o := Vector3(-25.0, 6.4, -73.4)
	var k := MeshKit.new().use(Color("#FBF6EA"), MeshKit.CONCRETE)
	k.box(Vector3(5.2, 2.6, 3.0), at(o + Vector3(0.6, 1.3, 0)), 0.05).box(Vector3(1.7, 5.2, 1.7), at(o + Vector3(-2.7, 2.6, 0.4)), 0.05)
	k.use(Color("#B4563A"), MeshKit.CORRUGATED).box(Vector3(5.4, 0.14, 2.0), at(o + Vector3(0.6, 2.95, 0.85), Vector3(26, 0, 0)), 0.0).box(Vector3(5.4, 0.14, 2.0), at(o + Vector3(0.6, 2.95, -0.85), Vector3(-26, 0, 0)), 0.0)
	k.box(Vector3(1.9, 1.7, 1.9), at(o + Vector3(-2.7, 6.0, 0.4)), 0.0, 0.05)
	k.use(Color("#6A6258"), MeshKit.METAL).box(Vector3(0.6, 0.9, 0.1), at(o + Vector3(-2.7, 4.3, 1.26)), 0.0)
	k.use(Color("#3A3632"), MeshKit.PLASTIC).cable(o + Vector3(3.4, 1.8, 0), Vector3(-4.0, -5.0, -52.0), 1.6, 0.05, 12)
	k.use(Color("#D8433A"), MeshKit.PAINT).box(Vector3(1.3, 1.0, 0.9), at(Vector3(-17.0, -0.6, -62.6)), 0.15)
	add_far(k)
	var lit := MeshKit.new().use(Color("#FFCB7A"), MeshKit.PLASTIC)
	for i in 4:
		lit.box(Vector3(0.36, 0.8, 0.05), at(o + Vector3(-0.9 + i * 1.1, 1.3, 1.53)), 0.0)
	add_glow(lit, by_weather(0.9, 2.0, 1.6))

func _waterfall() -> void:
	# Cliff on the right with water in three jumps
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for i in 26:
		var x := 5.4 + (i % 6) * 2.1 + rng.randf_range(-0.5, 0.5)
		var y := -6.0 + (i / 6) * 3.1
		k.use(Color("#5C6A62").lerp(Color("#7C8A76"), rng.randf()), MeshKit.ROCK)
		k.box(Vector3(2.9, 3.7, 3.0), at(Vector3(x, y, -17.5 - rng.randf_range(0.0, 1.6) - (i / 6) * 0.7), Vector3(rng.randf_range(-8, 8), rng.randf_range(-24, 24), rng.randf_range(-8, 8))), 0.35)
		if rng.randf() < 0.75:
			k.use(MOSS[rng.randi() % 4], MeshKit.FOLIAGE).ball(rng.randf_range(0.7, 1.4), Vector3(x + rng.randf_range(-1, 1), y + 1.9, -16.4 - (i / 6) * 0.7), 6, Vector3(1.3, 0.55, 0.9))
	add_far(k, 0.3)
	var water := MeshKit.new()
	for jump: Array in [[9.5, 6.2, 3.6, 1.5, -17.2], [9.2, 2.4, 3.9, 2.0, -16.0], [8.9, -2.4, 5.4, 2.6, -15.0]]:
		for strand in 5:
			var w: float = jump[3] / 5.0
			water.use(Color("#F2FBFF") if strand % 2 else Color("#CBE6EE"), MeshKit.PLASTIC, 0.3 + 0.15 * strand)
			water.box(Vector3(w * 1.15, jump[2], 0.16), at(Vector3(jump[0] - jump[3] / 2.0 + (strand + 0.5) * w, jump[1], jump[4] + 0.05 * (strand % 2))), 0.0)
		water.use(Color("#FFFFFF"), MeshKit.PLASTIC, 0.8)
		for foam in 6:
			water.ball(0.42, Vector3(jump[0] - jump[3] * 0.6 + foam * jump[3] * 0.24, jump[1] - jump[2] / 2.0 - 0.1, jump[4] + 0.3), 6, Vector3(1.2, 0.6, 1))
	add_cloth(water, 0.10)

func _forest() -> void:
	var wood := MeshKit.new()
	var crown := MeshKit.new()
	var moss := MeshKit.new()
	var vines := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for tree: Array in [[-9.4, -4.6, 8.0, 0.52], [-6.6, -6.0, 9.4, 0.42], [-3.2, -7.0, 8.6, 0.34], [3.6, -6.8, 9.0, 0.36], [7.0, -5.4, 8.8, 0.46], [9.8, -4.4, 7.4, 0.55]]:
		var o := Vector3(tree[0], -0.6, tree[1])
		var thick: float = tree[3]
		var lean := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.5, 0.2))
		var top := o + lean + Vector3(0, tree[2], 0)
		wood.use(Color("#6A5644").lerp(Color("#4E4436"), rng.randf()), MeshKit.WOOD)
		wood.tube([o + Vector3(0, -2.0, 0), o + Vector3(0, 0.8, 0), o + lean * 0.4 + Vector3(0, tree[2] * 0.5, 0), top], [thick * 1.5, thick, thick * 0.72, thick * 0.4], 7)
		for root in 5:  # Roots that grab the rock
			var a := TAU * root / 5.0 + rng.randf()
			var way := Vector3(cos(a), 0, sin(a) * 0.7)
			wood.tube([o + Vector3(0, 1.3, 0), o + way * thick * 2.0 + Vector3(0, 0.6, 0), o + way * thick * 3.8 + Vector3(0, -0.7, 0)], [thick * 0.5, thick * 0.38, thick * 0.16], 5)
		for branch in 3:
			var a := TAU * branch / 3.0 + rng.randf()
			var start := o + lean * 0.6 + Vector3(0, tree[2] * rng.randf_range(0.52, 0.8), 0)
			var end := start + Vector3(cos(a) * 1.9, rng.randf_range(0.5, 1.3), sin(a) * 1.1)
			wood.tube([start, (start + end) / 2.0 + Vector3(0, 0.25, 0), end], [thick * 0.42, thick * 0.3, thick * 0.12], 5)
			crown.use(MOSS[rng.randi() % 4], MeshKit.FOLIAGE).ball(rng.randf_range(0.9, 1.4), end + Vector3(0, 0.4, 0), 7, Vector3(1.4, 0.6, 1.1))
			for hang in 2:  # Beards of moss
				var length := rng.randf_range(0.7, 1.8)
				var at_ := start.lerp(end, 0.5 + hang * 0.4)
				vines.use(Color("#A9BE7A").lerp(Color("#7C9A5A"), rng.randf()), MeshKit.FOLIAGE, 0.9).box(Vector3(0.13, length, 0.05), at(at_ - Vector3(0, length / 2.0, 0)), 0.0, 1.6)
		for q in 3:
			crown.use(MOSS[rng.randi() % 4], MeshKit.FOLIAGE).ball(rng.randf_range(1.5, 2.1), top + Vector3(rng.randf_range(-1.3, 1.3), rng.randf_range(-0.1, 0.8), rng.randf_range(-0.9, 0.5)), 7, Vector3(1.3, 0.65, 1.1))
		for patch in 4:
			moss.use(MOSS[rng.randi() % 3], MeshKit.FOLIAGE).ball(thick * 0.75, o + lean * 0.2 + Vector3(rng.randf_range(-0.2, 0.2), 0.8 + patch * 1.2, thick * 0.45), 6, Vector3(1.0, 1.3, 0.5))
		for plant in 3:  # Orchids and bromeliads on the trunk
			var y := 1.7 + plant * 1.25
			var place: Vector3 = o + lean * (y / tree[2]) * 0.8 + Vector3((plant % 2 - 0.5) * thick * 1.4, y, thick * 0.8)
			for leaf in 3:
				var a := PI * (0.12 + leaf * 0.38)
				frond(vines, place, Vector3(cos(a), 0.7, 0.4), 0.5, 0.085, 0.2, Color("#6FA04A"), 2)
			vines.use(FLOWERS[rng.randi() % 5], MeshKit.FABRIC, 0.5)
			for bloom in 3:
				vines.ball(0.085, place + Vector3(-0.18 + bloom * 0.18, 0.22 + (bloom % 2) * 0.12, 0.2), 4, Vector3(1, 1, 0.6))
	add_back(wood, 0.5)
	add_far(crown, 0.6)
	add_far(moss, 0.7)
	add_cloth(vines, 0.10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _terrace() -> void:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	# Rock below: the terrace is the top of a crag
	for i in 24:
		var x := -7.6 + (i % 12) * 1.38 + rng.randf_range(-0.2, 0.2)
		var level := i / 12
		k.use(Color("#5A665C").lerp(Color("#7E8C78"), rng.randf()), MeshKit.ROCK)
		k.box(Vector3(rng.randf_range(1.5, 2.1), 1.5, 2.4), at(Vector3(x * (1.0 - level * 0.10), -1.15 - level * 1.25, 2.5 - level * 0.35), Vector3(rng.randf_range(-7, 7), rng.randf_range(-16, 16), rng.randf_range(-7, 7))), 0.22)
		if level < 2 and rng.randf() < 0.6:
			k.use(MOSS[rng.randi() % 4], MeshKit.FOLIAGE).ball(rng.randf_range(0.3, 0.55), Vector3(x, -0.62 - level * 1.2, 3.62 - level * 0.3), 6, Vector3(1.6, 0.6, 0.7))
	k.use(Color("#5A665C"), MeshKit.ROCK).box(Vector3(15.4, 4.5, 6.2), at(Vector3(0, -2.7, -0.3)), 0.4, 1.0)
	for crag: Array in [[-4.6, -6.6, 1.0, 8.6, 14.0], [3.4, -7.2, 0.6, 9.4, -9.0], [0.2, -8.4, 2.0, 11.0, 4.0], [8.0, -8.0, -1.0, 6.0, -16.0], [-8.6, -8.4, -1.0, 6.4, 18.0]]:
		k.use(Color("#56625A"), MeshKit.ROCK).box(Vector3(crag[3], 7.4, 6.6), at(Vector3(crag[0], crag[1], crag[2] - 0.6), Vector3(0, crag[4], 0)), 0.5, 0.72)  # Down into the clouds
	# Slabs at the edge of the floor
	for i in 11:
		k.use(Color("#8A9684").lerp(Color("#A4AC98"), rng.randf()), MeshKit.ROCK).box(Vector3(1.32, 0.42, 0.34), at(Vector3(-6.85 + i * 1.37, -0.26, 3.42), Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-2, 2))), 0.07)
	# Carved stones and a broken wall at the back, with a round relief of waves
	for i in 7:
		var x := -6.6 + i * 2.2
		if i == 3:
			continue
		k.use(Color("#8C9684"), MeshKit.ROCK).box(Vector3(1.9, 0.85 + 0.35 * sin(i * 2.3), 0.5), at(Vector3(x, 0.35, -3.35), Vector3(0, rng.randf_range(-5, 5), rng.randf_range(-3, 3))), 0.08)
	k.use(Color("#98A28E"), MeshKit.ROCK).cyl(0.95, 0.34, at(Vector3(0, 0.95, -3.4), Vector3(90, 0, 0)), 12)
	k.use(Color("#6C7A68"), MeshKit.ROCK).box(Vector3(1.5, 0.36, 0.6), at(Vector3(0, 0.16, -3.4)), 0.06)
	k.use(Color("#5E8A4E"), MeshKit.ROCK)
	for ring in 3:
		var arc := PackedVector3Array()
		for i in 11:
			var a := PI * (0.12 + 0.76 * i / 10.0)
			arc.append(Vector3(cos(a) * (0.28 + ring * 0.22), 0.66 + sin(a) * (0.28 + ring * 0.22), -3.20))
		k.tube(arc, [0.035], 4)
	# Steps that climb from the clouds
	for step in 5:
		k.use(Color("#8C9684"), MeshKit.ROCK).box(Vector3(2.0 - step * 0.05, 0.24, 0.5), at(Vector3(-3.6, -0.55 - step * 0.26, 3.9 + step * 0.42)), 0.06)
	add(k, 0.35).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _plants() -> void:
	var leaves := MeshKit.new()
	var stems := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	for x: float in [-7.0, -2.2, 2.3, 6.9]:  # Tall plants of the high moor: a thick stem and a silver crown
		var tall := rng.randf_range(0.7, 1.15)
		var o := Vector3(x, 0, -2.75)
		stems.use(Color("#7A6A4E"), MeshKit.FABRIC).cyl(0.17, tall, at(o + Vector3(0, tall / 2.0, 0)), 7, 0.13)
		for ring in 2:
			for i in 9:
				var a := TAU * (i + ring * 0.5) / 9.0
				frond(leaves, o + Vector3(0, tall, 0), Vector3(cos(a), 0.55 + ring * 0.7, sin(a)).normalized(), 0.62 - ring * 0.12, 0.07, 0.22 - ring * 0.12, Color("#B9CDA8") if ring else Color("#8FB08A"), 3)
		for bloom in 3:
			var a := TAU * bloom / 3.0
			stems.use(Color("#FFD94A"), MeshKit.FABRIC).ball(0.07, o + Vector3(cos(a) * 0.2, tall + 0.58, sin(a) * 0.2), 6)
	for i in 16:  # Ferns along the wall and hanging from the edge
		var front := i >= 9
		var o := Vector3(-7.0 + (i % 9) * 1.72, 0.05, -3.0) if not front else Vector3(-6.4 + (i - 9) * 2.15, -0.42, 3.62)
		for leaf in 6:
			var a := TAU * leaf / 6.0 + i
			var way := Vector3(cos(a), 0.35, sin(a)) if not front else Vector3(cos(a) * 0.8, 0.05, 0.6 + 0.4 * absf(sin(a)))
			frond(leaves, o, way.normalized(), rng.randf_range(0.45, 0.75) if not front else 0.6, 0.075, 0.35 if not front else 0.7, MOSS[(i + leaf) % 3].lightened(0.1), 4)
	add(stems, 0.8)
	add_cloth(leaves, 0.05).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _lookouts() -> void:
	# Trunks with a fork behind each platform, tied with rope
	for deck: Array in [[Vector3(-5.0, 2.5, 0), Vector2(3.0, 2.5)], [Vector3(5.0, 3.0, 0), Vector2(3.0, 2.5)], [Vector3(0.0, 4.5, 0), Vector2(2.5, 2.0)]]:
		add_deck(deck[0], deck[1], Color("#6A4A34"), 0.15, Color("#F2E6BC"), 0.45, MeshKit.WOOD, _ropes_and_moss.bind(deck[0], deck[1]))
	add_tower(Vector3(1.6, -0.6, -11.0), 9.5, 0.42, 0.6)

func _ropes_and_moss(k: MeshKit, center: Vector3, size: Vector2) -> void:
	k.use(Color("#D9C08A"), MeshKit.FABRIC)
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(0.20, 0.16, 0.20), at(center + Vector3(x * (size.x / 2.0 - 0.15), -0.32, 0.12 - size.y / 2.0)), 0.02)
	for i in 5:
		k.use(MOSS[i % 3], MeshKit.FOLIAGE).ball(0.16, center + Vector3((i - 2) * size.x * 0.21, -0.10, size.y / 2.0 - 0.12), 6, Vector3(1.6, 0.6, 1.0))

func _animate(t: float) -> void:
	for i in _clouds.size():
		_clouds[i].position.x = sin(t * 0.035 + i * 1.7) * (1.2 + i * 0.9)
