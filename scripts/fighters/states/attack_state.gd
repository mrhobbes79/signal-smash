class_name AttackState
extends FighterState
## Fighter performing a basic attack. Activates hitbox for a short window.

const ATTACK_DURATION: float = 0.35
const HITBOX_START: float = 0.1    ## Hitbox activates after this delay
const HITBOX_END: float = 0.25     ## Hitbox deactivates after this time
const ATTACK_DAMAGE: float = 8.0
const ATTACK_KNOCKBACK: float = 3.0
const ATTACK_LUNGE: float = 3.0    ## Forward movement during attack
const WINDUP_LEAN: float = -14.0   ## Degrees the body leans back before the hit...
const HIT_LEAN: float = 26.0       ## ...and forward during it

var _timer: float = 0.0
var _has_hit: bool = false

func enter() -> void:
	_timer = 0.0
	_has_hit = false

	if fighter == null:
		return

	# Attack SFX
	if fighter.has_node("/root/AudioManager"):
		fighter.get_node("/root/AudioManager").play_sfx("hit_heavy", -3.0)

	# Lunge forward
	var lunge_dir: float = 1.0 if fighter.facing_right else -1.0
	fighter.velocity.x += lunge_dir * ATTACK_LUNGE

	# Reset per-target hit tracking
	var hitbox: Area3D = fighter.get_node_or_null("Model/Hitbox")
	if not hitbox:
		hitbox = fighter.get_node_or_null("Hitbox")
	if hitbox:
		hitbox.set_meta("hit_targets", [])

	# Enable hitbox
	_set_hitbox_active(false)

func exit() -> void:
	_set_hitbox_active(false)
	_pose(0.0)

func physics_update(delta: float) -> void:
	if fighter == null:
		return
	_timer += delta

	# Activate hitbox during attack window
	if _timer >= HITBOX_START and _timer <= HITBOX_END:
		_set_hitbox_active(true)
	else:
		_set_hitbox_active(false)

	if _timer < HITBOX_START:
		_pose(WINDUP_LEAN * _timer / HITBOX_START)
	elif _timer <= HITBOX_END:
		_pose(HIT_LEAN, (_timer - HITBOX_START) / (HITBOX_END - HITBOX_START))
	else:
		_pose(HIT_LEAN * (ATTACK_DURATION - _timer) / (ATTACK_DURATION - HITBOX_END))

	# Apply air friction during attack
	fighter.velocity.x *= fighter.AIR_FRICTION

	# Attack finished
	if _timer >= ATTACK_DURATION:
		if fighter.is_on_floor():
			transitioned.emit("idle")
		else:
			transitioned.emit("fall")

func _set_hitbox_active(active: bool) -> void:
	var hitbox: Area3D = fighter.get_node_or_null("Model/Hitbox")
	if not hitbox:
		hitbox = fighter.get_node_or_null("Hitbox")
	if hitbox:
		hitbox.monitoring = active

## Leans the body; `swing` (0 to 1) shows the slash and moves it down while the hitbox is active
func _pose(lean: float, swing: float = -1.0) -> void:
	var body: Node3D = fighter.get_node("Model/Body")
	body.rotation_degrees.x = lean
	var slash: Node3D = body.get_node("Slash")
	slash.visible = swing >= 0.0
	slash.rotation_degrees.x = lerpf(-60.0, 35.0, swing) - lean
	slash.scale = Vector3.ONE * fighter.get_hitbox_scale()
