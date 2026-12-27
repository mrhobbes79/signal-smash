class_name MiamiSet
extends SetKit
## Beach terrace at neon dusk: rounded hotels with neon tubes on the right, open sea and a cruise ship on the left.

const PINK := Color("#FF4FA8")
const CYAN := Color("#35E8FF")
const VIOLET := Color("#A06BFF")
const SAND := Color("#D9B48A")

var _ship: Node3D

func _build() -> void:
	_sea()
	_skyline()
	_hotel(Vector3(9.6, -0.6, -9.2), 1.0, Color("#E9A7C0"), PINK, CYAN)
	_hotel(Vector3(18.6, -0.6, -13.5), 1.25, Color("#7FD0D6"), CYAN, PINK)
	_hotel(Vector3(-20.5, -0.6, -15.0), 0.85, Color("#F4D9A8"), VIOLET, PINK)
	_promenade()
	_palms()
	_terrace()
	_beach()
	_platforms()

func _sea() -> void:
	add_water(-1.35, Color("#2A2F86"), Color("#C2559C"), Color("#FFC08A"), Vector2(420, 190), Vector2(0, -107), 1.0)
	add_ground(-1.25, SAND, MeshKit.PAINT, 0.12, Vector2(120, 34), 5.0)
	# Foam where the waves arrive
	var foam := MeshKit.new().use(Color("#FFE4EC"), MeshKit.PLASTIC)
	for i in 34:
		var x := -52.0 + i * 3.2
		foam.box(Vector3(3.4, 0.03, 0.22 + 0.16 * sin(i * 2.1)), at(Vector3(x, -1.22, -12.0 + sin(i * 0.8) * 0.7), Vector3(0, sin(i * 1.3) * 9.0, 0)), 0.0)
		foam.box(Vector3(3.2, 0.03, 0.12), at(Vector3(x + 1.0, -1.30, -14.6 + sin(i * 0.6 + 2.0) * 0.9), Vector3(0, sin(i * 1.7) * 8.0, 0)), 0.0)
	add_far(foam)
	var ship := MeshKit.new()  # Cruise ship, bow to the left
	ship.use(Color("#F6EEF4"), MeshKit.PAINT).box(Vector3(17.0, 2.2, 3.4), at(Vector3(0, 1.0, 0)), 0.3).box(Vector3(3.6, 1.7, 2.6), at(Vector3(-9.4, 1.25, 0), Vector3(0, 0, -14)), 0.3, 0.6)
	ship.use(Color("#3A2A6E"), MeshKit.PAINT).box(Vector3(17.2, 0.7, 3.5), at(Vector3(0, 0.1, 0)), 0.1)
	ship.use(Color("#FFFFFF"), MeshKit.PAINT)
	for deck in 4:
		ship.box(Vector3(14.0 - deck * 1.7, 0.85, 3.0), at(Vector3(0.7 + deck * 0.4, 2.5 + deck * 0.9, 0)), 0.12)
	ship.use(PINK, MeshKit.PAINT).box(Vector3(1.5, 1.9, 1.4), at(Vector3(4.4, 6.7, 0), Vector3(0, 0, -12)), 0.2)
	_ship = Node3D.new()
	_ship.position = Vector3(-27, -1.3, -66)
	add_child(_ship)
	var hull := add_far(ship, 0.2)
	hull.reparent(_ship, false)
	var lights := MeshKit.new().use(Color("#FFD890"), MeshKit.PLASTIC)
	for deck in 5:
		for i in 13 - deck * 2:
			lights.box(Vector3(0.5, 0.26, 0.05), at(Vector3(-5.2 + deck * 0.9 + i * 0.95, 1.55 + deck * 0.92, 1.55 if deck else 1.74)), 0.0)
	add_glow(lights, 1.5).reparent(_ship, false)
	var boats := MeshKit.new()  # Sails, small against the light
	for boat: Array in [[-6.0, -58.0, 1.0], [2.5, -76.0, 1.3], [-46.0, -50.0, 0.9]]:
		var o := Vector3(boat[0], -1.2, boat[1])
		boats.use(Color("#F3E3EA"), MeshKit.PAINT).box(Vector3(1.9, 0.35, 0.6) * boat[2], at(o + Vector3(0, 0.2, 0)), 0.08)
		boats.use(Color("#FFF6F0"), MeshKit.FABRIC).box(Vector3(1.3, 2.7, 0.05) * boat[2], at(o + Vector3(0.15, 1.8 * boat[2], 0)), 0.0, 0.05)
	add_far(boats)

func _skyline() -> void:
	# Two rows of towers, only on the right: the left is for the sea
	var bay := func(x: float, z: float) -> float:
		return clampf((x - 8.0 + z * 0.12) / 16.0, 0.0, 1.0)
	add_city([[-46.0, 26, 7.0, 15.0, 3.4], [-70.0, 30, 9.0, 21.0, 4.6]], -2.0, ["#4A2F78", "#6A3A86", "#3A2A6E", "#8A4488", "#2F2A66"],
		by_weather(0.55, 0.62, 0.5), 41, bay, Color("#FF8CC8"), Color("#5FE6FF"), 0.9)
	var keys := func(t: float) -> float: return 1.0 + hump(t, 0.24, 0.05, 2.6) + hump(t, 0.36, 0.03, 1.8) + hump(t, 0.62, 0.10, 4.0)
	add_ridge(-150.0, 320.0, 10.0, -2.2, keys, "#3A2466", "#6A3A7E", 0.25, 12, 80)

## Hotel of the thirties: rounded corners, brows over the windows and a fin with neon in the middle
func _hotel(o: Vector3, s: float, wall: Color, tube: Color, other: Color) -> void:
	var k := MeshKit.new()
	var width := 6.4 * s
	var depth := 4.4 * s
	var floors := 5
	var high := 1.5 * s
	k.use(wall, MeshKit.CONCRETE).box(Vector3(width, floors * high, depth), at(o + Vector3(0, floors * high / 2.0, 0)), 0.05)
	for side: float in [-1.0, 1.0]:
		k.cyl(depth * 0.36, floors * high, at(o + Vector3(side * width / 2.0, floors * high / 2.0, depth * 0.14)), 10)
	k.use(wall.lightened(0.35), MeshKit.CONCRETE)
	for f in floors:
		var y := (f + 0.86) * high
		k.box(Vector3(width * 0.94, 0.13, 0.7), at(o + Vector3(0, y, depth / 2.0 + 0.12)), 0.03)
		for side: float in [-1.0, 1.0]:
			k.cyl(depth * 0.36 + 0.2, 0.13, at(o + Vector3(side * width / 2.0, y, depth * 0.14)), 10)
	k.box(Vector3(width * 0.62, 0.9 * s, depth * 0.8), at(o + Vector3(0, floors * high + 0.45 * s, 0)), 0.06)
	k.use(wall.darkened(0.12), MeshKit.CONCRETE).box(Vector3(1.1 * s, floors * high + 2.8 * s, 0.9), at(o + Vector3(0, (floors * high + 2.8 * s) / 2.0, depth / 2.0 + 0.1)), 0.08)
	for step in 3:
		k.box(Vector3(0.28 * s, floors * high + (2.1 - step * 0.75) * s, 0.8), at(o + Vector3((0.75 + step * 0.32) * s, (floors * high + (2.1 - step * 0.75) * s) / 2.0, depth / 2.0)), 0.04)
		k.box(Vector3(0.28 * s, floors * high + (2.1 - step * 0.75) * s, 0.8), at(o + Vector3(-(0.75 + step * 0.32) * s, (floors * high + (2.1 - step * 0.75) * s) / 2.0, depth / 2.0)), 0.04)
	add_far(k, 0.3)
	var glass := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.x * 10.0)
	for f in floors:
		for side: float in [-1.0, 1.0]:
			for c in 3:
				glass.use(Color("#FFC97A") if rng.randf() < by_weather(0.6, 0.75, 0.6) else Color("#3A3F86"), MeshKit.PLASTIC)
				glass.box(Vector3(0.52 * s, 0.72 * s, 0.05), at(o + Vector3(side * (1.62 + c * 0.66) * s, (f + 0.45) * high, depth / 2.0 + 0.03)), 0.0)
	add_glow(glass, by_weather(0.75, 1.0, 0.9))
	var neon := MeshKit.new().use(tube, MeshKit.PLASTIC)
	var front := depth / 2.0
	for f in [1, 3]:
		var y: float = (f + 0.86) * high + 0.1
		neon.tube([o + Vector3(-width * 0.47, y, front + 0.5), o + Vector3(-0.6 * s, y, front + 0.5)], [0.045], 5)
		neon.tube([o + Vector3(0.6 * s, y, front + 0.5), o + Vector3(width * 0.47, y, front + 0.5)], [0.045], 5)
	for side: float in [-1.0, 1.0]:
		neon.tube([o + Vector3(side * 0.42 * s, 1.0, front + 0.6), o + Vector3(side * 0.42 * s, floors * high + 2.5 * s, front + 0.6)], [0.05], 5)
	neon.use(other, MeshKit.PLASTIC)
	neon.tube([o + Vector3(-width * 0.31, floors * high + 0.95 * s, depth * 0.4), o + Vector3(width * 0.31, floors * high + 0.95 * s, depth * 0.4)], [0.05], 5)
	for ring in 3:  # A setting sun instead of a name
		var arc := PackedVector3Array()
		for i in 9:
			arc.append(o + Vector3(cos(PI * i / 8.0) * (0.2 + ring * 0.13) * s, floors * high + (0.9 + sin(PI * i / 8.0) * (0.2 + ring * 0.13)) * s, front + 0.6))
		neon.tube(arc, [0.032], 4)
	add_glow(neon, 2.1)

func _promenade() -> void:
	var k := MeshKit.new()
	k.use(Color("#C99C92"), MeshKit.TILE).box(Vector3(60.0, 0.5, 3.4), at(Vector3(8.0, -0.95, -7.0)), 0.04)
	k.use(Color("#F6E6DE"), MeshKit.CONCRETE).box(Vector3(60.0, 0.34, 0.3), at(Vector3(8.0, -0.6, -8.8)), 0.05)
	# Lifeguard post in pastel colors
	var o := Vector3(-9.6, -1.2, -7.4)
	k.use(Color("#F7F0EA"), MeshKit.WOOD)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.8, 0.8]:
			k.tube([o + Vector3(x * 1.25, 0, z * 1.25), o + Vector3(x, 2.0, z)], [0.07], 5)
	k.box(Vector3(3.0, 0.14, 2.6), at(o + Vector3(0, 2.0, 0.1)), 0.02)
	k.use(Color("#FF8AB4"), MeshKit.WOOD).box(Vector3(2.0, 1.5, 1.6), at(o + Vector3(0, 2.82, -0.2)), 0.03)
	k.use(Color("#58D3D9"), MeshKit.WOOD).box(Vector3(2.02, 0.4, 1.62), at(o + Vector3(0, 2.6, -0.2)), 0.02)
	k.use(Color("#FFD66B"), MeshKit.WOOD).box(Vector3(2.9, 0.12, 1.5), at(o + Vector3(0, 3.78, 0.42), Vector3(17, 0, 0)), 0.02).box(Vector3(2.9, 0.12, 1.5), at(o + Vector3(0, 3.78, -0.86), Vector3(-17, 0, 0)), 0.02)
	k.use(Color("#3A3F86"), MeshKit.PLASTIC).box(Vector3(0.9, 0.7, 0.05), at(o + Vector3(0, 3.05, 0.62)), 0.0)
	k.use(Color("#F7F0EA"), MeshKit.WOOD)
	for step in 6:
		k.box(Vector3(0.7, 0.06, 0.26), at(o + Vector3(2.1 - step * 0.1, 0.25 + step * 0.3, 1.6 - step * 0.05)), 0.0)
	k.tube([o + Vector3(1.45, 2.0, 1.3), o + Vector3(1.45, 2.7, 1.3), o + Vector3(-1.45, 2.7, 1.3), o + Vector3(-1.45, 2.0, 1.3)], [0.035], 4)
	# Bar with a straw roof
	var b := Vector3(-3.9, -0.7, -6.6)
	k.use(Color("#9A5A3A"), MeshKit.WOOD).box(Vector3(3.0, 1.1, 0.7), at(b + Vector3(0, 0.55, 0.5)), 0.04)
	k.use(Color("#F2C98A"), MeshKit.WOOD).box(Vector3(3.3, 0.1, 0.95), at(b + Vector3(0, 1.14, 0.5)), 0.03)
	for x: float in [-1.4, 1.4]:
		k.cyl(0.07, 2.5, at(b + Vector3(x, 1.25, -0.3)), 6)
	k.use(Color("#C98F4E"), MeshKit.FABRIC).cyl(2.4, 1.15, at(b + Vector3(0, 2.95, 0)), 8, 0.25)
	k.use(Color("#A8713A"), MeshKit.FABRIC).cyl(2.45, 0.14, at(b + Vector3(0, 2.38, 0)), 8)
	k.use(Color("#5A3322"), MeshKit.WOOD).box(Vector3(2.6, 0.9, 0.2), at(b + Vector3(0, 1.7, -0.7)), 0.02)
	for i in 9:
		k.use([Color("#58D3D9"), Color("#FF6FA8"), Color("#FFD66B"), Color("#8FE07A")][i % 4], MeshKit.PLASTIC).cyl(0.06, 0.34, at(b + Vector3(-1.1 + i * 0.27, 1.95 - (i % 2) * 0.42, -0.52)), 6, 0.03)
	for i in 4:
		k.use(Color("#F6E6DE"), MeshKit.PLASTIC).cyl(0.17, 0.08, at(b + Vector3(-1.05 + i * 0.7, 0.75, 1.2)), 8)
		k.use(Color("#7A7F96"), MeshKit.METAL).cyl(0.03, 0.75, at(b + Vector3(-1.05 + i * 0.7, 0.37, 1.2)), 5)
	add_far(k, 0.5)
	var lamps := MeshKit.new().use(Color("#FFD890"), MeshKit.PLASTIC)  # Strings of bulbs between the palms
	var cable := MeshKit.new().use(Color("#2A1E3A"), MeshKit.PLASTIC)
	for run: Array in [[Vector3(-11.2, 3.0, -5.0), Vector3(-6.2, 3.3, -4.4)], [Vector3(-6.2, 3.3, -4.4), Vector3(-0.6, 3.2, -4.9)], [Vector3(-0.6, 3.2, -4.9), Vector3(3.4, 3.0, -4.4)]]:
		cable.cable(run[0], run[1], 0.55, 0.014, 10)
		for i in 9:
			var t := (i + 0.5) / 9.0
			var p: Vector3 = run[0].lerp(run[1], t)
			lamps.ball(0.07, p - Vector3(0, 0.55 * 4.0 * t * (1.0 - t) + 0.08, 0), 6)
	add_far(cable)
	add_glow(lamps, 2.6)

func _palms() -> void:
	var trunks := MeshKit.new()
	var leaves := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for palm: Array in [[-11.2, -5.2, 4.6], [-6.2, -4.6, 5.4], [-0.6, -5.1, 5.0], [3.4, -4.7, 4.3], [6.6, -5.4, 5.6], [13.2, -5.6, 5.0], [-15.5, -8.0, 5.2],
			[-14.0, 4.5, 3.4], [15.0, 3.5, 3.6]]:
		var o := Vector3(palm[0], -1.0, palm[1])
		var low: bool = palm[1] > FRONT  # Beside the terrace: only their leaves reach the floor
		if low:
			o.y = -1.0 - palm[2] - 0.6
		var lean := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.2, 0.2))
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 7:
			var t := i / 6.0
			path.append(o + lean * t * t + Vector3(0, palm[2] * t, 0))
			radii.append(lerpf(0.21, 0.11, t) + (0.02 if i % 2 else 0.0))
		trunks.use(Color("#8A5A4A"), MeshKit.WOOD).tube(path, radii, 7)
		var top: Vector3 = path[6]
		trunks.use(Color("#7A4A2E"), MeshKit.WOOD)
		for c in 3:
			trunks.ball(0.12, top + Vector3(cos(c * 2.1) * 0.17, -0.14, sin(c * 2.1) * 0.17), 6)
		for i in 11:
			var a := TAU * i / 11.0 + rng.randf() * 0.4
			frond(leaves, top, Vector3(cos(a), 0, sin(a)), rng.randf_range(1.5, 2.1), 0.20, rng.randf_range(0.7, 1.5), Color("#2F9E78").lerp(Color("#7FBF5A"), rng.randf() * 0.6))
	add(trunks, 0.7)
	add_cloth(leaves, 0.10)

func _terrace() -> void:
	var k := MeshKit.new()
	# Low wall at the back with planters, coping in white
	k.use(Color("#F0C4C8"), MeshKit.CONCRETE).box(Vector3(16.0, 0.5, 0.3), at(Vector3(0, 0.25, -3.85)), 0.03)
	k.use(Color("#FFF1EA"), MeshKit.CONCRETE).box(Vector3(16.3, 0.1, 0.46), at(Vector3(0, 0.54, -3.85)), 0.03)
	k.use(Color("#C9857A"), MeshKit.TILE).box(Vector3(16.06, 0.52, 0.1), at(Vector3(0, -0.27, 3.98)), 0.02)
	k.use(Color("#FFF1EA"), MeshKit.CONCRETE).box(Vector3(16.4, 0.2, 8.4), at(Vector3(0, -0.62, 0)), 0.05)
	# Surfboards against the wall
	for i in 4:
		k.use([Color("#35C6D9"), Color("#FF8A3A"), Color("#FF5FA0"), Color("#FFE27A")][i], MeshKit.PLASTIC)
		k.ball(0.95, Vector3(0.3 + i * 0.55, 0.95, -3.45), 8, Vector3(0.25, 1.0, 0.07))
		k.use(Color("#FFF6F0"), MeshKit.PLASTIC).box(Vector3(0.05, 1.6, 0.02), at(Vector3(0.3 + i * 0.55, 0.95, -3.375)), 0.0)
	# Cooler, towels and two deck chairs
	k.use(Color("#E8443A"), MeshKit.PLASTIC).box(Vector3(0.8, 0.45, 0.5), at(Vector3(-1.5, 0.25, -3.2)), 0.05)
	k.use(Color("#FFF6F0"), MeshKit.PLASTIC).box(Vector3(0.84, 0.12, 0.54), at(Vector3(-1.5, 0.52, -3.2)), 0.04)
	for x: float in [-2.9, 3.2]:
		k.use(Color("#C98F4E"), MeshKit.WOOD).box(Vector3(0.7, 0.07, 1.2), at(Vector3(x, 0.28, -3.0)), 0.02).box(Vector3(0.7, 0.07, 0.8), at(Vector3(x, 0.55, -3.65), Vector3(-52, 0, 0)), 0.02)
		k.use(Color("#58D3D9") if x < 0.0 else Color("#FF8AB4"), MeshKit.FABRIC).box(Vector3(0.56, 0.05, 1.16), at(Vector3(x, 0.33, -3.0)), 0.01).box(Vector3(0.56, 0.05, 0.74), at(Vector3(x, 0.6, -3.62), Vector3(-52, 0, 0)), 0.01)
	for x: float in [-7.2, 7.2]:
		k.use(Color("#FFF1EA"), MeshKit.CONCRETE).box(Vector3(0.9, 0.6, 0.7), at(Vector3(x, 0.3, -3.3)), 0.05)
	add(k, 0.5)
	var plants := MeshKit.new()
	for x: float in [-7.2, 7.2]:
		for i in 9:
			var a := TAU * i / 9.0
			frond(plants, Vector3(x, 0.55, -3.3), Vector3(cos(a), 0.5, sin(a)), 0.8, 0.09, 0.35, Color("#2FA06A"), 4)
		plants.use(Color("#FF5FA0"), MeshKit.FOLIAGE, 0.6)
		for i in 5:
			plants.ball(0.09, Vector3(x + cos(i * 1.4) * 0.3, 0.95 + (i % 2) * 0.16, -3.3 + sin(i * 1.4) * 0.25), 6)
	add_cloth(plants, 0.05)
	var neon := MeshKit.new().use(CYAN, MeshKit.PLASTIC)
	neon.tube([Vector3(-8.0, 0.44, -3.66), Vector3(8.0, 0.44, -3.66)], [0.03], 5)
	neon.use(PINK, MeshKit.PLASTIC).tube([Vector3(-8.0, -0.50, 4.10), Vector3(8.0, -0.50, 4.10)], [0.045], 5)
	add_glow(neon, 1.9)

func _beach() -> void:
	# What is seen under the edge of the terrace
	var k := MeshKit.new().use(Color("#E9CFC0"), MeshKit.CONCRETE)
	k.box(Vector3(15.6, 1.0, 7.6), at(Vector3(0, -1.2, 0)), 0.05)
	k.use(Color("#8A5A4A"), MeshKit.WOOD)
	for step in 3:
		k.box(Vector3(3.0, 0.2, 0.5), at(Vector3(0, -0.72 - step * 0.2, 4.35 + step * 0.42)), 0.03)
	for u: Array in [[-6.2, 7.2, "#FF6FA8"], [5.6, 6.6, "#58D3D9"], [10.6, 7.8, "#FFD66B"], [-11.2, 6.4, "#FF8A3A"]]:  # Umbrellas, seen from above
		var o := Vector3(u[0], -3.1, u[1])
		k.use(Color("#F7F0EA"), MeshKit.PLASTIC).cyl(0.05, 2.2, at(o + Vector3(0, 1.0, 0)), 5)
		for q in 8:
			k.use(Color(u[2]) if q % 2 else Color("#FFF6F0"), MeshKit.FABRIC)
			var a := TAU * q / 8.0
			var b := TAU * (q + 1) / 8.0
			k.tube([o + Vector3(cos((a + b) / 2.0) * 0.25, 2.08, sin((a + b) / 2.0) * 0.25), o + Vector3(cos((a + b) / 2.0) * 1.15, 1.72, sin((a + b) / 2.0) * 1.15)], [0.10, 0.44], 4)
	for towel: Array in [[-3.6, 6.6, "#58D3D9", 14.0], [2.9, 7.2, "#FF8AB4", -20.0], [8.2, 6.2, "#FFD66B", 8.0], [-8.8, 7.6, "#A06BFF", -12.0]]:
		k.use(Color(towel[2]), MeshKit.FABRIC).box(Vector3(0.9, 0.04, 1.8), at(Vector3(towel[0], -1.21, towel[1]), Vector3(0, towel[3], 0)), 0.0)
		k.use(Color("#FFF6F0"), MeshKit.FABRIC).box(Vector3(0.92, 0.05, 0.2), at(Vector3(towel[0], -1.205, towel[1]), Vector3(0, towel[3], 0)), 0.0)
	add(k, 0.4)

func _platforms() -> void:
	var s := MeshKit.new().use(Color("#FFF1EA"), MeshKit.METAL)
	legs(s, Vector3(-5.0, 1.5, 0), Vector2(3.5, 3.0), 0.12)
	legs(s, Vector3(5.0, 2.5, 0), Vector2(4.0, 3.5), 0.14)
	add_support(s)
	var neon := MeshKit.new().use(CYAN, MeshKit.PLASTIC)
	neon.tube([Vector3(-6.7, 1.38, 1.52), Vector3(-3.3, 1.38, 1.52)], [0.035], 5)
	neon.use(PINK, MeshKit.PLASTIC).tube([Vector3(3.05, 2.38, 1.77), Vector3(6.95, 2.38, 1.77)], [0.035], 5)
	add_glow(neon, 1.9).set_meta("support", true)

func _animate(t: float) -> void:
	_ship.position.x = -27.0 + fmod(t * 0.12, 14.0)
	_ship.position.y = -1.3 + sin(t * 0.5) * 0.06
