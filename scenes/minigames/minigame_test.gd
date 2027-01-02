extends Node3D
## SIGNAL SMASH — Mini-Game Select & Test
## Visual grid selection for all mini-games.
## Choosing one shows its goal and controls first; ENTER starts it.
## While playing it draws the score bar and the controls of both players.

const AntennaAlignScene = preload("res://scenes/minigames/antenna_align.tscn")
const SpectrumSniperScene = preload("res://scenes/minigames/spectrum_sniper.tscn")
const CableRunScene = preload("res://scenes/minigames/cable_run.tscn")
const TowerClimbScene = preload("res://scenes/minigames/tower_climb.tscn")
const PingPongScene = preload("res://scenes/minigames/ping_pong.tscn")
const FirewallFrenzyScene = preload("res://scenes/minigames/firewall_frenzy.tscn")
const IPPuzzleScene = preload("res://scenes/minigames/ip_puzzle.tscn")
const WeatherDodgeScene = preload("res://scenes/minigames/weather_dodge.tscn")
const BandwidthAuctionScene = preload("res://scenes/minigames/bandwidth_auction.tscn")
const TroubleshooterScene = preload("res://scenes/minigames/troubleshooter.tscn")
const WiFi7ChannelsScene = preload("res://scenes/minigames/wifi7_channels.tscn")
const CBRSDeployScene = preload("res://scenes/minigames/cbrs_deploy.tscn")
const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")

const UI = preload("res://scenes/ui/ui_kit.gd")

const MINI_COLORS: Array[Color] = [
	Color("#2F6BE0"), Color("#7C3AED"), Color("#0E9F6E"),
	Color("#C2620A"), Color("#0891B2"), Color("#D92B4B"),
	Color("#A21CAF"), Color("#4B5FA8"), Color("#C2410C"),
	Color("#B91C5C"), Color("#0369A1"), Color("#4D7C0F"),
]

const GRID_COLS: int = 4

## Scene path of a mini-game to start right away (set by the Training Academy)
static var autostart_scene: String = ""
var _back_scene: String = "res://scenes/main/main_menu.tscn"
var _input_from: float = 0.0  # Second from which the keys count again

var _scenes: Array = []
var _current_scene_idx: int = 0
var _minigame: Node3D
var _camera: Camera3D
var _selecting: bool = true
var _showing_goal: bool = false  # Goal and controls of the chosen one, before starting
var _unlock_text: String = ""  # New unlocks from the last mini-game
var _time: float = 0.0
var _draw_node: Control
var _select_layer: CanvasLayer  # Grid + opaque background; hidden while playing

func _ready() -> void:
	_scenes = [
		AntennaAlignScene, SpectrumSniperScene, CableRunScene,
		TowerClimbScene, PingPongScene, FirewallFrenzyScene, IPPuzzleScene,
		WeatherDodgeScene, BandwidthAuctionScene, TroubleshooterScene,
		WiFi7ChannelsScene, CBRSDeployScene,
	]
	_build_camera()
	_build_hud()
	for i in range(_scenes.size()):
		if _scenes[i].resource_path == autostart_scene:
			_current_scene_idx = i
			_showing_goal = true
			_back_scene = "res://scenes/main/training_academy.tscn"
	autostart_scene = ""

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 4, 8)
	_camera.rotation_degrees.x = -20
	_camera.fov = 55.0
	_camera.current = true
	add_child(_camera)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	_select_layer = canvas

	_draw_node = _MiniGameSelectDraw.new()
	_draw_node.host = self
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_draw_node)

func _process(delta: float) -> void:
	_time += delta
	if _draw_node:
		_draw_node.queue_redraw()

func _start_minigame() -> void:
	_selecting = false
	_showing_goal = false
	_unlock_text = ""
	_select_layer.visible = false

	# Remove old mini-game if exists
	if _minigame:
		_minigame.queue_free()
		await get_tree().process_frame

	# Create mini-game
	var minigame: Node3D = _scenes[_current_scene_idx].instantiate()
	_minigame = minigame
	add_child(_minigame)
	_build_frame(minigame)

	# Get the MiniGameBase child and connect completion.
	# Buscar por tipo en vez de get_child(0): los minijuegos que usan _enter_tree
	# con call_deferred (cable_run, firewall_frenzy) pueden insertar un CanvasLayer
	# como primer hijo, lo que rompía la conexión y dejaba colgado el flujo.
	await get_tree().process_frame
	# The confirm button that opened the mini-game must not count as its first press
	# Outside the tree there are no frames to wait for: the exported game would never leave this loop
	while is_inside_tree() and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)):
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(minigame) or minigame != _minigame:
		return  # Player left with ESC/R before it started
	var base = null
	for child in _minigame.get_children():
		if child.has_signal("game_completed"):
			base = child
			break
	# Si el minijuego mismo expone la señal (caso de scripts heredando de MiniGameBase)
	if base == null and _minigame.has_signal("game_completed"):
		base = _minigame
	if base:
		base.game_completed.connect(_on_minigame_completed)
	else:
		push_warning("[MinigameTest] No game_completed signal found in %s" % _minigame.name)

	# Start
	var pids: Array[int] = [1, 2]
	_minigame.start(pids)

## Score bar, controls of both players and final result, over the mini-game
func _build_frame(minigame: Node3D) -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 20
	minigame.add_child(canvas)
	var frame := _FrameDraw.new()
	frame.base = minigame.get_children().filter(func(child: Node) -> bool: return child is MiniGameBase)[0]
	frame.key = get_key(_current_scene_idx)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(frame)

## Name of the scene file: the key of the scores, and part of the translation keys
func get_key(index: int) -> String:
	return _scenes[index].resource_path.get_file().get_basename()

func _on_minigame_completed(results: Dictionary) -> void:
	# The saved profile is P1's, as in the fights. The file name is the academy's key.
	Progression.record_minigame_result(get_key(_current_scene_idx),
		results[1]["score"], results[1]["is_winner"])
	_unlock_text = Unlocks.check_unlocks_text()
	_input_from = _time + 0.6  # The last key of the mini-game does not open another one
	_return_to_grid()

func _return_to_grid() -> void:
	_selecting = true
	_select_layer.visible = true
	if _minigame:
		_minigame.queue_free()
		_minigame = null
	if AudioManager:
		AudioManager.stop_music()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _time < _input_from:
		return

	if _showing_goal:
		match event.keycode:
			KEY_ENTER, KEY_SPACE:
				AudioManager.play_sfx("menu_select")
				_start_minigame()
			KEY_ESCAPE:
				_showing_goal = false
	elif _selecting:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_current_scene_idx = (_current_scene_idx - 1 + _scenes.size()) % _scenes.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_RIGHT, KEY_D:
				_current_scene_idx = (_current_scene_idx + 1) % _scenes.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_UP, KEY_W:
				_current_scene_idx = (_current_scene_idx - GRID_COLS + _scenes.size()) % _scenes.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_DOWN, KEY_S:
				_current_scene_idx = (_current_scene_idx + GRID_COLS) % _scenes.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_ENTER, KEY_SPACE:
				if AudioManager:
					AudioManager.play_sfx("menu_select")
				_showing_goal = true
			KEY_ESCAPE:
				get_tree().change_scene_to_file(_back_scene)
	else:
		match event.keycode:
			KEY_ESCAPE, KEY_R:
				_return_to_grid()


class _MiniGameSelectDraw extends Control:
	var host: Node

	func _draw() -> void:
		UI.background(self, host._time)
		if host._showing_goal:
			_draw_goal()
			return
		UI.header(self, LocaleManager.t("MENU_MINIGAME"))
		var card := Vector2(442, 258)
		for i in range(host._scenes.size()):
			var rect := Rect2(Vector2(34 + (i % host.GRID_COLS) * 466, 124 + (i / host.GRID_COLS) * 276), card)
			var is_selected: bool = i == host._current_scene_idx
			var key: String = "MINI_%s_" % host.get_key(i).to_upper()
			draw_rect(Rect2(rect.position + Vector2(8, 8), rect.size), Color(0, 0, 0, 0.4))
			draw_rect(rect, UI.INK)
			draw_rect(Rect2(rect.position, Vector2(card.x, 84)), host.MINI_COLORS[i])
			UI.title(self, rect.position + Vector2(18, 56), LocaleManager.t(key + "NAME"), 36, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, card.x - 40)
			draw_multiline_string(ThemeDB.fallback_font, rect.position + Vector2(18, 122), LocaleManager.t(key + "GOAL"), HORIZONTAL_ALIGNMENT_LEFT, card.x - 36, 24, 4, UI.TEXT)
			if is_selected:
				var grow: float = 6.0 + sin(host._time * 5.0) * 2.0
				draw_rect(rect.grow(grow), UI.INK, false, 14.0)
				draw_rect(rect.grow(grow), UI.SUN, false, 8.0)

		if host._unlock_text:
			UI.panel(self, Rect2(500, 22, 1370, 58), UI.INK, UI.SUN)
			UI.ink_title(self, Vector2(540, 63), host._unlock_text, 34, HORIZONTAL_ALIGNMENT_CENTER, 1290)
		UI.footer(self, [[LocaleManager.t("MINI_GRID_KEYS"), UI.TEXT], [LocaleManager.t("MINI_GRID_PAD"), UI.SOFT]])

	func _draw_goal() -> void:
		var s := get_viewport_rect().size
		var index: int = host._current_scene_idx
		var key: String = host.get_key(index).to_upper()
		UI.panel(self, Rect2(150, 90, s.x - 330, 160), UI.SUN, host.MINI_COLORS[index], 6.0)
		UI.title(self, Vector2(230, 200), LocaleManager.t("MINI_%s_NAME" % key), 100, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 460)

		UI.panel(self, Rect2(130, 280, s.x - 280, 300), UI.CYAN)
		draw_multiline_string(UI.display_font(), Vector2(200, 372), LocaleManager.t("MINI_%s_GOAL" % key), HORIZONTAL_ALIGNMENT_CENTER, s.x - 400, 60, 3, UI.TEXT)

		for pid in [1, 2]:
			var card := Rect2(130 if pid == 1 else s.x / 2.0 + 15, 610, s.x / 2.0 - 145, 130)
			UI.card(self, card, UI.player_color(pid))
			UI.title(self, card.position + Vector2(26, 52), "P%d" % pid, 40, UI.player_color(pid))
			UI.text(self, card.position + Vector2(26, 102), LocaleManager.t("MINI_KEYS_%s_P%d" % [key, pid]), 32, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 52)
		UI.text(self, Vector2(200, 556), "%s: %s" % [LocaleManager.t("MINI_LEARN"), LocaleManager.t("MINI_%s_LEARN" % key)], 32, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, s.x - 400)
		UI.button(self, Rect2(s.x / 2.0 - 420, 810, 820, 110), LocaleManager.t("MINI_START"), true, host._time, 56)
		UI.footer(self, [[LocaleManager.t("MINI_BACK"), UI.TEXT]])


class _FrameDraw extends Control:
	const NAMES: Array[String] = ["RICO", "ING. VERO"]
	var base: MiniGameBase
	var key: String

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if base.scores.is_empty():
			return
		var s := get_viewport_rect().size
		if base.is_finished:
			UI.background(self, Time.get_ticks_msec() / 1000.0)
			_draw_result(s)

		draw_rect(Rect2(0, 0, s.x, UI.MINI_TOP - 10), UI.INK)
		draw_rect(Rect2(0, UI.MINI_TOP - 10, s.x, 5), UI.PINK)
		for pid in [1, 2]:
			var color: Color = UI.player_color(pid)
			var is_left: bool = pid == 1
			UI.head(self, NAMES[pid - 1], Vector2(62 if is_left else s.x - 62, 54), 44, color, not is_left)
			var align := HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT
			UI.title(self, Vector2(124 if is_left else s.x - 624, 44), "P%d %s" % [pid, NAMES[pid - 1]], 30, color, align, 500)
			UI.title(self, Vector2(124 if is_left else s.x - 624, 94), str(roundi(base.scores[pid])), 48, UI.TEXT, align, 500)
		UI.title(self, Vector2(640, 40), LocaleManager.t("MINI_%s_NAME" % key.to_upper()), 28, UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER, 640)
		var seconds: int = ceili(base.time_remaining)
		UI.title(self, Vector2(640, 98), str(seconds), 62, UI.BAD if seconds <= 5 else UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 640)

		draw_rect(Rect2(0, s.y - UI.MINI_BOTTOM, s.x, UI.MINI_BOTTOM), UI.INK)
		var keys: String = "MINI_KEYS_%s_P" % key.to_upper()
		UI.text(self, Vector2(24, s.y - 15), "P1:  " + LocaleManager.t(keys + "1"), 26, UI.P1, HORIZONTAL_ALIGNMENT_LEFT, s.x / 2.0 - 40)
		UI.text(self, Vector2(s.x / 2.0 + 16, s.y - 15), "P2:  " + LocaleManager.t(keys + "2"), 26, UI.P2, HORIZONTAL_ALIGNMENT_RIGHT, s.x / 2.0 - 40)

	func _draw_result(s: Vector2) -> void:
		var is_tie: bool = base.scores[1] == base.scores[2]
		var winner: int = 1 if base.scores[1] > base.scores[2] else 2
		if is_tie:
			UI.title(self, Vector2(160, 560), LocaleManager.t("RESULT_DRAW"), 170, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)
			return
		UI.pose(self, NAMES[winner - 1], "win", Vector2(470, 570), 720)
		UI.title(self, Vector2(800, 520), LocaleManager.t("RESULT_WINS") % NAMES[winner - 1], 130, UI.player_color(winner), HORIZONTAL_ALIGNMENT_CENTER, 1060)
		UI.title(self, Vector2(800, 660), "%d - %d" % [roundi(base.scores[1]), roundi(base.scores[2])], 110, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 1060)
