class_name FeriaSet
extends SetKit
## Fair in a riverside square at blue hour: cut paper and bulbs overhead, a bandstand, stalls with striped roofs, and
## the hill of arena 0 behind the city. The square is a stone pier: at its sides and in front there is only the river.

const PAPER: Array[Color] = [Color("#F2447E"), Color("#2BC4A0"), Color("#FFC23A"), Color("#8E5BE8"), Color("#FF7A33"), Color("#38B6F0"), Color("#F6EFE2")]
const STONE := Color("#B98A78")
const WOOD := Color("#9A5E38")
const BULB := Color("#FFD08A")
const LEAF := Color("#1E9C6C")
const PINK := Color("#D8417E")
const GALLERY := -1.0  ## Street level behind the pier
const RIVER := -8.5

var _rng := RandomNumberGenerator.new()
var _bulbs := MeshKit.new()
var _lamp := 1.0  # Brightness of the bulbs in this weather

func _build() -> void:
	_rng.seed = 97
	_lamp = by_weather(1.0, 1.25, 1.15)
	_bulbs.use(BULB, MeshKit.PLASTIC)
	_far()
	_river()
	_street()
	_bandstand()
	_masts()
	_paper()
	_pinatas()
	_pier()
	_decks()
	add_glow(_bulbs, 2.6 * _lamp)
	_people()

func _far() -> void:
	var sierra := func(t: float) -> float: return 14.0 + 7.0 * sin(t * 9.0 + 0.6) + 4.0 * sin(t * 23.0) + hump(t, 0.80, 0.09,
		13.0) + hump(t, 0.06, 0.09, 12.0)
	add_ridge(-190.0, 420.0, 30.0, -8.0, sierra, "#2A2E72", "#3E3E88", 0.0, 5, 110)
	add_ridge(-125.0, 230.0, 34.0, -8.0, MonterreySet.silla, "#10123C", "#262458", 0.12, 3, 120)
	var open := func(x: float, z: float) -> float:  # Lower in front of the hill
		return lerpf(0.4, 1.0, clampf(absf(rad_to_deg(atan2(x, 11.0 - z)) + 11.0) / 13.0, 0.0, 1.0))
	add_city([[-46.0, 20, 2.5, 6.5, 2.6], [-60.0, 24, 4.0, 9.5, 2.8], [-78.0, 26, 5.0, 12.0, 3.6]], GALLERY, ["#3C3468", "#4A3A70", "#5A3E70", "#322E5E", "#6A4468"],
		by_weather(0.62, 0.68, 0.6), 93, open, Color("#FFB45E"), Color("#7FD8FF"), 0.95)

func _river() -> void:
	add_water(RIVER, tone(Color("#1D3566")), tone(Color("#7A4A80")), Color("#FFB070"), Vector2(160, 60), Vector2(0, 23.0), 0.8)
	# Boats with an arch of flowers, that go by very far below
	for i in 4:
		var k := MeshKit.new()
		var color := PAPER[i]
		k.use(color, MeshKit.WOOD).box(Vector3(4.2, 0.45, 1.4), at(Vector3(0, 0.2, 0)), 0.1, 1.08)
		k.use(PAPER[(i + 2) % 7], MeshKit.FABRIC).box(Vector3(3.2, 0.12, 1.7), at(Vector3(0, 1.95, 0)), 0.03)
		for x: float in [-1.5, 1.5]:
			for z: float in [-0.6, 0.6]:
				k.use(Color("#F6EFE2"), MeshKit.WOOD).cyl(0.05, 1.6, at(Vector3(x, 1.15, z)), 4)
		for f in 7:
			var a := PI * f / 6.0
			k.use(PAPER[(i + f) % 7], MeshKit.FOLIAGE).ball(0.24, Vector3(2.0, 0.5 + sin(a) * 1.5, cos(a) * 0.8), 5)
		var boat := add_far(k)
		boat.position = Vector3([-15.0, 16.5, -20.5, 21.5][i], RIVER, [5.0, 3.0, -1.0, 8.5][i])
		boat.rotation.y = [0.3, -0.25, 0.1, 0.4][i]
		_bulbs.ball(0.16, boat.position + Vector3(0, 1.6, 0), 6)
	for i in 14:  # Light of the lanterns on the water
		_bulbs.box(Vector3(0.9 - 0.05 * (i % 5), 0.02, 0.12), at(Vector3((-1.0 if i % 2 else 1.0) * (12.0 + (i * 37 % 11)), RIVER + 0.12, -4.0 + i * 1.0)), 0.0)

func _street() -> void:
	add_ground(GALLERY, tone(Color("#7C5468")), MeshKit.TILE, 0.25, Vector2(420, 190), -101.4)
	var k := MeshKit.new()
	k.use(STONE.darkened(0.3), MeshKit.ROCK).box(Vector3(120.0, 8.0, 0.6), at(Vector3(0, GALLERY - 4.0, -6.5)), 0.0)  # Wall of the river
	k.use(STONE, MeshKit.CONCRETE).box(Vector3(120.0, 0.22, 0.8), at(Vector3(0, GALLERY + 0.02, -6.5)), 0.0)
	for i in 10:  # Buttresses with plants and lanterns
		var x := -36.0 + i * 8.0
		k.use(STONE.darkened(0.15), MeshKit.BRICK).box(Vector3(1.4, 7.8, 0.5), at(Vector3(x, GALLERY - 4.0, -6.1)), 0.05)
		k.use(tone(Color("#2F7A5E")), MeshKit.FOLIAGE)
		for leaf in 5:
			k.ball(0.62 - leaf * 0.07, Vector3(x + 3.0 + leaf * 0.7, GALLERY - 0.3 - (leaf * 3 % 4) * 0.35, -6.1), 6, Vector3(1.2, 1.3, 0.5))
		_bulbs.ball(0.17, Vector3(x, GALLERY - 1.6, -5.7), 6)
	for step in 2:  # Steps for the public
		k.use(STONE.darkened(0.1 + step * 0.08), MeshKit.CONCRETE).box(Vector3(34.0, 0.45 * (step + 1), 1.0), at(Vector3(0, GALLERY + 0.225 * (step + 1), -8.3 - step)), 0.0)
	k.use(Color("#2A2440"), MeshKit.METAL).box(Vector3(60.0, 0.07, 0.08), at(Vector3(0, GALLERY + 0.95, -6.6)), 0.0)
	for i in 41:
		k.box(Vector3(0.05, 0.9, 0.05), at(Vector3(-30.0 + i * 1.5, GALLERY + 0.5, -6.6)), 0.0)
	# Stalls: a counter, goods, a striped roof and a warm back
	var backs := MeshKit.new().use(Color("#E08A48"), MeshKit.FABRIC)
	for i in 8:
		var x: float = [-21.5, -17.0, -12.5, -8.0, 9.4, 13.9, 18.4, 22.9][i]
		var o := Vector3(x, GALLERY, -12.6 - (i % 2) * 0.8)
		var color := PAPER[(i * 2) % 6]
		backs.box(Vector3(3.5, 2.3, 0.1), at(o + Vector3(0, 1.2, -1.1)), 0.0)
		k.use(WOOD, MeshKit.WOOD).box(Vector3(3.6, 0.95, 0.7), at(o + Vector3(0, 0.48, 0.8)), 0.03)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(0.12, 2.7, 0.12), at(o + Vector3(side * 1.75, 1.35, 1.1)), 0.0).box(Vector3(0.12, 2.7, 2.2), at(o + Vector3(side * 1.75, 1.35, 0)), 0.0)
		for s in 8:
			k.use(color if s % 2 else Color("#F6EFE2"), MeshKit.FABRIC)
			k.box(Vector3(0.48, 0.06, 2.6), at(o + Vector3(-1.68 + s * 0.48, 2.95, 0.35), Vector3(14, 0, 0)), 0.0)
			k.box(Vector3(0.48, 0.34, 0.05), at(o + Vector3(-1.68 + s * 0.48, 2.5, 1.62)), 0.0)
		for g in 7:
			k.use(PAPER[(g + i) % 6], MeshKit.PLASTIC).ball(0.17, o + Vector3(-1.35 + g * 0.45, 1.1, 0.8), 6)
		_bulbs.ball(0.13, o + Vector3(-0.8, 2.25, 0.6), 6).ball(0.13, o + Vector3(0.8, 2.25, 0.6), 6)
	# Trees with round tops
	for x: float in [-27.0, -20.0, 16.2, 27.0]:
		var o := Vector3(x, GALLERY, -17.0)
		k.use(Color("#5A3A34"), MeshKit.WOOD).cyl(0.24, 3.4, at(o + Vector3(0, 1.7, 0)), 6, 0.16)
		k.use(tone(Color("#2C6A58")), MeshKit.FOLIAGE).ball(2.0, o + Vector3(0, 4.4, 0), 8, Vector3(1.1, 0.9, 1)).ball(1.4, o + Vector3(1.1, 5.4, 0.4), 7)
	add_far(k)
	add_glow(backs, 0.55 * _lamp)

## Eight columns under a roof with two slopes, and the band playing
func _bandstand() -> void:
	var o := Vector3(3.0, GALLERY + 0.9, -13.0)
	var k := MeshKit.new()
	k.use(STONE.darkened(0.15), MeshKit.BRICK).cyl(3.8, 0.9, at(o - Vector3(0, 0.45, 0)), 8)
	k.use(STONE, MeshKit.CONCRETE).cyl(3.5, 0.4, at(o + Vector3(0, 0.2, 0)), 8).cyl(3.1, 0.9, at(o + Vector3(0, 0.75, 0)), 8)
	var iron := Color("#F3E8D8")
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var b := TAU * (i + 1.5) / 8.0
		var here := o + Vector3(cos(a) * 2.8, 0, sin(a) * 2.8)
		var next := o + Vector3(cos(b) * 2.8, 0, sin(b) * 2.8)
		k.use(iron, MeshKit.PAINT).cyl(0.09, 3.3, at(here + Vector3(0, 2.85, 0)), 6)
		k.tube([here + Vector3(0, 2.0, 0), next + Vector3(0, 2.0, 0)], [0.05], 4)
		for post in 3:
			k.tube([here.lerp(next, (post + 1) / 4.0) + Vector3(0, 1.2, 0), here.lerp(next, (post + 1) / 4.0) + Vector3(0, 2.0, 0)], [0.03], 3)
		k.tube([here + Vector3(0, 3.9, 0), here.lerp(next, 0.5) + Vector3(0, 4.35, 0), next + Vector3(0, 3.9, 0)], [0.05], 4)  # Arches
		for bulb in 3:
			_bulbs.ball(0.085, here.lerp(next, bulb / 3.0) * Vector3(1, 1, 1) + (here.lerp(next, bulb / 3.0) - o) * 0.17 + Vector3(0, 4.42, 0), 5)
	k.use(PINK, MeshKit.CORRUGATED).cyl(3.6, 0.9, at(o + Vector3(0, 4.95, 0)), 8, 1.9)
	k.use(PAPER[2], MeshKit.CORRUGATED).cyl(1.9, 1.2, at(o + Vector3(0, 6.0, 0)), 8, 0.25)
	k.use(iron, MeshKit.PAINT).cyl(3.65, 0.14, at(o + Vector3(0, 4.5, 0)), 8).cyl(0.06, 1.0, at(o + Vector3(0, 7.0, 0)), 5).ball(0.2, o + Vector3(0, 7.5, 0), 6)
	for i in 5:  # Musicians: wide hats and guitars
		var m := o + Vector3(-1.7 + i * 0.85, 1.2, 1.1 - absf(i - 2) * 0.35)
		k.use(Color("#2C2348"), MeshKit.FABRIC).box(Vector3(0.44, 1.35, 0.3), at(m + Vector3(0, 0.68, 0)), 0.0, 1.15)
		k.use(Color("#C98A62"), MeshKit.PLASTIC).ball(0.16, m + Vector3(0, 1.52, 0), 6)
		k.use(Color("#F3E8D8"), MeshKit.FABRIC).cyl(0.42, 0.06, at(m + Vector3(0, 1.62, 0)), 9).cyl(0.17, 0.26, at(m + Vector3(0, 1.76, 0)), 6, 0.1)
		k.use(Color("#C9722E"), MeshKit.WOOD).ball(0.24, m + Vector3(0.05, 0.85, 0.24), 7, Vector3(1.15, 0.9, 0.35)).box(Vector3(0.62, 0.07, 0.05), at(m + Vector3(-0.42, 1.0, 0.26), Vector3(0, 0, -18)), 0.0)
	add_far(k)
	add_glow(MeshKit.new().use(Color("#F09A50"), MeshKit.PLASTIC).cyl(2.7, 0.05, at(o + Vector3(0, 4.38, 0)), 8), 0.9 * _lamp)

## Two masts with a beam: they carry the ropes and the show lights
func _masts() -> void:
	var k := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var o := Vector3(side * 11.4, 0, -5.9)
		k.use(STONE.darkened(0.15), MeshKit.ROCK).box(Vector3(1.5, 8.6, 1.2), at(o + Vector3(0, -4.9, -0.2)), 0.06)
		k.use(WOOD, MeshKit.WOOD).cyl(0.2, 7.8, at(o + Vector3(0, 3.3, 0)), 8, 0.15)
		for band in 6:
			k.use(PAPER[(band + int(side > 0.0) * 3) % 6], MeshKit.PAINT).cyl(0.23, 0.42, at(o + Vector3(0, 0.4 + band * 1.1, 0)), 8)
	k.use(WOOD, MeshKit.WOOD).box(Vector3(23.4, 0.26, 0.26), at(Vector3(0, 6.75, -5.9)), 0.04)
	add_back(k)
	for lamp: Array in [[-8.0, 0, -0.9, "#38D6FF"], [-4.6, 1, 0.7, "#FF5FB6"], [4.6, 0, -0.7, "#38D6FF"], [8.0, 1, 0.9, "#FF5FB6"]]:
		add_show_light(Vector3(lamp[0], 6.4, -5.8), lamp[1], lamp[2], Color(Color(lamp[3]), 0.42), 1.5, -5.0, 8.4)

## One sheet of cut paper: a frame with a diamond in the middle and three points. What hangs lower moves more
func _sheet(k: MeshKit, o: Vector3, color: Color) -> void:
	var w := 0.62
	var h := 0.46
	var piece := func(y: float, x: float, long: float, wide: float) -> void:
		k.use(color, MeshKit.FABRIC, clampf(-y / h, 0.0, 1.2)).strip(o + Vector3(x, y, 0), o + Vector3(x, y - long, 0), Vector3(wide / 2.0, 0, 0), Vector3(wide / 2.0, 0, 0))
	piece.call(0.0, 0.0, h * 0.26, w)
	for side: float in [-1.0, 1.0]:
		piece.call(-h * 0.26, side * w * 0.37, h * 0.42, w * 0.26)
	piece.call(-h * 0.26, 0.0, h * 0.42, w * 0.13)
	piece.call(-h * 0.68, 0.0, h * 0.2, w)
	for tip in 3:
		var x := (tip - 1) * w / 3.0
		k.use(color, MeshKit.FABRIC, 1.0).strip(o + Vector3(x, -h * 0.88, 0), o + Vector3(x, -h * 1.12, 0), Vector3(w / 6.0, 0, 0), Vector3(0.01, 0, 0))

func _paper() -> void:
	var k := MeshKit.new()
	var ropes := MeshKit.new().use(Color("#2A2032"), MeshKit.FABRIC)
	for rope: Array in [[Vector3(-11.4, 6.6, -5.7), Vector3(11.4, 6.6, -5.7), 1.15, 24], [Vector3(-11.4, 5.6, -5.8), Vector3(3.0, 8.2, -13.0), 1.1, 15],
			[Vector3(11.4, 5.6, -5.8), Vector3(3.0, 8.2, -13.0), 0.9, 10], [Vector3(-24.0, 5.4, -12.0), Vector3(3.0, 8.2, -13.0), 1.6, 22],
			[Vector3(25.0, 5.4, -12.0), Vector3(3.0, 8.2, -13.0), 1.4, 18]]:
		ropes.cable(rope[0], rope[1], rope[2], 0.016, 14)
		for i in rope[3]:
			var t: float = (i + 0.5) / rope[3]
			var o: Vector3 = rope[0].lerp(rope[1], t) - Vector3(0, rope[2] * 4.0 * t * (1.0 - t), 0)
			_sheet(k, o, PAPER[(i + int(rope[3])) % PAPER.size()])
			if i % 2 == 0:
				_bulbs.ball(0.07, o + Vector3(0.45, -0.05, 0.05), 5)
	add_cloth(k, 0.14)
	add_far(ropes)

func _pinatas() -> void:
	for i in 3:
		var k := MeshKit.new()
		k.use(PAPER[i], MeshKit.FABRIC).ball(0.36, Vector3.ZERO, 8)
		for spike in 7:
			var turn := Basis(Vector3.BACK, TAU * spike / 7.0)
			k.use(PAPER[(i + spike) % 6], MeshKit.FABRIC).cyl(0.17, 0.62, Transform3D(turn, turn * Vector3(0, 0.6, 0)), 6, 0.02)
			k.use(Color("#F6EFE2"), MeshKit.FABRIC).ball(0.07, turn * Vector3(0, 0.95, 0), 5)
		k.use(Color("#2A2032"), MeshKit.FABRIC).cyl(0.012, 1.4, at(Vector3(0, 1.6, 0)), 3)
		var star := add_back(k)
		star.position = Vector3([-7.4, -2.2, 9.6][i], [4.75, 4.6, 5.0][i], -5.6)
		spin(star, Vector3.UP, [0.5, -0.4, 0.45][i])

func _pier() -> void:
	# Pattern of tiles, and the stone pier with arches down to the water
	var k := MeshKit.new()
	for z: float in [-4.65, 4.65]:
		k.use(LEAF.darkened(0.1), MeshKit.TILE).box(Vector3(19.4, 0.012, 0.32), at(Vector3(0, 0.006, z)), 0.0)
	for x: float in [-9.65, 9.65]:
		k.box(Vector3(0.32, 0.012, 9.0), at(Vector3(x, 0.006, 0)), 0.0)
	for i in 8:  # Star of eight points
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		k.use(PAPER[2] if i % 2 else Color("#F0DCC0"), MeshKit.TILE).strip(Vector3(0, 0.012, 0.6) + turn * Vector3(0, 0, 0.45), Vector3(0, 0.012, 0.6) + turn * Vector3(0, 0, 2.3 if i % 2 else 1.7), turn * Vector3(0.42, 0, 0), turn * Vector3(0.02, 0, 0))
	k.use(STONE, MeshKit.CONCRETE).box(Vector3(20.5, 0.34, 10.5), at(Vector3(0, -0.66, 0)), 0.05)
	k.use(STONE.darkened(0.12), MeshKit.BRICK).box(Vector3(19.4, 8.6, 8.8), at(Vector3(0, -5.0, 0)), 0.0)
	for i in 5:
		k.use(STONE, MeshKit.ROCK).box(Vector3(1.2, 8.6, 1.1), at(Vector3(-9.2 + i * 4.6, -5.0, 4.2)), 0.06)
	for i in 4:
		var x := -6.9 + i * 4.6
		k.use(Color("#2A1E34"), MeshKit.ROCK).box(Vector3(2.8, 4.8, 0.1), at(Vector3(x, -6.6, 4.42)), 0.0).cyl(1.4, 0.1, at(Vector3(x, -4.2, 4.42), Vector3(90, 0, 0)), 12)
		_bulbs.ball(0.16, Vector3(x, -3.6, 4.7), 6)
	for i in 21:  # Garland of paper along the front
		k.use(PAPER[i % 7], MeshKit.FABRIC).strip(Vector3(-9.5 + i * 0.95, -0.84, 5.28), Vector3(-9.5 + i * 0.95, -1.5, 5.28), Vector3(0.4, 0, 0), Vector3(0.03, 0, 0))
	add(k)

func _decks() -> void:
	var light := Color("#FFE6B4")
	for side: float in [-1.0, 1.0]:
		# Stalls: boards, crates with fruit and a striped skirt
		var c := Vector3(side * 6.0, 1.5, 0)
		var color := LEAF if side < 0.0 else PINK
		add_deck(c, Vector2(4.0, 3.0), WOOD, 0.0, light, 0.7, MeshKit.WOOD, func(k: MeshKit) -> void:
			for board in 4:
				k.use(WOOD.darkened(0.1 * (board % 2)), MeshKit.WOOD).box(Vector3(3.8, 0.31, 0.08), at(Vector3(c.x, 0.17 + board * 0.33, -1.43)), 0.0)
			for x: float in [-1.9, 0.0, 1.9]:
				k.box(Vector3(0.14, 1.36, 0.26), at(Vector3(c.x + x, 0.68, -1.35)), 0.0)
			for crate in 4:
				var o := Vector3(c.x - 1.42 + crate * 0.95, 0.0, -1.32)
				k.use(Color("#C98A52"), MeshKit.WOOD).box(Vector3(0.78, 0.42, 0.2), at(o + Vector3(0, 0.3, 0)), 0.0)
				for fruit in 4:
					k.use([Color("#FF8A2A"), Color("#D8362E"), Color("#8CC63F"), Color("#FFC23A")][crate], MeshKit.PLASTIC).ball(0.10, o + Vector3(-0.27 + fruit * 0.18, 0.55, 0), 5)
			for s in 10:
				k.use(color if s % 2 else Color("#F6EFE2"), MeshKit.FABRIC).box(Vector3(0.4, 0.22, 0.05), at(Vector3(c.x - 1.8 + s * 0.4, 1.25, 1.45)), 0.0))
	# Dance platform: carved posts and paper under the edge
	add_deck(Vector3(0, 2.2, 0), Vector2(5.0, 3.0), WOOD, 0.0, light, 0.7, MeshKit.WOOD, func(k: MeshKit) -> void:
		for x: float in [-2.35, 2.35]:
			k.use(WOOD, MeshKit.WOOD).tube([Vector3(x, 0, -1.36), Vector3(x, 0.4, -1.36), Vector3(x, 0.55, -1.36), Vector3(x, 1.5, -1.36), Vector3(x, 1.65, -1.36), Vector3(x, 2.05, -1.36)], [0.14, 0.14, 0.08, 0.08, 0.13, 0.13], 8)
			k.tube([Vector3(x, 1.35, -1.36), Vector3(x * 0.68, 2.0, -1.36)], [0.06], 5)
		k.box(Vector3(5.0, 0.14, 0.16), at(Vector3(0, 1.98, -1.36)), 0.0)
		k.use(Color("#F6EFE2"), MeshKit.WOOD).box(Vector3(4.9, 0.05, 0.05), at(Vector3(0, 2.0, 1.45)), 0.0)
		for s in 11:
			var x := -2.27 + s * 0.454
			k.use(PAPER[s % 6], MeshKit.FABRIC).strip(Vector3(x, 1.98, 1.45), Vector3(x, 1.76, 1.45), Vector3(0.2, 0, 0), Vector3(0.03, 0, 0)))
	# Stage of the band: two walls of speakers hold it
	add_deck(Vector3(7.0, 3.0, -2.0), Vector2(4.0, 3.0), Color("#2A2338"), 0.0, light, 0.7, MeshKit.PLASTIC, func(k: MeshKit) -> void:
		for x: float in [5.75, 8.25]:
			for box in 3:
				var o := Vector3(x, 0.47 + box * 0.93, -3.35)
				k.use(Color("#2A2338") if box % 2 else Color("#3A3050"), MeshKit.PLASTIC).box(Vector3(1.35, 0.9, 0.26), at(o), 0.02)
				for cone: float in [-0.32, 0.32]:
					k.use(Color("#C9B8D8"), MeshKit.METAL).cyl(0.29, 0.03, at(o + Vector3(cone, 0, 0.14), Vector3(90, 0, 0)), 10)
					k.use(Color("#17121F"), MeshKit.PLASTIC).cyl(0.23, 0.05, at(o + Vector3(cone, 0, 0.14), Vector3(90, 0, 0)), 10)
		k.use(WOOD, MeshKit.WOOD).box(Vector3(3.9, 0.12, 0.2), at(Vector3(7.0, 2.72, -3.35)), 0.0)
		for s in 8:
			k.use(Color("#F6EFE2") if s % 2 else PAPER[4], MeshKit.FABRIC).box(Vector3(0.5, 0.2, 0.05), at(Vector3(5.25 + s * 0.5, 2.7, -0.55)), 0.0))
	# Its arch of bulbs, open so it hides nobody
	var arch := MeshKit.new().use(PAPER[0], MeshKit.PAINT)
	var points := PackedVector3Array()
	for i in 15:
		var a := PI * i / 14.0
		points.append(Vector3(7.0 + cos(a) * 1.95, 3.2 + sin(a) * 2.3, -3.62))
		_bulbs.ball(0.08, points[i] + Vector3(0, 0, 0.1), 5)
	arch.tube(points, [0.09], 6)
	add_back(arch)

func _people() -> void:
	var spots: Array[Vector3] = []
	for row in 3:  # Behind the rail and on the steps
		for i in 34:
			spots.append(Vector3(-15.4 + i * 0.93 + row * 0.35 + _rng.randf_range(-0.2, 0.2), GALLERY + row * 0.45, -7.4 - row + _rng.randf_range(-0.15, 0.15)))
	for i in 50:  # Around the stalls and the bandstand
		spots.append(Vector3(_rng.randf_range(-25.0, 25.0), GALLERY, _rng.randf_range(-11.4, -10.4)))
	for i in 24:
		spots.append(Vector3(_rng.randf_range(-20.0, 20.0), GALLERY, _rng.randf_range(-26.0, -18.0)))
	add_audience(spots, [Color("#8E70B0"), Color("#B06C92"), Color("#6C68B0"), Color("#BC7C66"), Color("#5E949C"), Color("#A88058")], Color("#F0A060"), 98)
