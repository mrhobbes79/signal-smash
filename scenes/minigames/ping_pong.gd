extends Node3D
## Ping Pong (Packet Pong) Mini-Game
## Classic pong but the ball is a "packet" bouncing between players.
## Ball speed increases each rally. Score when ball passes opponent's paddle.
##
## Teaches: Packet routing, latency, timing

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const PADDLE_SPEED: float = 400.0
const PADDLE_HEIGHT: float = 80.0
const PADDLE_WIDTH: float = 12.0
const BALL_SIZE: float = 10.0
const BALL_START_SPEED: float = 300.0
const BALL_SPEED_INCREMENT: float = 15.0
const BALL_MAX_SPEED: float = 700.0
const FIELD_MARGIN: float = 60.0

var _base: Node3D

# Game state
var _paddle_y: Dictionary = {}    # { pid: float }
var _ball_pos: Vector2 = Vector2.ZERO
var _ball_vel: Vector2 = Vector2.ZERO
var _ball_speed: float = BALL_START_SPEED
var _rally_count: int = 0
var _score_flash: float = 0.0
var _last_scorer: int = 0

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Packet Pong"
	_base.concept_taught = "Packet routing, latency, timing"
	_base.duration_seconds = 30.0
	_base.buff_stat = "speed"
	_base.buff_value = 10
	_base.music_index = 4
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	for pid in _base.player_ids:
		_paddle_y[pid] = 0.0  # Will be set relative to screen center
	_reset_ball(0)

func _reset_ball(direction: int) -> void:
	_ball_pos = Vector2.ZERO  # Center — adjusted in draw
	_ball_speed = BALL_START_SPEED + _rally_count * BALL_SPEED_INCREMENT * 0.5
	_ball_speed = minf(_ball_speed, BALL_MAX_SPEED)
	var angle: float = randf_range(-0.5, 0.5)
	if direction == 0:
		direction = 1 if randf() > 0.5 else -1
	_ball_vel = Vector2(direction * _ball_speed * cos(angle), _ball_speed * sin(angle))
	_rally_count = 0

func _process(delta: float) -> void:
	if not _base.is_running:
		return
	_process_inputs(delta)
	_update_ball(delta)
	if _score_flash > 0.0:
		_score_flash -= delta

func _process_inputs(delta: float) -> void:
	# P1 — WASD vertical
	if 1 in _base.player_ids:
		var v: float = 0.0
		if Input.is_action_pressed("move_forward"):
			v = -1.0
		elif Input.is_action_pressed("move_back"):
			v = 1.0
		_paddle_y[1] += v * PADDLE_SPEED * delta

	# P2 — Arrows vertical
	if 2 in _base.player_ids:
		var v: float = 0.0
		if Input.is_key_pressed(KEY_UP):
			v = -1.0
		elif Input.is_key_pressed(KEY_DOWN):
			v = 1.0
		_paddle_y[2] += v * PADDLE_SPEED * delta

func _update_ball(delta: float) -> void:
	# Ball uses screen-relative coordinates calculated in _draw
	# We store abstract positions and use field dimensions
	_ball_pos += _ball_vel * delta

	# Bounce off top/bottom (field height set to ~500 centered)
	var half_field_h: float = 250.0
	if _ball_pos.y < -half_field_h + BALL_SIZE:
		_ball_pos.y = -half_field_h + BALL_SIZE
		_ball_vel.y = absf(_ball_vel.y)
	elif _ball_pos.y > half_field_h - BALL_SIZE:
		_ball_pos.y = half_field_h - BALL_SIZE
		_ball_vel.y = -absf(_ball_vel.y)

	# Clamp paddles
	for pid in _base.player_ids:
		_paddle_y[pid] = clampf(_paddle_y[pid], -half_field_h + PADDLE_HEIGHT / 2.0, half_field_h - PADDLE_HEIGHT / 2.0)

	# Paddle collision
	var half_field_w: float = 350.0
	var paddle_x_offset: float = half_field_w - 20.0

	# P1 paddle (left)
	if 1 in _base.player_ids:
		if _ball_pos.x < -paddle_x_offset + PADDLE_WIDTH and _ball_vel.x < 0:
			if absf(_ball_pos.y - _paddle_y[1]) < PADDLE_HEIGHT / 2.0:
				_ball_vel.x = absf(_ball_vel.x)
				# Add spin based on where ball hits paddle
				var offset: float = (_ball_pos.y - _paddle_y[1]) / (PADDLE_HEIGHT / 2.0)
				_ball_vel.y += offset * 100.0
				_rally_count += 1
				_ball_speed = minf(_ball_speed + BALL_SPEED_INCREMENT, BALL_MAX_SPEED)
				_ball_vel = _ball_vel.normalized() * _ball_speed
				if AudioManager:
					AudioManager.play_sfx("align_beep")

	# P2 paddle (right)
	if 2 in _base.player_ids:
		if _ball_pos.x > paddle_x_offset - PADDLE_WIDTH and _ball_vel.x > 0:
			if absf(_ball_pos.y - _paddle_y[2]) < PADDLE_HEIGHT / 2.0:
				_ball_vel.x = -absf(_ball_vel.x)
				var offset: float = (_ball_pos.y - _paddle_y[2]) / (PADDLE_HEIGHT / 2.0)
				_ball_vel.y += offset * 100.0
				_rally_count += 1
				_ball_speed = minf(_ball_speed + BALL_SPEED_INCREMENT, BALL_MAX_SPEED)
				_ball_vel = _ball_vel.normalized() * _ball_speed
				if AudioManager:
					AudioManager.play_sfx("align_beep")

	# Score detection
	if _ball_pos.x < -half_field_w - 20:
		# P2 scores
		if 2 in _base.player_ids:
			_base.add_score(2, 100.0)
			_last_scorer = 2
		_score_flash = 0.5
		_reset_ball(-1)
		if AudioManager:
			AudioManager.play_sfx("score")
	elif _ball_pos.x > half_field_w + 20:
		# P1 scores
		if 1 in _base.player_ids:
			_base.add_score(1, 100.0)
			_last_scorer = 1
		_score_flash = 0.5
		_reset_ball(1)
		if AudioManager:
			AudioManager.play_sfx("score")

# ═══════════ DRAWING ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _PongDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _PongDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var field := Rect2(60, area.position.y + 24, area.size.x - 120, area.size.y - 100)
		var center: Vector2 = field.get_center()
		var scale_factor := Vector2(field.size.x / 700.0, field.size.y / 500.0)  # The game runs on a 700 x 500 field

		draw_rect(field, Color(UI.INK, 0.85))
		draw_rect(field, UI.CYAN, false, 6.0)
		draw_dashed_line(Vector2(center.x, field.position.y), Vector2(center.x, field.end.y), Color(UI.TEXT, 0.4), 6.0, 24.0)

		for pid in game._base.player_ids:
			var size := Vector2(28, game.PADDLE_HEIGHT * scale_factor.y)
			var x: float = field.position.x + 24 if pid == 1 else field.end.x - 24 - size.x
			draw_rect(Rect2(x, center.y + game._paddle_y[pid] * scale_factor.y - size.y / 2.0, size.x, size.y), UI.player_color(pid))

		# The packet and its trail
		var ball: Vector2 = center + game._ball_pos * scale_factor
		for i in range(5, 0, -1):
			draw_circle(ball - game._ball_vel.normalized() * i * 20.0, 24.0 - i * 3.5, Color(UI.SUN, 0.5 - i * 0.08))
		draw_circle(ball, 26, UI.INK)
		draw_circle(ball, 21, UI.SUN)

		UI.text(self, Vector2(60, field.end.y + 48), "%s: %d   |   %s: %d%%" % [LocaleManager.t("MG_RALLY"), game._rally_count,
			LocaleManager.t("STAT_SPD"), game._ball_speed / game.BALL_MAX_SPEED * 100.0], 32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, field.size.x)
		if game._score_flash > 0.0:
			UI.title(self, Vector2(300, center.y + 40), LocaleManager.t("MG_POINT") % game._last_scorer, 110, UI.player_color(game._last_scorer), HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 600)
