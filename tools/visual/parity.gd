extends Node
## Plays whole matches with the same key presses and writes the state of both fighters on every physics frame.
## Two versions of the game follow the same rules when their files are equal. Run by parity.sh.
## The clocks of the game that follow real time (hit-stop, hazard cooldown) are moved to frames, or no two runs would match.

const KEYS := [[KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE, KEY_J, KEY_Q, KEY_E], [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SHIFT, KEY_L, KEY_K, KEY_O]]
const FRAMES := 3000

var fight: Node3D
var log: FileAccess
var rng := RandomNumberGenerator.new()
var held := [KEY_NONE, KEY_NONE]
var frame := 0
var stop_frames := 0
var hazard := {}
var hits := 0
var last := [0.0, 0.0]
var seen := {}

func _ready() -> void:
	process_priority = 1000
	process_physics_priority = 1000
	set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	log = FileAccess.open(args[0], FileAccess.WRITE)
	for arena in range(10):
		for pair in [[arena % 4, (arena + 1) % 4]]:
			GameMgr.selected_arena = arena
			GameMgr.p1_char_index = pair[0]
			GameMgr.p2_char_index = pair[1]
			rng.seed = 100 + arena
			seed(1)
			hazard.clear()
			frame = 0
			last = [0.0, 0.0]
			fight = load("res://scenes/fighters/fight_test.tscn").instantiate()
			add_child(fight)
			set_physics_process(true)
			while frame < FRAMES and not fight._match_over:
				await get_tree().physics_frame
			set_physics_process(false)
			for p in 2:
				_key(held[p], false)
				held[p] = KEY_NONE
			fight.free()
			Engine.time_scale = 1.0
			await get_tree().process_frame
	print("PARITY frames logged, hits=%d states=%s" % [hits, seen.keys()])
	log.close()
	get_tree().quit()

func _key(code: Key, pressed: bool) -> void:
	if code == KEY_NONE:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _process(_delta: float) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	if fight._hit_stop_end_ms > 0:  # Three frames instead of 50 ms
		stop_frames += 1
		fight._hit_stop_end_ms = 1 if stop_frames >= 3 else 1 << 60
	else:
		stop_frames = 0

func _physics_process(_delta: float) -> void:
	frame += 1
	var fighters := [fight._fighter1, fight._fighter2]
	for pid in fight._hazard_cooldown.keys():
		if not hazard.has(pid):
			hazard[pid] = frame
		if frame - hazard[pid] < 60:
			fight._hazard_cooldown[pid] = Time.get_ticks_msec() / 1000.0
		else:
			hazard.erase(pid)
			fight._hazard_cooldown.erase(pid)
	if not fight._countdown_active:
		for p in 2:
			_play(p, fighters[p], fighters[1 - p])
	var line: PackedStringArray = [str(GameMgr.selected_arena), str(frame), str(fight._round), str(fight._combo_phase)]
	for p in 2:
		var f: CharacterBody3D = fighters[p]
		var hitbox: Area3D = f.get_node("Model/Hitbox")
		if f.damage_accumulated > last[p]:
			hits += 1
		last[p] = f.damage_accumulated
		seen[str(f.state_machine.current_state.name)] = true
		line.append_array([str(f.global_position), str(f.velocity), str(f.state_machine.current_state.name), "%.4f" % f.damage_accumulated,
			"%.4f" % f.signal_percent, "%.3f" % f.combo_meter, "%.3f" % f.hitstun_timer, "%.3f" % f.special_cooldown,
			str(f.facing_right), str(f.is_invulnerable()), str(hitbox.monitoring), str(hitbox.global_transform)])
	log.store_line("|".join(line))

## Mostly walks to the rival and hits; sometimes jumps, drops, uses the special or the combo
func _play(p: int, me: Node3D, rival: Node3D) -> void:
	if frame % 7 == p:
		_key(held[p], false)
		var away: Vector3 = rival.global_position - me.global_position
		var pick: int = 1 if away.x > 0.0 else 0
		if absf(away.x) < 0.9:
			pick = 3 if away.z > 0.3 else (2 if away.z < -0.3 else -1)
		if rng.randf() < 0.2:
			pick = rng.randi_range(0, 3)
		if absf(me.global_position.x) > 6.5:
			pick = 0 if me.global_position.x > 0.0 else 1
		held[p] = KEYS[p][pick] if pick >= 0 else KEY_NONE
		_key(held[p], true)
	if frame % 11 == p * 5:
		var roll := rng.randf()
		var action := -1
		if roll < 0.45:
			action = 5
		elif roll < 0.65:
			action = 4
		elif roll < 0.72:
			action = 6
		if frame % 900 == 440:
			me.combo_meter = 100.0
		if me.combo_meter >= 100.0:
			action = 7
		if action >= 0:
			_key(KEYS[p][action], true)
			_key(KEYS[p][action], false)
