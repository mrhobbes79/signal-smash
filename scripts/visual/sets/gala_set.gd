class_name GalaSet
extends SetKit
## Ballroom at night: a brass sunburst over a grand staircase with the trophy at the top, opera boxes full of public,
## chandeliers, and the dinner tables far below. It is indoors, so the weather of the menu does not change it.

const BRASS := Color("#EDB540")
const PALE := Color("#FFE9AE")
const VELVET := Color("#4B1E78")
const PLUM := Color("#2A1248")
const WINE := Color("#A81F5E")
const CANDLE := Color("#FFD489")
const GALLERY := -1.4  ## Height of the floor at the foot of the stairs
const LOWER := -10.0
const TOP := Vector3(0, 2.8, -20.0)  ## Landing of the stairs

var _spots: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()

func _build() -> void:
	_rng.seed = 88
	_room()
	_curtains()
	_sunburst()
	_stairs()
	_trophy()
	_boxes()
	_chandeliers()
	_gate()
	_dance_floor()
	_dinner()
	_decks()
	_stands()
	add_audience(_spots, [Color("#7C62B4"), Color("#9070C4"), Color("#66509A"), Color("#A8588E"), Color("#A88458"), Color("#6A5AA0")], Color("#E0A858"), 89)

func _room() -> void:
	var k := MeshKit.new()
	k.use(Color("#38205E"), MeshKit.TILE).box(Vector3(50.0, 0.5, 19.0), at(Vector3(0, GALLERY - 0.25, -16.3)), 0.0)
	k.use(PLUM, MeshKit.PAINT).box(Vector3(50.0, 1.6, 0.3), at(Vector3(0, GALLERY - 0.8, -6.9)), 0.0)
	k.use(Color("#33185A"), MeshKit.FABRIC).box(Vector3(50.0, 24.0, 0.4), at(Vector3(0, 1.0, -25.6)), 0.0)
	k.use(Color("#1E0D36"), MeshKit.PAINT).box(Vector3(50.0, 0.3, 24.0), at(Vector3(0, 12.0, -14.5)), 0.0)
	k.box(Vector3(60.0, 14.0, 0.3), at(Vector3(0, 19.0, -3.0)), 0.0)
	for side: float in [-1.0, 1.0]:
		k.use(Color("#2C1450"), MeshKit.FABRIC).box(Vector3(0.4, 24.0, 26.0), at(Vector3(side * 24.0, 1.0, -15.0)), 0.0)
		k.box(Vector3(0.4, 10.6, 14.0), at(Vector3(side * 24.0, -5.6, 5.0)), 0.0)  # In front only below the floor
		for i in 5:
			k.use(BRASS.darkened(0.25), MeshKit.PLASTIC).box(Vector3(0.3, 22.0, 0.7), at(Vector3(side * 23.7, 1.0, -24.0 + i * 5.0)), 0.0)
	# Balustrade between the public and the void
	k.use(BRASS, MeshKit.PLASTIC).box(Vector3(46.0, 0.12, 0.18), at(Vector3(0, GALLERY + 1.0, -6.95)), 0.0)
	k.box(Vector3(46.0, 0.08, 0.16), at(Vector3(0, GALLERY + 0.08, -6.95)), 0.0)
	for i in 61:
		k.cyl(0.05, 0.9, at(Vector3(-21.0 + i * 0.7, GALLERY + 0.55, -6.95)), 5, 0.03)
	add_far(k)

## Four steps of public at each side, with the way to the trophy open
func _stands() -> void:
	var k := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		for row in 4:
			var y := GALLERY + 0.4 + row * 0.5
			var o := Vector3(side * 10.2, (y + GALLERY) / 2.0, -7.9 - row * 0.95)
			k.use(Color("#54307E") if row % 2 else Color("#472870"), MeshKit.FABRIC).box(Vector3(11.4, y - GALLERY, 0.95), at(o), 0.0)
			k.use(BRASS, MeshKit.PLASTIC).box(Vector3(11.4, 0.05, 0.05), at(o + Vector3(0, (y - GALLERY) / 2.0, 0.48)), 0.0)
			for i in 12:
				_spots.append(Vector3(side * (4.95 + i * 0.93 + (row % 2) * 0.4) + _rng.randf_range(-0.15, 0.15), y, -7.9 - row * 0.95))
	add_far(k)

## Folds of velvet at both sides of the stairs, tied with a cord
func _curtains() -> void:
	var k := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var x := side * (7.4 + i * 0.62)
			var y := 5.4 + 0.16 * (8 - i)
			k.use(VELVET.lightened(0.05) if i % 2 else VELVET.darkened(0.25), MeshKit.FABRIC)
			k.box(Vector3(0.52, 13.4 - y + 3.0, 0.52), at(Vector3(x, y + (13.4 - y) / 2.0 - 1.5, -24.6), Vector3(0, 45, 0)), 0.0)
			k.box(Vector3(0.46, y + 1.4, 0.46), at(Vector3(side * (10.6 + (i - 2.0) * 0.36), (y - 1.4) / 2.0 - 0.6, -24.6), Vector3(0, 45, 0)), 0.0)
		k.use(BRASS, MeshKit.PLASTIC).box(Vector3(3.6, 0.3, 0.9), at(Vector3(side * 11.4, 4.0, -24.4)), 0.05)
	add_far(k)

## The landmark: rays of brass that open like a fan over the trophy
func _sunburst() -> void:
	var k := MeshKit.new()
	var lit := MeshKit.new()
	var o := Vector3(0, 3.8, -25.2)
	k.use(Color("#2C1248"), MeshKit.PAINT).cyl(3.3, 0.1, at(o + Vector3(0, 0, -0.05), Vector3(90, 0, 0)), 24)  # Dark behind the trophy
	for i in 21:
		var a := lerpf(-0.12, PI + 0.12, i / 20.0)
		var long := 8.6 if i % 2 == 0 else 6.6
		var turn := Basis(Vector3.BACK, a - PI / 2.0)
		(k if i % 2 == 0 else lit).use(BRASS if i % 2 == 0 else Color("#C77A30"), MeshKit.METAL).box(Vector3(0.44, long - 3.3, 0.12), Transform3D(turn, o + turn * Vector3(0, 3.3 + (long - 3.3) / 2.0, 0)), 0.0, 1.9)
	for radius: float in [3.3, 6.9, 8.9]:
		var arc := PackedVector3Array()
		for i in 25:
			var a := lerpf(-0.12, PI + 0.12, i / 24.0)
			arc.append(o + Vector3(cos(a), sin(a), 0) * radius + Vector3(0, 0, 0.15))
		(lit if radius < 4.0 else k).use(PALE, MeshKit.PLASTIC).tube(arc, [0.10], 4)
	Surfaces.dress(add_far(k), Color.WHITE, 0, 0.0, 0.3, 0.28)
	add_glow(lit, 0.75)

func _stairs() -> void:
	var k := MeshKit.new()
	var steps := 13
	var bottom := -10.4
	for i in steps:
		var y := GALLERY + (TOP.y - GALLERY) * (i + 1) / steps
		var z := bottom - i * 0.62
		k.use(Color("#6B4E96") if i % 2 else Color("#5C4186"), MeshKit.TILE).box(Vector3(8.4 - i * 0.12, y - GALLERY, 0.64), at(Vector3(0, (y + GALLERY) / 2.0, z)), 0.0)
		k.use(BRASS, MeshKit.PLASTIC).box(Vector3(8.4 - i * 0.12, 0.05, 0.05), at(Vector3(0, y, z + 0.32)), 0.0)
		k.use(WINE if i % 2 else WINE.darkened(0.12), MeshKit.FABRIC).box(Vector3(3.2, 0.05, 0.66), at(Vector3(0, y + 0.03, z + 0.01)), 0.0).box(Vector3(3.2, 0.34, 0.03), at(Vector3(0, y - 0.15, z + 0.35)), 0.0)
		for side: float in [-1.0, 1.0]:
			k.use(BRASS, MeshKit.PLASTIC).cyl(0.05, 0.9, at(Vector3(side * (4.05 - i * 0.06), y + 0.45, z)), 5)
			if i % 2:  # Guests along the way
				_spots.append(Vector3(side * (2.35 + (i % 4) * 0.35), y, z))
	for side: float in [-1.0, 1.0]:
		k.use(PALE, MeshKit.PLASTIC).tube([Vector3(side * 4.05, GALLERY + 1.25, bottom), Vector3(side * 3.33, TOP.y + 0.95, bottom - 0.62 * (steps - 1))], [0.09], 6)
		for post: Vector3 in [Vector3(side * 4.4, GALLERY, bottom + 0.5), Vector3(side * 3.6, TOP.y, TOP.z + 1.4)]:
			k.use(BRASS, MeshKit.PLASTIC).cyl(0.24, 1.6, at(post + Vector3(0, 0.8, 0)), 8, 0.18).ball(0.3, post + Vector3(0, 1.8, 0), 8)
	k.use(Color("#5C4186"), MeshKit.TILE).box(Vector3(9.0, TOP.y - GALLERY, 5.0), at(Vector3(0, (TOP.y + GALLERY) / 2.0, TOP.z - 1.2)), 0.0)
	k.use(WINE, MeshKit.FABRIC).box(Vector3(3.2, 0.05, 2.6), at(Vector3(0, TOP.y + 0.03, TOP.z + 0.9)), 0.0)
	k.use(Color("#E9DCF2"), MeshKit.TILE).box(Vector3(2.0, 0.9, 2.0), at(TOP + Vector3(0, 0.45, -0.6)), 0.08).use(BRASS, MeshKit.PLASTIC).box(Vector3(2.2, 0.14, 2.2), at(TOP + Vector3(0, 0.92, -0.6)), 0.03)
	add_far(k)

func _trophy() -> void:
	var k := MeshKit.new().use(BRASS.lightened(0.12), MeshKit.PLASTIC)
	var heights := PackedVector3Array()
	var radii := PackedFloat32Array()
	for ring: Array in [[0.0, 0.62], [0.16, 0.62], [0.22, 0.34], [0.44, 0.16], [0.86, 0.13], [0.96, 0.30], [1.04, 0.14], [1.16, 0.34], [1.42, 0.66], [1.86, 0.86], [2.24, 0.92], [2.32, 1.0], [2.36, 0.94]]:
		heights.append(Vector3(0, ring[0], 0))
		radii.append(ring[1])
	k.tube(heights, radii, 12)
	for side: float in [-1.0, 1.0]:
		var ear := PackedVector3Array()
		for i in 8:
			var a := lerpf(-1.25, 1.75, i / 7.0)
			ear.append(Vector3(side * (0.78 + cos(a) * 0.62), 1.72 + sin(a) * 0.52, 0))
		k.tube(ear, [0.09], 6)
	k.use(PALE, MeshKit.PLASTIC)
	icon(k, "wifi", at(Vector3(0, 1.82, 0.93)), 0.7)
	icon(k, "wifi", at(Vector3(0, 1.82, -0.93), Vector3(0, 180, 0)), 0.7)
	var cup := add_far(k)
	Surfaces.dress(cup, Color.WHITE, 0, 0.2, 0.5, 0.7)
	cup.scale = Vector3.ONE * 1.35
	cup.position = TOP + Vector3(0, 0.98, -0.6)
	spin(cup, Vector3.UP, 0.5)

## Two floors of opera boxes at each side, turned towards the stage
func _boxes() -> void:
	var k := MeshKit.new()
	var lamps := MeshKit.new().use(CANDLE, MeshKit.PLASTIC)
	var walls := MeshKit.new().use(Color("#C46A3C"), MeshKit.FABRIC)  # Warm light behind the guests
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * 7.6, 0, -22.0)
		var to := Vector3(side * 21.5, 0, -9.0)
		var along := (to - from).normalized()
		var out := along.cross(Vector3.UP) * side  # Towards the stage
		var way := Basis(along * side, Vector3.UP, out * 1.0)
		var long := from.distance_to(to) / 4.0
		for tier in 2:
			var y := 1.5 + tier * 3.5
			for i in 4:
				var o := from + along * long * (i + 0.5) + Vector3(0, y, 0)
				k.use(Color("#3B1C66"), MeshKit.PAINT).box(Vector3(long, 0.3, 2.4), Transform3D(way, o - out * 1.2), 0.0)
				k.use(VELVET.lightened(0.10), MeshKit.FABRIC).box(Vector3(long - 0.3, 0.95, 0.16), Transform3D(way, o + Vector3(0, 0.5, 0)), 0.0)
				k.use(BRASS, MeshKit.PLASTIC).box(Vector3(long, 0.12, 0.26), Transform3D(way, o + Vector3(0, 1.02, 0)), 0.0).box(Vector3(long, 0.16, 0.24), Transform3D(way, o + Vector3(0, -0.12, 0.0)), 0.0)
				k.ball(0.26, o + out * 0.1 + Vector3(0, 0.48, 0), 6, Vector3(1, 1, 1))
				walls.box(Vector3(long, 3.4, 0.1), Transform3D(way, o - out * 2.3 + Vector3(0, 1.7, 0)), 0.0)
				k.use(WINE.darkened(0.15), MeshKit.FABRIC)  # Curtains of the box
				for edge: float in [-1.0, 1.0]:
					k.box(Vector3(0.45, 3.0, 0.3), Transform3D(way, o - out * 0.4 + along * edge * (long / 2.0 - 0.35) + Vector3(0, 1.6, 0)), 0.0)
				k.box(Vector3(long, 0.5, 0.2), Transform3D(way, o - out * 0.2 + Vector3(0, 2.95, 0)), 0.0)
				lamps.ball(0.13, o + out * 0.2 + along * (long / 2.0) + Vector3(0, 1.5, 0), 6)
				for guest in 3:
					_spots.append(o - out * _rng.randf_range(0.5, 1.0) + along * ((guest - 1) * 0.95 + _rng.randf_range(-0.15, 0.15)) + Vector3(0, 0.15, 0))
		for i in 5:
			k.use(BRASS.darkened(0.1), MeshKit.PLASTIC).cyl(0.2, 10.6, at(from + along * long * i + Vector3(0, 3.7, 0)), 8)
	add_far(k)
	add_glow(walls, 0.42)
	add_glow(lamps, 2.4)

## Rings of brass with candles and drops of glass. They turn very slowly
func _chandeliers() -> void:
	for lamp: Array in [[Vector3(-7.6, 6.0, -10.5), 0.85], [Vector3(7.6, 6.0, -10.5), 0.85], [Vector3(0, 9.6, -15.0), 1.35]]:
		var size: float = lamp[1]
		var k := MeshKit.new()
		var lit := MeshKit.new()
		for ring: Array in [[1.75, -0.5, 12], [1.15, 0.15, 8], [0.6, 0.75, 6]]:
			var hoop := PackedVector3Array()
			for i in 13:
				hoop.append(Vector3(cos(TAU * i / 12.0) * ring[0], ring[1], sin(TAU * i / 12.0) * ring[0]) * size)
			k.use(BRASS, MeshKit.PLASTIC).tube(hoop, [0.06 * size], 5)
			for i in ring[2]:
				var a: float = TAU * i / ring[2]
				var o := Vector3(cos(a) * ring[0], ring[1], sin(a) * ring[0]) * size
				lit.use(CANDLE, MeshKit.PLASTIC).ball(0.10 * size, o + Vector3(0, 0.26, 0) * size, 5, Vector3(0.8, 1.5, 0.8))
				lit.use(Color("#8C6FD0"), MeshKit.PLASTIC).cyl(0.075 * size, 0.42 * size, at(o - Vector3(0, 0.34, 0) * size), 4, 0.0)
				if i % 3 == 0:
					k.tube([o, Vector3(0, 2.0, 0) * size], [0.018], 3)
		k.cyl(0.05, 6.0, at(Vector3(0, 2.0 * size + 3.0, 0)), 5)
		var pivot := Node3D.new()
		pivot.position = lamp[0]
		add_child(pivot)
		for piece: MeshInstance3D in [add_far(k), add_glow(lit, 1.9)]:
			piece.reparent(pivot, false)
		Surfaces.dress(pivot.get_child(0), Color.WHITE, 0, 0.0, 0.3, 0.3)
		spin(pivot, Vector3.UP, 0.08)

## Brass gate behind the stage, that holds the show lights
func _gate() -> void:
	var k := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		k.use(BRASS.darkened(0.08), MeshKit.PLASTIC).cyl(0.5, 16.4, at(Vector3(side * 12.4, -1.8, -6.2)), 10, 0.44)
		for y: float in [-1.4, 0.2, 5.4]:
			k.use(PALE, MeshKit.PLASTIC).cyl(0.66, 0.22, at(Vector3(side * 12.4, y, -6.2)), 10)
		k.use(VELVET, MeshKit.FABRIC).box(Vector3(1.7, 3.6, 0.1), at(Vector3(side * 12.4, 2.9, -5.6)), 0.0)
		k.use(BRASS, MeshKit.PLASTIC)
		icon(k, "signal", at(Vector3(side * 12.4, 3.1, -5.52)), 1.2)
	k.use(BRASS.darkened(0.08), MeshKit.PLASTIC).box(Vector3(26.0, 0.42, 0.5), at(Vector3(0, 6.6, -6.2)), 0.05)
	for i in 13:  # Scallops of velvet along the beam
		k.use(VELVET if i % 2 else VELVET.lightened(0.1), MeshKit.FABRIC).ball(1.0, Vector3(-12.0 + i * 2.0, 6.45, -6.1), 8, Vector3(1.0, 0.62, 0.16), -1.0, 0.0)
	add_back(k)
	for lamp: Array in [[-8.8, 0, -0.9, "#38D6FF"], [-5.2, 1, 0.7, "#FF5FB6"], [5.2, 0, -0.7, "#38D6FF"], [8.8, 1, 0.9, "#FF5FB6"]]:
		add_show_light(Vector3(lamp[0], 6.1, -6.0), lamp[1], lamp[2], Color(Color(lamp[3]), 0.42), 1.5, -5.5, 9.4, BRASS)

func _dance_floor() -> void:
	# Inlays of brass: a border and the sun of the hall
	var k := MeshKit.new().use(BRASS, MeshKit.PLASTIC)
	for inset: float in [0.35, 0.65]:
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(22.0 - inset * 2.0, 0.012, 0.07), at(Vector3(0, 0.006, side * (5.5 - inset))), 0.0)
			k.box(Vector3(0.07, 0.012, 11.0 - inset * 2.0), at(Vector3(side * (11.0 - inset), 0.006, 0)), 0.0)
	for i in 16:
		var turn := Basis(Vector3.UP, TAU * i / 16.0)
		var long := 1.9 if i % 2 == 0 else 1.2
		k.use(BRASS if i % 2 == 0 else Color("#8C5CC8"), MeshKit.METAL).box(Vector3(0.26, 0.012, long), Transform3D(turn, Vector3(0, 0.006, 0.6) + turn * Vector3(0, 0, 0.7 + long / 2.0)), 0.0)
	var ring := PackedVector3Array()
	for i in 25:
		ring.append(Vector3(cos(TAU * i / 24.0) * 2.8, -0.016, 0.6 + sin(TAU * i / 24.0) * 2.8))
	k.use(BRASS, MeshKit.PLASTIC).tube(ring, [0.04], 4)
	for side: float in [-1.0, 1.0]:  # Warm light of the chandeliers
		var pool := MeshInstance3D.new()
		pool.mesh = PlaneMesh.new()
		pool.mesh.size = Vector2.ONE
		pool.material_override = _show
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.set_instance_shader_parameter("color", Color(Color("#FF8A3A"), 0.13))
		pool.set_instance_shader_parameter("spot", 1.0)
		pool.transform = Transform3D(Basis.from_scale(Vector3(10.0, 1.0, 10.0)), Vector3(side * 5.0, 0.02, 0.2))
		add_child(pool)
	# What holds the floor: a block with pilasters and velvet
	k.use(Color("#3A1C64"), MeshKit.PAINT).box(Vector3(20.6, 9.4, 9.6), at(Vector3(0, -5.2, 0)), 0.0)
	k.use(BRASS, MeshKit.PLASTIC).box(Vector3(21.6, 0.26, 10.6), at(Vector3(0, -0.66, 0)), 0.04)
	for i in 6:
		k.use(BRASS.darkened(0.12), MeshKit.PLASTIC).box(Vector3(0.6, 9.0, 0.4), at(Vector3(-10.0 + i * 4.0, -5.2, 4.9)), 0.05)
	for i in 5:
		var o := Vector3(-8.0 + i * 4.0, -0.8, 4.95)
		k.use(WINE.darkened(0.1) if i % 2 else VELVET.lightened(0.12), MeshKit.FABRIC).ball(1.6, o, 10, Vector3(1.0, 0.72, 0.14), -1.0, 0.0)
		k.use(PALE, MeshKit.PLASTIC).ball(0.16, o + Vector3(0, -1.25, 0.1), 6)
		k.use(BRASS, MeshKit.PLASTIC)
		icon(k, ["bars", "wifi", "signal", "wifi", "bars"][i], at(o + Vector3(0, -2.7, -0.08)), 1.3)
	add(k)
	var strip := MeshKit.new().use(CANDLE, MeshKit.PLASTIC)
	for i in 37:  # Bulbs along the edge
		strip.ball(0.075, Vector3(-10.8 + i * 0.6, -0.27, 5.53), 5)
	add_glow(strip, 2.6)

## The dinner, ten metres below: round tables with a lamp each
func _dinner() -> void:
	var k := MeshKit.new().use(Color("#3A1F5E"), MeshKit.FABRIC).box(Vector3(60.0, 0.4, 44.0), at(Vector3(0, LOWER - 0.2, 4.0)), 0.0)
	var lamps := MeshKit.new()
	for i in 22:
		var side := -1.0 if i % 2 else 1.0
		var o := Vector3(side * (13.6 + (int(i / 2) % 3) * 4.0), LOWER, 11.0 - int(i / 6) * 5.0 + (int(i / 2) % 3) * 1.4)
		k.use(Color("#CDBFE0"), MeshKit.FABRIC).cyl(1.25, 0.95, at(o + Vector3(0, 0.48, 0)), 10, 1.08)
		k.use(BRASS, MeshKit.PLASTIC).cyl(0.34, 0.06, at(o + Vector3(0, 1.0, 0)), 8)
		lamps.use(CANDLE, MeshKit.PLASTIC).cyl(0.26, 0.42, at(o + Vector3(0, 1.4, 0)), 6, 0.14)
		lamps.use(Color("#A8641E"), MeshKit.PLASTIC).cyl(0.62, 0.02, at(o + Vector3(0, 0.98, 0)), 10)
		for guest in 3:
			var a := TAU * guest / 3.0 + i
			_spots.append(o + Vector3(cos(a) * 1.7, -0.3, sin(a) * 1.7))
	add_far(k)
	add_glow(lamps, 1.8)

func _decks() -> void:
	var gold := Color("#FFE3A0")
	for side: float in [-1.0, 1.0]:
		# Opera boxes: balusters under the platform and velvet at the front
		var c := Vector3(side * 7.0, 1.5, 0)
		add_deck(c, Vector2(4.0, 3.0), BRASS, 0.0, gold, 0.6, MeshKit.PLASTIC, func(k: MeshKit) -> void:
			k.box(Vector3(3.9, 0.12, 0.22), at(Vector3(c.x, 0.08, -1.36)), 0.0).box(Vector3(3.9, 0.12, 0.22), at(Vector3(c.x, 1.22, -1.36)), 0.0)
			for i in 9:
				k.tube([Vector3(c.x - 1.8 + i * 0.45, 0.1, -1.36), Vector3(c.x - 1.8 + i * 0.45, 0.42, -1.36), Vector3(c.x - 1.8 + i * 0.45, 0.85, -1.36), Vector3(c.x - 1.8 + i * 0.45, 1.2, -1.36)], [0.05, 0.12, 0.05, 0.08], 6)
			_valance(k, c, 4.0, 5))
		# Bars: bottles in front of a lit mirror
		var b := Vector3(side * 3.0, 1.5, 0)
		add_deck(b, Vector2(3.0, 3.0), Color("#5C2C92"), 0.0, gold, 0.6, MeshKit.PAINT, func(k: MeshKit) -> void:
			k.box(Vector3(2.9, 1.34, 0.08), at(Vector3(b.x, 0.67, -1.44)), 0.0)
			k.use(BRASS, MeshKit.PLASTIC)
			for x: float in [-1.4, 0.0, 1.4]:
				k.box(Vector3(0.12, 1.36, 0.26), at(Vector3(b.x + x, 0.68, -1.35)), 0.0)
			k.box(Vector3(2.8, 0.06, 0.24), at(Vector3(b.x, 0.46, -1.32)), 0.0)
			for i in 8:
				var x := b.x - 1.22 + i * 0.35
				k.use([Color("#3FA66A"), WINE, PALE, Color("#5B8CE0")][i % 4], MeshKit.PLASTIC).tube([Vector3(x, 0.49, -1.3), Vector3(x, 0.78, -1.3), Vector3(x, 0.86, -1.3), Vector3(x, 1.02, -1.3)], [0.075, 0.075, 0.03, 0.03], 6)
			_valance(k, b, 3.0, 4))
	# Balcony of honor on four brass columns
	add_deck(Vector3(0, 3.5, 0), Vector2(7.0, 4.0), BRASS, 0.0, gold, 0.6, MeshKit.PLASTIC, func(k: MeshKit) -> void:
		for x: float in [-3.25, -2.7, 2.7, 3.25]:
			k.tube([Vector3(x, 0.0, -1.84), Vector3(x, 0.22, -1.84), Vector3(x, 0.3, -1.84), Vector3(x, 2.9, -1.84), Vector3(x, 3.0, -1.84), Vector3(x, 3.24, -1.84)], [0.19, 0.19, 0.12, 0.10, 0.18, 0.18], 8)
		k.box(Vector3(6.9, 0.16, 0.24), at(Vector3(0, 3.16, -1.84)), 0.0)
		_valance(k, Vector3(0, 3.42, 0.5), 7.0, 7))

## Scallops of velvet with a brass cord under the front edge of a platform
static func _valance(k: MeshKit, center: Vector3, wide: float, count: int) -> void:
	for i in count:
		var o := center + Vector3((i + 0.5) * wide / count - wide / 2.0, -0.14, 1.42)
		k.use(WINE if i % 2 else VELVET.lightened(0.12), MeshKit.FABRIC).ball(wide / count / 2.0, o, 8, Vector3(1.0, 0.26 / (wide / count / 2.0), 0.08), -1.0, 0.0)
	k.use(PALE, MeshKit.PLASTIC).box(Vector3(wide, 0.05, 0.05), at(center + Vector3(0, -0.15, 1.46)), 0.0)
