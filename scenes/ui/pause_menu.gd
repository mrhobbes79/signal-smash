extends CanvasLayer
## Pause menu of the fight. Works while the tree is paused, with the keys of both players or a gamepad.

const UI = preload("res://scenes/ui/ui_kit.gd")
const OptionsPanel = preload("res://scenes/ui/options_panel.gd")

const OPTIONS: Array[String] = ["PAUSE_RESUME", "PAUSE_CONTROLS", "MENU_OPTIONS", "PAUSE_EXIT"]
## Action, P1 keys, P2 keys, gamepad. What is not a translation key is shown as it is
const CONTROLS: Array[Array] = [
	["ACTION_MOVE", "W A S D", "↑ ↓ ← →", "PAD_STICK"],
	["ACTION_JUMP", "KEY_SPACE_NAME", "SHIFT", "A"],
	["ACTION_ATTACK", "J", "L / CTRL", "X"],
	["ACTION_SPECIAL", "Q", "K", "Y"],
	["ACTION_COMBO", "E", "O", "B"],
	["ACTION_DROP", "S", "↓", "PAD_DOWN"],
	["ACTION_PAUSE", "ESC", "ESC", "START"],
]

var _selected: int = 0
var _showing_controls: bool = false
var _time: float = 0.0
var _draw_node: Control
var _options := OptionsPanel.new()

func _ready() -> void:
	layer = 30
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw_node = _PauseDraw.new()
	_draw_node.menu = self
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw_node)
	add_child(_options)

func _exit_tree() -> void:
	get_tree().paused = false

func _process(delta: float) -> void:
	_time += delta
	if visible:
		_draw_node.queue_redraw()

func open() -> void:
	_selected = 0
	_showing_controls = false
	_options.visible = false
	visible = true
	get_tree().paused = true
	Engine.time_scale = 1.0  # A hit-stop would slow the menu down
	InputManager.menu_input_enabled = true
	AudioManager.play_sfx("menu_select")

func _close() -> void:
	visible = false
	InputManager.menu_input_enabled = false
	# The button that closed the menu sends more keys this frame: they must not reach the fighters
	for i in 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return  # _exit_tree() has let the game go on
	get_tree().paused = false

func _input(event: InputEvent) -> void:
	if not get_tree().paused:
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()  # Otherwise it would also arrive as ENTER
		if event.pressed and visible:
			_close()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and visible:
			_handle_key(event.keycode)

func _handle_key(keycode: Key) -> void:
	if _options.visible:
		_options.handle_key(keycode)
		return
	if _showing_controls:
		if keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_showing_controls = false
			AudioManager.play_sfx("menu_back")
		return
	match keycode:
		KEY_UP, KEY_W:
			_selected = (_selected - 1 + OPTIONS.size()) % OPTIONS.size()
			AudioManager.play_sfx("menu_move")
		KEY_DOWN, KEY_S:
			_selected = (_selected + 1) % OPTIONS.size()
			AudioManager.play_sfx("menu_move")
		KEY_ESCAPE:
			_close()
		KEY_ENTER, KEY_SPACE:
			AudioManager.play_sfx("menu_select")
			match OPTIONS[_selected]:
				"PAUSE_RESUME":
					_close()
				"PAUSE_CONTROLS":
					_showing_controls = true
				"MENU_OPTIONS":
					_options.open()
				"PAUSE_EXIT":
					get_tree().paused = false
					AudioManager.stop_music()
					get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")


class _PauseDraw extends Control:
	var menu: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, s), Color(UI.INK, 0.72))
		if menu._options.visible:
			return
		if menu._showing_controls:
			_draw_controls(s)
		else:
			_draw_options(s)

	func _draw_options(s: Vector2) -> void:
		var center: float = s.x / 2.0
		UI.title(self, Vector2(center - 600, 320), LocaleManager.t("PAUSE_TITLE"), 130, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 1200)
		for i in range(menu.OPTIONS.size()):
			var y: float = 400.0 + i * 100.0
			var label: String = LocaleManager.t(menu.OPTIONS[i])
			if i == menu._selected:
				var grow: float = 14.0 + sin(menu._time * 5.0) * 5.0
				UI.panel(self, Rect2(center - 320 - grow, y, 620 + grow * 2.0, 78), UI.INK, UI.SUN, 5.0)
				draw_string(UI.display_font(), Vector2(center - 290, y + 54), label, HORIZONTAL_ALIGNMENT_CENTER, 580,
					UI.fit(label, 46, 580, UI.display_font()), UI.INK)
			else:
				UI.panel(self, Rect2(center - 290, y, 560, 78), UI.PINK)
				UI.title(self, Vector2(center - 270, y + 52), label, 38, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 540)
		UI.footer(self, [[LocaleManager.t("PAUSE_HELP"), UI.TEXT]])

	func _draw_controls(s: Vector2) -> void:
		UI.header(self, LocaleManager.t("PAUSE_CONTROLS"))
		UI.panel(self, Rect2(200, 170, s.x - 330, 760), UI.CYAN)
		var columns: Array[float] = [270.0, 780.0, 1130.0, 1480.0]
		var colors: Array[Color] = [UI.SUN, UI.P1, UI.P2, UI.TEXT]
		for c in range(1, 4):
			UI.title(self, Vector2(columns[c], 250), ["", "P1", "P2", LocaleManager.t("PAD_NAME")][c], 44, colors[c], HORIZONTAL_ALIGNMENT_LEFT, 280)
		for r in range(menu.CONTROLS.size()):
			for c in range(4):
				UI.text(self, Vector2(columns[c], 340 + r * 86), LocaleManager.t(menu.CONTROLS[r][c]), 34, colors[c],
					HORIZONTAL_ALIGNMENT_LEFT, 480 if c == 0 else 280)
		UI.footer(self, [[LocaleManager.t("PAUSE_BACK"), UI.TEXT]])
