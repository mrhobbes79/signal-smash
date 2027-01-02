class_name CdmxSet
extends SetKit
## Roof terrace of the old center on a milky morning: a theater dome, flowering jacarandas, market awnings in the street,
## tangled cables and two volcanoes behind the haze.

const LILAC: Array[Color] = [Color("#9A6BD6"), Color("#B48AE6"), Color("#7E55C4"), Color("#C9A6F0")]
const STONE := Color("#D8C4A4")
const VOLCANIC := Color("#94463C")

func _build() -> void:
	_far()
	_theater(Vector3(-2.3, -9.0, -25.0))
	_old_houses()
	_street()
	_jacarandas()
	_terrace()
	_below()
	_scaffold()

func _far() -> void:
	# One cone with smoke and one lying down, with snow
	var cone := func(t: float) -> float:
		return 3.0 + hump(t, 0.80, 0.030, 9.0) + 27.0 * maxf(1.0 - absf(t - 0.80) / 0.15, 0.0) + hump(t, 0.24, 0.05, 13.0) + hump(t, 0.31, 0.04, 17.0) + hump(t, 0.39, 0.05, 13.0) + hump(t, 0.54, 0.12, 5.0)
	add_ridge(-180.0, 360.0, 26.0, -8.0, cone, "#56708C", "#8FA6BC", 0.0, 61, 120)
	var snow := MeshKit.new().use(Color("#F6F8FA"), MeshKit.PLASTIC)
	snow.cyl(6.6, 9.0, at(Vector3(108.0, 26.0, -177.0)), 9, 1.6)
	for cap: Array in [[-94.0, 9.4, 5.0], [-68.0, 14.6, 5.6], [-40.0, 9.4, 5.2]]:
		snow.ball(cap[2], Vector3(cap[0], cap[1], -176.0), 8, Vector3(1.7, 0.5, 0.7), 0.0)
	snow.use(Color("#E9E4DE"), MeshKit.PLASTIC)
	for i in 5:
		snow.ball(1.6 + i * 0.7, Vector3(109.0 + i * 3.8, 32.0 + i * 1.7, -178.0), 7, Vector3(1.4, 0.8, 1.0))
	add_far(snow)
	add_ground(-9.0, Color("#7C7872"), MeshKit.CONCRETE)
	var avenue := func(x: float, z: float) -> float:
		if absf(x + 2.3) < 9.5 and z > -36.0:
			return 0.0  # The square of the theater
		return 0.55 if absf(x + 2.3) < 9.0 else 1.0
	add_city([[-32.0, 24, 4.5, 8.0, 2.4], [-46.0, 28, 5.0, 10.0, 3.0], [-66.0, 32, 5.0, 13.0, 3.8], [-92.0, 34, 6.0, 15.0, 5.0]], -9.0,
		["#C9A88E", "#B98A78", "#D8C8B0", "#A8A29A", "#C4836A", "#9AA6AE", "#E0D2B8"], by_weather(0.06, 0.6, 0.45), 91, avenue)
	# A slim tower that stands out of the old roofs
	var k := MeshKit.new().use(Color("#8FA2B0"), MeshKit.CONCRETE)
	var base := Vector3(-19.0, -9.0, -58.0)
	for step in 4:
		k.box(Vector3(6.4 - step * 1.3, 13.0 - step * 2.4, 6.4 - step * 1.3), at(base + Vector3(0, 6.5 + step * 6.3, 0)), 0.1)
	k.use(Color("#E8ECEE"), MeshKit.METAL).tube([base + Vector3(0, 25.0, 0), base + Vector3(0, 33.0, 0)], [0.35, 0.08], 5)
	k.use(Color("#5E7484"), MeshKit.PLASTIC)
	for step in 4:
		for band in 4:
			k.box(Vector3(6.5 - step * 1.3, 0.7, 6.5 - step * 1.3), at(base + Vector3(0, 2.6 + step * 6.6 + band * 1.6, 0)), 0.0)
	add_far(k, 0.2)

## White marble, a dome of orange tiles with ribs and a row of columns
func _theater(o: Vector3) -> void:
	var k := MeshKit.new()
	var marble := Color("#F3EEE4")
	k.use(marble, MeshKit.CONCRETE)
	k.box(Vector3(15.0, 7.4, 7.0), at(o + Vector3(0, 3.7, 0)), 0.08).box(Vector3(6.4, 9.0, 8.0), at(o + Vector3(0, 4.5, 0.2)), 0.08)
	k.box(Vector3(15.6, 0.4, 7.6), at(o + Vector3(0, 7.5, 0)), 0.08).box(Vector3(7.0, 0.45, 8.6), at(o + Vector3(0, 9.1, 0.2)), 0.08)
	for i in 5:
		k.box(Vector3(17.0 + i * 0.9, 0.3, 9.0 + i * 1.0), at(o + Vector3(0, 0.9 - i * 0.25, 0.8)), 0.04)
	for i in 6:
		var x := -2.5 + i * 1.0
		k.cyl(0.26, 5.4, at(o + Vector3(x, 4.1, 4.6)), 8, 0.22).box(Vector3(0.66, 0.24, 0.66), at(o + Vector3(x, 6.9, 4.6)), 0.03)
	k.box(Vector3(6.6, 0.8, 1.0), at(o + Vector3(0, 7.4, 4.5)), 0.05)
	k.use(marble.darkened(0.07), MeshKit.CONCRETE).box(Vector3(5.6, 1.7, 0.7), at(o + Vector3(0, 8.6, 4.4)), 0.04, 0.35)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			k.use(marble.darkened(0.1), MeshKit.CONCRETE).box(Vector3(1.5, 3.6, 0.3), at(o + Vector3(side * (4.3 + i * 1.35) , 4.2, 3.5)), 0.05)
			k.use(Color("#5A6A76"), MeshKit.PLASTIC).box(Vector3(0.8, 2.6, 0.1), at(o + Vector3(side * (4.3 + i * 1.35), 4.0, 3.68)), 0.0)
		k.use(Color("#E09A3A"), MeshKit.TILE).ball(1.7, o + Vector3(side * 5.9, 7.6, 0.6), 10, Vector3(1, 0.85, 1), 0.0)
		k.use(Color("#F7DC8A"), MeshKit.METAL).ball(0.26, o + Vector3(side * 5.9, 9.2, 0.6), 6)
	k.use(marble, MeshKit.CONCRETE).cyl(3.5, 1.5, at(o + Vector3(0, 10.0, 0)), 14)
	k.use(Color("#E88E2E"), MeshKit.TILE).ball(3.4, o + Vector3(0, 10.7, 0), 14, Vector3(1, 0.98, 1), 0.0)
	k.use(Color("#F6CF6A"), MeshKit.TILE)
	for i in 14:  # Ribs
		var rib := PackedVector3Array()
		for j in 6:
			var up := PI * 0.5 * j / 5.0
			rib.append(o + Vector3(0, 10.7, 0) + Vector3(cos(TAU * i / 14.0) * cos(up) * 3.45, sin(up) * 3.4, sin(TAU * i / 14.0) * cos(up) * 3.45))
		k.tube(rib, [0.09], 4)
	k.use(marble, MeshKit.CONCRETE).cyl(0.7, 1.1, at(o + Vector3(0, 14.5, 0)), 8)
	k.use(Color("#E09A3A"), MeshKit.METAL).ball(0.62, o + Vector3(0, 15.0, 0), 8, Vector3(1, 1.1, 1), 0.0).cyl(0.06, 1.5, at(o + Vector3(0, 16.2, 0)), 5)
	add_far(k, 0.25)
	add_glow(MeshKit.new().use(Color("#FFD9A0"), MeshKit.PLASTIC).box(Vector3(5.0, 4.2, 0.1), at(o + Vector3(0, 3.6, 4.25)), 0.0), by_weather(0.12, 1.1, 0.8))

## Houses of the colony on both sides: volcanic stone, balconies and domes
func _old_houses() -> void:
	var k := MeshKit.new()
	var glass := MeshKit.new()
	for house: Array in [[-10.0, -5.4, 5.0, 3.6, 0], [-15.4, -7.6, 5.0, 4.8, 1], [-6.0, -10.5, 4.2, 1.2, 2], [11.0, -5.0, 5.0, 2.9, 3], [16.2, -7.4, 5.0, 4.4, 0]]:
		var wall: Color = [VOLCANIC, Color("#E2A24A"), Color("#D9BFA0"), Color("#4F8F9A")][house[4]]
		var o := Vector3(house[0], 0, house[1])
		var top: float = house[3]
		var w: float = house[2]
		k.use(wall, MeshKit.BRICK if house[4] == 0 else MeshKit.CONCRETE).box(Vector3(w, top + 9.0, 4.0), at(o + Vector3(0, top - (top + 9.0) / 2.0, 0)), 0.04)
		k.use(STONE, MeshKit.CONCRETE).box(Vector3(w + 0.4, 0.26, 4.4), at(o + Vector3(0, top, 0)), 0.05)
		for i in 6:
			k.box(Vector3(0.34, 0.6, 0.34), at(o + Vector3(-w / 2.0 + 0.3 + i * (w - 0.6) / 5.0, top + 0.36, 1.9)), 0.05, 0.6)
		for floor_ in 2:
			for c in 2:
				var x := (c - 0.5) * w * 0.48
				var y := top - 1.75 - floor_ * 2.8
				k.use(STONE, MeshKit.CONCRETE).box(Vector3(1.36, 2.1, 0.2), at(o + Vector3(x, y, 2.02)), 0.04).box(Vector3(1.7, 0.18, 0.42), at(o + Vector3(x, y + 1.12, 2.1)), 0.03).box(Vector3(1.8, 0.14, 0.75), at(o + Vector3(x, y - 1.05, 2.3)), 0.03)
				glass.use(Color("#FFD08A") if (c + floor_ + house[4]) % 2 else Color("#4A5E70"), MeshKit.PLASTIC).box(Vector3(0.94, 1.8, 0.06), at(o + Vector3(x, y - 0.05, 2.14)), 0.0)
				k.use(Color("#262A30"), MeshKit.METAL)
				for bar in 8:
					k.box(Vector3(0.035, 0.75, 0.035), at(o + Vector3(x - 0.78 + bar * 0.223, y - 0.62, 2.62)), 0.0)
				k.box(Vector3(1.66, 0.05, 0.05), at(o + Vector3(x, y - 0.24, 2.62)), 0.0)
	# Dome of tiles and its lantern behind the red house
	var dome := Vector3(-11.4, 3.7, -8.6)
	k.use(STONE, MeshKit.CONCRETE).cyl(1.7, 1.2, at(dome), 8)
	k.use(Color("#E8C23A"), MeshKit.TILE).ball(1.6, dome + Vector3(0, 0.6, 0), 8, Vector3(1, 1.05, 1), 0.0)
	k.use(Color("#2F6FB0"), MeshKit.TILE).ball(1.2, dome + Vector3(0, 1.32, 0), 8, Vector3(1, 0.86, 1), 0.0)
	k.use(STONE, MeshKit.CONCRETE).cyl(0.36, 0.8, at(dome + Vector3(0, 2.6, 0)), 6).ball(0.36, dome + Vector3(0, 3.0, 0), 6)
	add_back(k, 0.4)
	add_glow(glass, by_weather(0.15, 1.0, 0.8))

## Down at both sides of the building: sidewalks, crossings, stalls and shops. Seen when the camera goes far
func _corner(side: float) -> void:
	var k := MeshKit.new()
	k.use(Color("#565A60"), MeshKit.CONCRETE).box(Vector3(17.0, 0.06, 9.0), at(Vector3(side * 15.6, -8.95, 2.4)), 0.0)  # Asphalt
	k.use(Color("#C4B8A6"), MeshKit.TILE).box(Vector3(17.0, 0.34, 1.9), at(Vector3(side * 15.6, -8.85, -2.6)), 0.05).box(Vector3(1.5, 0.34, 9.0), at(Vector3(side * 7.1, -8.85, 2.4)), 0.05)
	k.use(Color("#F4F0E4"), MeshKit.PAINT)
	for i in 6:
		k.box(Vector3(0.5, 0.02, 2.2), at(Vector3(side * (9.2 + i * 0.95), -8.90, -0.4)), 0.0)
	for i in 5:
		k.box(Vector3(1.4, 0.02, 0.14), at(Vector3(side * (9.5 + i * 2.8), -8.90, 2.6)), 0.0)
	for i in 4:  # Stalls on the sidewalk, with crates of fruit
		var o := Vector3(side * (9.4 + i * 2.5), -8.7, -2.3)
		var tarp := Color(["#FF4FA0", "#3F8FE0", "#F6C23A", "#4FB86A"][(i + int(side > 0.0) * 2) % 4])
		k.use(Color("#D8D2C6"), MeshKit.METAL)
		for x: float in [-1.0, 1.0]:
			k.cyl(0.04, 2.1, at(o + Vector3(x, 1.05, 0.7)), 4).cyl(0.04, 2.5, at(o + Vector3(x, 1.25, -0.6)), 4)
		k.use(tarp, MeshKit.FABRIC).box(Vector3(2.4, 0.06, 1.7), at(o + Vector3(0, 2.3, 0.1), Vector3(14, 0, 0)), 0.0)
		for stripe in 3:
			k.use(Color("#FFF6EA"), MeshKit.FABRIC).box(Vector3(0.24, 0.02, 1.7), at(o + Vector3(-0.8 + stripe * 0.8, 2.34, 0.1), Vector3(14, 0, 0)), 0.0)
		k.use(Color("#A87444"), MeshKit.WOOD).box(Vector3(2.1, 0.75, 0.9), at(o + Vector3(0, 0.4, 0.25)), 0.03)
		for heap in 5:
			k.use(Color(["#FF8A2E", "#E8443A", "#8FC04A", "#FFD23F", "#C04A8A"][(heap + i) % 5]), MeshKit.FOLIAGE).ball(0.2, o + Vector3(-0.8 + heap * 0.4, 0.86, 0.3), 6, Vector3(1, 0.7, 1.3))
	for i in 2:  # Parked cars
		var o := Vector3(side * (11.4 + i * 5.2), -8.5, 4.6)
		k.use(Color(["#3F9A8A", "#D8433A"][(i + int(side > 0.0)) % 2]), MeshKit.PAINT).box(Vector3(3.0, 0.6, 1.4), at(o), 0.14).box(Vector3(1.6, 0.55, 1.25), at(o + Vector3(-0.1, 0.52, 0)), 0.14, 0.82)
		k.use(Color("#24282E"), MeshKit.PLASTIC)
		for wheel: float in [-0.95, 0.95]:
			k.cyl(0.3, 1.46, at(o + Vector3(wheel, -0.22, 0), Vector3(90, 0, 0)), 8)
	k.use(Color("#2E4A3E"), MeshKit.METAL).cyl(0.07, 3.6, at(Vector3(side * 7.5, -7.1, -1.4)), 6).box(Vector3(0.9, 0.06, 0.06), at(Vector3(side * 7.5, -5.4, -1.4)), 0.0)
	add_far(k, 0.4)
	var lamps := MeshKit.new().use(Color("#FFE2A8"), MeshKit.PLASTIC)
	for x: float in [-0.4, 0.4]:
		lamps.ball(0.17, Vector3(side * 7.5 + x, -5.2, -1.4), 7)
	add_glow(lamps, by_weather(0.5, 3.0, 2.4))
	# Shops in the ground floor of the houses
	var shops := MeshKit.new()
	for i in 4:
		var o := Vector3(side * (8.9 + i * 2.5), -7.4, -3.34 if i < 2 else -5.5)
		shops.use(Color("#FFCF86") if i % 2 else Color("#54483E"), MeshKit.PLASTIC).box(Vector3(1.5, 2.3, 0.08), at(o), 0.0)
	add_glow(shops, by_weather(0.3, 1.0, 0.8))

func _street() -> void:
	_corner(-1.0)
	_corner(1.0)
	# Stalls with pink and blue tarps, seen from above, and an old trolley bus
	var k := MeshKit.new()
	for i in 12:
		var o := Vector3(-8.6 + (i % 6) * 3.0, -6.4 - (i % 2) * 0.12, -11.4 - (i / 6) * 3.4)
		k.use(Color(["#FF4FA0", "#3F8FE0", "#FF4FA0", "#F6C23A", "#4FB86A", "#FF4FA0"][(i * 5 + i / 6) % 6]), MeshKit.FABRIC)
		k.box(Vector3(2.8, 0.07, 1.5), at(o + Vector3(0, 0, 0.7), Vector3(13, 0, 0)), 0.0).box(Vector3(2.8, 0.07, 1.5), at(o + Vector3(0, 0, -0.7), Vector3(-13, 0, 0)), 0.0)
	k.use(Color("#E9E4DA"), MeshKit.PAINT).box(Vector3(7.4, 1.7, 1.9), at(Vector3(-3.0, -7.6, -20.4)), 0.2)
	k.use(Color("#3F9A6A"), MeshKit.PAINT).box(Vector3(7.5, 0.6, 1.96), at(Vector3(-3.0, -8.1, -20.4)), 0.1)
	k.use(Color("#2E3C46"), MeshKit.PLASTIC).box(Vector3(6.8, 0.6, 1.98), at(Vector3(-3.0, -7.25, -20.4)), 0.04)
	add_far(k)
	var wires := MeshKit.new().use(Color("#24272C"), MeshKit.PLASTIC)
	var poles := MeshKit.new().use(Color("#8E8A84"), MeshKit.CONCRETE)
	for pole: Vector3 in [Vector3(-6.6, 0, -4.9), Vector3(6.9, 0, -4.8)]:
		poles.cyl(0.13, 13.5, at(pole + Vector3(0, -2.2, 0)), 7, 0.09)
		poles.box(Vector3(1.5, 0.1, 0.1), at(pole + Vector3(0, 4.0, 0)), 0.0).box(Vector3(1.1, 0.1, 0.1), at(pole + Vector3(0, 3.3, 0)), 0.0)
	poles.use(Color("#7C858C"), MeshKit.METAL).cyl(0.24, 0.7, at(Vector3(-6.3, 2.7, -4.8)), 8).cyl(0.24, 0.7, at(Vector3(7.2, 2.6, -4.7)), 8)
	for i in 11:
		var y := 4.1 - (i % 5) * 0.2
		wires.cable(Vector3(-6.6 + (i % 3) * 0.3, y, -4.9), Vector3(6.9 - (i % 4) * 0.25, y - 0.1, -4.8), 0.55 + (i % 6) * 0.17, 0.014, 12)
	for i in 6:
		wires.cable(Vector3(-6.6, 3.9 - i * 0.18, -4.9), Vector3(-12.5 - i * 0.3, 2.4 - i * 0.2, -3.6 - i * 0.2), 0.5 + i * 0.1, 0.014, 8)
		wires.cable(Vector3(6.9, 3.9 - i * 0.18, -4.8), Vector3(13.6 + i * 0.3, 2.0 - i * 0.2, -3.2 - i * 0.2), 0.5 + i * 0.1, 0.014, 8)
	for coil in 2:  # Rolls of cable that nobody took away
		for turn in 3:
			var loop := PackedVector3Array()
			for i in 11:
				loop.append(Vector3([-5.9, 6.2][coil], 3.0, -4.75) + Vector3(cos(TAU * i / 10.0), sin(TAU * i / 10.0), 0) * (0.30 + turn * 0.045))
			wires.tube(loop, [0.018], 4)
	add_back(poles)
	add_far(wires)

func _jacarandas() -> void:
	var wood := MeshKit.new().use(Color("#6A5650"), MeshKit.WOOD)
	var flowers := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for tree: Array in [[-5.0, -7.0, 1.3, 1.0], [2.6, -8.6, 0.8, 1.0], [-12.8, -4.2, 0.6, 1.1], [13.4, -4.2, 0.4, 1.1], [4.4, -15.0, -1.0, 1.3], [18.5, -18.0, -1.5, 1.4], [-20.0, -14.0, 0.0, 1.4]]:
		var top := Vector3(tree[0], tree[2], tree[1])
		var size: float = tree[3]
		wood.tube([Vector3(top.x + 0.4, -9.0, top.z), Vector3(top.x, top.y - 2.0, top.z)], [0.30, 0.19], 6)
		for branch in 4:
			var a := TAU * branch / 4.0 + rng.randf()
			wood.tube([Vector3(top.x, top.y - 2.1, top.z), top + Vector3(cos(a) * 1.3, -0.5, sin(a) * 0.9) * size], [0.15, 0.05], 4)
		for i in 11:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * 1.9 * size
			flowers.use(LILAC[rng.randi() % 4], MeshKit.FOLIAGE)
			flowers.ball(rng.randf_range(0.55, 0.95) * size, top + Vector3(cos(a) * d, rng.randf_range(-0.6, 0.7) - d * 0.15, sin(a) * d * 0.7), 6, Vector3(1.2, 0.75, 1))
	add_back(wood)
	add_far(flowers, 0.7)

func _terrace() -> void:
	var k := MeshKit.new()
	# Balustrade at the back
	k.use(STONE, MeshKit.CONCRETE).box(Vector3(12.2, 0.2, 0.42), at(Vector3(0, 0.1, -3.3)), 0.04).box(Vector3(12.4, 0.14, 0.46), at(Vector3(0, 0.88, -3.3)), 0.04)
	for i in 25:
		k.ball(0.115, Vector3(-5.76 + i * 0.48, 0.38, -3.3), 6, Vector3(1, 1.5, 1)).cyl(0.055, 0.36, at(Vector3(-5.76 + i * 0.48, 0.68, -3.3)), 5)
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		k.box(Vector3(0.5, 1.05, 0.5), at(Vector3(x, 0.52, -3.3)), 0.05)
	for x: float in [-6.0, 6.0]:
		k.ball(0.27, Vector3(x, 1.28, -3.3), 8)
	# Birdcage, folding chair, gas cylinder, brooms and crates of an old roof
	k.use(Color("#C9CFD2"), MeshKit.METAL).cyl(0.23, 0.9, at(Vector3(4.8, 0.45, -2.8)), 9).cyl(0.12, 0.2, at(Vector3(4.8, 1.0, -2.8)), 7)
	k.use(Color("#D8433A"), MeshKit.PLASTIC).box(Vector3(0.45, 0.45, 0.45), at(Vector3(-4.7, 0.23, -2.8)), 0.03)
	k.use(Color("#F6C23A"), MeshKit.PLASTIC).box(Vector3(0.42, 0.4, 0.42), at(Vector3(-4.65, 0.66, -2.82), Vector3(0, 12, 0)), 0.03)
	for x: float in [-3.6, 0.2, 3.7]:
		k.use(Color("#B8532F"), MeshKit.PLASTIC).cyl(0.19, 0.42, at(Vector3(x, 0.21, -2.8)), 9, 0.27)
	k.use(VOLCANIC.darkened(0.05), MeshKit.BRICK).box(Vector3(12.06, 0.52, 0.1), at(Vector3(0, -0.27, 3.48)), 0.02)
	k.use(STONE, MeshKit.CONCRETE).box(Vector3(12.6, 0.3, 7.5), at(Vector3(0, -0.66, 0)), 0.08)
	add(k, 0.6)
	var plants := MeshKit.new()
	for pot: Array in [[-3.6, "#3F8A4A"], [0.2, "#4F9A5A"], [3.7, "#3F8A4A"]]:
		var o := Vector3(pot[0], 0.4, -2.8)
		for i in 9:
			var a := TAU * i / 9.0
			frond(plants, o, Vector3(cos(a) * 0.6, 0.9, sin(a) * 0.6).normalized(), 0.7, 0.09, 0.12, Color(pot[1]), 3)
		plants.use(Color("#FF4F7A"), MeshKit.FABRIC, 0.7)
		for i in 5:
			plants.ball(0.08, o + Vector3(cos(i * 1.3) * 0.26, 0.42 + (i % 2) * 0.12, sin(i * 1.3) * 0.2), 5)
	add_cloth(plants, 0.04)
	var paper := MeshKit.new()  # Cut paper hanging over the terrace, behind the fight
	for i in 15:
		var t := (i + 0.5) / 15.0
		var x := lerpf(-6.4, 6.7, t)
		var y := 2.75 - 0.5 * 4.0 * t * (1.0 - t)
		paper.use([Color("#FF4FA0"), Color("#35B8C9"), Color("#F6C23A"), Color("#7A55C4"), Color("#58B85A")][i % 5], MeshKit.FABRIC, 0.35)
		paper.strip(Vector3(x, y, -4.3), Vector3(x, y - 0.32, -4.3), Vector3(0.36, 0, 0), Vector3(0.36, 0, 0))
		for tooth in 3:
			paper.use(paper.tint, MeshKit.FABRIC, 0.9).strip(Vector3(x - 0.24 + tooth * 0.24, y - 0.32, -4.3), Vector3(x - 0.24 + tooth * 0.24, y - 0.48, -4.3), Vector3(0.12, 0, 0), Vector3(0.0, 0, 0.001))
	add_cloth(paper, 0.12)
	add_far(MeshKit.new().use(Color("#EDE6DA"), MeshKit.FABRIC).cable(Vector3(-6.5, 2.77, -4.3), Vector3(6.8, 2.77, -4.3), 0.5, 0.012, 14))

## Facade under the terrace: stone doorways and shop awnings
func _below() -> void:
	var k := MeshKit.new()
	k.use(VOLCANIC, MeshKit.BRICK).box(Vector3(11.8, 9.0, 6.8), at(Vector3(0, -5.2, 0)), 0.0)
	k.use(STONE, MeshKit.CONCRETE).box(Vector3(12.2, 0.24, 7.2), at(Vector3(0, -4.5, 0)), 0.05)
	for x: float in [-5.7, 5.7]:
		k.box(Vector3(0.7, 9.0, 0.3), at(Vector3(x, -5.2, 3.42)), 0.05)
	var glass := MeshKit.new()
	for i in 4:
		var x := -4.2 + i * 2.8
		k.use(STONE, MeshKit.CONCRETE).box(Vector3(1.7, 2.5, 0.24), at(Vector3(x, -2.55, 3.42)), 0.05).box(Vector3(2.1, 0.24, 0.5), at(Vector3(x, -1.25, 3.5)), 0.04).box(Vector3(2.2, 0.18, 0.95), at(Vector3(x, -3.75, 3.72)), 0.04)
		glass.use(Color("#FFD08A") if i % 2 else Color("#51687C"), MeshKit.PLASTIC).box(Vector3(1.16, 2.1, 0.06), at(Vector3(x, -2.6, 3.56)), 0.0)
		k.use(Color("#F3EEE4"), MeshKit.WOOD).box(Vector3(0.07, 2.1, 0.08), at(Vector3(x, -2.6, 3.58)), 0.0).box(Vector3(1.16, 0.07, 0.08), at(Vector3(x, -2.2, 3.58)), 0.0)
		k.use(Color("#22262C"), MeshKit.METAL)
		for bar in 10:
			k.box(Vector3(0.04, 0.9, 0.04), at(Vector3(x - 0.96 + bar * 0.213, -3.22, 4.14)), 0.0)
		k.box(Vector3(2.0, 0.06, 0.06), at(Vector3(x, -2.76, 4.14)), 0.0)
		k.use(Color("#B8532F"), MeshKit.PLASTIC).box(Vector3(0.7, 0.22, 0.24), at(Vector3(x + 0.4, -3.55, 4.0)), 0.03)
		k.use(Color(["#FF4F7A", "#F6C23A", "#FF8A3A", "#E858A8"][i]), MeshKit.FOLIAGE)
		for bloom in 4:
			k.ball(0.12, Vector3(x + 0.16 + bloom * 0.16, -3.38 + (bloom % 2) * 0.08, 4.02), 5)
	for i in 3:  # Doors of the ground floor
		var x := -3.7 + i * 3.7
		k.use(STONE, MeshKit.CONCRETE).box(Vector3(2.0, 3.7, 0.24), at(Vector3(x, -7.1, 3.42)), 0.05)
		k.use(Color(["#2F6F5E", "#7A3A2A", "#2F5A8A"][i]), MeshKit.WOOD).box(Vector3(0.74, 3.2, 0.1), at(Vector3(x - 0.39, -7.3, 3.56)), 0.03).box(Vector3(0.74, 3.2, 0.1), at(Vector3(x + 0.39, -7.3, 3.56)), 0.03)
		k.use(Color(["#D8433A", "#F6C23A", "#3F8FE0"][i]), MeshKit.FABRIC).box(Vector3(2.4, 0.06, 1.2), at(Vector3(x, -5.15, 3.95), Vector3(20, 0, 0)), 0.0)
	add(k, 0.5)
	add_glow(glass, by_weather(0.2, 1.0, 0.8))

func _scaffold() -> void:
	# One steel frame behind carries the four levels, with diagonals and couplings
	for deck: Array in [[Vector3(-3.0, 2.0, 0), Vector2(4.0, 3.0)], [Vector3(3.0, 3.5, 0), Vector2(4.0, 3.0)], [Vector3(-1.0, 5.0, 0), Vector2(3.5, 3.0)], [Vector3(4.0, 6.5, 0), Vector2(3.0, 2.5)]]:
		add_deck(deck[0], deck[1], Color("#4F7FA8"), 0.09, Color("#FFE9A8"))
	var k := MeshKit.new().use(Color("#4F7FA8"), MeshKit.METAL)
	for x: float in [-4.9, -2.7, 0.7, 2.5, 4.9]:
		k.cyl(0.05, 7.9, at(Vector3(x, 3.95, -1.95)), 6)
	for y: float in [1.7, 3.2, 4.7, 6.2, 7.5]:
		k.tube([Vector3(-5.1, y, -1.95), Vector3(5.6, y, -1.95)], [0.035], 5)
	k.use(Color("#F6C23A"), MeshKit.METAL)
	for x: float in [-4.9, -2.7, 0.7, 2.5, 4.9]:
		for y: float in [1.7, 3.2, 4.7, 6.2]:
			k.ball(0.09, Vector3(x, y, -1.95), 5)
	add_back(k)
	var net := MeshKit.new()  # Dust net on the left side
	for column in 4:
		for row in 5:
			net.use(Color("#3FA68A") if (row + column) % 2 else Color("#46B496"), MeshKit.FABRIC, 0.2 + row * 0.12)
			net.strip(Vector3(-4.6 + column * 0.55, 6.1 - row * 0.55, -2.05), Vector3(-4.6 + column * 0.55, 5.55 - row * 0.55, -2.05), Vector3(0.275, 0, 0), Vector3(0.275, 0, 0))
	add_cloth(net, 0.05)
	add_tower(Vector3(8.9, 2.6, -6.4), 6.4, 0.36, 0.4)
