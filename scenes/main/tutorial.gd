extends Control
## SIGNAL SMASH — Interactive Tutorial
## Plays on first launch (0 fights, 0 SP). Each step waits for the key it teaches.

const UI = preload("res://scenes/ui/ui_kit.gd")

const CONTINUE_KEYS: Array[Key] = [KEY_ENTER, KEY_SPACE]
## Keys that complete each step, and how they are shown for P1, P2 and the gamepad
const STEPS: Array[Dictionary] = [
	{"keys": CONTINUE_KEYS},
	{"keys": CONTINUE_KEYS, "goal": true},
	{"keys": [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT], "shown": ["W A S D", "↑ ↓ ← →", "PAD_STICK"]},
	{"keys": [KEY_SPACE, KEY_SHIFT], "shown": ["KEY_SPACE_NAME", "SHIFT", "A"]},
	{"keys": [KEY_J, KEY_L, KEY_CTRL], "shown": ["J", "L / CTRL", "X"]},
	{"keys": [KEY_Q, KEY_K], "shown": ["Q", "K", "Y"]},
	{"keys": CONTINUE_KEYS, "shown": ["E", "O", "B"]},
	{"keys": CONTINUE_KEYS},
]

var _current_step: int = 0
var _time: float = 0.0
var _draw_node: Control

func _ready() -> void:
	# Mark tutorial as shown to prevent infinite redirect loop
	Progression.tutorial_shown = true

	_draw_node = _TutorialDraw.new()
	_draw_node.tutorial = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# ESC skips the tutorial at any time
	if event.keycode == KEY_ESCAPE:
		_go_to_main_menu()
	elif event.keycode in STEPS[_current_step]["keys"]:
		if _current_step == STEPS.size() - 1:
			_go_to_main_menu()
			return
		_current_step += 1
		AudioManager.play_sfx("menu_select")

func _go_to_main_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")


class _TutorialDraw extends Control:
	var tutorial: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		var t: float = tutorial._time
		var current: int = tutorial._current_step
		var step: Dictionary = STEPS[current]
		var key: String = "TUTORIAL_%d_" % (current + 1)
		UI.background(self, t)
		UI.header(self, LocaleManager.t("TUTORIAL_TITLE"))

		UI.portrait(self, "RICO", Vector2(300, 960 - (absf(sin(t * 5.0)) * 60.0 if current == 3 else 0.0)), 740)

		var box := Rect2(590, 200, 1230, 640)
		var x: float = box.position.x + 60
		var width: float = box.size.x - 100
		UI.panel(self, box, UI.CYAN)
		UI.text(self, Vector2(x, 262), LocaleManager.t("TUTORIAL_STEP") % [current + 1, STEPS.size()], 28, UI.SOFT)
		UI.title(self, Vector2(x, 360), LocaleManager.t(key + "TITLE"), 84, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, width)
		var text: String = LocaleManager.t(key + "TEXT")
		if current == STEPS.size() - 1:
			text = text % LocaleManager.t("MENU_VERSUS")
		UI.text(self, Vector2(x, 430), text, 36, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, width)

		if step.has("goal"):
			_draw_goal(x, t)

		# One key cap per player and the gamepad
		if step.has("shown"):
			for i in range(3):
				var cap := Rect2(x + i * 380, 540 + sin(t * 4.0 + i) * 6.0, 340, 100)
				var color: Color = [UI.P1, UI.P2, UI.TEXT][i]
				var label: String = LocaleManager.t(step["shown"][i])
				UI.title(self, Vector2(x + 14 + i * 380, 520), ["P1", "P2", LocaleManager.t("PAD_NAME")][i], 30, color)
				UI.panel(self, cap, UI.INK, color)
				draw_string(UI.display_font(), cap.position + Vector2(30, 68), label, HORIZONTAL_ALIGNMENT_CENTER, 300, UI.fit(label, 46, 300, UI.display_font()), UI.INK)
		var goes_on: bool = step["keys"] == CONTINUE_KEYS
		UI.title(self, Vector2(x, 740), LocaleManager.t("TUTORIAL_CONTINUE" if goes_on else "TUTORIAL_TRY"), 36, UI.GOOD, HORIZONTAL_ALIGNMENT_LEFT, width)

		# Progress
		for i in range(STEPS.size()):
			UI.bar(self, Rect2(x + i * 138, 780, 124, 20), 1.0, UI.GOOD if i < current else (UI.SUN if i == current else Color("#5C4A80")))
		UI.footer(self, [[LocaleManager.t("TUTORIAL_KEYS"), UI.TEXT]])

	## A signal bar that empties, and the two rounds it takes
	func _draw_goal(x: float, t: float) -> void:
		var percent: float = clampf(130.0 - fmod(t, 4.0) * 45.0, 0.0, 100.0)
		var color: Color = UI.GOOD if percent > 70.0 else (UI.SUN if percent > 30.0 else UI.BAD)
		UI.head(self, "ING. VERO", Vector2(x + 60, 574), 58, UI.P2)
		UI.title(self, Vector2(x + 150, 546), "%s %d%%" % [LocaleManager.t("FIGHT_SIGNAL").to_upper(), percent], 38, color)
		UI.bar(self, Rect2(x + 146, 566, 640, 54), percent / 100.0, color)
		for i in range(2):
			var spot := Vector2(x + 900 + i * 110, 590)
			draw_circle(spot, 44, UI.TEXT)
			draw_circle(spot, 37, UI.P1 if percent <= 0.0 or i == 0 else Color("#5C4A80"))
			UI.ink_title(self, spot + Vector2(-26, 16), str(i + 1), 46, HORIZONTAL_ALIGNMENT_CENTER, 48)
