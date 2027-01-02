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
var play_frames := 0
var out_frames := 0
var hud_frames := 0
var worst := "none"
var calm := {}
var calm_speed := {}

## Runs before the fight: keeps the speed that the storm is about to change, and the hit-stop from ending by the clock
class Before extends Node:
	func _process(_delta: float) -> void:
		var test: Node = get_parent()
		if is_instance_valid(test.fight):
			for f: CharacterBody3D in [test.fight._fighter1, test.fight._fighter2]:
				test.calm_speed[f] = f.velocity.x
			if test.fight._hit_stop_end_ms > 1:  # On a busy machine it could end by the clock before _process() moves it to frames
				test.fight._hit_stop_end_ms = 1 << 60

func _ready() -> void:
	process_priority = 1000
	var before := Before.new()
	before.process_priority = -1000
	add_child(before)
	process_physics_priority = 1000
	set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	VisualQuality.is_auto = false  # On a busy machine it would lower the level, that starts the countdown again
	log = FileAccess.open(args[0], FileAccess.WRITE)
	for weather in 3:
		for arena in range(10):
			await _match(arena, weather)
	print("PARITY matches=30 hits=%d states=%s" % [hits, seen.keys()])
	print("CAMERA in normal play: %d of %d frames with a fighter out of the picture, %d under the HUD bars. Worst: %s" % [out_frames, play_frames, hud_frames, worst])
	log.close()
	get_tree().quit()

func _match(arena: int, weather: int) -> void:
	GameMgr.selected_arena = arena
	GameMgr.selected_weather = weather
	GameMgr.p1_char_index = (arena + weather) % 4
	GameMgr.p2_char_index = (arena + weather + 1) % 4
	rng.seed = 100 + arena + weather * 10
	seed(1)
	hazard.clear()
	frame = 0
	last = [0.0, 0.0]
	fight = load("res://scenes/fighters/fight_test.tscn").instantiate()
	add_child(fight)
	fight._storm_wind_dir = 0.0
	_log_collision()
	set_physics_process(true)
	while frame < FRAMES and not fight._match_over:
		await get_tree().physics_frame
	set_physics_process(false)
	for p in 2:
		_key(held[p], false)
		held[p] = KEY_NONE
	calm_speed.clear()
	fight.free()
	Engine.time_scale = 1.0
	await get_tree().process_frame

## Platforms and hazard: place, size and layer of everything a fighter can touch
func _log_collision() -> void:
	var lines: PackedStringArray = []
	for shape: CollisionShape3D in fight.find_children("*", "CollisionShape3D", true, false):
		var owner_body: CollisionObject3D = shape.get_parent()
		lines.append("COLLISION %d %s layer=%d mask=%d top=%s" % [GameMgr.selected_arena, shape.global_transform, owner_body.collision_layer,
			owner_body.collision_mask, owner_body.get_meta("top_y", "-")] + " size=%s" % [shape.shape.get("size") if shape.shape is BoxShape3D else shape.shape.get("height")])
	lines.sort()
	for line in lines:
		log.store_line(line)

## Out of the picture: the chest of a fighter that nobody launched, still over the arena
func _check_camera(fighters: Array) -> void:
	if fight._countdown_active or fight._combo_attacker or fight._round_over:
		return
	play_frames += 1
	var screen: Vector2 = get_viewport().get_visible_rect().size
	for f: CharacterBody3D in fighters:
		if f.signal_percent <= 0.0 or f.hitstun_timer > 0.0 or f.global_position.y < -1.0 or absf(f.global_position.x) > 9.5:
			calm[f.player_id] = 0
			continue
		if calm.get(f.player_id, 0) == 0 and not f.is_on_floor():  # Launched, and still in the air
			continue
		calm[f.player_id] = calm.get(f.player_id, 0) + 1
		if calm[f.player_id] < 30:  # Coming back from a launch
			continue
		var at: Vector2 = fight._camera.unproject_position(f.global_position + Vector3(0, 0.9, 0))
		if not Rect2(Vector2.ZERO, screen).has_point(at):
			out_frames += 1
			worst = "arena %d, fighter %s, screen %s" % [GameMgr.selected_arena, f.global_position.snapped(Vector3.ONE * 0.1), at.round()]
		elif fight._camera.unproject_position(f.global_position + Vector3(0, 1.7, 0)).y < 132.0:
			hud_frames += 1

func _key(code: Key, pressed: bool) -> void:
	if code == KEY_NONE:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _process(delta: float) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	if fight._hit_stop_end_ms > 0:  # Three frames instead of 50 ms
		stop_frames += 1
		fight._hit_stop_end_ms = 1 if stop_frames >= 3 else 1 << 60
	else:
		stop_frames = 0
	if fight._storm_wind_dir != 0.0 and fight._weather == 2:  # The storm ran this frame
		_replace_wind(delta)
		fight._storm_wind_dir = 0.0

## The storm pushes to the side that the clock of the computer says: here it changes every 300 frames
func _replace_wind(delta: float) -> void:
	for f: CharacterBody3D in [fight._fighter1, fight._fighter2]:
		if not f.is_on_floor():
			var side: float = 1.0 if (frame / 300) % 2 == 0 else -1.0
			f.velocity.x = calm_speed[f] + 0.8 * delta * side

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
	_check_camera(fighters)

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
