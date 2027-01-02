extends Node
## Base of the suites in tests/suites/: checks, waits and simulated input.
## Every method whose name starts with "test_" is a test. self_check.gd builds a clean state before each one,
## so a test sets what it needs and never relies on what another one left.

const FIGHT := "res://scenes/fighters/fight_test.tscn"
const GRID := "res://scenes/minigames/minigame_test.tscn"
const CSV := "res://data/localization/messages.csv"
const LANGUAGES := ["en", "es", "pt"]

var label := ""  # suite.test
var checks := 0
var failures := 0

var _keys := {}  # Held down, to release them when the test ends
var _buttons := {}  # { Vector2i(device, button): true }
var _sticks := {}  # { Vector2i(device, axis): true }

func ok(condition: bool, what: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
	print("PASS " if condition else "FAIL %s: " % label, what)
	return condition

# ─── Waits ──────────────────────────────────────────────────────────────

func frames(count := 1) -> void:
	for i in count:
		await get_tree().process_frame

func physics_frames(count := 1) -> void:
	for i in count:
		await get_tree().physics_frame

## Game time, that also runs while the tree is paused
func seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout
	await get_tree().process_frame

## Waits for `condition`. After `limit` seconds of game time it gives up and fails the test
func until(condition: Callable, what: String, limit := 30.0) -> bool:
	var spent := 0.0
	while not condition.call():
		if spent > limit:
			ok(false, "timed out waiting for " + what)
			return false
		await get_tree().process_frame
		spent += get_process_delta_time()
	return true

## Like until(), but by the clock: for work on other threads, that does not follow the frames
func until_clock(condition: Callable, what: String, limit := 120.0) -> bool:
	var from := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - from > limit * 1000.0:
			ok(false, "timed out waiting for " + what)
			return false
		await get_tree().process_frame
	return true

# ─── Keyboard and gamepads ──────────────────────────────────────────────

func key(code: Key, pressed: bool, unicode := 0, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	event.unicode = unicode
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if pressed:
		_keys[code] = true
	else:
		_keys.erase(code)

func tap(code: Key, unicode := 0) -> void:
	key(code, true, unicode)
	await frames(3)
	key(code, false)
	await frames(3)

func taps(codes: Array) -> void:
	for code: Key in codes:
		await tap(code)

## Repeats of a key that stays down, as the system sends them: the first after half a second, then every 33 ms
func repeat(code: Key, time: float) -> void:
	var spent := 0.0
	var next := 0.5
	while spent < time:
		await get_tree().process_frame
		spent += get_process_delta_time()
		if spent >= next:
			next += 0.033
			key(code, true, 0, true)

## The signal that the engine sends when a gamepad comes or goes
func plug(device: int) -> void:
	Input.joy_connection_changed.emit(device, true)
	Input.flush_buffered_events()

func unplug(device: int) -> void:
	Input.joy_connection_changed.emit(device, false)
	Input.flush_buffered_events()

func button(device: int, which: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = which
	event.pressed = pressed
	event.pressure = float(pressed)
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if pressed:
		_buttons[Vector2i(device, which)] = true
	else:
		_buttons.erase(Vector2i(device, which))

func press(device: int, which: JoyButton) -> void:
	await frames()
	button(device, which, true)
	await frames(3)
	button(device, which, false)
	await frames(3)

func stick(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if value != 0.0:
		_sticks[Vector2i(device, axis)] = true
	else:
		_sticks.erase(Vector2i(device, axis))

func release_all() -> void:
	for code: Key in _keys.keys():
		key(code, false)
	for held: Vector2i in _buttons.keys():
		button(held.x, held.y as JoyButton, false)
	for held: Vector2i in _sticks.keys():
		stick(held.x, held.y as JoyAxis, 0.0)

# ─── Scenes ─────────────────────────────────────────────────────────────

func go(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await frames(5)
	return get_tree().current_scene

func scene() -> Node:
	return get_tree().current_scene

func scene_name() -> String:
	var current := get_tree().current_scene
	return current.scene_file_path.get_file().get_basename() if current else ""

## A check: the screen `wanted` shows up within `limit` seconds of game time
func arrives(wanted: String, limit := 10.0) -> bool:
	var spent := 0.0
	while scene_name() != wanted and spent < limit:
		await get_tree().process_frame
		spent += get_process_delta_time()
	await frames(3)
	return ok(scene_name() == wanted, "reaches %s (now %s)" % [wanted, scene_name()])

# ─── Fight ──────────────────────────────────────────────────────────────

## A fight after its countdown
func fight(arena := 0, weather := 0) -> Node:
	GameMgr.selected_arena = arena
	GameMgr.selected_weather = weather
	var stage := await go(FIGHT)
	await until(func() -> bool: return not stage._countdown_active, "the end of the countdown", 10.0)
	return stage

func state(fighter: Node) -> String:
	return str(fighter.state_machine.current_state.name)

## Both fighters as new, four metres apart, in front of the antenna
func ground(stage: Node) -> void:
	for fighter: Node in [stage._fighter1, stage._fighter2]:
		fighter.reset_fighter()
		fighter.hitstun_timer = 0.0
	stage._fighter1.position = Vector3(-2.0, 0.05, 2.5)
	stage._fighter2.position = Vector3(2.0, 0.05, 2.5)
	await seconds(0.4)

## P1 does its FULL SIGNAL COMBO
func full_signal(stage: Node) -> void:
	stage._fighter1.combo_meter = 100.0
	key(KEY_E, true)
	key(KEY_E, false)
	await frames(3)

## Takes `loser` out, and waits for the next round unless that was the last one
func win_round(stage: Node, loser: Node) -> void:
	var played: int = stage._round
	loser.trigger_ko()
	await frames(3)
	if not stage._match_over:
		await until(func() -> bool: return stage._round > played and not stage._countdown_active, "the next round", 15.0)

## One basic attack of `attacker` at a rival `distance` metres to its right (left if negative). True if it hits
func attack_reaches(attacker: Node, target: Node, distance: float) -> bool:
	attacker.position = Vector3(0, 0.05, 2.5)
	target.position = Vector3(distance, 0.05, 2.5)
	attacker.facing_right = distance > 0.0
	attacker.velocity = Vector3.ZERO
	target.velocity = Vector3.ZERO
	await seconds(0.2)
	target.damage_accumulated = 0.0
	target.signal_percent = 100.0
	attacker.position.x = 0.0
	attacker.state_machine._on_state_transition("attack")
	attacker.velocity.x = 0.0
	await seconds(0.45)
	return target.damage_accumulated > 0.0

# ─── Mini-games and texts ───────────────────────────────────────────────

## The grid with mini-game `index` running
func minigame(index: int) -> Node:
	var grid := await go(GRID)
	grid._current_scene_idx = index
	grid._start_minigame()
	await frames(10)
	return grid

func base_of(grid: Node) -> MiniGameBase:
	return grid._minigame.get_children().filter(func(child: Node) -> bool: return child is MiniGameBase)[0]

## [key, en, es, pt] per line of the CSV. An exported pack has no CSV: run.sh passes its path
func csv_rows() -> Array[PackedStringArray]:
	var outside := OS.get_environment("SS_CSV")
	var file := FileAccess.open(outside if outside else CSV, FileAccess.READ)
	var rows: Array[PackedStringArray] = []
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > 1:
			rows.append(row)
	return rows
