class_name RioSet
extends SetKit
## A court painted on a roof, at noon: the colored houses climb both sides and open on the bay with its round hills.

const WALLS: Array[String] = ["#E8574A", "#2F86D9", "#F6B93B", "#3FAE74", "#9A62D6", "#F58A3C", "#EE6FA6", "#33B5C4", "#F3E3C4", "#D9704A", "#7CC05A", "#F0F0E6"]

var _kites: Array[Node3D] = []
var _cabin: Node3D

func _build() -> void:
	_bay()
	_hillsides()
	_near_houses()
	_court()
	_below()
	_alley()
	_platforms()
	_sky_life()

func _bay() -> void:
	add_water(-9.0, Color("#0E8FB3"), Color("#58C4E6"), Color("#FFFFFF"), Vector2(420, 210), Vector2(0, -118), 1.2)
	# Round granite hills: the tall one stands alone at the mouth of the bay
	var far := func(t: float) -> float: return 1.0 + hump(t, 0.12, 0.05, 13.0) + hump(t, 0.22, 0.04, 9.0) + hump(t, 0.72, 0.05, 11.0) + hump(t, 0.83, 0.07, 16.0) + hump(t, 0.93, 0.05, 10.0)
	add_ridge(-175.0, 400.0, 16.0, -9.0, far, "#4E86A8", "#7FA9BE", 0.0, 7, 110)
	add_ridge(-104.0, 90.0, 18.0, -9.0, _loaf, "#3E7A4C", "#8A8478", 0.0, 4, 90).position.x = 7.0
	var low := func(t: float) -> float: return 2.0 + hump(t, 0.30, 0.10, 6.0) + hump(t, 0.62, 0.16, 5.0)
	add_ridge(-92.0, 70.0, 10.0, -9.0, low, "#3E8A4E", "#5FA05A", 0.0, 9, 60).position.x = -52.0
	# Cable car to the top
	var line := MeshKit.new().use(Color("#26323C"), MeshKit.PLASTIC)
	line.cable(Vector3(-19.0, 4.4, -92.0), Vector3(9.6, 18.4, -101.0), 1.4, 0.06, 14)
	line.use(Color("#E8E4DA"), MeshKit.CONCRETE).box(Vector3(3.0, 1.6, 2.0), at(Vector3(9.8, 18.8, -100.0)), 0.2).box(Vector3(2.6, 1.8, 2.0), at(Vector3(-19.2, 3.8, -91.0)), 0.2)
	add_far(line)
	_cabin = Node3D.new()
	add_child(_cabin)
	add_far(MeshKit.new().use(Color("#F6D23C"), MeshKit.PAINT).box(Vector3(1.7, 1.1, 1.0), at(Vector3(0, -1.1, 0)), 0.2).use(Color("#22364A"), MeshKit.PLASTIC).box(Vector3(1.75, 0.45, 1.04), at(Vector3(0, -1.0, 0)), 0.02)).reparent(_cabin, false)
	var boats := MeshKit.new()
	for boat: Array in [[-16.0, -52.0, 1.0], [-9.5, -70.0, 1.2], [3.0, -58.0, 0.9], [18.0, -78.0, 1.3], [-28.0, -80.0, 1.2]]:
		var o := Vector3(boat[0], -8.9, boat[1])
		boats.use(Color("#FFFFFF"), MeshKit.PAINT).box(Vector3(2.4, 0.45, 0.8) * boat[2], at(o + Vector3(0, 0.25, 0)), 0.1)
		boats.use(Color("#FFFDF4"), MeshKit.FABRIC).box(Vector3(1.6, 3.6, 0.05) * boat[2], at(o + Vector3(0.2, 2.3 * boat[2], 0)), 0.0, 0.05)
	add_far(boats)
	# Strip of beach and the towers behind it, far below
	var sand := MeshKit.new().use(Color("#F2DDA8"), MeshKit.PAINT)
	for i in 14:
		sand.box(Vector3(7.0, 0.3, 3.2), at(Vector3(-50.0 + i * 5.6, -8.8, -44.0 - 7.0 * sin(i * 0.33)), Vector3(0, 18.0 * cos(i * 0.33), 0)), 0.0)
	add_far(sand)
	var shore := func(x: float, _z: float) -> float: return 1.0 if absf(x + 4.0) > 7.0 else 0.0
	add_city([[-36.0, 22, 2.5, 6.0, 1.6]], -9.0, ["#F0EBDD", "#D9D4C6", "#E9C9A8", "#C9D6DC"], by_weather(0.10, 0.6, 0.45), 23, shore)

static func _loaf(t: float) -> float:
	# Steep on the side of the sea, with a shoulder on the other
	return 1.5 + 24.0 * pow(maxf(1.0 - pow(absf(t - 0.56) / 0.135, 2.6), 0.0), 0.55) + hump(t, 0.33, 0.09, 8.5) + hump(t, 0.17, 0.08, 4.0)

## Boxes that climb at both sides and leave the middle open to the bay
func _hillsides() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var boxes: Array[Array] = []
	var trees := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var slope := MeshKit.new().use(Color("#4F8A4A"), MeshKit.FOLIAGE)
		slope.box(Vector3(34.0, 26.0, 40.0), at(Vector3(side * 34.0, -12.0, -20.0), Vector3(0, side * 10.0, side * 24.0)), 0.0)
		add_far(slope, 0.15)
		for row in 9:
			for column in 12:
				var x: float = side * (8.6 + column * 2.15 + rng.randf_range(-0.5, 0.5) + row * 0.35)
				var z: float = -5.5 - row * 3.1 + rng.randf_range(-0.8, 0.8)
				var ground: float = -8.5 + (absf(x) - 8.0) * 0.46 + row * 0.42
				if rng.randf() < 0.13:
					for q in 3:
						trees.use(Color("#3E8F4A").lerp(Color("#7FB84A"), rng.randf()), MeshKit.FOLIAGE)
						trees.ball(rng.randf_range(0.7, 1.2), Vector3(x + rng.randf_range(-0.8, 0.8), ground + 2.6 + q * 0.5, z), 7, Vector3(1, 0.8, 1))
					continue
				var height := rng.randf_range(2.6, 4.6)
				var size := Vector3(rng.randf_range(1.8, 2.5), height, rng.randf_range(1.9, 2.6))
				boxes.append([Vector3(x, ground + height / 2.0, z), size])
				if rng.randf() < 0.35:
					boxes.append([Vector3(x + 0.3, ground + height + 0.55, z), Vector3(size.x * 0.6, 1.1, size.z * 0.7)])
	add_buildings(boxes, WALLS, by_weather(0.12, 0.6, 0.45), rng)
	add_far(trees, 0.6)

## The row right behind the court, modelled: doors, windows, tanks and stairs
func _near_houses() -> void:
	var k := MeshKit.new()
	var glass := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for house: Array in [[-10.2, -4.6, 2.6, 4.4, 0], [-7.6, -5.0, 2.4, 2.9, 4], [-5.2, -5.4, 2.3, 1.5, 2], [5.4, -5.3, 2.4, 1.3, 6], [7.8, -4.9, 2.4, 2.6, 7], [10.4, -4.5, 2.6, 4.1, 5]]:
		var top: float = house[3]
		var width: float = house[2]
		var o := Vector3(house[0], 0, house[1])
		k.use(Color(WALLS[house[4]]), MeshKit.PAINT if house[4] % 2 else MeshKit.BRICK).box(Vector3(width, top + 8.0, 2.4), at(o + Vector3(0, top - (top + 8.0) / 2.0, 0)), 0.03)
		k.use(Color("#D9CDB8"), MeshKit.CONCRETE).box(Vector3(width + 0.25, 0.18, 2.65), at(o + Vector3(0, top, 0)), 0.03)
		for rod in 3:  # Bars left for the next floor
			k.use(Color("#8A4A2C"), MeshKit.METAL).cyl(0.018, 0.7, at(o + Vector3(-width / 2.0 + 0.2 + rod * 0.14, top + 0.4, 1.0)), 4)
		for floor_ in 2:
			var y := top - 1.0 - floor_ * 1.7
			for c in 2:
				var x := (c - 0.5) * width * 0.5
				k.use(Color("#F4EFE2"), MeshKit.WOOD).box(Vector3(0.68, 0.82, 0.10), at(o + Vector3(x, y, 1.22)), 0.02)
				glass.use(Color("#FFCF82") if rng.randf() < by_weather(0.15, 0.8, 0.6) else Color("#2C4A66"), MeshKit.PLASTIC).box(Vector3(0.52, 0.66, 0.05), at(o + Vector3(x, y, 1.27)), 0.0)
			k.use(Color(WALLS[(house[4] + 3) % 12]), MeshKit.WOOD).box(Vector3(width * 0.92, 0.06, 0.5), at(o + Vector3(0, y + 0.56, 1.42), Vector3(16, 0, 0)), 0.0)
		# Blue water tank
		if house[4] % 3 != 1:
			k.use(Color("#2E86D8"), MeshKit.PLASTIC).cyl(0.50, 0.75, at(o + Vector3(0.45, top + 0.48, -0.3)), 10, 0.58).use(Color("#4AA0EA"), MeshKit.PLASTIC).cyl(0.62, 0.10, at(o + Vector3(0.45, top + 0.90, -0.3)), 10)
		else:  # Dish
			k.use(Color("#E9ECEA"), MeshKit.PLASTIC).cyl(0.45, 0.10, at(o + Vector3(-0.3, top + 0.62, 0.2), Vector3(62, 24, 0)), 10, 0.30).use(Color("#7A828A"), MeshKit.METAL).cyl(0.03, 0.6, at(o + Vector3(-0.3, top + 0.3, 0.1)), 5)
	# Stairs between the houses, at both sides
	k.use(Color("#CFC4B2"), MeshKit.CONCRETE)
	for side: float in [-1.0, 1.0]:
		for step in 9:
			k.box(Vector3(0.9, 0.24, 0.42), at(Vector3(side * 3.55, -0.1 - step * 0.24, -3.6 - step * 0.4)), 0.02)
	add(k, 0.5)
	add_glow(glass, by_weather(0.35, 1.0, 0.8))
	var wires := MeshKit.new().use(Color("#20262C"), MeshKit.PLASTIC)
	for i in 7:
		wires.cable(Vector3(-9.0, 4.6 - i * 0.12, -4.0), Vector3(-3.6 + i * 0.2, 2.5 + i * 0.1, -3.9), 0.35 + i * 0.09, 0.013, 8)
		wires.cable(Vector3(9.2, 4.4 - i * 0.12, -4.0), Vector3(3.8 - i * 0.2, 2.4 + i * 0.1, -3.9), 0.35 + i * 0.08, 0.013, 8)
	wires.use(Color("#6A5A4A"), MeshKit.WOOD).cyl(0.09, 4.2, at(Vector3(-3.7, 1.2, -4.0)), 6).cyl(0.09, 4.2, at(Vector3(3.8, 1.2, -4.0)), 6)
	wires.box(Vector3(1.3, 0.08, 0.08), at(Vector3(-3.7, 2.9, -4.0)), 0.0).box(Vector3(1.3, 0.08, 0.08), at(Vector3(3.8, 2.9, -4.0)), 0.0)
	wires.use(Color("#8A9096"), MeshKit.METAL).cyl(0.17, 0.5, at(Vector3(4.1, 2.4, -3.95)), 8)
	add(wires)

func _court() -> void:
	var k := MeshKit.new().use(Color("#F7F6EC"), MeshKit.PAINT)
	# Lines of the little pitch, a hair over the floor
	for z: float in [-2.6, 2.6]:
		k.box(Vector3(13.0, 0.012, 0.09), at(Vector3(0, 0.006, z)), 0.0)
	for x: float in [-6.5, 0.0, 6.5]:
		k.box(Vector3(0.09, 0.012, 5.2), at(Vector3(x, 0.006, 0)), 0.0)
	for i in 20:
		var a := TAU * i / 20.0
		k.box(Vector3(0.09, 0.012, 0.44), at(Vector3(cos(a) * 1.35, 0.006, sin(a) * 1.35), Vector3(0, -rad_to_deg(a), 0)), 0.0)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.09, 0.012, 2.8), at(Vector3(side * 5.0, 0.006, 0)), 0.0)
		for z: float in [-1.4, 1.4]:
			k.box(Vector3(1.5, 0.012, 0.09), at(Vector3(side * 5.75, 0.006, z)), 0.0)
	# Back wall with a mural of triangles
	k.use(Color("#F1E9D6"), MeshKit.CONCRETE).box(Vector3(6.4, 0.95, 0.22), at(Vector3(0, 0.47, -2.95)), 0.02)
	for i in 8:
		var x := -2.8 + i * 0.8
		k.use(Color(WALLS[i]), MeshKit.PAINT).box(Vector3(0.74, 0.74, 0.03), at(Vector3(x, 0.48, -2.83)), 0.0, 0.05 if i % 2 else 1.0)
		k.use(Color(WALLS[(i + 5) % 12]), MeshKit.PAINT).ball(0.17, Vector3(x, 0.30, -2.81), 8, Vector3(1, 1, 0.12))
	k.use(Color("#D9CDB8"), MeshKit.CONCRETE).box(Vector3(6.6, 0.10, 0.34), at(Vector3(0, 0.98, -2.95)), 0.02)
	k.use(Color("#C9D0D4"), MeshKit.METAL)
	for side: float in [-1.0, 1.0]:
		for post in 4:
			k.cyl(0.03, 0.9, at(Vector3(side * (3.9 + post * 0.98), 0.45, -2.9)), 5)
		for rail: float in [0.45, 0.88]:
			k.tube([Vector3(side * 3.9, rail, -2.9), Vector3(side * 6.9, rail, -2.9)], [0.024], 4)
	# Football, crates and pots
	k.use(Color("#FFFFFF"), MeshKit.PLASTIC).ball(0.17, Vector3(-2.2, 0.17, -2.45), 9).use(Color("#1E242C"), MeshKit.PLASTIC).ball(0.09, Vector3(-2.2, 0.20, -2.35), 5)
	for crate: Array in [[2.7, 0.2, "#E8574A"], [3.05, 0.2, "#F6B93B"], [2.85, 0.52, "#2F86D9"]]:
		k.use(Color(crate[2]), MeshKit.PLASTIC).box(Vector3(0.36, 0.3, 0.3), at(Vector3(crate[0], crate[1], -2.5)), 0.03)
	for x: float in [-6.4, -5.8, 6.3]:
		k.use(Color("#C4532D"), MeshKit.PLASTIC).cyl(0.16, 0.34, at(Vector3(x, 0.17, -2.5)), 8, 0.22)
	k.use(Color("#C9572F"), MeshKit.BRICK).box(Vector3(14.06, 0.52, 0.1), at(Vector3(0, -0.27, 2.98)), 0.02)
	k.use(Color("#E3D7C2"), MeshKit.CONCRETE).box(Vector3(14.4, 0.26, 6.4), at(Vector3(0, -0.64, 0)), 0.05)
	add(k, 0.6)
	var plants := MeshKit.new()
	for x: float in [-6.4, -5.8, 6.3]:
		for i in 7:
			var a := TAU * i / 7.0
			frond(plants, Vector3(x, 0.35, -2.5), Vector3(cos(a) * 0.8, 0.7, sin(a) * 0.5), 0.9, 0.12, 0.3, Color("#3FA052"), 4)
	add_cloth(plants, 0.06)
	# Washing between the poles
	var line := MeshKit.new().use(Color("#F0EBDD"), MeshKit.FABRIC).cable(Vector3(-3.7, 2.5, -4.0), Vector3(3.8, 2.4, -4.0), 0.30, 0.012, 12)
	add(line)
	var clothes := MeshKit.new()
	for i in 8:
		var t := 0.10 + i * 0.115
		var o := Vector3(-3.7, 2.5, -4.0).lerp(Vector3(3.8, 2.4, -4.0), t) - Vector3(0, 0.30 * 4.0 * t * (1.0 - t), 0)
		for part in 3:
			clothes.use(Color(WALLS[(i * 5 + 1) % 12]), MeshKit.FABRIC, part / 2.0).box(Vector3(0.5 - (i % 3) * 0.08, 0.22, 0.02), at(o - Vector3(0, 0.12 + part * 0.21, 0)), 0.0)
	add_cloth(clothes, 0.12)

## Front of the houses under the court
func _below() -> void:
	var k := MeshKit.new()
	var glass := MeshKit.new()
	for i in 6:
		var x := -5.85 + i * 2.34
		k.use(Color(WALLS[[3, 5, 1, 2, 6, 7][i]]).darkened(0.05), MeshKit.PAINT if i % 2 else MeshKit.BRICK).box(Vector3(2.32, 9.0, 5.6), at(Vector3(x, -5.2 , 0.0 - (i % 2) * 0.12)), 0.02)
		k.use(Color("#F4EFE2"), MeshKit.WOOD).box(Vector3(0.95, 1.15, 0.12), at(Vector3(x - 0.35, -2.0, 2.84)), 0.02)
		glass.use(Color("#FFCF82") if i in [0, 3, 4] else Color("#35607E"), MeshKit.PLASTIC).box(Vector3(0.76, 0.96, 0.05), at(Vector3(x - 0.35, -2.0, 2.92)), 0.0)
		k.use(Color(WALLS[(i * 5 + 2) % 12]), MeshKit.WOOD).box(Vector3(0.36, 1.12, 0.07), at(Vector3(x + 0.40, -2.0, 2.90), Vector3(0, 24, 0)), 0.02)
		k.use(Color(WALLS[(i * 7 + 4) % 12]), MeshKit.CORRUGATED).box(Vector3(1.9, 0.06, 0.8), at(Vector3(x, -1.18, 3.15), Vector3(18, 0, 0)), 0.0)
		k.use(Color("#C4532D"), MeshKit.PLASTIC).box(Vector3(0.9, 0.2, 0.24), at(Vector3(x - 0.35, -2.66, 3.0)), 0.03)
		k.use(Color("#4FA04A"), MeshKit.FOLIAGE)
		for leaf in 4:
			k.ball(0.15, Vector3(x - 0.68 + leaf * 0.22, -2.48, 3.02), 6)
	add(k, 0.5)
	add_glow(glass, by_weather(0.4, 1.0, 0.8))

## Down at both sides of the court: an alley with stairs between low roofs. Seen when the camera goes far
func _alley() -> void:
	var k := MeshKit.new()
	k.use(Color("#CFC4B2"), MeshKit.CONCRETE).box(Vector3(46.0, 0.4, 12.0), at(Vector3(0, -9.9, 3.0)), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for side: float in [-1.0, 1.0]:
		for step in 14:  # Steps up to the hill
			k.use(Color("#E0D6C4") if step % 2 else Color("#C9BBA6"), MeshKit.CONCRETE).box(Vector3(1.7, 0.3, 0.55), at(Vector3(side * 8.7, -9.6 + step * 0.3, 2.2 - step * 0.5)), 0.03)
		k.use(Color("#3F8FC0"), MeshKit.METAL).tube([Vector3(side * 9.6, -8.7, 2.2), Vector3(side * 9.6, -4.7, -4.4)], [0.05], 5)
		for house in 7:
			var x := side * (11.4 + (house % 4) * 3.0)
			var z := 3.2 - (house / 4) * 3.4 + rng.randf_range(-0.3, 0.3)
			var top := -6.9 + (house % 3) * 0.8 + (house / 4) * 1.1
			var wall := Color(WALLS[(house * 3 + int(side > 0.0) * 5) % 12])
			k.use(wall, MeshKit.BRICK if house % 3 == 0 else MeshKit.PAINT).box(Vector3(2.7, top + 10.0, 2.9), at(Vector3(x, (top - 10.0) / 2.0, z)), 0.03)
			k.use(Color("#D9CDB8"), MeshKit.CONCRETE).box(Vector3(2.9, 0.16, 3.1), at(Vector3(x, top, z)), 0.03)
			k.use(Color("#F4EFE2"), MeshKit.WOOD).box(Vector3(0.8, 0.9, 0.1), at(Vector3(x - 0.5, top - 1.2, z + 1.48)), 0.02)
			k.use(Color("#35607E"), MeshKit.PLASTIC).box(Vector3(0.6, 0.7, 0.1), at(Vector3(x - 0.5, top - 1.2, z + 1.51)), 0.0)
			k.use(Color(WALLS[(house * 5 + 2) % 12]), MeshKit.WOOD).box(Vector3(0.7, 1.7, 0.1), at(Vector3(x + 0.6, top - 1.7, z + 1.48)), 0.02)
			match house % 3:
				0:
					k.use(Color("#2E86D8"), MeshKit.PLASTIC).cyl(0.5, 0.75, at(Vector3(x + 0.5, top + 0.46, z - 0.4)), 9, 0.58)
				1:
					k.use(Color("#B9C2C6"), MeshKit.CORRUGATED).box(Vector3(2.0, 0.08, 1.7), at(Vector3(x, top + 0.7, z), Vector3(8, 0, 0)), 0.0)
				2:
					for cloth in 4:
						k.use(Color(WALLS[cloth * 2 + 1]), MeshKit.FABRIC).box(Vector3(0.42, 0.5, 0.03), at(Vector3(x - 0.9 + cloth * 0.6, top + 0.75, z)), 0.0)
	add_far(k, 0.4)

func _platforms() -> void:
	# Each roof stands on the wall of its own house, behind it, and on iron brackets
	for deck: Array in [[Vector3(-4.5, 1.5, 0), Vector2(3.0, 3.0), "#F3E3C4"], [Vector3(4.5, 1.0, 0), Vector2(2.5, 2.5), "#F3E3C4"], [Vector3(-1.5, 2.8, 0), Vector2(2.5, 2.5), "#E9C9A8"], [Vector3(2.0, 3.5, 0), Vector2(2.0, 2.0), "#C9D6DC"]]:
		add_deck(deck[0], deck[1], Color(deck[2]), 0.11, Color("#FFF7E6"))

func _sky_life() -> void:
	for i in 4:
		var kite := MeshKit.new().use(Color(["#FF4F5E", "#FFD23F", "#35C6F0", "#FF8A3A"][i]), MeshKit.FABRIC)
		kite.box(Vector3(0.62, 0.62, 0.02), at(Vector3.ZERO, Vector3(0, 0, 45)), 0.0)
		kite.use(Color("#FFFFFF"), MeshKit.FABRIC).box(Vector3(0.05, 0.86, 0.03), at(Vector3.ZERO), 0.0)
		for bow in 5:
			kite.use(Color(WALLS[bow]), MeshKit.FABRIC).box(Vector3(0.17, 0.07, 0.02), at(Vector3(sin(bow * 1.2) * 0.14, -0.62 - bow * 0.22, 0)), 0.0)
		var node := add_far(kite, 1.0)
		node.position = [Vector3(-6.4, 6.0, -12.0), Vector3(-1.4, 7.2, -17.0), Vector3(5.6, 6.4, -13.0), Vector3(11.5, 7.6, -18.0)][i]
		_kites.append(node)
	var birds := MeshKit.new().use(Color("#33424E"), MeshKit.PLASTIC)
	for i in 7:
		var o := Vector3(-14.0 + i * 1.7, 11.5 + sin(i * 1.9) * 0.9, -46.0)
		birds.tube([o + Vector3(-0.55, 0.22, 0), o, o + Vector3(0.55, 0.22, 0)], [0.03, 0.06, 0.03], 4)
	add_far(birds)

func _animate(t: float) -> void:
	for i in _kites.size():
		_kites[i].rotation = Vector3(0.2, sin(t * 0.7 + i) * 0.5, sin(t * 1.1 + i * 2.0) * 0.3)
		_kites[i].position.y += sin(t * 0.9 + i * 1.7) * 0.0025
	var k := 0.5 - 0.5 * cos(t * 0.05)
	_cabin.position = Vector3(-19.0, 4.4, -92.0).lerp(Vector3(9.6, 18.4, -101.0), k) - Vector3(0, 1.4 * 4.0 * k * (1.0 - k), 0)
