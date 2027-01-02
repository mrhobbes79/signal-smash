class_name DallasSet
extends SetKit
## Machine hall at night: aisles of racks full of lights, cable trays overhead and, behind the glass, the prairie with a
## storm far away. It is indoors, so the weather of the menu does not change it.

const CYAN := Color("#35E8FF")
const GREEN := Color("#4DFF9A")
const AMBER := Color("#FFB03A")
const STEEL := Color("#4A5C78")
const RACK := Color("#1C2638")

var _bolt: MeshInstance3D
var _flash: MeshInstance3D
var _next_bolt := 4.0
var _bolt_left := 0.0
var _rng := RandomNumberGenerator.new()

func _build() -> void:
	_rng.seed = 19
	_prairie()
	_window()
	_racks()
	_ceiling()
	_walls()
	_floor()
	_underfloor()
	_cabinets()

func _prairie() -> void:
	# Everything outside is dark, with the city on the horizon
	add_ground(-3.0, Color("#16243A"), MeshKit.FOLIAGE, 0.05, Vector2(420, 170), -106.0)
	var city := func(x: float, _z: float) -> float: return clampf(1.35 - absf(x - 14.0) / 46.0, 0.0, 1.0)
	add_city([[-96.0, 26, 4.0, 17.0, 2.6], [-116.0, 26, 5.0, 22.0, 3.2]], -3.0, ["#22345A", "#1C2A4C", "#2C3E68"], 0.55, 47, city, Color("#FFC67A"), Color("#7FE8FF"), 1.2)
	var low := func(t: float) -> float: return 1.2 + 0.8 * sin(t * 13.0) + hump(t, 0.2, 0.1, 2.0)
	add_ridge(-150.0, 380.0, 10.0, -3.0, low, "#14203A", "#22345A", 0.05, 33, 60)
	var k := MeshKit.new()  # Wind turbines
	for i in 5:
		var o := Vector3(-46.0 + i * 8.6, -3.0, -72.0 - (i % 2) * 14.0)
		k.use(Color("#A9BAD4"), MeshKit.PAINT).cyl(0.30, 13.0, at(o + Vector3(0, 6.5, 0)), 6, 0.16)
		var fan := MeshKit.new().use(Color("#C4D2E6"), MeshKit.PAINT)
		for blade in 3:
			var turn := Basis(Vector3.BACK, TAU * blade / 3.0 + i)
			fan.box(Vector3(0.42, 5.0, 0.08), Transform3D(turn, turn * Vector3(0, 2.5, 0)), 0.0, 0.2)
		var node := add_far(fan)
		node.position = o + Vector3(0, 13.0, 0.4)
		spin(node, Vector3.BACK, 0.5 + i * 0.06)
	add_far(k)
	add_glow(MeshKit.new().use(Color("#FF3A2E"), MeshKit.PLASTIC).ball(0.22, Vector3(-46.0, 10.6, -72.0), 6).ball(0.22, Vector3(-28.8, 10.6, -72.0), 6).ball(0.22, Vector3(-11.6, 10.6, -72.0), 6), 5.0, 2.2)
	# Clouds of the storm: lit from inside when there is lightning
	var bank := MeshKit.new()
	for i in 26:
		bank.use(Color("#2A3A62").lerp(Color("#1A2646"), _rng.randf()), MeshKit.PLASTIC)
		bank.ball(_rng.randf_range(5.0, 10.0), Vector3(-90.0 + i * 7.0, 25.0 + _rng.randf_range(-3.0, 6.0), -142.0), 7, Vector3(1.6, 0.6, 1))
	_flash = add_glow(bank, 0.12)
	var bolt := MeshKit.new().use(Color("#E6F0FF"), MeshKit.PLASTIC)
	var path := PackedVector3Array([Vector3(0, 24, 0), Vector3(-1.6, 18, 0), Vector3(0.7, 14, 0), Vector3(-1.2, 8, 0), Vector3(0.4, 4, 0), Vector3(-0.8, -3, 0)])
	bolt.tube(path, [0.30, 0.26, 0.24, 0.2, 0.16, 0.08], 4).tube([path[2], Vector3(4.2, 9.5, 0), Vector3(5.6, 5.0, 0)], [0.16, 0.10, 0.04], 4).tube([path[3], Vector3(-4.6, 4.4, 0)], [0.13, 0.04], 4)
	_bolt = add_glow(bolt, 4.0)
	_bolt.position.z = -138.0
	_bolt.visible = false

func _window() -> void:
	# A wall of glass at the end of the hall, between steel columns
	var k := MeshKit.new().use(STEEL, MeshKit.METAL)
	for i in 9:
		k.box(Vector3(0.28, 9.0, 0.4), at(Vector3(-16.0 + i * 4.0, 3.4, -15.6)), 0.04)
	for y: float in [0.1, 3.5, 6.6]:
		k.box(Vector3(33.0, 0.2, 0.34), at(Vector3(0, y, -15.6)), 0.03)
	k.use(Color("#26344C"), MeshKit.PAINT).box(Vector3(33.0, 1.6, 0.5), at(Vector3(0, -0.8, -15.5)), 0.03)
	add_back(k)
	# Desks of the operators in front of the glass
	var desks := MeshKit.new()
	var screens := MeshKit.new()
	for i in 4:
		var o := Vector3(-3.3 + i * 2.2, 0, -12.6)
		desks.use(Color("#33425C"), MeshKit.PLASTIC).box(Vector3(1.9, 0.08, 0.9), at(o + Vector3(0, 0.75, 0)), 0.02).box(Vector3(0.08, 0.75, 0.8), at(o + Vector3(-0.85, 0.37, 0)), 0.0).box(Vector3(0.08, 0.75, 0.8), at(o + Vector3(0.85, 0.37, 0)), 0.0)
		desks.use(Color("#141C2A"), MeshKit.PLASTIC)
		for m: float in [-0.45, 0.45]:
			desks.box(Vector3(0.84, 0.52, 0.05), at(o + Vector3(m, 1.17, -0.1)), 0.02)
			screens.use([CYAN, GREEN, Color("#7FA8FF"), AMBER][(i + int(m > 0.0)) % 4].darkened(0.45), MeshKit.PLASTIC).box(Vector3(0.76, 0.44, 0.02), at(o + Vector3(m, 1.17, -0.065)), 0.0)
			screens.use(CYAN, MeshKit.PLASTIC)
			for bar in 5:
				var h := _rng.randf_range(0.06, 0.32)
				screens.box(Vector3(0.07, h, 0.01), at(o + Vector3(m - 0.26 + bar * 0.13, 0.99 + h / 2.0, -0.05)), 0.0)
		desks.use(Color("#C2453A") if i % 2 else Color("#3F78C4"), MeshKit.FABRIC).box(Vector3(0.52, 0.62, 0.12), at(o + Vector3(0, 0.95, 0.85)), 0.05).box(Vector3(0.52, 0.1, 0.5), at(o + Vector3(0, 0.52, 0.62)), 0.04)
	add_back(desks)
	add_glow(screens, 1.3)

func _racks() -> void:
	# Two blocks of three rows each, with an aisle in the middle that leads the eye to the window
	var k := MeshKit.new()
	var leds: Array[MeshKit] = [MeshKit.new(), MeshKit.new(), MeshKit.new()]
	var strips := MeshKit.new().use(CYAN, MeshKit.PLASTIC)
	for row in 3:
		var z := -3.1 - row * 3.4
		for side: float in [-1.0, 1.0]:
			for i in 7:
				var x: float = side * (2.75 + i * 1.04)
				k.use(RACK if (i + row) % 3 else Color("#24324A"), MeshKit.METAL).box(Vector3(0.98, 2.75, 1.1), at(Vector3(x, 1.38, z)), 0.03)
				k.use(Color("#0E1522"), MeshKit.PLASTIC).box(Vector3(0.84, 2.5, 0.04), at(Vector3(x, 1.38, z + 0.56)), 0.0)
				for unit in 9:
					var y := 0.32 + unit * 0.265
					k.use(Color("#3C4C68") if (unit + i) % 3 else Color("#54688A"), MeshKit.METAL).box(Vector3(0.78, 0.19, 0.05), at(Vector3(x, y, z + 0.585)), 0.0)
					if row > 1:
						continue
					for led in 4:
						var color: Color = [CYAN, GREEN, CYAN, AMBER][_rng.randi() % 4]
						leds[_rng.randi() % 3].use(color, MeshKit.PLASTIC).box(Vector3(0.055, 0.045, 0.02), at(Vector3(x - 0.30 + led * 0.09, y + 0.02, z + 0.62)), 0.0)
			strips.box(Vector3(7.3, 0.05, 0.05), at(Vector3(side * 5.87, 2.82, z + 0.55)), 0.0)
			strips.box(Vector3(7.3, 0.03, 0.05), at(Vector3(side * 5.87, 0.03, z + 0.72)), 0.0)
	# Glass doors that close the cold aisle
	k.use(Color("#7FB4D6"), MeshKit.METAL)
	for x: float in [-2.15, 2.15]:
		k.box(Vector3(0.1, 3.0, 0.1), at(Vector3(x, 1.5, -2.7)), 0.0).box(Vector3(0.1, 3.0, 0.1), at(Vector3(x, 1.5, -9.8)), 0.0)
		k.box(Vector3(0.06, 0.08, 7.2), at(Vector3(x, 2.95, -6.2)), 0.0)
	k.box(Vector3(4.4, 0.24, 0.12), at(Vector3(0, 3.1, -2.7)), 0.02)
	add_back(k)
	for i in 3:
		add_glow(leds[i], 2.6, [1.1, 1.7, 0.0][i], i * 0.4)
	add_glow(strips, 2.2)

func _ceiling() -> void:
	var k := MeshKit.new()
	k.use(Color("#141C2C"), MeshKit.METAL).box(Vector3(33.0, 0.2, 14.0), at(Vector3(0, 7.3, -9.0)), 0.0).box(Vector3(44.0, 12.0, 0.2), at(Vector3(0, 13.2, -2.1)), 0.0)
	for i in 8:  # Beams
		k.use(Color("#2A3852"), MeshKit.METAL).box(Vector3(33.0, 0.34, 0.24), at(Vector3(0, 7.0, -2.6 - i * 1.75)), 0.03)
	# Ladder trays with bundles of cable
	for tray: Array in [[-2.5, 4.7], [-5.9, 5.1], [-9.3, 5.5]]:
		k.use(Color("#8494AC"), MeshKit.METAL)
		for edge: float in [-0.3, 0.3]:
			k.box(Vector3(24.0, 0.12, 0.04), at(Vector3(0, tray[1], tray[0] + edge)), 0.0)
		for rung in 30:
			k.box(Vector3(0.05, 0.04, 0.6), at(Vector3(-11.6 + rung * 0.8, tray[1] - 0.04, tray[0])), 0.0)
		for hanger in 6:
			k.cyl(0.02, 7.0 - tray[1], at(Vector3(-10.0 + hanger * 4.0, (7.0 + tray[1]) / 2.0, tray[0])), 4)
		for cable in 6:
			k.use([Color("#2F86FF"), Color("#FF8A2E"), Color("#3FD07A"), Color("#FFD23F"), Color("#2F86FF"), Color("#E8506A")][cable], MeshKit.PLASTIC)
			k.tube([Vector3(-12.0, tray[1] + 0.06, tray[0] - 0.23 + cable * 0.09), Vector3(0, tray[1] + 0.05, tray[0] - 0.21 + cable * 0.085), Vector3(12.0, tray[1] + 0.06, tray[0] - 0.23 + cable * 0.09)], [0.04], 5)
	for drop: float in [-8.0, -5.9, -3.8, 3.8, 5.9, 8.0]:  # What goes down to the racks
		for cable in 4:
			k.use([Color("#2F86FF"), Color("#FF8A2E"), Color("#3FD07A"), Color("#FFD23F")][cable], MeshKit.PLASTIC)
			k.tube([Vector3(drop + cable * 0.08, 4.72, -2.5), Vector3(drop + cable * 0.08, 4.3, -2.75), Vector3(drop + cable * 0.06, 3.2, -2.95), Vector3(drop + cable * 0.06, 2.75, -3.0)], [0.03], 4)
	k.use(Color("#D8433A"), MeshKit.PAINT)  # Fire pipes
	for z: float in [-4.2, -7.6]:
		k.tube([Vector3(-13.0, 6.2, z), Vector3(13.0, 6.2, z)], [0.07], 6)
		for i in 7:
			k.cyl(0.05, 0.22, at(Vector3(-9.0 + i * 3.0, 6.05, z)), 5)
	add_back(k)
	var lamps := MeshKit.new().use(Color("#DCF2FF"), MeshKit.PLASTIC)
	for i in 5:
		lamps.box(Vector3(2.4, 0.06, 0.16), at(Vector3(-9.6 + i * 4.8, 6.72, -3.5)), 0.0).box(Vector3(2.4, 0.06, 0.16), at(Vector3(-9.6 + i * 4.8, 6.72, -8.6)), 0.0)
	add_glow(lamps, 2.2)

func _walls() -> void:
	# Cooling units at both sides, so the hall has an end
	var k := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		k.use(Color("#26344C"), MeshKit.PAINT).box(Vector3(0.5, 12.0, 15.0), at(Vector3(side * 16.4, 2.0, -9.4)), 0.0)
		for i in 4:
			var o := Vector3(side * 13.2, 0, -3.5 - i * 3.3)
			k.use(Color("#8FA2BC"), MeshKit.METAL).box(Vector3(3.0, 3.6, 2.6), at(o + Vector3(0, 1.3, 0)), 0.06)
			k.use(Color("#5A6C88"), MeshKit.METAL)
			for slat in 6:
				k.box(Vector3(2.5, 0.07, 0.06), at(o + Vector3(0, 0.05 + slat * 0.16, 1.32), Vector3(24, 0, 0)), 0.0)
			k.use(Color("#141C2A"), MeshKit.PLASTIC).cyl(0.88, 0.1, at(o + Vector3(0, 2.05, 1.3), Vector3(90, 0, 0)), 14)
			k.use(Color("#C8D4E4"), MeshKit.METAL)
			var ring := PackedVector3Array()
			for p in 15:
				ring.append(o + Vector3(cos(TAU * p / 14.0) * 0.92, 2.05 + sin(TAU * p / 14.0) * 0.92, 1.36))
			k.tube(ring, [0.05], 4)
			k.use(Color("#3F86D9"), MeshKit.PAINT).tube([o + Vector3(-0.9, 3.1, 0.6), o + Vector3(-0.9, 5.6, 0.6), o + Vector3(-0.9 * side, 5.6, -1.4)], [0.13], 6)
			k.use(Color("#D8433A"), MeshKit.PAINT).tube([o + Vector3(-0.4, 3.1, 0.6), o + Vector3(-0.4, 5.3, 0.6), o + Vector3(-0.4 * side, 5.3, -1.4)], [0.13], 6)
			if i < 2:
				var fan := MeshKit.new().use(Color("#6E84A6"), MeshKit.METAL)
				for blade in 5:
					var turn := Basis(Vector3.BACK, TAU * blade / 5.0)
					fan.box(Vector3(0.34, 0.78, 0.03), Transform3D(turn * Basis(Vector3.UP, 0.5), turn * Vector3(0, 0.42, 0)), 0.0)
				var node := add_far(fan)
				node.position = o + Vector3(0, 2.05, 1.40)
				spin(node, Vector3.BACK, 7.0 * side)
	add_back(k)

func _floor() -> void:
	# Lines of light between the tiles, low rail at the back
	var lines := MeshKit.new().use(CYAN, MeshKit.PLASTIC)
	for z: float in [-3.7, 3.72]:
		lines.box(Vector3(15.6, 0.014, 0.07), at(Vector3(0, 0.008, z)), 0.0)
	for x: float in [-7.8, 7.8]:
		lines.box(Vector3(0.07, 0.014, 7.4), at(Vector3(x, 0.008, 0)), 0.0)
	for i in 5:
		lines.box(Vector3(0.5, 0.014, 0.05), at(Vector3(-0.8 + i * 0.0, 0.008, -2.6 + i * 1.3), Vector3(0, 40, 0)), 0.0).box(Vector3(0.5, 0.014, 0.05), at(Vector3(-0.42, 0.008, -2.6 + i * 1.3), Vector3(0, -40, 0)), 0.0)
	add_glow(lines, 1.5)
	var k := MeshKit.new()
	for vent: Array in [[-3.2, 1.6], [2.4, 2.4], [5.6, -1.2], [-6.2, -1.6], [2.4, -1.8]]:  # Grilles for the cold air
		k.use(Color("#8494AC"), MeshKit.METAL).box(Vector3(1.0, 0.012, 1.0), at(Vector3(vent[0], 0.006, vent[1])), 0.0)
		k.use(Color("#141C2A"), MeshKit.PLASTIC)
		for slot in 7:
			k.box(Vector3(0.84, 0.014, 0.06), at(Vector3(vent[0], 0.009, vent[1] - 0.39 + slot * 0.13)), 0.0)
	# A cart with tools and boxes of spares, against the racks
	k.use(Color("#F0A030"), MeshKit.METAL).box(Vector3(1.0, 0.06, 0.5), at(Vector3(0.9, 0.78, -2.35)), 0.02).box(Vector3(1.0, 0.06, 0.5), at(Vector3(0.9, 0.25, -2.35)), 0.02)
	for x: float in [0.45, 1.35]:
		k.box(Vector3(0.05, 0.85, 0.05), at(Vector3(x, 0.5, -2.56)), 0.0).box(Vector3(0.05, 0.7, 0.05), at(Vector3(x, 0.45, -2.14)), 0.0)
	k.use(Color("#2F86FF"), MeshKit.PLASTIC).box(Vector3(0.4, 0.2, 0.3), at(Vector3(0.75, 0.92, -2.35)), 0.03).use(Color("#141C2A"), MeshKit.PLASTIC).box(Vector3(0.4, 0.26, 0.03), at(Vector3(1.15, 0.94, -2.42), Vector3(-14, 0, 0)), 0.0)
	k.use(Color("#C49A6A"), MeshKit.FABRIC).box(Vector3(0.62, 0.44, 0.5), at(Vector3(-1.2, 0.22, -2.4)), 0.02).box(Vector3(0.5, 0.36, 0.4), at(Vector3(-1.15, 0.62, -2.42), Vector3(0, 14, 0)), 0.02)
	add(k)

func _underfloor() -> void:
	# The cut under the floor: pedestals, cold pipes and bundles with their own light
	var k := MeshKit.new()
	k.use(Color("#5A6C88"), MeshKit.METAL).box(Vector3(16.1, 0.2, 0.14), at(Vector3(0, -0.10, 3.99)), 0.02).box(Vector3(16.1, 0.14, 0.14), at(Vector3(0, -0.44, 3.99)), 0.02)
	k.use(Color("#101828"), MeshKit.PLASTIC).box(Vector3(16.0, 3.2, 0.2), at(Vector3(0, -2.1, 1.4)), 0.0)
	k.use(Color("#8494AC"), MeshKit.METAL)
	for i in 11:
		k.cyl(0.07, 1.5, at(Vector3(-7.8 + i * 1.56, -1.25, 3.7)), 6)
	k.box(Vector3(16.2, 0.24, 3.2), at(Vector3(0, -2.1, 2.6)), 0.04)
	k.use(Color("#3F86D9"), MeshKit.PAINT).tube([Vector3(-8.0, -1.05, 2.6), Vector3(8.0, -1.05, 2.6)], [0.22], 8)
	k.use(Color("#D8433A"), MeshKit.PAINT).tube([Vector3(-8.0, -1.62, 2.7), Vector3(8.0, -1.62, 2.7)], [0.17], 8)
	k.use(Color("#C8D4E4"), MeshKit.METAL)
	for i in 6:
		k.cyl(0.27, 0.12, at(Vector3(-6.6 + i * 2.6, -1.05, 2.6), Vector3(0, 0, 90)), 8)
	for cable in 6:
		k.use([Color("#2F86FF"), Color("#FF8A2E"), Color("#3FD07A"), Color("#FFD23F"), Color("#E8506A"), Color("#35E8FF")][cable], MeshKit.PLASTIC)
		k.cable(Vector3(-8.0, -0.62 - (cable % 2) * 0.09, 3.1 + cable * 0.09), Vector3(8.0, -0.62 - (cable % 2) * 0.09, 3.1 + cable * 0.09), 0.14, 0.04, 14)
	# Bases of the coolers, only behind the fight: at the sides of the floor there is nothing to stand on
	k.use(Color("#1C2638"), MeshKit.METAL)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(8.0, 9.0, 14.0), at(Vector3(side * 13.0, -5.0, -9.3)), 0.0)
	# The hall goes on far below
	k.use(Color("#1E2C46"), MeshKit.TILE).box(Vector3(60.0, 0.4, 34.0), at(Vector3(0, -11.0, 2.0)), 0.0)
	k.use(Color("#26344C"), MeshKit.METAL)
	for side: float in [-1.0, 1.0]:
		for row in 2:
			for i in 5:
				k.box(Vector3(1.9, 2.6, 1.2), at(Vector3(side * (10.5 + i * 2.3), -9.5, -1.0 + row * 4.0)), 0.04)
	for i in 5:
		k.cyl(0.24, 9.0, at(Vector3(-7.2 + i * 3.6, -6.5, 2.2)), 8)
	add(k)
	var light := MeshKit.new().use(CYAN, MeshKit.PLASTIC)
	for side: float in [-1.0, 1.0]:  # Lights of the racks far below
		for row in 2:
			light.box(Vector3(11.0, 0.08, 0.08), at(Vector3(side * 15.1, -8.2, -0.38 + row * 4.0)), 0.0)
	light.box(Vector3(15.8, 0.05, 0.05), at(Vector3(0, -0.55, 3.86)), 0.0).box(Vector3(15.8, 0.04, 0.05), at(Vector3(0, -1.96, 2.1)), 0.0)
	add_glow(light, 2.4)

func _cabinets() -> void:
	# What holds the platforms: open frames, with their batteries behind the fight
	for deck: Array in [[Vector3(-5.0, 1.5, 0), Vector2(2.5, 3.0)], [Vector3(5.0, 1.5, 0), Vector2(2.5, 3.0)], [Vector3(0.0, 3.0, 0), Vector2(3.0, 2.5)]]:
		add_deck(deck[0], deck[1], Color("#8494AC"), 0.10, Color("#8CF4FF"), 2.6)

## Far lightning, dim with reduced motion. It counts for the limit of flashes
func _animate(_t: float) -> void:
	var delta := get_process_delta_time()
	_next_bolt -= delta
	_bolt_left -= delta
	if _next_bolt <= 0.0:
		_next_bolt = _rng.randf_range(5.0, 11.0)
		if FxPool.claim_flash() == 0:
			_bolt_left = 0.22
			_bolt.position = Vector3(_rng.randf_range(-44.0, 30.0), 0, -138.0)
	_bolt.visible = _bolt_left > 0.0 and not VisualQuality.reduced_motion
	var glow := 0.12
	if _bolt_left > 0.0:
		glow = 0.3 if VisualQuality.reduced_motion else 1.3
	_flash.set_instance_shader_parameter("surf", Vector4(0, 0, 0.4, glow))
