extends Node3D
## IP Puzzle Mini-Game
## Players assemble correct IP addresses from number blocks.
## Navigate octets with horizontal, adjust values with vertical, submit with confirm.
##
## Teaches: IP addressing, subnetting, CIDR notation

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const CORRECT_PTS: float = 100.0
const WRONG_PTS: float = -20.0
const TOTAL_PUZZLES: int = 5
const OCTET_MIN: int = 0
const OCTET_MAX: int = 255
const VALUE_CHANGE_COOLDOWN: float = 0.05
const HOLD_REPEAT_DELAY: float = 0.25  # Before a held key starts repeating
const HOLD_FAST_AFTER: float = 0.6     # From here a held key jumps to the next multiple of 10

var _base: Node3D

# Puzzle definitions: { target: "display string", octets: [int, int, int, int], cidr: int }
var _puzzles: Array[Dictionary] = []
var _current_puzzle: int = 0

# Per player
var _player_octets: Dictionary = {}          # { pid: [int, int, int, int] }
var _player_selected_octet: Dictionary = {}  # { pid: int } — 0-3
var _player_puzzle_index: Dictionary = {}    # { pid: int }
var _player_completed: Dictionary = {}       # { pid: int } — count of completed puzzles
var _player_value_timer: Dictionary = {}     # { pid: float }
var _player_hold_time: Dictionary = {}       # { pid: float } — how long up/down has been held
var _player_hold_dir: Dictionary = {}        # { pid: int } — 1, -1, or 0 when released
var _player_flash: Dictionary = {}           # { pid: float } — feedback flash
var _player_flash_color: Dictionary = {}     # { pid: Color }

var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "IP Puzzle"
	_base.concept_taught = "IP addressing, subnetting, CIDR notation"
	_base.duration_seconds = 30.0
	_base.buff_stat = "range"
	_base.buff_value = 10
	_base.music_index = 6
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_generate_puzzles()

	for pid in _base.player_ids:
		_player_octets[pid] = [0, 0, 0, 0]
		_player_selected_octet[pid] = 0
		_player_puzzle_index[pid] = 0
		_player_completed[pid] = 0
		_player_value_timer[pid] = 0.0
		_player_hold_time[pid] = 0.0
		_player_hold_dir[pid] = 0
		_player_flash[pid] = 0.0
		_player_flash_color[pid] = Color.WHITE

func _generate_puzzles() -> void:
	_puzzles.clear()

	# Puzzle 1: Simple Class C network
	_puzzles.append({
		"display": "192.168.1.0/24",
		"octets": [192, 168, 1, 0],
		"hint": "MG_HINT_HOME"
	})

	# Puzzle 2: Another Class C
	_puzzles.append({
		"display": "10.0.0.1/8",
		"octets": [10, 0, 0, 1],
		"hint": "MG_HINT_CLASS_A"
	})

	# Puzzle 3: Subnet gateway
	_puzzles.append({
		"display": "172.16.50.1/16",
		"octets": [172, 16, 50, 1],
		"hint": "MG_HINT_CLASS_B"
	})

	# Puzzle 4: Specific subnet
	_puzzles.append({
		"display": "192.168.100.128/25",
		"octets": [192, 168, 100, 128],
		"hint": "MG_HINT_MASK"
	})

	# Puzzle 5: Tricky subnet
	_puzzles.append({
		"display": "10.255.255.254/8",
		"octets": [10, 255, 255, 254],
		"hint": "MG_HINT_LAST"
	})

func _process(delta: float) -> void:
	if not _base.is_running:
		return
	_process_inputs(delta)
	# Update flash timers
	for pid in _base.player_ids:
		if _player_flash[pid] > 0.0:
			_player_flash[pid] -= delta

func _process_inputs(delta: float) -> void:
	# P1
	if 1 in _base.player_ids:
		if Input.is_action_just_pressed("move_left"):
			_select_octet(1, -1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_action_just_pressed("move_right"):
			_select_octet(1, 1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		_hold_value(1, int(Input.is_action_pressed("move_forward")) - int(Input.is_action_pressed("move_back")), delta)
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump"):
			_submit_answer(1)

	# P2
	if 2 in _base.player_ids:
		if _p2_just_pressed(KEY_LEFT):
			_select_octet(2, -1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if _p2_just_pressed(KEY_RIGHT):
			_select_octet(2, 1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		_hold_value(2, int(Input.is_key_pressed(KEY_UP)) - int(Input.is_key_pressed(KEY_DOWN)), delta)
		if _p2_just_pressed(KEY_L) or _p2_just_pressed(KEY_SHIFT):
			_submit_answer(2)

func _select_octet(pid: int, direction: int) -> void:
	_player_selected_octet[pid] = clampi(_player_selected_octet[pid] + direction, 0, 3)
	_player_hold_dir[pid] = 0  # A key still held starts slow again on the new octet

## A tap moves exactly 1. Holding repeats by 1, then by tens.
func _hold_value(pid: int, direction: int, delta: float) -> void:
	if direction != _player_hold_dir[pid]:
		_player_hold_dir[pid] = direction
		_player_hold_time[pid] = 0.0
		_player_value_timer[pid] = HOLD_REPEAT_DELAY
		_adjust_octet(pid, direction)
		return
	if direction == 0:
		return
	_player_hold_time[pid] += delta
	_player_value_timer[pid] -= delta
	if _player_value_timer[pid] > 0.0:
		return
	_player_value_timer[pid] = VALUE_CHANGE_COOLDOWN
	var step: int = 1
	if _player_hold_time[pid] >= HOLD_FAST_AFTER:
		var value: int = _player_octets[pid][_player_selected_octet[pid]]
		step = 10 - posmod(value * direction, 10)
	_adjust_octet(pid, direction * step)

func _adjust_octet(pid: int, direction: int) -> void:
	var idx: int = _player_selected_octet[pid]
	var octets: Array = _player_octets[pid]
	octets[idx] = clampi(octets[idx] + direction, OCTET_MIN, OCTET_MAX)
	_player_octets[pid] = octets

func _submit_answer(pid: int) -> void:
	var puzzle_idx: int = _player_puzzle_index[pid]
	if puzzle_idx >= TOTAL_PUZZLES:
		return  # Already done all puzzles

	var puzzle: Dictionary = _puzzles[puzzle_idx]
	var target: Array = puzzle["octets"]
	var player_answer: Array = _player_octets[pid]

	var correct: bool = true
	for i in range(4):
		if player_answer[i] != target[i]:
			correct = false
			break

	if correct:
		_base.add_score(pid, CORRECT_PTS)
		_player_completed[pid] += 1
		_player_puzzle_index[pid] += 1
		_player_flash[pid] = 0.8
		_player_flash_color[pid] = Color("#22C55E")
		# Reset octets for next puzzle
		_player_octets[pid] = [0, 0, 0, 0]
		_player_selected_octet[pid] = 0
		if AudioManager:
			AudioManager.play_sfx("signal_lock")
	else:
		_base.add_score(pid, WRONG_PTS)
		_player_flash[pid] = 0.5
		_player_flash_color[pid] = Color("#EF4444")
		if AudioManager:
			AudioManager.play_sfx("hit_light")

# ═══════════ DRAWING ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _IPDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _IPDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var card := Rect2(30 if pid == 1 else area.size.x / 2.0 + 15, area.position.y + 24, area.size.x / 2.0 - 45, area.size.y - 60)
			var x: float = card.position.x + 40
			var width: float = card.size.x - 80
			var y: float = card.position.y
			UI.card(self, card, color)

			var index: int = game._player_puzzle_index[pid]
			if index >= game.TOTAL_PUZZLES:
				UI.title(self, Vector2(x, y + 330), LocaleManager.t("MG_ALL_DONE"), 64, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, width)
				continue
			UI.text(self, Vector2(x, y + 60), LocaleManager.t("MG_ADDRESS_N") % [index + 1, game.TOTAL_PUZZLES], 32, UI.SOFT)
			UI.title(self, Vector2(x, y + 160), game._puzzles[index]["display"], 76, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, width)
			UI.text(self, Vector2(x, y + 214), LocaleManager.t(game._puzzles[index]["hint"]), 30, UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER, width)

			var box := Vector2(184, 150)
			for i in range(4):
				var rect := Rect2(Vector2(x + 7 + i * 215, y + 340), box)
				var is_selected: bool = i == game._player_selected_octet[pid]
				draw_rect(rect, color if is_selected else Color("#2B1650"))
				var value: String = str(game._player_octets[pid][i])
				if is_selected:
					UI.ink_title(self, rect.position + Vector2(8, 102), value, 76, HORIZONTAL_ALIGNMENT_CENTER, box.x - 24)
					UI.title(self, rect.position + Vector2(0, -18), "▲", 44, color, HORIZONTAL_ALIGNMENT_CENTER, box.x)
					UI.title(self, rect.position + Vector2(0, box.y + 48), "▼", 44, color, HORIZONTAL_ALIGNMENT_CENTER, box.x)
				else:
					UI.title(self, rect.position + Vector2(8, 98), value, 68, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, box.x - 24)
				if i < 3:
					draw_circle(rect.end + Vector2(16, -14), 8, UI.TEXT)

			if game._player_flash[pid] > 0.0:
				var is_right: bool = game._player_flash_color[pid] == Color("#22C55E")
				UI.title(self, Vector2(x, y + 700), LocaleManager.t("MG_CORRECT" if is_right else "MG_WRONG"), 72, UI.GOOD if is_right else UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, width)
