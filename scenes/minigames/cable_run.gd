extends Node3D
## Cable Run Mini-Game
## Route a cable from point A to B through a maze avoiding obstacles.
## At the end, select the correct connector type for bonus points.
## Teaches: Cable management, connector types, proper routing

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const GRID_W: int = 10
const GRID_H: int = 8
const MOVE_COOLDOWN: float = 0.12
const OBSTACLE_PENALTY: float = -20.0
const FINISH_BONUS: float = 150.0
const CONNECTOR_BONUS: float = 80.0
const CORRECT_CONNECTOR: int = 0  # Index of correct answer — randomized

var _base: Node3D

# Grid: 0=empty, 1=obstacle, 2=start, 3=end
var _grid: Array = []

# Per player
var _player_pos: Dictionary = {}       # { pid: Vector2i }
var _player_path: Dictionary = {}      # { pid: Array[Vector2i] }
var _player_finished: Dictionary = {}  # { pid: bool }
var _player_move_timer: Dictionary = {}
var _player_selecting: Dictionary = {} # { pid: bool } — choosing connector
var _player_connector_idx: Dictionary = {} # { pid: int }

var _connectors: Array[String] = ["RJ45", "SMA", "N-Type", "F-Type"]
var _correct_connector_idx: int = 0
var _start_pos := Vector2i(0, 4)
var _end_pos := Vector2i(9, 4)

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Cable Run"
	_base.concept_taught = "Cable management, connector types"
	_base.duration_seconds = 30.0
	_base.buff_stat = "stability"
	_base.buff_value = 10
	_base.music_index = 2  # Mozart — playful allegro
	add_child(_base)
	_init_draw_overlay()

func _init_draw_overlay() -> void:
	# Overlay construido en _ready (antes estaba en _enter_tree con await — causaba race).
	if _draw_layer == null:
		_draw_layer = CanvasLayer.new()
		_draw_layer.layer = 12
		add_child(_draw_layer)
		_draw_control = _CableDraw.new()
		_draw_control.game = self
		_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
		_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_draw_layer.add_child(_draw_control)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_generate_grid()
	_correct_connector_idx = randi() % _connectors.size()

	for pid in _base.player_ids:
		_player_pos[pid] = _start_pos
		_player_path[pid] = [_start_pos]
		_player_finished[pid] = false
		_player_move_timer[pid] = 0.0
		_player_selecting[pid] = false
		_player_connector_idx[pid] = 0

	_build_environment()

func _generate_grid() -> void:
	_grid.clear()
	for y in range(GRID_H):
		var row: Array = []
		for x in range(GRID_W):
			row.append(0)
		_grid.append(row)

	# Set start and end
	_grid[_start_pos.y][_start_pos.x] = 2
	_grid[_end_pos.y][_end_pos.x] = 3

	# Place random obstacles (30% density, avoid start/end and a clear path)
	for y in range(GRID_H):
		for x in range(GRID_W):
			if _grid[y][x] != 0:
				continue
			# Keep row 4 mostly clear (simple path)
			if y == 4 and randf() < 0.85:
				continue
			if randf() < 0.3:
				_grid[y][x] = 1

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F172A")
	env.ambient_light_color = Color("#06B6D4")
	env.ambient_light_energy = 0.5
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -20, 0)
	sun.light_energy = 0.7
	add_child(sun)

func _process(delta: float) -> void:
	if not _base.is_running:
		return
	_process_inputs(delta)

func _process_inputs(delta: float) -> void:
	for pid in _base.player_ids:
		_player_move_timer[pid] -= delta

	# P1
	if 1 in _base.player_ids and not _player_finished[1]:
		if _player_selecting[1]:
			_process_connector_select(1)
		else:
			_process_movement(1, delta)

	# P2
	if 2 in _base.player_ids and not _player_finished[2]:
		if _player_selecting[2]:
			_process_connector_select_p2(2)
		else:
			_process_movement_p2(2, delta)

func _process_movement(pid: int, _delta: float) -> void:
	if _player_move_timer[pid] > 0:
		return
	var dir := Vector2i.ZERO
	if Input.is_action_pressed("move_left"):
		dir.x = -1
	elif Input.is_action_pressed("move_right"):
		dir.x = 1
	elif Input.is_action_pressed("move_forward"):
		dir.y = -1
	elif Input.is_action_pressed("move_back"):
		dir.y = 1

	if dir != Vector2i.ZERO:
		_try_move(pid, dir)

func _process_movement_p2(pid: int, _delta: float) -> void:
	if _player_move_timer[pid] > 0:
		return
	var dir := Vector2i.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		dir.x = -1
	elif Input.is_key_pressed(KEY_RIGHT):
		dir.x = 1
	elif Input.is_key_pressed(KEY_UP):
		dir.y = -1
	elif Input.is_key_pressed(KEY_DOWN):
		dir.y = 1

	if dir != Vector2i.ZERO:
		_try_move(pid, dir)

func _try_move(pid: int, dir: Vector2i) -> void:
	var new_pos: Vector2i = _player_pos[pid] + dir

	# Bounds check
	if new_pos.x < 0 or new_pos.x >= GRID_W or new_pos.y < 0 or new_pos.y >= GRID_H:
		return

	_player_move_timer[pid] = MOVE_COOLDOWN
	_player_pos[pid] = new_pos
	_player_path[pid].append(new_pos)

	# Check obstacle
	if _grid[new_pos.y][new_pos.x] == 1:
		_base.add_score(pid, OBSTACLE_PENALTY)
		if AudioManager:
			AudioManager.play_sfx("hit_light")
	else:
		if AudioManager:
			AudioManager.play_sfx("align_beep")

	# Check finish
	if new_pos == _end_pos:
		_player_selecting[pid] = true
		_base.add_score(pid, FINISH_BONUS)
		if AudioManager:
			AudioManager.play_sfx("score")

func _process_connector_select(pid: int) -> void:
	if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_forward"):
		_player_connector_idx[pid] = (_player_connector_idx[pid] - 1 + _connectors.size()) % _connectors.size()
		if AudioManager:
			AudioManager.play_sfx("menu_move")
	elif Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("move_back"):
		_player_connector_idx[pid] = (_player_connector_idx[pid] + 1) % _connectors.size()
		if AudioManager:
			AudioManager.play_sfx("menu_move")
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump"):
		_confirm_connector(pid)

var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

func _process_connector_select_p2(pid: int) -> void:
	if _p2_just_pressed(KEY_LEFT) or _p2_just_pressed(KEY_UP):
		_player_connector_idx[pid] = (_player_connector_idx[pid] - 1 + _connectors.size()) % _connectors.size()
		if AudioManager:
			AudioManager.play_sfx("menu_move")
	elif _p2_just_pressed(KEY_RIGHT) or _p2_just_pressed(KEY_DOWN):
		_player_connector_idx[pid] = (_player_connector_idx[pid] + 1) % _connectors.size()
		if AudioManager:
			AudioManager.play_sfx("menu_move")
	elif _p2_just_pressed(KEY_SHIFT) or _p2_just_pressed(KEY_L):
		_confirm_connector(pid)

func _confirm_connector(pid: int) -> void:
	_player_finished[pid] = true
	if _player_connector_idx[pid] == _correct_connector_idx:
		_base.add_score(pid, CONNECTOR_BONUS)
		if AudioManager:
			AudioManager.play_sfx("signal_lock")
		print("[MINI] P%d correct connector! +%.0f bonus" % [pid, CONNECTOR_BONUS])
	else:
		if AudioManager:
			AudioManager.play_sfx("ko")
		print("[MINI] P%d wrong connector!" % pid)

# ═══════════ DRAWING ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

# _enter_tree con await removido — la creación del overlay ahora vive en _init_draw_overlay() llamado desde _ready


class _CableDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var cell: float = 104.0
		var origin := Vector2((area.size.x - cell * game.GRID_W) / 2.0, area.position.y + 40)

		for y in range(game.GRID_H):
			for x in range(game.GRID_W):
				var rect := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-3)
				match game._grid[y][x]:
					0:
						draw_rect(rect, Color(UI.INK, 0.8))
					1:
						draw_rect(rect, Color("#7A1230"))
						draw_line(rect.position + Vector2(28, 28), rect.end - Vector2(28, 28), UI.BAD, 8.0, true)
						draw_line(Vector2(rect.end.x - 28, rect.position.y + 28), Vector2(rect.position.x + 28, rect.end.y - 28), UI.BAD, 8.0, true)
					2:
						draw_rect(rect, Color("#0B6B45"))
						UI.text(self, rect.position + Vector2(4, 60), LocaleManager.t("MG_START"), 28, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 8)
					3:
						draw_rect(rect, Color("#1C4FC4"))
						UI.text(self, rect.position + Vector2(4, 60), LocaleManager.t("MG_END"), 28, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 8)

		for pid in game._base.player_ids:
			# Each cable has its own side of the cell, so one does not hide the other
			var color: Color = UI.player_color(pid)
			var points: PackedVector2Array = []
			for spot in game._player_path[pid]:
				points.append(origin + (Vector2(spot) + Vector2(0.5, 0.36 if pid == 1 else 0.64)) * cell)
			if points.size() > 1:
				draw_polyline(points, UI.INK, 18.0)
				draw_polyline(points, color, 10.0)
			draw_circle(points[-1], 26, UI.INK)
			draw_circle(points[-1], 22, color)
			UI.ink_title(self, points[-1] + Vector2(-22, 10), "P%d" % pid, 26, HORIZONTAL_ALIGNMENT_CENTER, 40)
			if game._player_selecting[pid]:
				_draw_connectors(pid, color, Vector2(28 if pid == 1 else area.size.x - 408, area.position.y + 180))

	## The question at the end of the cable
	func _draw_connectors(pid: int, color: Color, pos: Vector2) -> void:
		UI.card(self, Rect2(pos, Vector2(380, 500)), color)
		UI.title(self, pos + Vector2(20, 54), LocaleManager.t("MG_WHICH_CONNECTOR"), 32, color, HORIZONTAL_ALIGNMENT_LEFT, 340)
		var chosen: int = game._player_connector_idx[pid]
		for i in range(game._connectors.size()):
			var rect := Rect2(pos + Vector2(24, 84 + i * 76), Vector2(332, 64))
			draw_rect(rect, color if i == chosen else Color("#2B1650"))
			if i == chosen:
				UI.ink_title(self, rect.position + Vector2(10, 45), game._connectors[i], 36, HORIZONTAL_ALIGNMENT_CENTER, 312)
			else:
				UI.text(self, rect.position + Vector2(10, 44), game._connectors[i], 32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 312)
		if game._player_finished[pid]:
			var is_right: bool = chosen == game._correct_connector_idx
			UI.title(self, pos + Vector2(20, 456), LocaleManager.t("MG_CORRECT") if is_right else LocaleManager.t("MG_IT_WAS") % game._connectors[game._correct_connector_idx],
				34, UI.GOOD if is_right else UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, 340)
