extends Node3D
## Spectrum Sniper Mini-Game
## Waterfall spectrum display. Find the cleanest channel and lock in before opponent.
## Channels change every 5 seconds simulating dynamic RF environment.
## Teaches: Spectrum analysis, channel selection, interference

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const NUM_CHANNELS: int = 12
const CHANNEL_CHANGE_INTERVAL: float = 5.0
const LOCK_TIME: float = 1.0  # Hold on channel for 1s to lock
const SCORE_PER_LOCK: float = 100.0

var _base: Node3D
var _channel_noise: Array[float] = []  # Interference level per channel (0=clean, 1=noisy)
var _change_timer: float = 0.0

# Per player
var _player_cursor: Dictionary = {}     # { pid: int } — current channel index
var _player_lock_timer: Dictionary = {} # { pid: float } — time held on current channel
var _player_locked_channel: Dictionary = {} # { pid: int } — last locked channel (-1 = none)
var _player_labels: Dictionary = {}

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Spectrum Sniper"
	_base.concept_taught = "Spectrum analysis, channel selection"
	_base.duration_seconds = 45.0
	_base.buff_stat = "power"
	_base.buff_value = 20
	_base.music_index = 1  # Bach — fugue, analytical
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_randomize_channels()
	_change_timer = CHANNEL_CHANGE_INTERVAL

	for pid in _base.player_ids:
		_player_cursor[pid] = NUM_CHANNELS / 2
		_player_lock_timer[pid] = 0.0
		_player_locked_channel[pid] = -1

	_build_environment()

func _randomize_channels() -> void:
	_channel_noise.clear()
	# Generate noise levels — most channels noisy, 2-3 clean
	for i in range(NUM_CHANNELS):
		_channel_noise.append(randf_range(0.3, 1.0))
	# Make 2-3 channels clean
	var clean_count: int = randi_range(2, 3)
	for c in range(clean_count):
		var idx: int = randi() % NUM_CHANNELS
		_channel_noise[idx] = randf_range(0.0, 0.15)

func _build_environment() -> void:
	# Dark background
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F172A")
	env.ambient_light_color = Color("#06B6D4")
	env.ambient_light_energy = 0.4
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.8
	add_child(sun)

func _process(delta: float) -> void:
	if not _base.is_running:
		return

	# Channel change timer
	_change_timer -= delta
	if _change_timer <= 0.0:
		_randomize_channels()
		_change_timer = CHANNEL_CHANGE_INTERVAL
		# Reset locks
		for pid in _base.player_ids:
			_player_lock_timer[pid] = 0.0
			_player_locked_channel[pid] = -1

	# Process inputs
	_process_inputs(delta)

func _process_inputs(delta: float) -> void:
	# P1
	if 1 in _base.player_ids:
		if Input.is_action_just_pressed("move_left"):
			_player_cursor[1] = maxi(_player_cursor[1] - 1, 0)
			_player_lock_timer[1] = 0.0
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_action_just_pressed("move_right"):
			_player_cursor[1] = mini(_player_cursor[1] + 1, NUM_CHANNELS - 1)
			_player_lock_timer[1] = 0.0
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_action_pressed("attack") or Input.is_action_pressed("jump"):
			_try_lock(1, delta)

	# P2
	if 2 in _base.player_ids:
		if _base._p2_just_pressed(KEY_LEFT):
			_player_cursor[2] = maxi(_player_cursor[2] - 1, 0)
			_player_lock_timer[2] = 0.0
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if _base._p2_just_pressed(KEY_RIGHT):
			_player_cursor[2] = mini(_player_cursor[2] + 1, NUM_CHANNELS - 1)
			_player_lock_timer[2] = 0.0
			if AudioManager:
				AudioManager.play_sfx("align_beep")
		if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_L):
			_try_lock(2, delta)

func _try_lock(pid: int, delta: float) -> void:
	_player_lock_timer[pid] += delta
	if _player_lock_timer[pid] >= LOCK_TIME and _player_locked_channel[pid] != _player_cursor[pid]:
		# Lock successful!
		_player_locked_channel[pid] = _player_cursor[pid]
		var noise: float = _channel_noise[_player_cursor[pid]]
		var quality: float = 1.0 - noise  # Clean channel = high score
		var points: float = SCORE_PER_LOCK * quality
		_base.add_score(pid, points)
		_player_lock_timer[pid] = 0.0
		if AudioManager:
			if quality > 0.7:
				AudioManager.play_sfx("signal_lock")
			else:
				AudioManager.play_sfx("hit_light")
		print("[MINI] P%d locked CH%d — noise: %.0f%%, points: %.0f" % [pid, _player_cursor[pid] + 1, noise * 100, points])

# ═══════════ DRAWING via CanvasLayer ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _SpectrumDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _SpectrumDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var channel_w: float = (area.size.x - 80.0) / game.NUM_CHANNELS
		var graph := Rect2(40, area.position.y + 160, area.size.x - 80, 610)

		# Channel change warning
		if game._change_timer < 1.5:
			UI.title(self, Vector2(200, area.position.y + 46), LocaleManager.t("MG_SHIFTING"), 44, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 400)

		# Tall and red is noisy, short and green is clean
		for i in range(game.NUM_CHANNELS):
			var x: float = graph.position.x + i * channel_w
			var noise: float = game._channel_noise[i]
			var color: Color = UI.GOOD if noise < 0.2 else (UI.SUN if noise < 0.5 else Color("#FF5C6C"))
			var height: float = graph.size.y * clampf(noise + sin(Time.get_ticks_msec() * 0.006 + i * 0.5) * 0.03, 0.03, 1.0)
			draw_rect(Rect2(x + 6, graph.position.y, channel_w - 12, graph.size.y), Color(UI.INK, 0.55))
			draw_rect(Rect2(x + 6, graph.end.y - height, channel_w - 12, height), color)
			UI.text(self, Vector2(x, graph.end.y + 38), "CH %d" % (i + 1), 30, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, channel_w)
			UI.text(self, Vector2(x, graph.end.y + 76), "%d%%" % (noise * 100), 28, color, HORIZONTAL_ALIGNMENT_CENTER, channel_w)

		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var x: float = graph.position.x + game._player_cursor[pid] * channel_w
			var y: float = area.position.y + 12 + pid * 44
			draw_rect(Rect2(x + 4, y, channel_w - 8, 40), color)
			UI.ink_title(self, Vector2(x + 6, y + 32), "P%d" % pid, 32, HORIZONTAL_ALIGNMENT_CENTER, channel_w - 12)
			draw_rect(Rect2(x + 4, y, 4, graph.end.y - y), color)
			draw_rect(Rect2(x + channel_w - 8, y, 4, graph.end.y - y), color)
			# Hold to lock
			var progress: float = game._player_lock_timer[pid] / game.LOCK_TIME
			if progress > 0.0:
				draw_rect(Rect2(x + 14, graph.end.y - 60 + pid * 16, (channel_w - 28) * minf(progress, 1.0), 14), color)
			if game._player_locked_channel[pid] >= 0:
				draw_rect(Rect2(graph.position.x + game._player_locked_channel[pid] * channel_w + 4, graph.end.y + 80 + pid * 12, channel_w - 8, 9), color)
