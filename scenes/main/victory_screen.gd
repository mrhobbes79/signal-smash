extends Control
## Victory Screen — Shown after a fight ends.
## Displays winner, SP/KT earned, phase progress, and options.

const UI = preload("res://scenes/ui/ui_kit.gd")

## The first one is the main button
const OPTIONS: Array[Array] = [
	["RESULT_REMATCH", "res://scenes/main/versus_card.tscn"],
	["RESULT_CHANGE", "res://scenes/main/character_select.tscn"],
	["RESULT_MENU", "res://scenes/main/main_menu.tscn"],
]

var _selected: int = 0
var _time: float = 0.0
var _frames: int = 0  # The first ones add a part each: the letters of all of them at once would freeze the screen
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
	_frames += 1
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if _time < 1.0:
		return  # Prevent accidental skip

	match event.keycode:
		KEY_UP, KEY_W, KEY_LEFT, KEY_A:
			_selected = (_selected - 1 + OPTIONS.size()) % OPTIONS.size()
			AudioManager.play_sfx("menu_move")
		KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D:
			_selected = (_selected + 1) % OPTIONS.size()
			AudioManager.play_sfx("menu_move")
		KEY_ENTER, KEY_SPACE:
			AudioManager.play_sfx("menu_select")
			get_tree().change_scene_to_file(OPTIONS[_selected][1])
		KEY_ESCAPE:
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

## What the winner did in the fight, best first
func _get_medals() -> Array[String]:
	var won: bool = _result.get("won", false)
	var stats: Dictionary = _result.get("stats", [{}, {}])[0 if won else 1]
	var medals: Array[String] = []
	if _result.get("perfect", false):
		medals.append(LocaleManager.t("RESULT_PERFECT"))
	medals.append(LocaleManager.t("MEDAL_SWEEP" if mini(_result.get("p1_rounds", 0), _result.get("p2_rounds", 0)) == 0 else "MEDAL_CLOSE"))
	if stats.get("combos", 0) > 0:
		medals.append(LocaleManager.t("MEDAL_COMBO") % stats["combos"])
	medals.append(LocaleManager.t("MEDAL_HITS") % stats.get("hits", 0))
	return medals.slice(0, 3)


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
			UI.pose(self, GameMgr.get_p1()["name"], "attack", Vector2(270, 480), 470)
			UI.pose(self, GameMgr.get_p2()["name"], "attack", Vector2(660, 700), 470, true)
		else:
			UI.pose(self, winner, "win", Vector2(460, 580 - absf(sin(t * 4.0)) * 30.0), 660)

		var banner := Rect2(-40, 40, s.x + 40, 150)
		UI.panel(self, banner, color, UI.INK, 8.0)
		UI.title(self, Vector2(60, 146), LocaleManager.t("RESULT_DRAW") if is_draw else LocaleManager.t("RESULT_WINS") % winner,
			104, color, HORIZONTAL_ALIGNMENT_LEFT, 1300)
		UI.title(self, Vector2(1400, 146), "%d - %d" % [result.get("p1_rounds", 0), result.get("p2_rounds", 0)], 104, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 440)

		if screen._frames < 2:
			return
		_draw_result(Rect2(960, 226, 880, 596), result, is_draw)
		if screen._frames < 3:
			return
		UI.button(self, Rect2(960, 838, 870, 84), LocaleManager.t(OPTIONS[0][0]), screen._selected == 0, t, 54)
		for i in [1, 2]:
			UI.button(self, Rect2(956 + (i - 1) * 440, 938, 420, 60), LocaleManager.t(OPTIONS[i][0]), screen._selected == i, t, 32)
		if screen._unlock_text:
			UI.panel(self, Rect2(60, 930, 830, 66), UI.INK, UI.SUN)
			UI.ink_title(self, Vector2(90, 975), screen._unlock_text, 34, HORIZONTAL_ALIGNMENT_CENTER, 790)
		UI.footer(self, [[LocaleManager.t("RESULT_KEYS"), UI.TEXT]])

	## Medals of the winner, and below what the saved profile gained. The profile is always P1's.
	func _draw_result(rect: Rect2, result: Dictionary, is_draw: bool) -> void:
		var won: bool = result.get("won", false)
		var color: Color = UI.SUN if is_draw else (UI.P1 if won else UI.P2)
		UI.panel(self, rect, color)
		var x: float = rect.position.x + 56
		var width: float = rect.size.x - 100
		var y: float = rect.position.y
		if is_draw:
			UI.title(self, Vector2(x, y + 130), LocaleManager.t("RESULT_EVEN"), 44, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, width)
		else:
			UI.title(self, Vector2(x, y + 62), LocaleManager.t("RESULT_MEDALS") % (GameMgr.get_p1() if won else GameMgr.get_p2())["name"], 42, color, HORIZONTAL_ALIGNMENT_LEFT, width)
			var medals: Array[String] = screen._get_medals()
			for i in range(medals.size()):
				var row: float = y + 122 + i * 60
				draw_circle(Vector2(x + 20, row - 12), 22, UI.SUN)
				UI.ink_title(self, Vector2(x + 6, row), "★", 32)
				UI.title(self, Vector2(x + 60, row), medals[i], 36, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, width - 60)

		draw_line(Vector2(x, y + 276), Vector2(x + width, y + 276), UI.PINK, 4.0)
		UI.title(self, Vector2(x, y + 324), LocaleManager.t("RESULT_PROFILE"), 30, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, width)
		var gains: String = "+%d SP" % result.get("sp_earned", 0)
		if result.get("kt_earned", 0) > 0:
			gains += "   +%d KT" % result["kt_earned"]
		UI.title(self, Vector2(x, y + 374), gains, 40, UI.GOOD)
		UI.text(self, Vector2(x, y + 374), "%d SP   |   %d KT" % [Progression.signal_points, Progression.knowledge_tokens], 28, UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, width)

		UI.text(self, Vector2(x, y + 430), "%s: %s" % [LocaleManager.t("RANK"), LocaleManager.t("RANK_%d" % Progression.current_phase)], 32, UI.TEXT)
		if screen._leveled_up:
			UI.title(self, Vector2(x, y + 430), LocaleManager.t("RESULT_RANK_UP"), 36, UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, width)
		var needs := Progression.get_next_phase_requirements()
		if needs.get("maxed", false):
			UI.text(self, Vector2(x, y + 484), LocaleManager.t("RESULT_MAX_RANK"), 30, UI.TEXT)
			return
		if not screen._leveled_up:
			UI.text(self, Vector2(x, y + 430), LocaleManager.t("RESULT_NEXT_RANK") % LocaleManager.t("RANK_%d" % (Progression.current_phase + 1)), 28, UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, width)
		UI.bar(self, Rect2(x - 8, y + 456, width, 34), Progression.get_phase_progress(), UI.PINK)
		UI.text(self, Vector2(x, y + 540), "%d/%d SP   |   %d/%d KT   |   %s" % [Progression.signal_points, needs["sp"],
			Progression.knowledge_tokens, needs["kt"], LocaleManager.t("RESULT_WIN_COUNT") % [Progression.total_wins, needs["wins"]]],
			28, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, width)
