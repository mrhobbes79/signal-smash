class_name FighterRig
extends Node3D
## The body of a fighter: six moving limbs under Model/Body, animated from the state machine.
## Only looks: it never touches velocity, hitbox, hurtbox, Body or the Slash (all of them belong to the game code).

const FIGHTER := preload("res://scripts/visual/shaders/fighter.gdshader")
const UI := preload("res://scenes/ui/ui_kit.gd")
const OUTLINE := preload("res://scripts/visual/shaders/outline.gdshader")
const PIVOTS := {
	"torso": Vector3(0, 0.6, 0), "head": Vector3(0, 1.14, 0),
	"arm_l": Vector3(-0.31, 1.0, 0), "arm_r": Vector3(0.31, 1.0, 0),
	"leg_l": Vector3(-0.15, 0.6, 0), "leg_r": Vector3(0.15, 0.6, 0),
}
## Pose of each fighter during FULL SIGNAL, in degrees: x swings the limb back or forward, z opens it
const CASTS := {
	# Throws the cable
	"RICO": {"torso": Vector3(16, 34, 0), "head": Vector3(-8, -26, 0), "arm_l": Vector3(46, 0, -34), "arm_r": Vector3(-100, -26, 6),
		"leg_l": Vector3(28, 0, -6), "leg_r": Vector3(-38, 0, 6)},
	# Lifts the scanner over her head
	"ING. VERO": {"torso": Vector3(-8, 16, 0), "head": Vector3(-4, -12, 0), "arm_l": Vector3(-26, 0, -62), "arm_r": Vector3(-168, 0, 8),
		"leg_l": Vector3(14, 0, -10), "leg_r": Vector3(-16, 0, 10)},
	# Orders the tower to fall
	"DON AURELIO": {"torso": Vector3(10, 24, 0), "head": Vector3(-14, -18, 0), "arm_l": Vector3(20, 0, -48), "arm_r": Vector3(-128, -14, 10),
		"leg_l": Vector3(22, 0, -14), "leg_r": Vector3(-26, 0, 14)},
	# Opens his arms and lets the data out
	"MORXEL": {"torso": Vector3(22, 6, 0), "head": Vector3(-20, 0, 0), "arm_l": Vector3(-66, 0, -58), "arm_r": Vector3(-66, 0, 58),
		"leg_l": Vector3(-34, 0, -16), "leg_r": Vector3(24, 0, 16)},
}

signal landed(speed: float)
signal state_changed(state: String)

var fighter: CharacterBody3D
var accent := Color.WHITE
var limbs := {}
var hold := ""  ## Pose set by the director during FULL SIGNAL: "Cast" or "Hit"
var _cast: Dictionary
var _held_at := Vector3.ZERO  ## Where the body is drawn during a hold, while the fighter already flies
var _held_for := 9.0
var _drop := 0.0
const HOLD := 0.12        ## Seconds the body stays in place...
const HOLD_EXIT := 0.10   ## ...and what it takes to catch up
var _pose := {}
var _mat: ShaderMaterial
var _t := 0.0
var _st := ""
var _st_t := 0.0
var _air := false
var _vy := 0.0
var _squash := 1.0
var _squash_v := 0.0
var _phase := 0.0
var _flash := 0.0
var _yaw := 0.0
var _tumble := 0.0

## kits: limb name -> MeshKit in the space of its joint. edge: color of the player, around the figure
static func attach(f: CharacterBody3D, kits: Dictionary, col: Color, rim: Color, edge: Color, cast: String) -> FighterRig:
	var r := FighterRig.new()
	r.name = "Rig"
	r.fighter = f
	r.accent = col
	r._cast = CASTS[cast]
	r._mat = ShaderMaterial.new()
	r._mat.shader = FIGHTER
	r._mat.set_shader_parameter("maps", Surfaces.MAPS)
	r._mat.set_shader_parameter("rim_color", rim)
	# Ink inside, the color of the player outside, a thin ink line around: one of them contrasts with whatever is behind
	var inner := _shell(UI.INK, 2.2, 0.55)
	var middle := _shell(edge, 7.0, 0.75)
	inner.next_pass = middle
	middle.next_pass = _shell(UI.INK, 9.0, 0.85)
	r._mat.next_pass = inner
	for k: String in PIVOTS:
		var piv := Node3D.new()
		piv.name = k
		piv.position = PIVOTS[k]
		var mi := MeshInstance3D.new()
		mi.mesh = kits[k].mesh()
		mi.material_override = r._mat
		mi.layers = 2  # The light that only fighters receive
		mi.extra_cull_margin = 0.5
		piv.add_child(mi)
		r.add_child(piv)
		r.limbs[k] = piv
		r._pose[k] = Vector3.ZERO
	r._yaw = deg_to_rad(f.BODY_TURN if f.facing_right else -f.BODY_TURN)
	f.get_node("Model/Body").add_child(r)
	return r

static func _shell(color: Color, px: float, push: float) -> ShaderMaterial:
	var shell := ShaderMaterial.new()
	shell.shader = OUTLINE
	shell.set_shader_parameter("color", color)
	shell.set_shader_parameter("px", px)
	shell.set_shader_parameter("push", push)
	return shell

func flash(v := 1.0) -> void:
	_flash = v

## Only the drawing waits: the fighter is launched on time
func hold_at(place: Vector3) -> void:
	_held_at = place
	_held_for = 0.0

## Floor under the drawn body
func feet() -> Vector3:
	return global_position - Vector3(0, _drop, 0)

func is_held() -> bool:
	return _held_for < HOLD

func _process(delta: float) -> void:
	if fighter == null or fighter.state_machine.current_state == null:
		return
	_t += delta
	_st_t += delta
	var s: String = fighter.state_machine.current_state.name
	if s != _st:
		_st = s
		_st_t = 0.0
		state_changed.emit(s)
	if hold != "":
		s = hold
	var v := fighter.velocity
	var air := not fighter.is_on_floor()
	if _air and not air:
		_squash_v = -clampf(absf(_vy) * 0.55, 2.0, 9.0)
		landed.emit(absf(_vy))
	_air = air
	if air:
		_vy = v.y
	var hs := Vector2(v.x, v.z).length()
	var P := {
		"torso": Vector3.ZERO, "head": Vector3.ZERO, "arm_l": Vector3(-28, 0, -8), "arm_r": Vector3(-34, 0, 8),
		"leg_l": Vector3(-9, 0, -7), "leg_r": Vector3(11, 0, 7),
	}
	var drop := 0.0
	var fast := 20.0
	var reach := 1.0
	var pitch := 0.0
	match s:
		"Idle":
			var b := sin(_t * 4.2)
			P.torso = Vector3(7 + b * 1.6, -10, 0)
			P.head = Vector3(-4 - b, 8, 0)
			P.arm_l.x += b * 5.0
			P.arm_r.x -= b * 5.0
			drop = -0.018 - b * 0.012
		"Run":
			_phase += delta * hs * 1.55
			var c := sin(_phase)
			P.leg_l = Vector3(c * 46, 0, -3)
			P.leg_r = Vector3(-c * 46, 0, 3)
			P.arm_l = Vector3(-c * 52 - 16, 0, -12)
			P.arm_r = Vector3(c * 52 - 16, 0, 12)
			P.torso = Vector3(17, c * 9, 0)
			P.head = Vector3(-10, -c * 6, 0)
			drop = -0.05 + absf(cos(_phase)) * 0.07
		"Jump":
			P.leg_l = Vector3(-62, 0, -4)
			P.leg_r = Vector3(24, 0, 4)
			P.arm_l = Vector3(-150, 0, -18)
			P.arm_r = Vector3(-70, 0, 24)
			P.torso = Vector3(4, 0, 0)
		"Fall":
			P.leg_l = Vector3(-24, 0, -10)
			P.leg_r = Vector3(16, 0, 10)
			P.arm_l = Vector3(-120, 0, -52)
			P.arm_r = Vector3(-110, 0, 52)
			P.torso = Vector3(-4, 0, 0)
			P.head = Vector3(12, 0, 0)
		"Attack":
			fast = 48.0
			if _st_t < 0.09:
				P.torso = Vector3(4, -46, 0)
				P.arm_r = Vector3(48, 0, 26)
				P.arm_l = Vector3(-62, 0, -6)
				P.leg_l = Vector3(-26, 0, -4)
				P.leg_r = Vector3(26, 0, 4)
				reach = 0.9
			else:
				var k := clampf((_st_t - 0.09) / 0.05, 0.0, 1.0)
				var back := smoothstep(0.24, 0.35, _st_t)
				reach = lerpf(1.55 * k + (1.0 - k), 1.0, back)
				P.torso = Vector3(15, 44, 0) * (1.0 - back * 0.6)
				P.arm_r = Vector3(-97, -34, 6)
				P.arm_l = Vector3(38, 0, -24)
				P.leg_l = Vector3(30, 0, -4)
				P.leg_r = Vector3(-44, 0, 4)
				P.head = Vector3(-6, -34, 0) * (1.0 - back * 0.6)
		"Hit":
			fast = 60.0
			P.torso = Vector3(-24, 12, 6)
			P.head = Vector3(-26, 0, -8)
			P.arm_l = Vector3(-96, 0, -40)
			P.arm_r = Vector3(-84, 0, 44)
			P.leg_l = Vector3(-50, 0, -14)
			P.leg_r = Vector3(-18, 0, 16)
			pitch = -clampf(hs * 1.7, 0.0, 34.0)
		"Cast":
			fast = 30.0
			reach = 1.12
			var tremor := Vector3(sin(_t * 40.0) * 2.5, 0, 0)
			for k: String in _cast:
				P[k] = _cast[k]
			P.arm_r += tremor
			P.torso += tremor * 0.4
		"KO":
			fast = 26.0
			pitch = lerpf(-20.0, -86.0, clampf(_st_t / 0.38, 0.0, 1.0))
			P.arm_l = Vector3(-150, 0, -50)
			P.arm_r = Vector3(-130, 0, 56)
			P.leg_l = Vector3(-14, 0, -20)
			P.leg_r = Vector3(6, 0, 20)
			drop = 0.12 * clampf(_st_t / 0.38, 0.0, 1.0)
	var w := 1.0 - exp(-fast * delta)
	for k: String in limbs:
		_pose[k] = _pose[k].lerp(P[k], w)
		limbs[k].rotation_degrees = _pose[k]
	limbs.head.position = PIVOTS.torso + Basis.from_euler(limbs.torso.rotation) * (PIVOTS.head - PIVOTS.torso)
	for a: String in ["arm_l", "arm_r"]:
		limbs[a].position = PIVOTS.torso + Basis.from_euler(limbs.torso.rotation) * (PIVOTS[a] - PIVOTS.torso)
	limbs.arm_r.scale = limbs.arm_r.scale.lerp(Vector3(lerpf(1.0, 0.86, (reach - 1.0) * 1.6), reach, 1.0), w)
	# squash and stretch spring
	_squash_v += (1.0 - _squash) * 420.0 * delta
	_squash_v *= exp(-15.0 * delta)
	_squash = clampf(_squash + _squash_v * delta, 0.62, 1.25)
	var st := _squash * (1.0 + clampf(absf(v.y) * 0.006, 0.0, 0.10) * float(air))
	scale = Vector3(1.0 / sqrt(st), st, 1.0 / sqrt(st))
	_drop = drop
	position = Vector3(0, drop, 0)
	_held_for += delta
	if _held_for < HOLD + HOLD_EXIT:
		var real := global_position
		global_position = (_held_at + Vector3(0, drop, 0)).lerp(real, clampf((_held_for - HOLD) / HOLD_EXIT, 0.0, 1.0))
	_tumble = lerpf(_tumble, pitch, w)
	_yaw = lerp_angle(_yaw, deg_to_rad(fighter.BODY_TURN if fighter.facing_right else -fighter.BODY_TURN),
		1.0 - exp(-18.0 * delta))
	global_basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, deg_to_rad(_tumble)) * Basis.from_scale(scale)
	_flash = maxf(0.0, _flash - delta * 14.0)
	for k: String in limbs:
		var part: MeshInstance3D = limbs[k].get_child(0)
		part.set_instance_shader_parameter("flash", _flash)
		part.set_instance_shader_parameter("floor_y", fighter.global_position.y)
