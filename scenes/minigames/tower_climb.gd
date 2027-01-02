extends Node3D
## Tower Climb Race Mini-Game
## Players race to climb a tower by tapping buttons rhythmically.
## Tap too fast without pause = slip back. Secure harness at checkpoints.
##
## Teaches: Pacing, risk management, checkpoint discipline

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const MAX_HEIGHT: float = 100.0
const CLIMB_AMOUNT: float = 5.0
const SLIP_PENALTY: float = 10.0
const CHECKPOINT_SKIP_PENALTY: float = 15.0
const TAP_COOLDOWN: float = 0.3
const CHECKPOINTS: Array[float] = [25.0, 50.0, 75.0]

var _base: Node3D

# Per player
var _player_height: Dictionary = {}        # { pid: float }
var _player_last_tap: Dictionary = {}      # { pid: float } — time of last tap
var _player_secured: Dictionary = {}       # { pid: Array[bool] } — checkpoint secured flags
var _player_finished: Dictionary = {}      # { pid: bool }
var _player_slip_flash: Dictionary = {}    # { pid: float } — visual flash timer

var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Tower Climb"
	_base.concept_taught = "Pacing, risk management, checkpoint discipline"
	_base.duration_seconds = 45.0
	_base.buff_stat = "speed"
	_base.buff_value = 15
	_base.music_index = 3
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	for pid in _base.player_ids:
		_player_height[pid] = 0.0
		_player_last_tap[pid] = -1.0
		_player_secured[pid] = [false, false, false]
		_player_finished[pid] = false
		_player_slip_flash[pid] = 0.0

func _process(delta: float) -> void:
	if not _base.is_running:
		return
	_process_inputs(delta)
	# Update slip flash timers
	for pid in _base.player_ids:
		if _player_slip_flash[pid] > 0.0:
			_player_slip_flash[pid] -= delta

func _process_inputs(_delta: float) -> void:
	# P1 — confirm = J/attack, action = J/attack alternate (we use attack for confirm, jump for action)
	if 1 in _base.player_ids and not _player_finished[1]:
		if Input.is_action_just_pressed("attack"):
			_try_climb(1)
		if Input.is_action_just_pressed("jump"):
			_try_secure(1)

	# P2 — L to climb, Shift to secure harness
	if 2 in _base.player_ids and not _player_finished[2]:
		if _p2_just_pressed(KEY_L):
			_try_climb(2)
		if _p2_just_pressed(KEY_SHIFT):
			_try_secure(2)

func _try_climb(pid: int) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var last: float = _player_last_tap[pid]
	var elapsed: float = now - last if last >= 0.0 else 999.0

	# Check if tapping too fast (no cooldown respected)
	if elapsed < TAP_COOLDOWN:
		# Slip!
		_player_height[pid] = maxf(_player_height[pid] - SLIP_PENALTY, 0.0)
		_player_slip_flash[pid] = 0.5
		_player_last_tap[pid] = now
		if AudioManager:
			AudioManager.play_sfx("hit_light")
		return

	# Check if skipped a checkpoint (not secured)
	var next_checkpoint_idx: int = _get_next_unsecured_checkpoint(pid)
	if next_checkpoint_idx >= 0:
		var cp_height: float = CHECKPOINTS[next_checkpoint_idx]
		if _player_height[pid] < cp_height and _player_height[pid] + CLIMB_AMOUNT >= cp_height:
			if not _player_secured[pid][next_checkpoint_idx]:
				# Climbing past unsecured checkpoint — slip!
				_player_height[pid] = maxf(_player_height[pid] - CHECKPOINT_SKIP_PENALTY, 0.0)
				_player_slip_flash[pid] = 0.8
				_player_last_tap[pid] = now
				if AudioManager:
					AudioManager.play_sfx("ko")
				return

	# Normal climb
	_player_height[pid] = minf(_player_height[pid] + CLIMB_AMOUNT, MAX_HEIGHT)
	_player_last_tap[pid] = now
	if AudioManager:
		AudioManager.play_sfx("align_beep")

	# Check win
	if _player_height[pid] >= MAX_HEIGHT:
		_player_finished[pid] = true
		_base.add_score(pid, 500.0)
		if AudioManager:
			AudioManager.play_sfx("signal_lock")

func _try_secure(pid: int) -> void:
	# Find nearest unsecured checkpoint within range
	for i in range(CHECKPOINTS.size()):
		if _player_secured[pid][i]:
			continue
		var cp: float = CHECKPOINTS[i]
		# One climb step of reach: the last safe height is a full step below the checkpoint
		if absf(_player_height[pid] - cp) <= CLIMB_AMOUNT:
			_player_secured[pid][i] = true
			_base.add_score(pid, 50.0)
			if AudioManager:
				AudioManager.play_sfx("score")
			return

func _get_next_unsecured_checkpoint(pid: int) -> int:
	for i in range(CHECKPOINTS.size()):
		if not _player_secured[pid][i]:
			return i
	return -1

# ═══════════ DRAWING ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _TowerDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _TowerDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var tower := Vector2(190, area.size.y - 130)
		var bottom: float = area.end.y - 36

		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var x: float = area.size.x * (0.25 if pid == 1 else 0.75) - tower.x / 2.0

			# Lattice tower
			draw_rect(Rect2(x, bottom - tower.y, tower.x, tower.y), Color(UI.INK, 0.75))
			for side in [x, x + tower.x - 12]:
				draw_rect(Rect2(side, bottom - tower.y, 12, tower.y), Color("#E8E3F5"))
			for i in range(8):
				var y: float = bottom - i * tower.y / 8.0
				draw_line(Vector2(x, y), Vector2(x + tower.x, y - tower.y / 8.0), Color("#8E7FB5"), 5.0, true)
				draw_line(Vector2(x + tower.x, y), Vector2(x, y - tower.y / 8.0), Color("#8E7FB5"), 5.0, true)

			# Checkpoints and top
			for i in range(game.CHECKPOINTS.size()):
				var y: float = bottom - game.CHECKPOINTS[i] / game.MAX_HEIGHT * tower.y
				var is_secured: bool = game._player_secured[pid][i]
				var mark: Color = UI.GOOD if is_secured else UI.SUN
				draw_rect(Rect2(x - 16, y - 5, tower.x + 32, 10), mark)
				UI.title(self, Vector2(x + tower.x + 28, y + 12), LocaleManager.t("MG_SECURED" if is_secured else "MG_SECURE_HERE"), 30, mark, HORIZONTAL_ALIGNMENT_LEFT, 250)
			draw_rect(Rect2(x - 16, bottom - tower.y - 6, tower.x + 32, 12), UI.CYAN)
			UI.title(self, Vector2(x + tower.x + 28, bottom - tower.y + 12), LocaleManager.t("MG_TOP"), 34, UI.CYAN)

			var height: float = game._player_height[pid]
			var is_slipping: bool = game._player_slip_flash[pid] > 0.0
			UI.head(self, "RICO" if pid == 1 else "ING. VERO", Vector2(x + tower.x / 2.0, bottom - height / game.MAX_HEIGHT * tower.y), 48, UI.BAD if is_slipping else color)
			UI.title(self, Vector2(x - 300, area.position.y + 130), "%d m" % height, 72, color, HORIZONTAL_ALIGNMENT_RIGHT, 270)
			if is_slipping:
				UI.title(self, Vector2(x - 330, area.position.y + 200), LocaleManager.t("MG_SLIP"), 44, UI.BAD, HORIZONTAL_ALIGNMENT_RIGHT, 300)
			elif game._player_finished[pid]:
				UI.title(self, Vector2(x - 330, area.position.y + 200), LocaleManager.t("MG_ARRIVED"), 44, UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, 300)

		UI.title(self, Vector2(620, area.end.y - 50), LocaleManager.t("MG_RHYTHM"), 40, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 690)
