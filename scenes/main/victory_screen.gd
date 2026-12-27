extends Control
## Victory Screen — Shown after a fight ends.
## Displays winner, SP/KT earned, phase progress, and options.

const UI = preload("res://scenes/ui/ui_kit.gd")

var _time: float = 0.0
var _draw_node: Control
var _result: Dictionary = {}
var _phase_before: int = 0
var _phase_after: int = 0
var _leveled_up: bool = false
var _unlock_text: String = ""

func _ready() -> void:
	_draw_node = _VictoryDraw.new()
	_draw_node.screen = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Get result from progression manager
	if Progression:
		_result = Progression.last_fight_result
		_phase_before = _result.get("phase_before", Progression.current_phase)
		_phase_after = Progression.current_phase
		_leveled_up = _phase_after > _phase_before
		_unlock_text = Unlocks.check_unlocks_text()

	if AudioManager:
		if _result.get("won", false):
			AudioManager.play_sfx("victory")
		else:
			AudioManager.play_sfx("link_down")

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if _time < 1.0:
		return  # Prevent accidental skip

	match event.keycode:
		KEY_ENTER, KEY_SPACE:
			# Rematch — go back to character select
			get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")
		KEY_ESCAPE:
			# Main menu
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")


class _VictoryDraw extends Control:
	var screen: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		var t: float = screen._time
		var result: Dictionary = screen._result
		var is_draw: bool = result.get("draw", false)
		var won: bool = result.get("won", false)
		var winner: String = (GameMgr.get_p1() if won else GameMgr.get_p2())["name"]
		var color: Color = UI.SUN if is_draw else (UI.P1 if won else UI.P2)

		UI.background(self, t)

		# Winner, or both on a draw
		if is_draw:
			UI.portrait(self, GameMgr.get_p1()["name"], Vector2(290, 940), 640)
			UI.portrait(self, GameMgr.get_p2()["name"], Vector2(660, 940), 640, true)
		else:
			UI.portrait(self, winner, Vector2(470, 960 - absf(sin(t * 4.0)) * 26.0), 800)

		var banner := Rect2(-40, 40, s.x + 40, 150)
		UI.panel(self, banner, color, UI.INK, 8.0)
		UI.title(self, Vector2(60, 146), LocaleManager.t("RESULT_DRAW") if is_draw else LocaleManager.t("RESULT_WINS") % winner,
			104, color, HORIZONTAL_ALIGNMENT_LEFT, 1300)
		UI.title(self, Vector2(1400, 146), "%d - %d" % [result.get("p1_rounds", 0), result.get("p2_rounds", 0)], 104, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 440)

		_draw_progress(Rect2(960, 230, 880, 640), result, is_draw, won)
		if screen._unlock_text:
			UI.panel(self, Rect2(960, 896, 880, 66), UI.INK, UI.SUN)
			draw_string(UI.display_font(), Vector2(995, 940), screen._unlock_text, HORIZONTAL_ALIGNMENT_CENTER, 820,
				UI.fit(screen._unlock_text, 32, 820, UI.display_font()), UI.INK)
		UI.footer(self, [[LocaleManager.t("RESULT_KEYS"), UI.TEXT]])

	## The saved profile is P1's
	func _draw_progress(rect: Rect2, result: Dictionary, is_draw: bool, won: bool) -> void:
		UI.panel(self, rect, UI.CYAN)
		var x: float = rect.position.x + 60
		var width: float = rect.size.x - 110
		var y: float = rect.position.y
		var note: String = "RESULT_EVEN" if is_draw else ("RESULT_LOCKED" if won else "RESULT_LOST")
		if result.get("perfect", false):
			note = "RESULT_PERFECT"
		UI.title(self, Vector2(x, y + 62), LocaleManager.t(note), 38, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, width)

		UI.title(self, Vector2(x, y + 134), LocaleManager.t("RESULT_REWARDS"), 34, UI.SUN)
		for i in range(2):
			var row: float = y + 190 + i * 60
			var gain: int = result.get(["sp_earned", "kt_earned"][i], 0)
			UI.text(self, Vector2(x, row), LocaleManager.t(["RESULT_SP", "RESULT_KT"][i]), 30, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 380)
			UI.title(self, Vector2(x + 390, row), "+%d %s" % [gain, ["SP", "KT"][i]], 38, UI.GOOD if gain > 0 else UI.SOFT)
			UI.text(self, Vector2(x, row), LocaleManager.t("RESULT_TOTAL") % [Progression.signal_points, Progression.knowledge_tokens][i],
				24, UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, width)
		UI.text(self, Vector2(x, y + 310), LocaleManager.t("RECORD") % [Progression.total_wins, Progression.total_losses], 28, UI.TEXT)

		draw_line(Vector2(x, y + 345), Vector2(x + width, y + 345), UI.PINK, 4.0)
		UI.title(self, Vector2(x, y + 408), "%s: %s" % [LocaleManager.t("RANK"), LocaleManager.t("RANK_%d" % Progression.current_phase)], 42, UI.SUN)
		if screen._leveled_up:
			UI.title(self, Vector2(x, y + 408), LocaleManager.t("RESULT_RANK_UP"), 36 + int(sin(screen._time * 6.0) * 3.0), UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, width)

		var needs := Progression.get_next_phase_requirements()
		if needs.get("maxed", false):
			UI.text(self, Vector2(x, y + 470), LocaleManager.t("RESULT_MAX_RANK"), 28, UI.TEXT)
			return
		UI.text(self, Vector2(x, y + 462), LocaleManager.t("RESULT_NEXT_RANK") % LocaleManager.t("RANK_%d" % (Progression.current_phase + 1)), 28, UI.TEXT)
		var progress: float = Progression.get_phase_progress()
		UI.text(self, Vector2(x, y + 462), "%d%%" % int(progress * 100.0), 28, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, width)
		UI.bar(self, Rect2(x - 10, y + 484, width, 34), progress, UI.PINK)
		UI.text(self, Vector2(x, y + 566), "%d/%d SP   |   %d/%d KT   |   %s" % [Progression.signal_points, needs["sp"],
			Progression.knowledge_tokens, needs["kt"], LocaleManager.t("RESULT_WIN_COUNT") % [Progression.total_wins, needs["wins"]]],
			26, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, width)
