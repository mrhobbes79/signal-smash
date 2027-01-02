class_name ExpoSet
extends SetKit
## Exhibition hall by day: a raised stage over the lower floor, aisles of booths that go far back under white trusses and
## skylights, and the public behind the rail. It is indoors, so the weather of the menu does not change it.

const WHITE := Color("#EEF2F6")
const COBALT := Color("#2B5FC0")
const CORAL := Color("#F0563F")
const TEAL := Color("#17A79A")
const SUN := Color("#F7B52C")
const NAVY := Color("#22304E")
const BOOTHS: Array[Color] = [CORAL, TEAL, SUN, COBALT, Color("#7A5BD0")]
const ICONS: Array[String] = ["signal", "bars", "wifi", "bolt", "gear"]
const GALLERY := -1.4  ## Height of the floor where the public stands
const LOWER := -9.0

var _rng := RandomNumberGenerator.new()

func _build() -> void:
	_rng.seed = 71
	_gallery()
	_aisles()
	_ceiling()
	_ring()
	_portal()
	_stage()
	_lower_floor()
	_decks()
	_people()

func _gallery() -> void:
	var k := MeshKit.new()
	k.use(Color("#93A3BA"), MeshKit.TILE).box(Vector3(72.0, 0.5, 56.0), at(Vector3(0, GALLERY - 0.25, -34.4)), 0.0)
	k.use(CORAL, MeshKit.FABRIC).box(Vector3(4.2, 0.03, 50.0), at(Vector3(0, GALLERY + 0.015, -37.0)), 0.0)  # Carpet of the main aisle
	for z: float in [-15.6, -24.6, -33.6]:
		k.use(Color("#8FA6C8"), MeshKit.FABRIC).box(Vector3(60.0, 0.03, 2.2), at(Vector3(0, GALLERY + 0.02, z)), 0.0)
	k.use(NAVY, MeshKit.PAINT).box(Vector3(72.0, 1.3, 0.3), at(Vector3(0, GALLERY - 0.7, -6.3)), 0.0)  # Edge towards the void
	for step in 2:  # Steps for the public
		k.use(Color("#8794A8"), MeshKit.FABRIC).box(Vector3(30.0, 0.4 * (step + 1), 1.0), at(Vector3(0, GALLERY + 0.2 * (step + 1), -8.3 - step)), 0.0)
	k.use(WHITE, MeshKit.METAL).box(Vector3(44.0, 0.08, 0.10), at(Vector3(0, GALLERY + 1.0, -6.4)), 0.0)  # Rail
	k.box(Vector3(44.0, 0.05, 0.06), at(Vector3(0, GALLERY + 0.55, -6.4)), 0.0)
	for i in 23:
		k.box(Vector3(0.07, 1.0, 0.07), at(Vector3(-22.0 + i * 2.0, GALLERY + 0.5, -6.4)), 0.0)
	# End of the hall: a wall of glass between white ribs
	k.use(Color("#7FA2C6"), MeshKit.PLASTIC).box(Vector3(72.0, 16.0, 0.3), at(Vector3(0, 5.5, -60.0)), 0.0)
	k.use(WHITE, MeshKit.PAINT)
	for i in 13:
		k.box(Vector3(0.5, 16.0, 0.5), at(Vector3(-36.0 + i * 6.0, 5.5, -59.6)), 0.0)
	for side: float in [-1.0, 1.0]:  # Side walls
		k.use(Color("#AFC0D4"), MeshKit.PAINT).box(Vector3(0.4, 22.0, 60.0), at(Vector3(side * 34.0, 1.0, -30.0)), 0.0)
		k.use(COBALT.darkened(0.1), MeshKit.PAINT).box(Vector3(0.1, 1.6, 60.0), at(Vector3(side * 33.7, 4.6, -30.0)), 0.0)
	add_far(k)
	add_glow(MeshKit.new().use(Color("#8FD0FF"), MeshKit.PLASTIC).box(Vector3(60.0, 0.07, 0.05), at(Vector3(0, GALLERY - 0.18, -6.12)), 0.0), 1.2)

## One booth: walls of its color, a lit sign over the counter and a screen. `way` is 1 when it opens to the right
func _booth(k: MeshKit, lit: MeshKit, o: Vector3, wide: float, color: Color, which: int) -> void:
	var tall := _rng.randf_range(2.6, 3.6)
	k.use(color, MeshKit.PAINT).box(Vector3(wide, tall, 0.16), at(o + Vector3(0, tall / 2.0, -1.4)), 0.0)
	k.use(WHITE, MeshKit.PLASTIC)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.14, tall, 2.8), at(o + Vector3(side * wide / 2.0, tall / 2.0, 0)), 0.0)
	k.box(Vector3(wide + 0.14, 0.62, 0.2), at(o + Vector3(0, tall - 0.2, 1.4)), 0.0)
	k.use(color.darkened(0.12), MeshKit.PLASTIC).box(Vector3(wide * 0.5, 0.95, 0.6), at(o + Vector3(-wide * 0.16, 0.48, 0.9)), 0.03)
	k.use(WHITE, MeshKit.PLASTIC).box(Vector3(wide * 0.54, 0.07, 0.7), at(o + Vector3(-wide * 0.16, 0.98, 0.9)), 0.0)
	k.use(color.darkened(0.15), MeshKit.PLASTIC)
	icon(k, ICONS[which % ICONS.size()], at(o + Vector3(0, tall - 0.2, 1.54)), 0.5)
	lit.use(Color("#CFE8FF").lerp(color, 0.25), MeshKit.PLASTIC).box(Vector3(wide * 0.52, 0.95, 0.05), at(o + Vector3(wide * 0.1, 1.75, -1.28)), 0.0)

func _aisles() -> void:
	var k := MeshKit.new()
	var lit := MeshKit.new()
	var which := 0
	for row in 4:
		var z := -13.0 - row * 9.0
		for side: float in [-1.0, 1.0]:
			for i in 5:
				_booth(k, lit, Vector3(side * (4.6 + i * 4.7), GALLERY, z), 3.9, BOOTHS[(which * 3 + row) % BOOTHS.size()], which + row)
				which += 1
	# Plants along the main aisle
	for i in 5:
		for side: float in [-1.0, 1.0]:
			var o := Vector3(side * 2.35, GALLERY, -14.8 - i * 9.0)
			k.use(WHITE, MeshKit.PLASTIC).box(Vector3(0.6, 0.7, 0.6), at(o + Vector3(0, 0.35, 0)), 0.03, 1.15)
			k.use(Color("#3F9A5A"), MeshKit.FOLIAGE).ball(0.55, o + Vector3(0, 1.15, 0), 7, Vector3(1, 1.25, 1))
	add_far(k)
	add_glow(lit, 0.55)
	# Signs that hang over the aisles, one color each
	var signs := MeshKit.new()
	for row in 3:
		for i in 6:
			var o := Vector3(-22.5 + i * 9.0, 6.3 + row * 0.5, -14.0 - row * 9.0)
			if absf(o.x) < 5.0:
				o.x *= 1.5
			var color := BOOTHS[(i + row * 2) % BOOTHS.size()]
			signs.use(color, MeshKit.FABRIC).box(Vector3(2.2, 2.6, 0.08), at(o), 0.0)
			signs.use(WHITE, MeshKit.FABRIC)
			icon(signs, ICONS[(i * 2 + row) % ICONS.size()], at(o + Vector3(0, 0.1, 0.07)), 1.4)
			signs.use(Color("#8A97A8"), MeshKit.METAL)
			for side: float in [-1.0, 1.0]:
				signs.tube([o + Vector3(side, 1.3, 0), o + Vector3(side, 12.5 - o.y, 0)], [0.02], 3)
	add_far(signs)

func _ceiling() -> void:
	# White trusses across and along, and the skylights between them
	var k := MeshKit.new().use(WHITE, MeshKit.PAINT)
	for i in 9:
		truss(k, Vector3(-34.0, 11.6, -7.0 - i * 6.0), Vector3(34.0, 11.6, -7.0 - i * 6.0), 1.0, 0.09)
	for x: float in [-22.0, -11.0, 0.0, 11.0, 22.0]:
		k.box(Vector3(0.3, 0.5, 54.0), at(Vector3(x, 12.3, -33.0)), 0.0)
	k.use(Color("#98ABC2"), MeshKit.CORRUGATED).box(Vector3(72.0, 0.2, 60.0), at(Vector3(0, 13.4, -31.0)), 0.0)
	k.box(Vector3(72.0, 9.0, 0.2), at(Vector3(0, 17.0, -4.0)), 0.0)
	add_far(k)
	var sky := MeshKit.new().use(Color("#F4FAFF"), MeshKit.PLASTIC)
	for i in 8:
		for x: float in [-27.5, -16.5, -5.5, 5.5, 16.5, 27.5]:
			sky.box(Vector3(6.6, 0.06, 3.0), at(Vector3(x, 13.2, -10.0 - i * 6.0)), 0.0)
	add_glow(sky, 0.9)

## The landmark: a ring of signs that turns over the main aisle
func _ring() -> void:
	var k := MeshKit.new()
	var lit := MeshKit.new()
	for i in 10:
		var a := TAU * i / 10.0
		var way := Basis(Vector3.UP, a)
		k.use(BOOTHS[i % BOOTHS.size()], MeshKit.PLASTIC).box(Vector3(2.45, 1.7, 0.14), Transform3D(way, way * Vector3(0, 0, 3.7)), 0.03)
		k.use(WHITE, MeshKit.PLASTIC)
		icon(k, ICONS[i % ICONS.size()], Transform3D(way, way * Vector3(0, 0, 3.8)), 1.1)
		for y: float in [-0.98, 0.98]:
			lit.use(Color("#FFF6DC"), MeshKit.PLASTIC).box(Vector3(2.5, 0.12, 0.2), Transform3D(way, way * Vector3(0, y, 3.7)), 0.0)
		if i % 2 == 0:
			k.use(Color("#8A97A8"), MeshKit.METAL).tube([way * Vector3(0, 0.9, 3.7), Vector3(0, 4.6, 0)], [0.03], 3)
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 6.9, -19.0)
	add_child(pivot)
	for piece: MeshInstance3D in [add_far(k), add_glow(lit, 1.1)]:
		piece.reparent(pivot, false)
	spin(pivot, Vector3.UP, 0.16)

## The truss gate behind the stage: it holds the middle platform and the show lights
func _portal() -> void:
	var k := MeshKit.new().use(Color("#D5DDE8"), MeshKit.METAL, 0.2)
	for side: float in [-1.0, 1.0]:
		truss(k, Vector3(side * 10.2, LOWER, -5.4), Vector3(side * 10.2, 6.6, -5.4), 0.5, 0.05)
		# Screens at both sides, with the bars of a signal that goes up
		k.use(NAVY, MeshKit.PLASTIC).box(Vector3(2.5, 3.9, 0.2), at(Vector3(side * 10.2, 3.4, -5.0)), 0.03)
		k.use(Color("#D5DDE8"), MeshKit.METAL, 0.2)
	truss(k, Vector3(-10.4, 6.5, -5.4), Vector3(10.4, 6.5, -5.4), 0.5, 0.05)
	add_back(k)
	for i in 5:
		var bars := MeshKit.new()
		for side: float in [-1.0, 1.0]:
			bars.use([TEAL, TEAL, SUN, SUN, CORAL][i], MeshKit.PLASTIC).box(Vector3(0.34, 0.5 + i * 0.6, 0.04), at(Vector3(side * 10.2 - 0.88 + i * 0.44, 1.75 + (0.5 + i * 0.6) / 2.0, -4.87)), 0.0)
		if i < 3:
			add_glow(bars, 0.9)
		else:
			add_glow(bars, 1.0, 2.4 + i * 0.7, i * 0.5)
	var body := Color("#2A3346")
	for lamp: Array in [[-7.6, 0, -1.0, "#38D6FF"], [-4.4, 1, 0.8, "#FF6FBE"], [4.4, 0, -0.8, "#38D6FF"], [7.6, 1, 1.0, "#FF6FBE"]]:
		add_show_light(Vector3(lamp[0], 6.1, -5.3), lamp[1], lamp[2], Color(Color(lamp[3]), 0.6), 1.5, -4.5, 7.4, body)

func _stage() -> void:
	# White lines on the carpet, and what holds the stage over the lower floor
	var k := MeshKit.new().use(WHITE, MeshKit.PAINT)
	for z: float in [-4.1, 4.1]:
		k.box(Vector3(17.2, 0.012, 0.09), at(Vector3(0, 0.006, z)), 0.0)
	for x: float in [-8.6, 8.6]:
		k.box(Vector3(0.09, 0.012, 8.2), at(Vector3(x, 0.006, 0)), 0.0)
	var ring := PackedVector3Array()
	for i in 25:
		ring.append(Vector3(cos(TAU * i / 24.0) * 2.3, 0.0, 0.6 + sin(TAU * i / 24.0) * 2.3))
	var inlay := MeshKit.new().use(WHITE, MeshKit.PAINT).tube(ring, [0.035], 4)
	icon(inlay, "signal", at(Vector3(0, 0, 0.6), Vector3(-90, 0, 0)), 2.6)
	var drawing := add(inlay)  # Pressed flat: nobody trips on it
	drawing.scale.y = 0.03
	drawing.position.y = 0.006
	k.use(Color("#D5DDE8"), MeshKit.METAL, 0.2)
	for x: float in [-8.2, -2.8, 2.8, 8.2]:
		truss(k, Vector3(x, LOWER, 3.4), Vector3(x, -0.5, 3.4), 0.5, 0.05)
	for z: float in [3.4, -3.4]:
		truss(k, Vector3(-8.2, -0.85, z), Vector3(8.2, -0.85, z), 0.5, 0.05)
	k.use(NAVY, MeshKit.PAINT).box(Vector3(17.6, 0.3, 8.6), at(Vector3(0, -0.62, 0)), 0.0)
	for i in 3:  # Banners that hang from the front
		var o := Vector3(-5.5 + i * 5.5, -2.35, 3.8)
		k.use([CORAL, SUN, TEAL][i], MeshKit.FABRIC).box(Vector3(3.6, 2.5, 0.08), at(o), 0.0)
		k.use(WHITE, MeshKit.FABRIC)
		icon(k, ["bars", "signal", "wifi"][i], at(o + Vector3(0, -0.25, 0.07)), 1.35)
	add(k)
	var strip := MeshKit.new().use(Color("#8FD0FF"), MeshKit.PLASTIC)
	strip.box(Vector3(18.0, 0.09, 0.05), at(Vector3(0, -0.16, 4.52)), 0.0)
	for side: float in [-1.0, 1.0]:
		strip.box(Vector3(0.05, 0.09, 9.0), at(Vector3(side * 9.02, -0.16, 0)), 0.0)
	add_glow(strip, 1.3)

func _lower_floor() -> void:
	# The other floor of the show, nine metres below: that is what the sides and the front open to
	var k := MeshKit.new()
	k.use(Color("#71829E"), MeshKit.TILE).box(Vector3(80.0, 0.4, 44.0), at(Vector3(0, LOWER - 0.2, 6.0)), 0.0)
	for x: float in [-19.0, 19.0]:
		k.use(COBALT.lightened(0.15), MeshKit.FABRIC).box(Vector3(3.4, 0.03, 44.0), at(Vector3(x, LOWER + 0.02, 6.0)), 0.0)
	k.use(CORAL.lightened(0.1), MeshKit.FABRIC).box(Vector3(70.0, 0.03, 2.6), at(Vector3(0, LOWER + 0.03, 8.4)), 0.0)
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var o := Vector3(side * (13.6 + (i % 2) * 10.2), LOWER, 4.0 - int(i / 2) * 4.6)
			var color := BOOTHS[(i + int(side > 0.0) * 2) % BOOTHS.size()]
			k.use(color, MeshKit.PAINT).box(Vector3(4.0, 2.4, 0.16), at(o + Vector3(0, 1.2, -1.4)), 0.0)
			k.use(WHITE, MeshKit.PLASTIC).box(Vector3(0.14, 2.4, 2.8), at(o + Vector3(-2.0, 1.2, 0)), 0.0).box(Vector3(0.14, 2.4, 2.8), at(o + Vector3(2.0, 1.2, 0)), 0.0)
			k.use(color.lightened(0.35), MeshKit.FABRIC).box(Vector3(3.8, 0.04, 2.7), at(o + Vector3(0, 0.04, 0)), 0.0)
			k.use(WHITE, MeshKit.PLASTIC).box(Vector3(1.8, 1.0, 0.7), at(o + Vector3(-0.6, 0.5, 0.7)), 0.03)
	add_far(k)

func _decks() -> void:
	# Two booths: their roof is the platform, their wall the support
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * 5.5, 1.5, 0)
		var color := CORAL if side < 0.0 else TEAL
		add_deck(c, Vector2(3.5, 3.0), color, 0.0, Color("#FFF6DC"), 0.6, MeshKit.PAINT, func(k: MeshKit) -> void:
			k.box(Vector3(3.3, 1.34, 0.10), at(Vector3(c.x, 0.67, -1.42)), 0.0)
			for x: float in [-1.68, 1.68]:
				k.use(WHITE, MeshKit.PLASTIC).box(Vector3(0.12, 1.36, 0.28), at(Vector3(c.x + x, 0.68, -1.34)), 0.0)
			k.box(Vector3(3.0, 0.06, 0.24), at(Vector3(c.x, 0.44, -1.26)), 0.0)  # Shelf with the devices on show
			for i in 5:
				k.use(NAVY if i % 2 else WHITE, MeshKit.PLASTIC).box(Vector3(0.36, 0.12, 0.18), at(Vector3(c.x - 1.2 + i * 0.6, 0.53, -1.26)), 0.02)
				k.box(Vector3(0.03, 0.2, 0.03), at(Vector3(c.x - 1.32 + i * 0.6, 0.66, -1.3)), 0.0)
			k.use(WHITE, MeshKit.PLASTIC)
			icon(k, "wifi" if side < 0.0 else "signal", at(Vector3(c.x + side * 0.95, 0.95, -1.35)), 0.6)
			k.use(color, MeshKit.PAINT).box(Vector3(3.5, 0.24, 0.08), at(Vector3(c.x, 1.25, 1.44)), 0.0)  # Sign under the front edge
			word(k, "DEMO", at(Vector3(c.x, 1.25, 1.49)), 0.17, WHITE))
	# The middle one hangs from the gate
	add_deck(Vector3(0, 3.0, 0), Vector2(5.0, 3.5), Color("#D5DDE8"), 0.0, Color("#FFF6DC"), 0.6, MeshKit.METAL, func(k: MeshKit) -> void:
		for z: float in [-1.55, 1.55]:
			truss(k, Vector3(-2.4, 2.66, z), Vector3(2.4, 2.66, z), 0.26, 0.03)
		for x: float in [-2.3, 2.3]:
			truss(k, Vector3(x, 2.66, -1.55), Vector3(x, 2.66, 1.55), 0.26, 0.03)
			k.tube([Vector3(x, 2.95, -1.86), Vector3(x * 1.12, 6.4, -5.4)], [0.035], 5)
			k.box(Vector3(0.24, 0.42, 0.24), at(Vector3(x * 1.1, 5.9, -4.95)), 0.03)
		k.use(NAVY, MeshKit.PLASTIC).box(Vector3(1.5, 0.36, 0.05), at(Vector3(0, 2.63, 1.72)), 0.0)
		word(k, "EXPO", at(Vector3(0, 2.63, 1.76)), 0.27, WHITE))

func _people() -> void:
	var spots: Array[Vector3] = []
	for row in 3:  # Behind the rail and on the steps
		for i in 34:
			spots.append(Vector3(-14.4 + i * 0.88 + row * 0.3 + _rng.randf_range(-0.2, 0.2), GALLERY + row * 0.4, -7.2 - row * 1.05 + _rng.randf_range(-0.15, 0.15)))
	for i in 46:  # Along the aisles
		var x := _rng.randf_range(-1.8, 1.8) if i % 2 else _rng.randf_range(-22.0, 22.0)
		var z: float = _rng.randf_range(-44.0, -12.0) if i % 2 else [-15.6, -24.6, -33.6][i % 3] + _rng.randf_range(-0.8, 0.8)
		spots.append(Vector3(x, GALLERY, z))
	for i in 40:  # On the lower floor
		spots.append(Vector3((-1.0 if i % 2 else 1.0) * _rng.randf_range(11.0, 27.0), LOWER, _rng.randf_range(5.8, 9.6) if i % 3 else _rng.randf_range(-6.0, 10.0)))
	add_audience(spots, [Color("#4E6288"), Color("#5F7396"), Color("#3C4C70"), Color("#8A5560"), Color("#3F7A80"), Color("#8C7A58")], Color("#7E9CC8"), 72)
