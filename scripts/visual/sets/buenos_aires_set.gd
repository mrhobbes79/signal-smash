class_name BuenosAiresSet
extends SetKit
## Yard of a ranch when the storm opens: golden grass to the horizon, a windmill, a big tree and the city very far away.

const GRASS := preload("res://scripts/visual/shaders/grass.gdshader")
const STRAW: Array[Color] = [Color("#E9C46A"), Color("#D9A441"), Color("#F2D98A"), Color("#C48A3A"), Color("#B8A04E")]

func _build() -> void:
	_plain()
	_horizon()
	_grass()
	_windmill(Vector3(-11.5, -0.9, -11.0))
	_ranch(Vector3(12.0, -0.9, -11.5))
	_tree(Vector3(-20.0, -0.9, -21.0))
	_yard()
	_carts()
	_line_of_poles()

func _plain() -> void:
	add_ground(-0.9, tone(Color("#C99A4A")), MeshKit.FOLIAGE, 0.10, Vector2(460, 300), -80.0)
	var k := MeshKit.new().use(tone(Color("#A9824E")), MeshKit.PAINT)  # Dirt road towards the city
	for i in 16:
		var z := -6.0 - i * 6.4
		k.box(Vector3(2.4 + i * 0.05, 0.04, 6.8), at(Vector3(3.0 + sin(i * 0.42) * 3.4, -0.88, z), Vector3(0, 13.0 * cos(i * 0.42), 0)), 0.0)
	k.use(Color("#8FA8B4"), MeshKit.TILE)  # Pools that the rain left
	for pool: Array in [[-6.0, -17.0, 3.2, 1.1], [8.0, -26.0, 4.6, 1.2], [-18.0, -34.0, 7.0, 1.6], [20.0, -42.0, 8.0, 1.8]]:
		k.cyl(1.0, 0.05, Transform3D(Basis.from_scale(Vector3(pool[2], 1.0, pool[3])), Vector3(pool[0], -0.87, pool[1])), 10)
	add_far(k)

func _horizon() -> void:
	var gap := func(x: float, _z: float) -> float: return clampf(1.25 - absf(x + 3.0) / 60.0, 0.0, 1.0)
	add_city([[-128.0, 30, 3.0, 12.0, 2.6]], -1.0, ["#6E7688", "#5A6478", "#848A98", "#4E586C"], by_weather(0.25, 0.65, 0.55), 31, gap)
	var k := MeshKit.new()
	# Tall white needle of the city
	k.use(Color("#F3EFE4"), MeshKit.CONCRETE).box(Vector3(2.0, 22.0, 2.0), at(Vector3(-15.0, 10.0, -118.0)), 0.05, 0.62).box(Vector3(1.24, 2.2, 1.24), at(Vector3(-15.0, 22.1, -118.0)), 0.0, 0.04)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 46:  # Rows of poplars and bushes
		var x := -110.0 + i * 4.9 + rng.randf_range(-1.6, 1.6)
		var z := rng.randf_range(-96.0, -74.0)
		k.use(tone(Color("#5E6E3C").lerp(Color("#3E5638"), rng.randf())), MeshKit.FOLIAGE)
		if i % 3 == 0:
			k.ball(1.0, Vector3(x, 2.1, z), 6, Vector3(0.8, 3.4, 0.8))
		else:
			k.ball(rng.randf_range(1.0, 1.9), Vector3(x, -0.2, z), 6, Vector3(1.5, 0.8, 1))
	for i in 11:  # Cattle
		var o := Vector3(-34.0 + i * 6.3 + rng.randf_range(-2, 2), -0.9, rng.randf_range(-48.0, -33.0))
		k.use(Color(["#4A2E22", "#F1E9DC", "#7A4428"][i % 3]), MeshKit.FABRIC).box(Vector3(1.5, 0.75, 0.6), at(o + Vector3(0, 0.95, 0)), 0.12).box(Vector3(0.45, 0.42, 0.36), at(o + Vector3(0.95, 0.75 + (i % 2) * 0.4, 0)), 0.08)
		for leg in 4:
			k.box(Vector3(0.13, 0.65, 0.13), at(o + Vector3(-0.55 + (leg % 2) * 1.1, 0.32, -0.18 + (leg / 2) * 0.36)), 0.0)
	add_far(k)
	var far := func(t: float) -> float: return 1.2 + 0.7 * sin(t * 17.0) + hump(t, 0.78, 0.10, 2.5)
	add_ridge(-170.0, 460.0, 10.0, -1.2, far, "#6A7A5A", "#8A8A6A", 0.0, 3, 70)

func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * 0.045
		var root := out * 0.05
		var tip := out * 0.24 + Vector3(0, 0.72 + 0.2 * (i % 3), 0)
		for corner: Array in [[root - side, 0.0], [root + side, 0.0], [tip, 1.0]]:
			tool.set_uv(Vector2(0, corner[1]))
			tool.add_vertex(corner[0])
	return tool.commit()

func _grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var places: Array[Transform3D] = []
	while places.size() < 2600:
		var near := places.size() < 1000
		var x := rng.randf_range(-24.0, 24.0) if near else rng.randf_range(-46.0, 46.0)
		var z := rng.randf_range(-13.0, 11.0) if near else rng.randf_range(-44.0, -9.0)
		var size := rng.randf_range(0.75, 1.35)
		if absf(x) < 10.6 and absf(z) < 5.5:
			continue  # The yard
		if z > FRONT:
			size = minf(size, 0.95)  # Its tips stay under the floor of the fight
		if absf(x - 3.0 - sin((-6.0 - z) / 6.4 * 0.42) * 3.4) < 1.5 and z < -6.0:
			continue  # The road
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.5, size, size * 1.5)), Vector3(x, -0.92, z)))
	var material := ShaderMaterial.new()
	material.shader = GRASS
	places.shuffle()
	var colors: Array[Color] = []
	for straw in STRAW:
		colors.append(tone(straw))
	add_crowd(_tuft(), places, colors, material)

func _windmill(o: Vector3) -> void:
	var k := MeshKit.new().use(Color("#B9C0C4"), MeshKit.METAL)
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.tube([o + Vector3(side.x * 1.0, 0, side.y * 1.0), o + Vector3(side.x * 0.16, 7.4, side.y * 0.16)], [0.06], 4)
	for level in 5:
		var w := lerpf(0.92, 0.26, level / 4.0)
		var y := 0.7 + level * 1.5
		k.tube([o + Vector3(-w, y, w), o + Vector3(w, y, w), o + Vector3(w, y, -w), o + Vector3(-w, y, -w), o + Vector3(-w, y, w)], [0.03], 4)
		k.tube([o + Vector3(-w, y, w), o + Vector3(w * 0.8, y + 1.4, w * 0.8)], [0.02], 3)
	k.use(Color("#C8322B"), MeshKit.PAINT).box(Vector3(0.05, 1.0, 1.5), at(o + Vector3(0, 7.7, -1.9)), 0.0)
	k.use(Color("#8A9096"), MeshKit.METAL).tube([o + Vector3(0, 7.7, 0.3), o + Vector3(0, 7.7, -1.3)], [0.07], 5)
	# Round tank and trough
	k.use(Color("#9AA6A8"), MeshKit.CORRUGATED).cyl(1.7, 1.1, at(o + Vector3(3.1, 0.55, 0.6)), 14)
	k.use(Color("#5E97A8"), MeshKit.TILE).cyl(1.56, 0.06, at(o + Vector3(3.1, 1.08, 0.6)), 14)
	k.use(Color("#8A9096"), MeshKit.METAL).tube([o + Vector3(0.1, 1.4, 0), o + Vector3(1.8, 1.4, 0.4), o + Vector3(1.9, 1.15, 0.4)], [0.05], 5)
	add(k)
	var wheel := MeshKit.new().use(Color("#DDE2E2"), MeshKit.METAL)
	for i in 14:
		var turn := Basis(Vector3.BACK, TAU * i / 14.0)
		wheel.box(Vector3(0.34, 1.0, 0.03), Transform3D(turn * Basis(Vector3.UP, 0.45), turn * Vector3(0, 1.0, 0)), 0.0)
	wheel.use(Color("#8A9096"), MeshKit.METAL).ball(0.17, Vector3.ZERO, 8)
	for ring: float in [0.55, 1.42]:
		var circle := PackedVector3Array()
		for i in 15:
			circle.append(Vector3.UP.rotated(Vector3.BACK, TAU * i / 14.0) * ring)
		wheel.tube(circle, [0.022], 4)
	var node := add(wheel)
	node.position = o + Vector3(0, 7.7, 0.45)
	spin(node, Vector3.BACK, by_weather(1.5, 0.9, 4.0))

func _ranch(o: Vector3) -> void:
	var k := MeshKit.new()
	k.use(Color("#F0E2C4"), MeshKit.CONCRETE).box(Vector3(7.0, 2.7, 3.6), at(o + Vector3(0, 1.35, 0)), 0.04)
	k.use(Color("#B4532F"), MeshKit.CONCRETE).box(Vector3(7.06, 0.6, 3.66), at(o + Vector3(0, 0.3, 0)), 0.02)
	k.use(Color("#A8482C"), MeshKit.CORRUGATED).box(Vector3(7.9, 0.12, 2.6), at(o + Vector3(0, 3.35, 1.0), Vector3(27, 0, 0)), 0.0).box(Vector3(7.9, 0.12, 2.6), at(o + Vector3(0, 3.35, -1.0), Vector3(-27, 0, 0)), 0.0)
	k.box(Vector3(7.9, 0.10, 1.9), at(o + Vector3(0, 2.5, 2.85), Vector3(9, 0, 0)), 0.0)
	k.use(Color("#7A4A2A"), MeshKit.WOOD).box(Vector3(7.6, 0.16, 1.9), at(o + Vector3(0, 0.08, 2.7)), 0.02)
	for i in 5:
		k.box(Vector3(0.15, 2.3, 0.15), at(o + Vector3(-3.5 + i * 1.75, 1.2, 3.55)), 0.02)
	k.box(Vector3(0.9, 1.9, 0.08), at(o + Vector3(-0.4, 1.1, 1.82)), 0.02)
	for x: float in [-2.4, 1.6]:
		k.use(Color("#3F6E5A"), MeshKit.WOOD)
		for shutter: float in [-0.62, 0.62]:
			k.box(Vector3(0.40, 1.0, 0.07), at(o + Vector3(x + shutter, 1.55, 1.84)), 0.02)
	k.use(Color("#D9CBB0"), MeshKit.BRICK).box(Vector3(0.7, 2.0, 0.7), at(o + Vector3(2.5, 4.2, -0.6)), 0.03)
	k.use(Color("#8A5A38"), MeshKit.WOOD).box(Vector3(1.6, 0.09, 0.45), at(o + Vector3(0.9, 0.55, 2.3)), 0.0).box(Vector3(1.6, 0.5, 0.07), at(o + Vector3(0.9, 0.85, 2.1)), 0.0)
	add(k, 0.5)
	var lit := MeshKit.new().use(Color("#FFC46E"), MeshKit.PLASTIC)
	for x: float in [-2.4, 1.6]:
		lit.box(Vector3(0.8, 0.95, 0.05), at(o + Vector3(x, 1.55, 1.82)), 0.0)
	lit.ball(0.10, o + Vector3(-1.6, 2.15, 3.3), 6)
	add_glow(lit, by_weather(0.6, 1.4, 1.3))

## A lone tree, wide as a house
func _tree(o: Vector3) -> void:
	var k := MeshKit.new().use(Color("#7A5A42"), MeshKit.WOOD)
	for root in 6:
		var a := TAU * root / 6.0
		k.tube([o + Vector3(cos(a) * 2.6, 0.0, sin(a) * 1.6), o + Vector3(cos(a) * 1.0, 0.9, sin(a) * 0.7), o + Vector3(0, 2.4, 0)], [0.22, 0.42, 0.62], 6)
	for branch: Array in [[-3.4, 6.0, 0.4], [3.2, 6.4, -0.3], [-0.6, 7.4, 0.2], [1.6, 5.4, 1.4]]:
		k.tube([o + Vector3(0, 2.0, 0), o + Vector3(branch[0] * 0.45, 4.0, branch[2]), o + Vector3(branch[0], branch[1], branch[2])], [0.6, 0.36, 0.16], 6)
	add_far(k, 0.4)
	var crown := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 17:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 5.2
		crown.use(Color("#5F7A34").lerp(Color("#9AA244"), rng.randf()), MeshKit.FOLIAGE)
		crown.ball(rng.randf_range(1.5, 2.3), o + Vector3(cos(a) * d, 7.1 + rng.randf_range(-0.7, 1.5) - d * 0.16, sin(a) * d * 0.6), 7, Vector3(1.15, 0.72, 1))
	add_far(crown, 0.5)

func _yard() -> void:
	var k := MeshKit.new()
	# Stone rim and grass bank under the yard
	k.use(Color("#A08C70"), MeshKit.ROCK).box(Vector3(20.5, 0.6, 10.5), at(Vector3(0, -0.72, 0)), 0.08)
	k.use(Color("#7A5A3A"), MeshKit.WOOD)
	for i in 10:
		k.box(Vector3(2.0, 0.44, 0.16), at(Vector3(-9.0 + i * 2.0, -0.26, 5.04), Vector3(0, 0, sin(i * 2.7) * 0.8)), 0.04)
	# Fence of split rails, behind the fight
	k.use(Color("#8A6240"), MeshKit.WOOD)
	for i in 11:
		var x := -10.0 + i * 2.0
		if absf(x - 2.0) < 0.5:
			continue
		k.box(Vector3(0.18, 1.25, 0.18), at(Vector3(x, 0.6, -4.75), Vector3(0, 0, sin(i * 3.1) * 3.0)), 0.03)
		if i < 10 and absf(x - 1.0) > 1.1 and absf(x - 3.0) > 1.1:
			for rail: float in [0.42, 0.92]:
				k.tube([Vector3(x, rail, -4.7), Vector3(x + 2.0, rail + sin(i * 1.9) * 0.05, -4.7)], [0.055], 5)
	# Hay bales by the ranch, gray from the weather: yellow and round is the antenna. Milk cans, a saddle on a stand and firewood
	for bale: Array in [[8.0, -0.35, -7.2], [6.8, -0.35, -7.3], [7.4, 0.60, -7.3], [16.8, -0.35, -7.6], [-15.5, -0.35, -8.5]]:
		k.use(Color("#A8987A"), MeshKit.FABRIC).cyl(0.55, 1.05, at(Vector3(bale[0], bale[1], bale[2]), Vector3(90, 0, 0)), 12)
		k.use(Color("#857658"), MeshKit.FABRIC).cyl(0.33, 1.08, at(Vector3(bale[0], bale[1], bale[2]), Vector3(90, 0, 0)), 10)
	k.use(Color("#C9D0D2"), MeshKit.METAL)
	for can: float in [4.2, 4.75]:
		k.cyl(0.21, 0.55, at(Vector3(can, 0.28, -4.0)), 9).cyl(0.13, 0.2, at(Vector3(can, 0.64, -4.0)), 9).cyl(0.17, 0.06, at(Vector3(can, 0.75, -4.0)), 9)
	k.use(Color("#7A5236"), MeshKit.WOOD)
	for i in 9:
		k.cyl(0.13, 0.95, at(Vector3(5.7 + (i % 4) * 0.27 + (i / 4) * 0.13, 0.13 + (i / 4) * 0.23, -4.0), Vector3(90, 0, 0)), 6)
	k.use(Color("#8A6240"), MeshKit.WOOD).box(Vector3(0.12, 0.9, 0.12), at(Vector3(0.2, 0.45, -4.0)), 0.0).box(Vector3(1.0, 0.14, 0.14), at(Vector3(0.2, 0.92, -4.0)), 0.02)
	k.use(Color("#7A3A22"), MeshKit.WOOD).box(Vector3(0.7, 0.14, 0.5), at(Vector3(0.2, 1.05, -4.0)), 0.05).box(Vector3(0.5, 0.45, 0.07), at(Vector3(0.2, 0.82, -3.76)), 0.02)
	k.use(Color("#D8433A"), MeshKit.FABRIC).box(Vector3(0.84, 0.05, 0.62), at(Vector3(0.2, 0.98, -4.0)), 0.0)
	add(k, 0.6)

func _carts() -> void:
	# The side platforms are carts: big wheels behind, shafts and a beam
	for x: float in [-7.0, 7.0]:
		add_deck(Vector3(x, 1.5, 0), Vector2(3.0, 3.0), Color("#6E4528"), 0.16, Color("#F0D9A0"), 0.45, MeshKit.WOOD, _rails.bind(x))
	var k := MeshKit.new()
	for x: float in [-7.0, 7.0]:
		for wheel: float in [-0.95, 0.95]:
			var o := Vector3(x + wheel, 0.78, -1.95)
			var rim := PackedVector3Array()
			for i in 13:
				rim.append(o + Vector3.UP.rotated(Vector3.BACK, TAU * i / 12.0) * 0.72)
			k.use(Color("#C8453A") if x < 0.0 else Color("#2F7A8A"), MeshKit.WOOD).tube(rim, [0.055], 5)
			for i in 6:
				var way := Vector3.UP.rotated(Vector3.BACK, PI * i / 6.0) * 0.7
				k.tube([o - way, o + way], [0.03], 4)
			k.use(Color("#3A2A20"), MeshKit.METAL).ball(0.12, o, 7)
	add(k, 0.6)

## Rails at the back of the cart
func _rails(k: MeshKit, x: float) -> void:
	k.use(Color("#8A5A38"), MeshKit.WOOD)
	for board in 3:
		k.box(Vector3(3.0, 0.12, 0.06), at(Vector3(x, 1.85 + board * 0.24, -1.88)), 0.0)
	for post: float in [-1.4, 0.0, 1.4]:
		k.box(Vector3(0.1, 0.95, 0.1), at(Vector3(x + post, 1.95, -1.9)), 0.0)

func _line_of_poles() -> void:
	var k := MeshKit.new()
	var wires := MeshKit.new().use(Color("#2A2622"), MeshKit.PLASTIC)
	var tops: Array[Vector3] = []
	for i in 8:
		var o := Vector3(5.2 + i * 1.0 + i * i * 0.10, -0.9, -13.0 - i * 9.5)
		k.use(Color("#6A5240"), MeshKit.WOOD).cyl(0.13, 6.6, at(o + Vector3(0, 3.3, 0)), 6, 0.09).box(Vector3(1.7, 0.12, 0.12), at(o + Vector3(0, 6.1, 0)), 0.0)
		k.use(Color("#CFE3DC"), MeshKit.PLASTIC)
		for x: float in [-0.7, 0.0, 0.7]:
			k.cyl(0.05, 0.16, at(o + Vector3(x, 6.25, 0)), 5)
		tops.append(o + Vector3(0, 6.32, 0))
	for i in 7:
		for x: float in [-0.7, 0.0, 0.7]:
			wires.cable(tops[i] + Vector3(x, 0, 0), tops[i + 1] + Vector3(x, 0, 0), 0.5, 0.02, 6)
	add_far(k)
	add_far(wires)
	add_tower(Vector3(-5.2, -0.9, -9.6), 8.4, 0.42, 1.0)
