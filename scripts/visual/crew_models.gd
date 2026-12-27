class_name CrewModels
extends RefCounted
## The four fighters, modelled limb by limb with MeshKit. Each one has a shape of its own, so it reads at 130 px tall:
## Rico helmet and gloves, Vero ponytail and flared coat, Aurelio hat and poncho, MorXel spikes and backpack.
## Limb-local space: (0,0,0) is the joint, +Z is forward. The joints are in FighterRig.PIVOTS.

const WHITE := Color("#F4F6EC")
const DARK := Color("#20242E")

## limb name -> MeshKit
static func kits(character: Dictionary) -> Dictionary:
	var build: Callable = {"RICO": _rico, "ING. VERO": _vero, "DON AURELIO": _aurelio, "MORXEL": _morxel}[character["name"]]
	return build.call(character["color"], character["secondary"], character["accent"])

static func _at(position: Vector3, degrees := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(degrees * PI / 180.0), position)

static func _eye(h: MeshKit, x: float, y: float, z: float, size := 1.0) -> void:
	h.use(Color.WHITE, MeshKit.PLASTIC).ball(0.062 * size, Vector3(x, y, z), 8, Vector3(1, 1.15, 0.6))
	h.use(Color("#120C14"), MeshKit.PLASTIC).ball(0.034 * size, Vector3(x * 0.95, y, z + 0.034 * size), 6, Vector3(1, 1.2, 0.5))

static func _rico(blue: Color, navy: Color, yellow: Color) -> Dictionary:
	var orange := Color("#FF6A13")
	var skin := Color("#E0A878")
	var dark := Color("#241A1E")
	var out := {}
	var t := MeshKit.new()  # torso, joint at the belt
	t.use(blue, MeshKit.FABRIC).box(Vector3(0.56, 0.50, 0.36), _at(Vector3(0, 0.28, 0)), 0.07, 1.06)
	t.use(navy, MeshKit.FABRIC).box(Vector3(0.46, 0.16, 0.32), _at(Vector3(0, -0.02, 0)), 0.05)
	t.use(Color("#FF7A1A"), MeshKit.FABRIC).box(Vector3(0.585, 0.30, 0.385), _at(Vector3(0, 0.37, 0)), 0.06, 1.05)  # hi-vis vest
	t.use(Color("#F4F6EC"), MeshKit.PLASTIC).box(Vector3(0.60, 0.055, 0.40), _at(Vector3(0, 0.30, 0)), 0.015)
	t.box(Vector3(0.07, 0.31, 0.012), _at(Vector3(-0.17, 0.375, 0.198)), 0.0)
	t.box(Vector3(0.07, 0.31, 0.012), _at(Vector3(0.17, 0.375, 0.198)), 0.0)
	t.use(blue.lightened(0.18), MeshKit.FABRIC).box(Vector3(0.32, 0.09, 0.27), _at(Vector3(0, 0.55, 0)), 0.03)
	t.use(dark, MeshKit.WOOD).box(Vector3(0.60, 0.10, 0.42), _at(Vector3(0, 0.05, 0)), 0.025)
	t.use(yellow, MeshKit.METAL, 0.7).box(Vector3(0.13, 0.11, 0.05), _at(Vector3(0, 0.05, 0.21)), 0.02)
	t.use(Color("#8A4B22"), MeshKit.WOOD).box(Vector3(0.12, 0.2, 0.18), _at(Vector3(0.31, -0.04, 0.03)), 0.03)
	t.box(Vector3(0.12, 0.17, 0.15), _at(Vector3(-0.31, -0.02, 0.04)), 0.03)
	t.use(Color("#C9CFD6"), MeshKit.METAL, 0.9)
	t.box(Vector3(0.03, 0.17, 0.05), _at(Vector3(0.33, 0.11, 0.06), Vector3(8, 0, 6)), 0.008)
	t.use(Color("#E23A2E"), MeshKit.PLASTIC).box(Vector3(0.035, 0.12, 0.035), _at(Vector3(0.31, 0.12, -0.02)), 0.01)
	# radio
	t.use(Color("#20242E"), MeshKit.PLASTIC).box(Vector3(0.09, 0.15, 0.06), _at(Vector3(-0.19, 0.42, 0.22)), 0.015)
	t.cyl(0.012, 0.16, _at(Vector3(-0.22, 0.56, 0.22)), 5)
	var coil := PackedVector3Array()  # cable coil on the back
	for k in 40:
		var a := k * TAU / 10.0
		coil.append(Vector3(cos(a) * (0.19 - k * 0.0011), 0.30 + sin(a) * (0.19 - k * 0.0011), -0.23 - (k / 10) * 0.032))
	t.use(yellow, MeshKit.PLASTIC).tube(coil, [0.026], 5)
	t.tube([Vector3(0.12, 0.17, -0.30), Vector3(0.20, 0.02, -0.30), Vector3(0.15, -0.14, -0.27), Vector3(0.18, -0.20, -0.25)],
		[0.024], 5)
	out.torso = t
	var h := MeshKit.new()  # head, joint at the neck
	h.use(skin, MeshKit.PLASTIC).cyl(0.09, 0.12, _at(Vector3(0, 0.01, 0)), 8)
	h.ball(0.245, Vector3(0, 0.24, 0), 10, Vector3(1.0, 1.02, 0.96)).ball(0.05, Vector3(0, 0.21, 0.235), 6)
	h.ball(0.055, Vector3(-0.24, 0.23, 0), 6).ball(0.055, Vector3(0.24, 0.23, 0), 6)
	h.use(Color("#4A2A1A"), MeshKit.FABRIC).box(Vector3(0.44, 0.12, 0.30), _at(Vector3(0, 0.29, -0.10)), 0.04)
	for s: float in [-1.0, 1.0]:
		h.use(Color("#FFFFFF"), MeshKit.PLASTIC).ball(0.066, Vector3(s * 0.095, 0.285, 0.200), 8, Vector3(1, 1.15, 0.6))
		h.use(Color("#120C14"), MeshKit.PLASTIC).ball(0.036, Vector3(s * 0.090, 0.283, 0.236), 6, Vector3(1, 1.2, 0.5))
		h.use(Color("#3A2015"), MeshKit.FABRIC)
		h.box(Vector3(0.12, 0.03, 0.03), _at(Vector3(s * 0.10, 0.375, 0.225), Vector3(0, 0, s * 14.0)), 0.006)
	h.use(Color("#7C2F30"), MeshKit.PLASTIC)
	h.box(Vector3(0.13, 0.03, 0.02), _at(Vector3(0.01, 0.125, 0.222), Vector3(0, 0, 6)), 0.006)
	h.use(orange, MeshKit.PLASTIC).ball(0.305, Vector3(0, 0.36, -0.01), 10, Vector3(1, 0.92, 1.06), 0.0)
	h.cyl(0.325, 0.045, _at(Vector3(0, 0.365, 0)), 10)
	h.box(Vector3(0.40, 0.035, 0.18), _at(Vector3(0, 0.355, 0.31), Vector3(8, 0, 0)), 0.012)
	h.box(Vector3(0.09, 0.07, 0.56), _at(Vector3(0, 0.625, -0.01)), 0.025)
	h.box(Vector3(0.05, 0.05, 0.46), _at(Vector3(-0.14, 0.588, -0.01), Vector3(0, 0, 24)), 0.015)
	h.box(Vector3(0.05, 0.05, 0.46), _at(Vector3(0.14, 0.588, -0.01), Vector3(0, 0, -24)), 0.015)
	h.use(Color("#20242E"), MeshKit.PLASTIC).box(Vector3(0.13, 0.09, 0.07), _at(Vector3(0, 0.46, 0.30)), 0.02)
	h.use(Color("#FFF6D0"), MeshKit.PLASTIC).cyl(0.04, 0.03, _at(Vector3(0, 0.46, 0.345), Vector3(90, 0, 0)), 8)
	out.head = h
	for s: float in [-1.0, 1.0]:
		var a := MeshKit.new()  # arm, joint at the shoulder, elbow bent into a guard
		a.use(blue, MeshKit.FABRIC).ball(0.125, Vector3.ZERO, 8)
		a.tube([Vector3(0, 0, 0), Vector3(s * 0.05, -0.20, 0.0), Vector3(s * 0.055, -0.27, 0.05)], [0.108, 0.098, 0.098], 8)
		a.use(Color("#F4F6EC"), MeshKit.PLASTIC)
		a.tube([Vector3(s * 0.03, -0.12, 0), Vector3(s * 0.038, -0.155, 0)], [0.112, 0.110], 8)
		a.use(skin, MeshKit.PLASTIC).tube([Vector3(s * 0.055, -0.27, 0.05), Vector3(s * 0.035, -0.37, 0.12)], [0.078, 0.072], 8)
		a.use(yellow, MeshKit.FABRIC)
		a.tube([Vector3(s * 0.037, -0.36, 0.11), Vector3(s * 0.03, -0.41, 0.145)], [0.112, 0.102], 8)
		a.box(Vector3(0.20, 0.19, 0.22), _at(Vector3(s * 0.02, -0.49, 0.20), Vector3(-35, 0, 0)), 0.055)
		a.box(Vector3(0.07, 0.12, 0.09), _at(Vector3(-s * 0.10, -0.46, 0.20), Vector3(-35, 0, 0)), 0.025)
		a.use(Color("#D98A1E"), MeshKit.PLASTIC)
		a.box(Vector3(0.17, 0.05, 0.10), _at(Vector3(s * 0.02, -0.575, 0.235), Vector3(-35, 0, 0)), 0.02)
		out["arm_l" if s < 0.0 else "arm_r"] = a
		var l := MeshKit.new()  # leg, joint at the hip
		l.use(navy, MeshKit.FABRIC)
		l.tube([Vector3(0, 0.02, 0), Vector3(0, -0.24, 0.015), Vector3(0, -0.44, 0)], [0.130, 0.118, 0.108], 8)
		l.use(Color("#2C3550"), MeshKit.FABRIC).box(Vector3(0.17, 0.14, 0.07), _at(Vector3(0, -0.25, 0.105)), 0.03)
		l.use(Color("#6A3E1E"), MeshKit.WOOD).tube([Vector3(0, -0.38, 0), Vector3(0, -0.50, 0)], [0.128, 0.122], 8)
		l.box(Vector3(0.23, 0.13, 0.36), _at(Vector3(0, -0.505, 0.055)), 0.045)
		l.use(Color("#E8A33A"), MeshKit.PLASTIC).box(Vector3(0.225, 0.075, 0.11), _at(Vector3(0, -0.50, 0.20)), 0.03)
		l.use(dark, MeshKit.PLASTIC).box(Vector3(0.25, 0.045, 0.385), _at(Vector3(0, -0.578, 0.055)), 0.012)
		out["leg_l" if s < 0.0 else "leg_r"] = l
	return out

static func _vero(purple: Color, violet: Color, cyan: Color) -> Dictionary:
	var skin := Color("#D9A077")
	var hair := Color("#241C26")
	var coat := purple.lightened(0.10)
	var out := {}
	var t := MeshKit.new()  # torso: fitted jacket that opens into a coat
	t.use(purple, MeshKit.FABRIC).box(Vector3(0.44, 0.46, 0.29), _at(Vector3(0, 0.29, 0)), 0.06, 1.12)
	t.use(violet, MeshKit.FABRIC).box(Vector3(0.38, 0.16, 0.27), _at(Vector3(0, -0.02, 0)), 0.05)
	t.use(coat, MeshKit.FABRIC).box(Vector3(0.60, 0.34, 0.12), _at(Vector3(0, -0.13, -0.17), Vector3(14, 0, 0)), 0.03, 0.74)
	for s: float in [-1.0, 1.0]:
		t.box(Vector3(0.12, 0.34, 0.36), _at(Vector3(s * 0.265, -0.12, -0.03), Vector3(0, 0, s * 12.0)), 0.03, 0.9)
		t.box(Vector3(0.10, 0.36, 0.03), _at(Vector3(s * 0.09, 0.36, 0.165), Vector3(-4, 0, s * -13.0)), 0.01)  # lapels
	t.use(cyan, MeshKit.PLASTIC).box(Vector3(0.50, 0.07, 0.34), _at(Vector3(0, 0.06, 0)), 0.02)
	for s: float in [-1.0, 1.0]:
		t.box(Vector3(0.13, 0.035, 0.38), _at(Vector3(s * 0.285, -0.28, -0.04), Vector3(0, 0, s * 12.0)), 0.01)  # hem
	t.box(Vector3(0.62, 0.035, 0.05), _at(Vector3(0, -0.285, -0.215), Vector3(14, 0, 0)), 0.01)
	t.box(Vector3(0.19, 0.14, 0.05), _at(Vector3(0.11, 0.38, 0.185)), 0.02)  # chest meter
	t.use(Color("#0B2233"), MeshKit.PLASTIC).box(Vector3(0.14, 0.09, 0.02), _at(Vector3(0.11, 0.385, 0.212)), 0.005)
	t.use(Color("#9DFBFF"), MeshKit.PLASTIC)
	for bar in 4:
		t.box(Vector3(0.018, [0.03, 0.06, 0.045, 0.07][bar], 0.01), _at(Vector3(0.065 + bar * 0.03, 0.375, 0.226)), 0.0)
	t.use(WHITE, MeshKit.PLASTIC).box(Vector3(0.09, 0.12, 0.02), _at(Vector3(-0.13, 0.33, 0.185)), 0.008)  # badge
	t.use(DARK, MeshKit.PLASTIC).box(Vector3(0.30, 0.36, 0.15), _at(Vector3(0, 0.27, -0.22)), 0.04)  # analyzer backpack
	t.use(cyan, MeshKit.PLASTIC).box(Vector3(0.20, 0.05, 0.02), _at(Vector3(0, 0.35, -0.30)), 0.006)
	t.box(Vector3(0.20, 0.05, 0.02), _at(Vector3(0, 0.25, -0.30)), 0.006)
	for s: float in [-1.0, 1.0]:  # antennas open in a V
		t.tube([Vector3(s * 0.12, 0.42, -0.20), Vector3(s * 0.40, 0.92, -0.20)], [0.022, 0.014], 5)
		t.ball(0.036, Vector3(s * 0.40, 0.93, -0.20), 6)
	out.torso = t
	var h := MeshKit.new()
	h.use(skin, MeshKit.PLASTIC).cyl(0.075, 0.14, _at(Vector3(0, 0.0, 0)), 8)
	h.ball(0.225, Vector3(0, 0.23, 0), 10, Vector3(0.96, 1.06, 0.94)).ball(0.04, Vector3(0, 0.19, 0.215), 6)
	h.use(hair, MeshKit.FABRIC).ball(0.245, Vector3(0, 0.275, -0.025), 10, Vector3(1.0, 1.0, 1.02), 0.05)
	h.box(Vector3(0.44, 0.26, 0.24), _at(Vector3(0, 0.21, -0.125)), 0.07)
	h.box(Vector3(0.36, 0.07, 0.10), _at(Vector3(0.03, 0.41, 0.175), Vector3(24, 0, -7)), 0.03)  # fringe
	h.use(cyan, MeshKit.PLASTIC).cyl(0.075, 0.07, _at(Vector3(0, 0.44, -0.22), Vector3(-62, 0, 0)), 8)
	h.use(hair, MeshKit.FABRIC)  # high ponytail
	h.tube([Vector3(0, 0.44, -0.22), Vector3(0, 0.51, -0.33), Vector3(0, 0.40, -0.45), Vector3(0, 0.18, -0.50), Vector3(0, 0.02, -0.52)],
		[0.05, 0.078, 0.080, 0.066, 0.045], 7)
	h.use(cyan, MeshKit.FABRIC).tube([Vector3(0, 0.05, -0.515), Vector3(0, -0.12, -0.49)], [0.052, 0.008], 7)
	h.use(cyan, MeshKit.PLASTIC).box(Vector3(0.45, 0.145, 0.10), _at(Vector3(0, 0.265, 0.185)), 0.035)  # spectrum visor
	h.box(Vector3(0.05, 0.05, 0.30), _at(Vector3(-0.225, 0.265, 0.05)), 0.01).box(Vector3(0.05, 0.05, 0.30), _at(Vector3(0.225, 0.265, 0.05)), 0.01)
	h.use(Color("#0E3A52"), MeshKit.PLASTIC).box(Vector3(0.38, 0.095, 0.03), _at(Vector3(0, 0.265, 0.230)), 0.01)
	_eye(h, -0.09, 0.262, 0.232, 0.78)
	_eye(h, 0.09, 0.262, 0.232, 0.78)
	h.use(Color("#A83A55"), MeshKit.PLASTIC).box(Vector3(0.10, 0.028, 0.02), _at(Vector3(0.01, 0.105, 0.203), Vector3(0, 0, 7)), 0.006)
	out.head = h
	for s: float in [-1.0, 1.0]:
		var a := MeshKit.new()
		a.use(purple, MeshKit.FABRIC).ball(0.105, Vector3.ZERO, 8)
		a.tube([Vector3.ZERO, Vector3(s * 0.045, -0.20, 0), Vector3(s * 0.045, -0.30, 0.06)], [0.088, 0.080, 0.088], 8)
		a.use(coat, MeshKit.FABRIC).tube([Vector3(s * 0.045, -0.28, 0.05), Vector3(s * 0.035, -0.36, 0.10)], [0.105, 0.112], 8)
		a.use(cyan, MeshKit.PLASTIC).tube([Vector3(s * 0.036, -0.35, 0.095), Vector3(s * 0.033, -0.38, 0.115)], [0.116, 0.116], 8)
		a.box(Vector3(0.145, 0.16, 0.17), _at(Vector3(s * 0.025, -0.455, 0.165), Vector3(-35, 0, 0)), 0.045)
		a.box(Vector3(0.05, 0.10, 0.07), _at(Vector3(-s * 0.06, -0.44, 0.18), Vector3(-35, 0, 0)), 0.02)
		if s > 0.0:  # handheld scanner
			a.use(DARK, MeshKit.PLASTIC).box(Vector3(0.08, 0.10, 0.28), _at(Vector3(0.03, -0.50, 0.30), Vector3(-25, 0, 0)), 0.02)
			a.use(Color("#9DFBFF"), MeshKit.PLASTIC).box(Vector3(0.055, 0.02, 0.13), _at(Vector3(0.03, -0.435, 0.315), Vector3(-25, 0, 0)), 0.005)
			a.cyl(0.016, 0.16, _at(Vector3(0.03, -0.42, 0.45), Vector3(40, 0, 0)), 5)
		out["arm_l" if s < 0.0 else "arm_r"] = a
		var l := MeshKit.new()
		l.use(violet, MeshKit.FABRIC)
		l.tube([Vector3(0, 0.02, 0), Vector3(0, -0.24, 0.015), Vector3(0, -0.42, 0)], [0.108, 0.092, 0.080], 8)
		l.use(DARK, MeshKit.PLASTIC).tube([Vector3(0, -0.30, 0.005), Vector3(0, -0.50, 0)], [0.108, 0.100], 8)
		l.box(Vector3(0.18, 0.12, 0.32), _at(Vector3(0, -0.51, 0.055)), 0.045)
		l.use(cyan, MeshKit.PLASTIC).tube([Vector3(0, -0.30, 0.005), Vector3(0, -0.335, 0.005)], [0.115, 0.115], 8)
		l.box(Vector3(0.20, 0.04, 0.345), _at(Vector3(0, -0.58, 0.055)), 0.012)
		out["leg_l" if s < 0.0 else "leg_r"] = l
	return out

static func _aurelio(brown: Color, umber: Color, amber: Color) -> Dictionary:
	var skin := Color("#C08A5E")
	var straw := Color("#F0A93A")
	var red := Color("#D8322A")
	var hair := Color("#4A4346")
	var leather := Color("#4A2E18")
	var out := {}
	var t := MeshKit.new()  # torso: barrel chest under a poncho
	t.use(brown, MeshKit.FABRIC).box(Vector3(0.62, 0.50, 0.42), _at(Vector3(0, 0.25, 0)), 0.09, 1.04)
	t.use(umber, MeshKit.FABRIC).box(Vector3(0.54, 0.16, 0.38), _at(Vector3(0, -0.02, 0)), 0.05)
	t.use(leather, MeshKit.WOOD).box(Vector3(0.66, 0.11, 0.47), _at(Vector3(0, 0.04, 0)), 0.03)
	t.use(Color("#FFD25A"), MeshKit.METAL, 0.8).box(Vector3(0.19, 0.14, 0.05), _at(Vector3(0, 0.04, 0.235)), 0.03)
	# poncho: three stepped layers, a triangle at any distance
	t.use(amber, MeshKit.FABRIC).box(Vector3(0.92, 0.16, 0.60), _at(Vector3(0, 0.27, 0)), 0.03, 0.90)
	t.use(red, MeshKit.FABRIC).box(Vector3(0.84, 0.07, 0.555), _at(Vector3(0, 0.375, 0)), 0.015, 0.95)
	t.use(WHITE, MeshKit.FABRIC).box(Vector3(0.80, 0.035, 0.535), _at(Vector3(0, 0.425, 0)), 0.01, 0.97)
	t.use(amber, MeshKit.FABRIC).box(Vector3(0.78, 0.15, 0.52), _at(Vector3(0, 0.51, 0)), 0.03, 0.62)
	t.use(red, MeshKit.FABRIC)
	for f in 7:  # fringe
		for z: float in [-0.275, 0.275]:
			t.box(Vector3(0.05, 0.09, 0.03), _at(Vector3(-0.36 + f * 0.12, 0.165, z)), 0.0)
	t.box(Vector3(0.34, 0.09, 0.32), _at(Vector3(0, 0.585, 0.01)), 0.03)  # neckerchief
	t.use(Color("#C9CFD6"), MeshKit.METAL, 0.9)  # wrench on the hip
	t.box(Vector3(0.045, 0.30, 0.05), _at(Vector3(-0.36, 0.0, 0.08), Vector3(12, 0, 0)), 0.01)
	t.box(Vector3(0.05, 0.08, 0.13), _at(Vector3(-0.36, 0.17, 0.115), Vector3(12, 0, 0)), 0.015)
	t.use(Color("#8A4B22"), MeshKit.WOOD).box(Vector3(0.12, 0.20, 0.18), _at(Vector3(0.36, -0.06, 0.03)), 0.03)
	t.use(Color("#C9CFD6"), MeshKit.METAL, 0.8)  # yagi on the back
	t.tube([Vector3(0.10, 0.10, -0.31), Vector3(-0.16, 1.02, -0.37)], [0.020], 5)
	for e in 5:
		var k := 0.36 + e * 0.15
		var w := 0.21 - e * 0.025
		var c := Vector3(0.10, 0.10, -0.31).lerp(Vector3(-0.16, 1.02, -0.37), k)
		t.tube([c + Vector3(-w, -w * 0.28, 0), c + Vector3(w, w * 0.28, 0)], [0.014], 4)
	out.torso = t
	var h := MeshKit.new()
	h.use(skin, MeshKit.PLASTIC).cyl(0.10, 0.12, _at(Vector3(0, 0.01, 0)), 8)
	h.ball(0.25, Vector3(0, 0.22, 0), 10, Vector3(1.04, 0.98, 0.98)).ball(0.068, Vector3(0, 0.21, 0.245), 6)
	h.ball(0.055, Vector3(-0.255, 0.21, 0), 6).ball(0.055, Vector3(0.255, 0.21, 0), 6)
	h.use(hair, MeshKit.FABRIC).box(Vector3(0.50, 0.15, 0.26), _at(Vector3(0, 0.25, -0.12)), 0.05)
	_eye(h, -0.10, 0.285, 0.205, 0.95)
	_eye(h, 0.10, 0.285, 0.205, 0.95)
	h.use(hair, MeshKit.FABRIC)
	for s: float in [-1.0, 1.0]:
		h.box(Vector3(0.15, 0.05, 0.05), _at(Vector3(s * 0.105, 0.365, 0.225), Vector3(0, 0, s * -10.0)), 0.015)
		h.tube([Vector3(s * 0.02, 0.145, 0.265), Vector3(s * 0.13, 0.125, 0.255), Vector3(s * 0.235, 0.06, 0.20), Vector3(s * 0.27, 0.115, 0.17)],
			[0.050, 0.056, 0.036, 0.012], 6)  # mustache
	h.use(straw, MeshKit.FABRIC)  # wide hat with a turned-up edge
	h.cyl(0.50, 0.045, _at(Vector3(0, 0.405, 0)), 12, 0.54)
	h.cyl(0.55, 0.05, _at(Vector3(0, 0.445, 0)), 12, 0.575)
	h.cyl(0.255, 0.30, _at(Vector3(0, 0.58, 0)), 10, 0.175)
	h.use(red, MeshKit.FABRIC).cyl(0.268, 0.075, _at(Vector3(0, 0.485, 0)), 10, 0.252)
	h.use(Color("#C97A1E"), MeshKit.FABRIC).cyl(0.545, 0.012, _at(Vector3(0, 0.473, 0)), 12)
	h.use(straw, MeshKit.FABRIC).cyl(0.30, 0.02, _at(Vector3(0, 0.476, 0)), 12)
	out.head = h
	for s: float in [-1.0, 1.0]:
		var a := MeshKit.new()
		a.use(brown.lightened(0.08), MeshKit.FABRIC).ball(0.145, Vector3.ZERO, 8)
		a.tube([Vector3.ZERO, Vector3(s * 0.08, -0.19, 0), Vector3(s * 0.09, -0.26, 0.04)], [0.130, 0.120, 0.125], 8)
		a.use(WHITE, MeshKit.FABRIC).tube([Vector3(s * 0.09, -0.25, 0.035), Vector3(s * 0.085, -0.29, 0.06)], [0.132, 0.130], 8)
		a.use(skin, MeshKit.PLASTIC).tube([Vector3(s * 0.085, -0.28, 0.055), Vector3(s * 0.065, -0.41, 0.14)], [0.098, 0.090], 8)
		a.use(skin.darkened(0.08), MeshKit.PLASTIC)
		a.box(Vector3(0.19, 0.18, 0.20), _at(Vector3(s * 0.055, -0.48, 0.19), Vector3(-35, 0, 0)), 0.055)
		a.box(Vector3(0.07, 0.12, 0.09), _at(Vector3(-s * 0.055, -0.455, 0.20), Vector3(-35, 0, 0)), 0.025)
		out["arm_l" if s < 0.0 else "arm_r"] = a
		var l := MeshKit.new()
		l.use(umber.lightened(0.06), MeshKit.FABRIC)
		l.tube([Vector3(0, 0.02, 0), Vector3(0, -0.22, 0.015), Vector3(0, -0.42, 0)], [0.150, 0.138, 0.130], 8)
		l.use(leather, MeshKit.WOOD).tube([Vector3(0, -0.34, 0), Vector3(0, -0.50, 0)], [0.145, 0.130], 8)
		l.box(Vector3(0.23, 0.13, 0.38), _at(Vector3(0, -0.505, 0.065)), 0.05)
		l.use(amber, MeshKit.PLASTIC).tube([Vector3(0, -0.335, 0), Vector3(0, -0.365, 0)], [0.152, 0.150], 8)
		l.use(Color("#22150C"), MeshKit.PLASTIC).box(Vector3(0.25, 0.045, 0.41), _at(Vector3(0, -0.578, 0.065)), 0.012)
		l.box(Vector3(0.20, 0.07, 0.11), _at(Vector3(0, -0.55, -0.085)), 0.01)  # heel
		out["leg_l" if s < 0.0 else "leg_r"] = l
	return out

static func _morxel(green: Color, pine: Color, mint: Color) -> Dictionary:
	var skin := Color("#A98662")
	var neon := Color("#3CFFA6")
	var black := Color("#15181F")
	var hood := green.darkened(0.12)
	var out := {}
	var t := MeshKit.new()  # torso: loose hoodie
	t.use(green, MeshKit.FABRIC).box(Vector3(0.54, 0.48, 0.36), _at(Vector3(0, 0.27, 0)), 0.09, 0.94)
	t.box(Vector3(0.56, 0.10, 0.38), _at(Vector3(0, 0.05, 0)), 0.03)
	t.use(pine, MeshKit.FABRIC).box(Vector3(0.44, 0.14, 0.31), _at(Vector3(0, -0.05, 0)), 0.05)
	t.use(hood, MeshKit.FABRIC).box(Vector3(0.36, 0.15, 0.05), _at(Vector3(0, 0.15, 0.18)), 0.03, 0.8)  # pocket
	t.box(Vector3(0.46, 0.20, 0.24), _at(Vector3(0, 0.55, -0.15), Vector3(-18, 0, 0)), 0.08)  # hood lying on the back
	t.box(Vector3(0.44, 0.11, 0.36), _at(Vector3(0, 0.52, 0)), 0.045)
	t.use(neon, MeshKit.PLASTIC)
	for s: float in [-1.0, 1.0]:
		t.tube([Vector3(s * 0.07, 0.49, 0.185), Vector3(s * 0.075, 0.42, 0.20)], [0.015], 4)  # cords
	t.box(Vector3(0.12, 0.028, 0.02), _at(Vector3(-0.12, 0.375, 0.187), Vector3(0, 0, -28)), 0.0)  # ">_" on the chest
	t.box(Vector3(0.12, 0.028, 0.02), _at(Vector3(-0.12, 0.325, 0.187), Vector3(0, 0, 28)), 0.0)
	t.box(Vector3(0.13, 0.028, 0.02), _at(Vector3(0.10, 0.30, 0.187)), 0.0)
	t.use(black, MeshKit.PLASTIC).box(Vector3(0.44, 0.52, 0.20), _at(Vector3(0, 0.26, -0.29)), 0.03)  # rack on the back
	t.use(Color("#39414F"), MeshKit.METAL, 0.4)
	for r in 4:
		t.box(Vector3(0.38, 0.085, 0.03), _at(Vector3(0, 0.08 + r * 0.12, -0.39)), 0.008)
	t.box(Vector3(0.035, 0.42, 0.03), _at(Vector3(0.235, 0.27, -0.28)), 0.0).box(Vector3(0.035, 0.42, 0.03), _at(Vector3(-0.235, 0.27, -0.28)), 0.0)
	for r in 4:
		for c in 3:
			t.use(Color("#FF4A4A") if (r + c) % 4 == 0 else neon, MeshKit.PLASTIC)
			t.box(Vector3(0.028, 0.028, 0.02), _at(Vector3(0.05 + c * 0.05, 0.08 + r * 0.12, -0.41)), 0.0)
	for s: float in [-1.0, 1.0]:  # patch cords that hang from the rack
		t.use(Color("#2F7FE8") if s < 0.0 else neon, MeshKit.PLASTIC)
		t.tube([Vector3(s * 0.14, 0.08, -0.38), Vector3(s * 0.20, -0.05, -0.43), Vector3(s * 0.19, -0.20, -0.39)], [0.032], 5)
	out.torso = t
	var h := MeshKit.new()
	h.use(skin, MeshKit.PLASTIC).cyl(0.08, 0.12, _at(Vector3(0, 0.01, 0)), 8)
	h.ball(0.23, Vector3(0, 0.22, 0), 10, Vector3(0.98, 1.05, 0.95)).ball(0.042, Vector3(0, 0.175, 0.22), 6)
	h.use(black, MeshKit.FABRIC).ball(0.245, Vector3(0, 0.27, -0.02), 10, Vector3.ONE, 0.10)
	h.box(Vector3(0.42, 0.22, 0.24), _at(Vector3(0, 0.23, -0.12)), 0.06)
	# spikes swept back, green at the tips
	for sp: Array in [[Vector3(0, 0.45, 0.12), Vector3(0, 0.70, 0.13)], [Vector3(0, 0.48, 0.0), Vector3(0, 0.78, -0.06)],
		[Vector3(0, 0.45, -0.12), Vector3(0, 0.70, -0.27)], [Vector3(0, 0.36, -0.20), Vector3(0, 0.50, -0.42)],
		[Vector3(-0.12, 0.42, 0.04), Vector3(-0.24, 0.62, 0.0)], [Vector3(0.12, 0.42, 0.04), Vector3(0.24, 0.62, 0.0)]]:
		var mid: Vector3 = sp[0].lerp(sp[1], 0.5)
		h.use(black, MeshKit.FABRIC).tube([sp[0], mid], [0.085, 0.058], 5)
		h.use(neon, MeshKit.FABRIC).tube([mid, sp[1]], [0.058, 0.008], 5)
	h.use(mint, MeshKit.PLASTIC).box(Vector3(0.47, 0.13, 0.10), _at(Vector3(0, 0.255, 0.185)), 0.03)  # terminal visor
	h.box(Vector3(0.06, 0.13, 0.15), _at(Vector3(-0.235, 0.255, 0.03)), 0.02).box(Vector3(0.06, 0.13, 0.15), _at(Vector3(0.235, 0.255, 0.03)), 0.02)
	h.use(Color("#03271C"), MeshKit.PLASTIC).box(Vector3(0.40, 0.085, 0.03), _at(Vector3(0, 0.255, 0.230)), 0.01)
	h.use(neon, MeshKit.PLASTIC)
	for s: float in [-1.0, 1.0]:
		h.box(Vector3(0.085, 0.034, 0.02), _at(Vector3(s * 0.09, 0.255, 0.245), Vector3(0, 0, s * 12.0)), 0.0)
	h.use(Color("#5A2F2A"), MeshKit.PLASTIC).box(Vector3(0.11, 0.028, 0.02), _at(Vector3(0.03, 0.095, 0.205), Vector3(0, 0, 14)), 0.006)
	out.head = h
	for s: float in [-1.0, 1.0]:
		var a := MeshKit.new()
		a.use(green, MeshKit.FABRIC).ball(0.120, Vector3.ZERO, 8)
		a.tube([Vector3.ZERO, Vector3(s * 0.05, -0.20, 0), Vector3(s * 0.05, -0.30, 0.06), Vector3(s * 0.04, -0.37, 0.105)],
			[0.105, 0.100, 0.112, 0.092], 8)
		a.use(neon, MeshKit.PLASTIC).tube([Vector3(s * 0.03, -0.13, 0), Vector3(s * 0.036, -0.155, 0)], [0.112, 0.112], 8)
		a.use(black, MeshKit.PLASTIC)
		a.box(Vector3(0.17, 0.17, 0.19), _at(Vector3(s * 0.03, -0.45, 0.165), Vector3(-35, 0, 0)), 0.05)
		a.use(skin, MeshKit.PLASTIC).box(Vector3(0.155, 0.07, 0.09), _at(Vector3(s * 0.03, -0.535, 0.215), Vector3(-35, 0, 0)), 0.02)
		if s < 0.0:  # keyboard strapped to the forearm
			a.use(black, MeshKit.PLASTIC).box(Vector3(0.05, 0.36, 0.17), _at(Vector3(-0.155, -0.33, 0.10), Vector3(-28, 0, 0)), 0.015)
			a.use(neon, MeshKit.PLASTIC)
			for row in 4:
				a.box(Vector3(0.02, 0.05, 0.12), _at(Vector3(-0.182, -0.225 - row * 0.066, 0.045 + row * 0.035), Vector3(-28, 0, 0)), 0.0)
		out["arm_l" if s < 0.0 else "arm_r"] = a
		var l := MeshKit.new()
		l.use(pine, MeshKit.FABRIC)
		l.tube([Vector3(0, 0.02, 0), Vector3(0, -0.24, 0.015), Vector3(0, -0.45, 0)], [0.130, 0.122, 0.088], 8)
		l.use(pine.lightened(0.08), MeshKit.FABRIC).box(Vector3(0.05, 0.15, 0.15), _at(Vector3(s * 0.125, -0.20, 0.01)), 0.02)  # pocket
		l.use(black, MeshKit.PLASTIC).box(Vector3(0.23, 0.15, 0.39), _at(Vector3(0, -0.485, 0.06)), 0.055)  # oversized sneakers
		l.use(WHITE, MeshKit.PLASTIC).box(Vector3(0.245, 0.055, 0.415), _at(Vector3(0, -0.572, 0.06)), 0.016)
		l.box(Vector3(0.12, 0.05, 0.10), _at(Vector3(0, -0.425, 0.17), Vector3(30, 0, 0)), 0.01)
		l.use(neon, MeshKit.PLASTIC).box(Vector3(0.24, 0.028, 0.24), _at(Vector3(0, -0.50, 0.02)), 0.0)
		out["leg_l" if s < 0.0 else "leg_r"] = l
	return out
