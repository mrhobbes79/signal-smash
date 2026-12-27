extends Node
## InputManager — Autoload for controller detection and player assignment.
## Detects connected gamepads and assigns them to player slots.
## Supports hot-plug (connect/disconnect during gameplay).

signal controller_connected(device_id: int, player_slot: int)
signal controller_disconnected(device_id: int, player_slot: int)

## Player slots: { slot_index: device_id } — -1 = keyboard, 0+ = gamepad
var player_devices: Dictionary = {
	0: -1,   # P1: keyboard by default
	1: -1,   # P2: keyboard (arrows) by default
	2: -1,   # P3: unassigned
	3: -1,   # P4: unassigned
}

var _connected_joypads: Array[int] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # Gamepads must also drive menus while paused
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# Scan already-connected controllers
	_scan_controllers()
	print("[INPUT] InputManager initialized. Controllers: %d" % _connected_joypads.size())

func _scan_controllers() -> void:
	_connected_joypads.clear()
	for device_id in Input.get_connected_joypads():
		_connected_joypads.append(device_id)
		_auto_assign(device_id)
	_print_assignments()

func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		print("[INPUT] Controller connected: device %d — %s" % [device_id, Input.get_joy_name(device_id)])
		if device_id not in _connected_joypads:
			_connected_joypads.append(device_id)
		_auto_assign(device_id)
	else:
		print("[INPUT] Controller disconnected: device %d" % device_id)
		_connected_joypads.erase(device_id)
		_release_menu_keys(device_id)
		_unassign(device_id)
	_print_assignments()

func _auto_assign(device_id: int) -> void:
	# Skip if this device is already assigned to a slot
	if device_id in player_devices.values():
		return
	# First gamepad goes to P2, second to P1; P3/P4 do not exist in the fight yet
	for slot in [1, 0]:
		if player_devices[slot] == -1:
			player_devices[slot] = device_id
			controller_connected.emit(device_id, slot)
			print("[INPUT] Assigned device %d to P%d" % [device_id, slot + 1])
			return

func _unassign(device_id: int) -> void:
	for slot in range(4):
		if player_devices[slot] == device_id:
			player_devices[slot] = -1
			controller_disconnected.emit(device_id, slot)
			print("[INPUT] Unassigned device %d from P%d" % [device_id, slot + 1])

func assign_device(slot: int, device_id: int) -> void:
	if slot >= 0 and slot < 4:
		player_devices[slot] = device_id
		print("[INPUT] Manual assign: device %d → P%d" % [device_id, slot + 1])

func get_device(slot: int) -> int:
	return player_devices.get(slot, -1)

func get_connected_count() -> int:
	return _connected_joypads.size()

func get_controller_name(device_id: int) -> String:
	if device_id < 0:
		return "Keyboard"
	return Input.get_joy_name(device_id)

func _print_assignments() -> void:
	for slot in range(4):
		var dev: int = player_devices[slot]
		var name: String = "Keyboard" if dev < 0 else Input.get_joy_name(dev)
		print("[INPUT]   P%d → %s (device %d)" % [slot + 1, name, dev])

# ─── Gamepad → menu keys ────────────────────────────────────────────────
# Menus only read the keyboard, so each gamepad presses its player's keys.

const STICK_PRESS: float = 0.5
const STICK_RELEASE: float = 0.3

## The fight reads gamepads directly and turns this off. Releases always go through.
var menu_input_enabled: bool = true

## With a single gamepad (P2), the selection screens let it choose for P1 once P2 is ready
var lone_pad_as_p1: bool = false

func has_lone_pad() -> bool:
	return player_devices[0] == -1 and player_devices[1] != -1

var _held_menu_keys: Dictionary = {}  # { device_id: { source: Array of keycodes } }

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_set_menu_source(event.device, "button%d" % event.button_index, event.pressed,
			_get_menu_keys(event.device, event.button_index))
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var horizontal: bool = event.axis == JOY_AXIS_LEFT_X
		_set_stick_source(event.device, JOY_BUTTON_DPAD_LEFT if horizontal else JOY_BUTTON_DPAD_UP, -event.axis_value)
		_set_stick_source(event.device, JOY_BUTTON_DPAD_RIGHT if horizontal else JOY_BUTTON_DPAD_DOWN, event.axis_value)

func _set_stick_source(device_id: int, dpad_button: int, value: float) -> void:
	if value > STICK_PRESS or value < STICK_RELEASE:
		_set_menu_source(device_id, "stick%d" % dpad_button, value > STICK_PRESS,
			_get_menu_keys(device_id, dpad_button))

func _set_menu_source(device_id: int, source: String, pressed: bool, keys: Array) -> void:
	var held: Dictionary = _held_menu_keys.get_or_add(device_id, {})
	if pressed and menu_input_enabled and source not in held:
		held[source] = keys
		_send_keys(keys, true)
	elif not pressed and source in held:
		_send_keys(held[source], false)
		held.erase(source)

func _get_menu_keys(device_id: int, button: int) -> Array:
	var is_p1: bool = player_devices[0] == device_id or (lone_pad_as_p1 and has_lone_pad())
	if not is_p1 and player_devices[1] != device_id:
		return []  # Unassigned gamepad
	match button:
		JOY_BUTTON_DPAD_UP: return [KEY_W] if is_p1 else [KEY_UP]
		JOY_BUTTON_DPAD_DOWN: return [KEY_S] if is_p1 else [KEY_DOWN]
		JOY_BUTTON_DPAD_LEFT: return [KEY_A] if is_p1 else [KEY_LEFT]
		JOY_BUTTON_DPAD_RIGHT: return [KEY_D] if is_p1 else [KEY_RIGHT]
		# ENTER before SHIFT: SHIFT can be the one that leaves the screen
		JOY_BUTTON_A: return [KEY_SPACE] if is_p1 else [KEY_ENTER, KEY_SHIFT]
		JOY_BUTTON_X: return [KEY_J] if is_p1 else [KEY_L]  # Mini-game action
		JOY_BUTTON_B: return [KEY_ESCAPE]
		JOY_BUTTON_Y: return [KEY_Q] if is_p1 else [KEY_K]  # Special, for the tutorial
		JOY_BUTTON_LEFT_SHOULDER: return [KEY_PAGEUP]  # Weather
		JOY_BUTTON_RIGHT_SHOULDER: return [KEY_PAGEDOWN]
		JOY_BUTTON_START: return [KEY_ENTER]
	return []

func _send_keys(keys: Array, pressed: bool) -> void:
	for keycode in keys:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)

func _release_menu_keys(device_id: int) -> void:
	for keys in _held_menu_keys.get(device_id, {}).values():
		_send_keys(keys, false)
	_held_menu_keys.erase(device_id)
