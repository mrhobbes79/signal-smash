extends Node3D
## The Troubleshooter Mini-Game
## Customer calls with network problems. Diagnose the root cause.
## Read diagnostic clues and select the correct answer from A/B/C/D.
##
## Teaches: Network troubleshooting, diagnostic reading, root cause analysis

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const TOTAL_CASES: int = 5
const CORRECT_POINTS: float = 100.0
const SPEED_BONUS: float = 50.0
const SPEED_THRESHOLD: float = 3.0  # Seconds — answer under this for bonus
const NAV_COOLDOWN: float = 0.2     # Seconds between option changes

var _base: Node3D

# Case data
var _cases: Array[Dictionary] = []
var _current_case: int = -1
var _case_timer: float = 0.0
var _case_active: bool = false
var _case_resolved: bool = false
var _resolve_timer: float = 0.0  # Brief pause between cases

# Per-player state
var _player_selection: Dictionary = {}   # { pid: int } — 0-3 (A/B/C/D)
var _player_answered: Dictionary = {}    # { pid: bool }
var _player_nav_cooldown: Dictionary = {} # { pid: float }

var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

# Feedback
var _last_results: Dictionary = {}  # { pid: { correct: bool, points: float } }

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "The Troubleshooter"
	_base.concept_taught = "Network troubleshooting, diagnostics, root cause analysis"
	_base.duration_seconds = 60.0
	_base.buff_stat = "range"
	_base.buff_value = 15
	_base.music_index = 5
	add_child(_base)

	_build_cases()

## The texts are in the translations: CASE_1_COMPLAINT, CASE_1_CLUE_1...
func _build_cases() -> void:
	_cases = [{"correct": 0}, {"correct": 1}, {"correct": 2}, {"correct": 3}, {"correct": 0}]

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_start_game()

func _start_game() -> void:
	_current_case = -1
	_last_results.clear()
	for pid in _base.player_ids:
		_player_selection[pid] = 0
		_player_answered[pid] = false
		_player_nav_cooldown[pid] = 0.0

	_build_environment()
	_next_case()

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F172A")
	env.ambient_light_color = Color("#22C55E")
	env.ambient_light_energy = 0.3
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 0.6
	add_child(sun)

func _next_case() -> void:
	_current_case += 1
	if _current_case >= TOTAL_CASES:
		return

	_case_timer = 0.0
	_case_active = true
	_case_resolved = false
	_last_results.clear()

	for pid in _base.player_ids:
		_player_selection[pid] = 0
		_player_answered[pid] = false

func _resolve_case() -> void:
	_case_active = false
	_case_resolved = true
	_resolve_timer = 2.5  # Show result for 2.5 seconds

	var case_data: Dictionary = _cases[_current_case]
	for pid in _base.player_ids:
		var sel: int = _player_selection.get(pid, -1)
		var is_correct: bool = sel == case_data["correct"]
		var points: float = 0.0
		if is_correct:
			points = CORRECT_POINTS
			if _case_timer < SPEED_THRESHOLD:
				points += SPEED_BONUS
			_base.add_score(pid, points)
		_last_results[pid] = { "correct": is_correct, "points": points }

func _process(delta: float) -> void:
	if not _base.is_running:
		return

	if _current_case >= TOTAL_CASES:
		return

	if _case_active:
		_case_timer += delta
		_process_inputs(delta)

		# Check if all players answered
		var all_answered: bool = true
		for pid in _base.player_ids:
			if not _player_answered.get(pid, false):
				all_answered = false
				break
		if all_answered:
			_resolve_case()

	elif _case_resolved:
		_resolve_timer -= delta
		if _resolve_timer <= 0.0:
			_next_case()

func _process_inputs(delta: float) -> void:
	# Update cooldowns
	for pid in _base.player_ids:
		if _player_nav_cooldown.get(pid, 0.0) > 0:
			_player_nav_cooldown[pid] -= delta

	# P1 (WASD + J to confirm)
	if 1 in _base.player_ids and not _player_answered.get(1, false):
		if _player_nav_cooldown.get(1, 0.0) <= 0:
			var p1_v: float = Input.get_axis("move_forward", "move_back")  # Inverted: up = previous
			if p1_v < -0.5:
				_player_selection[1] = maxi(_player_selection[1] - 1, 0)
				_player_nav_cooldown[1] = NAV_COOLDOWN
				if AudioManager:
					AudioManager.play_sfx("align_beep")
			elif p1_v > 0.5:
				_player_selection[1] = mini(_player_selection[1] + 1, 3)
				_player_nav_cooldown[1] = NAV_COOLDOWN
				if AudioManager:
					AudioManager.play_sfx("align_beep")
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump"):
			_player_answered[1] = true
			if AudioManager:
				AudioManager.play_sfx("signal_lock")

	# P2 (Arrows + L to confirm)
	if 2 in _base.player_ids and not _player_answered.get(2, false):
		if _p2_just_pressed(KEY_UP):
			_player_selection[2] = maxi(_player_selection[2] - 1, 0)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		elif _p2_just_pressed(KEY_DOWN):
			_player_selection[2] = mini(_player_selection[2] + 1, 3)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if _p2_just_pressed(KEY_SHIFT) or _p2_just_pressed(KEY_L):
			_player_answered[2] = true
			if AudioManager:
				AudioManager.play_sfx("signal_lock")

# ═══════════ DRAWING via CanvasLayer ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _TroubleshootDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _TroubleshootDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		if game._current_case >= game.TOTAL_CASES:
			UI.title(self, Vector2(200, area.get_center().y), LocaleManager.t("MG_CASES_CLOSED"), 100, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 400)
			return
		var case_data: Dictionary = game._cases[game._current_case]
		var key: String = "CASE_%d_" % (game._current_case + 1)

		# What the customer says and what the tools say
		var card := Rect2(30, area.position.y + 20, area.size.x - 60, 330)
		UI.card(self, card, UI.SUN)
		var x: float = card.position.x + 36
		UI.text(self, Vector2(x, card.position.y + 48), LocaleManager.t("MG_CASE_N") % [game._current_case + 1, game.TOTAL_CASES], 30, UI.SOFT)
		UI.title(self, Vector2(x, card.position.y + 108), "\"%s\"" % LocaleManager.t(key + "COMPLAINT"), 42, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 72)
		for i in range(3):
			UI.text(self, Vector2(x + 10, card.position.y + 172 + i * 50), "•  " + LocaleManager.t(key + "CLUE_%d" % (i + 1)), 34, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 1300)
		if game._case_active and game._case_timer < game.SPEED_THRESHOLD:
			UI.title(self, Vector2(x, card.position.y + 48), LocaleManager.t("MG_SPEED_BONUS"), 34, UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, card.size.x - 80)
		if game._case_resolved:
			UI.title(self, Vector2(x, card.end.y + 50), LocaleManager.t(key + "ANSWER"), 36, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 72)

		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var panel := Rect2(30 if pid == 1 else area.size.x / 2.0 + 15, card.end.y + 74, area.size.x / 2.0 - 45, 466)
			UI.card(self, panel, color)
			var is_answered: bool = game._player_answered[pid]
			for i in range(4):
				var option := Rect2(panel.position + Vector2(24, 20 + i * 90), Vector2(panel.size.x - 48, 78))
				var is_selected: bool = i == game._player_selection[pid]
				var is_right: bool = game._case_resolved and i == case_data["correct"]
				var fill: Color = Color("#2B1650")
				if is_right:
					fill = UI.GOOD
				elif is_selected:
					fill = color
				draw_rect(option, fill)
				var string: String = "%s)  %s" % ["ABCD"[i], LocaleManager.t(key + "OPTION_%d" % (i + 1))]
				if is_selected or is_right:
					UI.ink_title(self, option.position + Vector2(24, 54), string, 38, HORIZONTAL_ALIGNMENT_LEFT, option.size.x - 60)
				else:
					UI.text(self, option.position + Vector2(24, 52), string, 34, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, option.size.x - 48)
			var status: String = LocaleManager.t("MG_ANSWERED" if is_answered else "MG_CHOOSE")
			var status_color: Color = UI.GOOD if is_answered else UI.SUN
			if game._case_resolved:
				var result: Dictionary = game._last_results[pid]
				status = "%s  +%d" % [LocaleManager.t("MG_CORRECT"), result["points"]] if result["correct"] else LocaleManager.t("MG_WRONG")
				status_color = UI.GOOD if result["correct"] else UI.BAD
			UI.title(self, panel.position + Vector2(24, 434), status, 38, status_color, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 48)
