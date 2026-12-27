extends Node3D
## Firewall Frenzy Mini-Game
## Packets (green=good, red=bad) stream toward a firewall line.
## Players toggle firewall rules to block/allow packets correctly.
##
## Teaches: Firewall rules, packet filtering, threat assessment

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const LANES_PER_PLAYER: int = 4
const TOTAL_LANES: int = 8
const SPAWN_INTERVAL: float = 0.5
const PACKET_MIN_SPEED: float = 120.0
const PACKET_MAX_SPEED: float = 250.0
const FIREWALL_X_PCT: float = 0.75  # Firewall at 75% across
const CORRECT_BLOCK_PTS: float = 20.0
const CORRECT_ALLOW_PTS: float = 10.0
const WRONG_BLOCK_PTS: float = -15.0
const WRONG_ALLOW_PTS: float = -25.0

var _base: Node3D

# Firewall state per lane: true = blocking, false = allowing
var _firewall_state: Array[bool] = []

# Packets: Array of dictionaries { lane: int, x: float, speed: float, is_bad: bool, active: bool }
var _packets: Array[Dictionary] = []
var _spawn_timers: Array[float] = []

# Per player
var _player_selected_lane: Dictionary = {}  # { pid: int } — relative lane (0-3)

var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Firewall Frenzy"
	_base.concept_taught = "Firewall rules, packet filtering"
	_base.duration_seconds = 45.0
	_base.buff_stat = "stability"
	_base.buff_value = 15
	_base.music_index = 5
	add_child(_base)
	_init_draw_overlay()

func _init_draw_overlay() -> void:
	if _draw_layer == null:
		_draw_layer = CanvasLayer.new()
		_draw_layer.layer = 12
		add_child(_draw_layer)
		_draw_control = _FirewallDraw.new()
		_draw_control.game = self
		_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
		_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_draw_layer.add_child(_draw_control)

func start(player_ids: Array) -> void:
	_base.start(player_ids)

	# Initialize firewall (all lanes blocking by default)
	_firewall_state.clear()
	for i in range(TOTAL_LANES):
		_firewall_state.append(true)

	# Initialize spawn timers
	_spawn_timers.clear()
	for i in range(TOTAL_LANES):
		_spawn_timers.append(randf_range(0.0, SPAWN_INTERVAL))

	_packets.clear()

	for pid in _base.player_ids:
		_player_selected_lane[pid] = 0

func _process(delta: float) -> void:
	if not _base.is_running:
		return
	_process_inputs(delta)
	_update_packets(delta)
	_spawn_packets(delta)

func _process_inputs(_delta: float) -> void:
	# P1 — manages lanes 0-3 (top half)
	if 1 in _base.player_ids:
		if Input.is_action_just_pressed("move_forward"):
			_player_selected_lane[1] = maxi(_player_selected_lane[1] - 1, 0)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_action_just_pressed("move_back"):
			_player_selected_lane[1] = mini(_player_selected_lane[1] + 1, LANES_PER_PLAYER - 1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump"):
			var lane: int = _player_selected_lane[1]
			_firewall_state[lane] = not _firewall_state[lane]
			if AudioManager:
				AudioManager.play_sfx("menu_move")

	# P2 — manages lanes 4-7 (bottom half)
	if 2 in _base.player_ids:
		if _p2_just_pressed(KEY_UP):
			_player_selected_lane[2] = maxi(_player_selected_lane[2] - 1, 0)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if _p2_just_pressed(KEY_DOWN):
			_player_selected_lane[2] = mini(_player_selected_lane[2] + 1, LANES_PER_PLAYER - 1)
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if _p2_just_pressed(KEY_L) or _p2_just_pressed(KEY_SHIFT):
			var lane: int = LANES_PER_PLAYER + _player_selected_lane[2]
			_firewall_state[lane] = not _firewall_state[lane]
			if AudioManager:
				AudioManager.play_sfx("menu_move")

func _spawn_packets(delta: float) -> void:
	# Cap total packets to prevent unbounded growth
	if _packets.size() >= 200:
		return
	for i in range(TOTAL_LANES):
		_spawn_timers[i] -= delta
		if _spawn_timers[i] <= 0.0:
			_spawn_timers[i] = SPAWN_INTERVAL + randf_range(-0.1, 0.2)
			var packet: Dictionary = {
				"lane": i,
				"x": 0.0,  # Start from left edge
				"speed": randf_range(PACKET_MIN_SPEED, PACKET_MAX_SPEED),
				"is_bad": randf() < 0.45,  # 45% chance of bad packet
				"active": true,
				"scored": false
			}
			_packets.append(packet)

func _update_packets(delta: float) -> void:
	var firewall_x: float = FIREWALL_X_PCT
	var packets_to_remove: Array[int] = []

	for i in range(_packets.size()):
		var pkt: Dictionary = _packets[i]
		if not pkt["active"]:
			continue

		pkt["x"] += pkt["speed"] * delta / 1000.0  # Normalize to 0-1 range

		# Check firewall collision
		if pkt["x"] >= firewall_x and not pkt["scored"]:
			pkt["scored"] = true
			var lane: int = pkt["lane"]
			var is_blocking: bool = _firewall_state[lane]
			var is_bad: bool = pkt["is_bad"]
			var owner_pid: int = 1 if lane < LANES_PER_PLAYER else 2

			if owner_pid in _base.player_ids:
				if is_blocking:
					if is_bad:
						_base.add_score(owner_pid, CORRECT_BLOCK_PTS)
						if AudioManager:
							AudioManager.play_sfx("score")
					else:
						_base.add_score(owner_pid, WRONG_BLOCK_PTS)
						if AudioManager:
							AudioManager.play_sfx("hit_light")
					pkt["active"] = false
				else:
					if is_bad:
						_base.add_score(owner_pid, WRONG_ALLOW_PTS)
						if AudioManager:
							AudioManager.play_sfx("ko")
					else:
						_base.add_score(owner_pid, CORRECT_ALLOW_PTS)

		# Remove if past right edge
		if pkt["x"] > 1.2:
			pkt["active"] = false

		_packets[i] = pkt

	# Clean up inactive packets periodically
	if Engine.get_physics_frames() % 60 == 0:
		var active_packets: Array[Dictionary] = []
		for pkt in _packets:
			if pkt["active"]:
				active_packets.append(pkt)
		_packets = active_packets

# ═══════════ DRAWING ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

# _enter_tree con await removido — el overlay se construye en _init_draw_overlay() llamado desde _ready


class _FirewallDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var field := Rect2(30, area.position.y + 20, area.size.x - 60, area.size.y - 40)
		var lane_h: float = field.size.y / game.TOTAL_LANES
		var wall_x: float = field.position.x + field.size.x * game.FIREWALL_X_PCT

		for i in range(game.TOTAL_LANES):
			var pid: int = 1 if i < game.LANES_PER_PLAYER else 2
			var color: Color = UI.player_color(pid)
			var lane := Rect2(field.position.x, field.position.y + i * lane_h + 3, field.size.x, lane_h - 6)
			var is_selected: bool = game._player_selected_lane[pid] == i % game.LANES_PER_PLAYER
			var is_blocking: bool = game._firewall_state[i]
			draw_rect(lane, Color(UI.INK, 0.85))
			draw_rect(Rect2(lane.position, Vector2(12, lane.size.y)), color)

			# The wall of the lane says what it does
			var wall := Rect2(wall_x, lane.position.y, 250, lane.size.y)
			draw_rect(wall, Color("#7A1230") if is_blocking else Color("#0B6B45"))
			UI.title(self, wall.position + Vector2(16, lane_h / 2.0 + 10), LocaleManager.t("MG_BLOCKS" if is_blocking else "MG_ALLOWS"), 34, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 210)
			if is_selected:
				draw_rect(wall.grow(2), color, false, 8.0)
				UI.title(self, Vector2(wall.end.x + 16, wall.position.y + lane_h / 2.0 + 14), "◀ P%d" % pid, 40, color)

		for packet in game._packets:
			if packet["active"]:
				var size: float = lane_h * 0.62
				var center := Vector2(field.position.x + packet["x"] * field.size.x, field.position.y + (packet["lane"] + 0.5) * lane_h)
				if center.x > field.end.x - size:
					continue
				var is_bad: bool = packet["is_bad"]
				var rect := Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size))
				draw_rect(rect, UI.INK)
				draw_rect(rect.grow(-5), Color("#FF5C6C") if is_bad else UI.GOOD)
				# The shape tells them apart without the color
				if is_bad:
					draw_line(center - Vector2(15, 15), center + Vector2(15, 15), UI.INK, 9.0)
					draw_line(center + Vector2(-15, 15), center + Vector2(15, -15), UI.INK, 9.0)
				else:
					draw_polyline(PackedVector2Array([center + Vector2(-17, 0), center + Vector2(-5, 14), center + Vector2(18, -14)]), UI.INK, 9.0)
