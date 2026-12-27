extends Control
## Visual options, drawn over the main menu and the pause menu. The menu that opens it sends it the keys.
## Every change applies and is saved at once, so there is nothing to confirm.

const UI = preload("res://scenes/ui/ui_kit.gd")

## Label and values, as translation keys. The help under the panel is the label + "_HELP"
const ROWS: Array[Array] = [
	["OPT_QUALITY", ["QUALITY_AUTO", "QUALITY_0", "QUALITY_1", "QUALITY_2"]],
	["OPT_MOTION", ["OPT_OFF", "OPT_ON"]],
	["OPT_COUNTER", ["OPT_OFF", "OPT_ON"]],
]
const BACK: int = 3  ## Row of the button

var _selected: int = 0

func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

func open() -> void:
	_selected = 0
	visible = true

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_UP, KEY_W:
			_selected = posmod(_selected - 1, BACK + 1)
			AudioManager.play_sfx("menu_move")
		KEY_DOWN, KEY_S:
			_selected = posmod(_selected + 1, BACK + 1)
			AudioManager.play_sfx("menu_move")
		KEY_LEFT, KEY_A:
			_change(-1, false)
		KEY_RIGHT, KEY_D:
			_change(1, false)
		KEY_ENTER, KEY_SPACE:
			if _selected == BACK:
				_close()
			else:
				_change(1, true)
		KEY_ESCAPE:
			_close()

func _close() -> void:
	visible = false
	AudioManager.play_sfx("menu_back")

func get_value(row: int) -> int:
	return [0 if VisualQuality.is_auto else VisualQuality.level + 1, int(VisualQuality.reduced_motion), int(VisualQuality.frame_counter)][row]

func _change(step: int, wraps: bool) -> void:
	if _selected == BACK:
		return
	var count: int = ROWS[_selected][1].size()
	var value: int = get_value(_selected) + step
	value = posmod(value, count) if wraps else clampi(value, 0, count - 1)
	match _selected:
		0:
			VisualQuality.choose(value)
		1:
			VisualQuality.reduced_motion = value == 1
		2:
			VisualQuality.frame_counter = value == 1
	VisualQuality.commit(get_tree())
	AudioManager.play_sfx("equip")

func _draw() -> void:
	var s := get_viewport_rect().size
	var time: float = Time.get_ticks_msec() / 1000.0
	var left: float = s.x / 2.0 - 760.0
	draw_rect(Rect2(Vector2.ZERO, s), Color(UI.INK, 0.8))
	UI.header(self, LocaleManager.t("OPT_TITLE"))
	for row in range(ROWS.size()):
		var y: float = 190.0 + row * 140.0
		var is_selected: bool = row == _selected
		UI.panel(self, Rect2(left, y, 1500, 112), UI.SUN if is_selected else UI.CYAN, Color(UI.INK, 0.95), 6.0 if is_selected else 2.0)
		UI.title(self, Vector2(left + 50, y + 72), LocaleManager.t(ROWS[row][0]), 42, UI.SUN if is_selected else UI.TEXT,
			HORIZONTAL_ALIGNMENT_LEFT, 410)
		var values: Array = ROWS[row][1]
		var x: float = left + 480
		for i in range(values.size()):
			var width: float = 980.0 / values.size()
			if values.size() == 4:  # The automatic one also says a level
				width = 410.0 if i == 0 else 190.0
			var rect := Rect2(x, y + 22, width - 24, 68)
			x += width
			var label: String = LocaleManager.t(values[i])
			if values[i] == "QUALITY_AUTO" and VisualQuality.is_auto:  # Says the level in use
				label += ": " + LocaleManager.t("QUALITY_%d" % VisualQuality.level)
			if i == get_value(row):  # The dot tells the chosen one without the color
				UI.panel(self, rect, UI.INK, UI.SUN if is_selected else UI.CYAN, 3.0)
				draw_circle(rect.position + Vector2(38, 34), 9.0, UI.INK)
				UI.ink_title(self, rect.position + Vector2(56, 47), label, 34, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 84)
			else:
				UI.panel(self, rect, Color(UI.SOFT, 0.6), Color("#2B1650"), 2.0)
				UI.title(self, rect.position + Vector2(24, 47), label, 34, UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 48)
	UI.button(self, Rect2(s.x / 2.0 - 250, 626, 480, 82), LocaleManager.t("MENU_BACK"), _selected == BACK, time)
	if _selected != BACK:
		var help: String = ROWS[_selected][0] + "_HELP"
		if _selected == 0 and VisualQuality.is_auto:
			help = "OPT_QUALITY_AUTO"
		UI.text(self, Vector2(left, 790), LocaleManager.t(help), 30, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 1500)
	UI.footer(self, [[LocaleManager.t("OPT_FOOTER"), UI.TEXT]])
