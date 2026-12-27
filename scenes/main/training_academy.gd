extends Control
## SIGNAL SMASH — Training Academy
## Hub scene with 4 tabs: Training Rooms, Crew Quarters, Leaderboard Hall, Equipment Workshop.

const UI = preload("res://scenes/ui/ui_kit.gd")

## ═══════════ TABS ═══════════

enum Tab { TRAINING, CREW, LEADERBOARD, WORKSHOP }

const TAB_NAMES := ["ACADEMY_TRAINING", "ACADEMY_CREW", "ACADEMY_RECORDS", "ACADEMY_WORKSHOP"]  # Translation keys

var _current_tab: int = Tab.TRAINING
var _time: float = 0.0
var _draw_node: Control

## ═══════════ TRAINING TAB STATE ═══════════

const MinigameTestScript = preload("res://scenes/minigames/minigame_test.gd")

const MINIGAMES := [
	{"key": "antenna_align", "scene": "res://scenes/minigames/antenna_align.tscn"},
	{"key": "bandwidth_auction", "scene": "res://scenes/minigames/bandwidth_auction.tscn"},
	{"key": "cable_run", "scene": "res://scenes/minigames/cable_run.tscn"},
	{"key": "firewall_frenzy", "scene": "res://scenes/minigames/firewall_frenzy.tscn"},
	{"key": "ip_puzzle", "scene": "res://scenes/minigames/ip_puzzle.tscn"},
	{"key": "ping_pong", "scene": "res://scenes/minigames/ping_pong.tscn"},
	{"key": "spectrum_sniper", "scene": "res://scenes/minigames/spectrum_sniper.tscn"},
	{"key": "tower_climb", "scene": "res://scenes/minigames/tower_climb.tscn"},
	{"key": "troubleshooter", "scene": "res://scenes/minigames/troubleshooter.tscn"},
	{"key": "weather_dodge", "scene": "res://scenes/minigames/weather_dodge.tscn"},
	{"key": "wifi7_channels", "scene": "res://scenes/minigames/wifi7_channels.tscn"},
	{"key": "cbrs_deploy", "scene": "res://scenes/minigames/cbrs_deploy.tscn"},
]

static var _minigame_index: int = 0  ## Kept while a mini-game is played

## ═══════════ CREW TAB STATE ═══════════

const CHARACTERS := GameManager.CHARACTER_DATA

var _crew_index: int = 0

## ═══════════ LIFECYCLE ═══════════

func _ready() -> void:
	_draw_node = _AcademyDraw.new()
	_draw_node.academy = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

## ═══════════ INPUT ═══════════

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return

	match event.keycode:
		KEY_ESCAPE:
			if AudioManager:
				AudioManager.play_sfx("menu_move")
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

		KEY_LEFT, KEY_A:
			_current_tab = (_current_tab - 1 + TAB_NAMES.size()) % TAB_NAMES.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")

		KEY_RIGHT, KEY_D:
			_current_tab = (_current_tab + 1) % TAB_NAMES.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")

		KEY_UP, KEY_W:
			_navigate_list(-1)

		KEY_DOWN, KEY_S:
			_navigate_list(1)

		KEY_ENTER, KEY_SPACE:
			_select_action()

func _navigate_list(direction: int) -> void:
	match _current_tab:
		Tab.TRAINING:
			_minigame_index = (_minigame_index + direction + MINIGAMES.size()) % MINIGAMES.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		Tab.CREW:
			_crew_index = (_crew_index + direction + CHARACTERS.size()) % CHARACTERS.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")

func _select_action() -> void:
	match _current_tab:
		Tab.TRAINING:
			if AudioManager:
				AudioManager.play_sfx("menu_select")
			var selected_mg: Dictionary = MINIGAMES[_minigame_index]
			# The mini-game scenes need the grid scene to start them and handle ESC
			MinigameTestScript.autostart_scene = selected_mg["scene"]
			get_tree().change_scene_to_file("res://scenes/minigames/minigame_test.tscn")
		Tab.WORKSHOP:
			if AudioManager:
				AudioManager.play_sfx("menu_select")
			get_tree().change_scene_to_file("res://scenes/main/loadout_screen.tscn")

## ═══════════ DRAW ═══════════

class _AcademyDraw extends Control:
	var academy: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		UI.background(self, academy._time)
		UI.header(self, LocaleManager.t("MENU_ACADEMY"))
		UI.title(self, Vector2(s.x - 900, 66), "%s: %s   |   %d SP   |   %d KT" % [LocaleManager.t("RANK"), LocaleManager.t("RANK_%d" % Progression.current_phase),
			Progression.signal_points, Progression.knowledge_tokens], 32, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 850)
		for i in range(TAB_NAMES.size()):
			var rect := Rect2(40 + i * 463, 122, 430, 66)
			var is_active: bool = i == academy._current_tab
			UI.panel(self, rect, UI.INK if is_active else UI.PINK, UI.SUN if is_active else Color(UI.INK, 0.9), 3.0)
			if is_active:
				UI.ink_title(self, rect.position + Vector2(20, 47), LocaleManager.t(TAB_NAMES[i]), 34, HORIZONTAL_ALIGNMENT_CENTER, 390)
			else:
				UI.title(self, rect.position + Vector2(20, 46), LocaleManager.t(TAB_NAMES[i]), 30, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 390)
		match academy._current_tab:
			Tab.TRAINING:
				_draw_training()
			Tab.CREW:
				_draw_crew()
			Tab.LEADERBOARD:
				_draw_records()
			Tab.WORKSHOP:
				_draw_workshop(s)
		UI.footer(self, [[LocaleManager.t("ACADEMY_KEYS"), UI.TEXT], [LocaleManager.t("ACADEMY_PAD"), UI.SOFT]])

	func _draw_training() -> void:
		for i in range(MINIGAMES.size()):
			var rect := Rect2(50 + (i / 6) * 920, 216 + (i % 6) * 126, 870, 106)
			var is_selected: bool = i == academy._minigame_index
			var game_name: String = LocaleManager.t("MINI_%s_NAME" % MINIGAMES[i]["key"].to_upper())
			var best: float = Progression.best_minigame_scores.get(MINIGAMES[i]["key"], 0.0)
			var record: String = LocaleManager.t("ACADEMY_BEST") % best if best > 0.0 else LocaleManager.t("ACADEMY_NEW")
			if is_selected:
				UI.panel(self, rect.grow(4), UI.INK, UI.SUN, 5.0)
				UI.ink_title(self, rect.position + Vector2(50, 68), game_name, 44, HORIZONTAL_ALIGNMENT_LEFT, 540)
				UI.ink_title(self, rect.position + Vector2(590, 66), record, 34, HORIZONTAL_ALIGNMENT_RIGHT, 240)
			else:
				UI.panel(self, rect, UI.PINK, Color(UI.INK, 0.9), 2.0)
				UI.title(self, rect.position + Vector2(50, 66), game_name, 38, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 540)
				UI.text(self, rect.position + Vector2(590, 64), record, 30, UI.CYAN if best > 0.0 else UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 240)

	func _draw_crew() -> void:
		for i in range(CHARACTERS.size()):
			var is_selected: bool = i == academy._crew_index
			var card := Rect2(58 + i * 454, 214, 408, 744)
			if is_selected:
				draw_colored_polygon(UI.slanted(card.grow(10.0)), UI.SUN)
			UI.character_card(self, CHARACTERS[i], card, UI.INK if is_selected else Color(CHARACTERS[i]["color"]).lightened(0.25),
				sin(academy._time * 4.0) * 5.0 if is_selected else 0.0)

	func _draw_records() -> void:
		var stats: Array[Array] = [
			["RECORDS_WINS", Progression.total_wins, UI.GOOD], ["RECORDS_LOSSES", Progression.total_losses, UI.BAD],
			["RECORDS_FIGHTS", Progression.total_fights, UI.TEXT], ["RECORDS_MINIGAMES", Progression.total_minigames, UI.TEXT],
			["RESULT_SP", Progression.signal_points, UI.CYAN], ["RESULT_KT", Progression.knowledge_tokens, UI.SUN],
		]
		for i in range(stats.size()):
			var card := Rect2(50 + (i % 3) * 612, 226 + (i / 3) * 226, 590, 200)
			UI.card(self, card, stats[i][2])
			UI.title(self, card.position + Vector2(30, 124), str(stats[i][1]), 100, stats[i][2])
			UI.text(self, card.position + Vector2(30, 174), LocaleManager.t(stats[i][0]), 32, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 530)
		var rank := Rect2(50, 684, 1814, 250)
		UI.card(self, rank, UI.PINK)
		UI.title(self, rank.position + Vector2(40, 82), "%s: %s" % [LocaleManager.t("RANK"), LocaleManager.t("RANK_%d" % Progression.current_phase)], 60, UI.SUN)
		var needs := Progression.get_next_phase_requirements()
		if needs.get("maxed", false):
			UI.text(self, rank.position + Vector2(40, 160), LocaleManager.t("RESULT_MAX_RANK"), 36, UI.TEXT)
			return
		UI.text(self, rank.position + Vector2(40, 80), LocaleManager.t("RESULT_NEXT_RANK") % LocaleManager.t("RANK_%d" % (Progression.current_phase + 1)), 36, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 1734)
		UI.bar(self, Rect2(rank.position + Vector2(36, 114), Vector2(1730, 46)), Progression.get_phase_progress(), UI.PINK)
		UI.text(self, rank.position + Vector2(40, 214), "%d/%d SP   |   %d/%d KT   |   %s" % [Progression.signal_points, needs["sp"], Progression.knowledge_tokens, needs["kt"],
			LocaleManager.t("RESULT_WIN_COUNT") % [Progression.total_wins, needs["wins"]]], 34, UI.SOFT)

	func _draw_workshop(s: Vector2) -> void:
		UI.portrait(self, "ING. VERO", Vector2(430, 960), 720)
		UI.panel(self, Rect2(780, 300, 1040, 480), UI.CYAN)
		UI.title(self, Vector2(850, 410), LocaleManager.t("LOADOUT_TITLE"), 72, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, 900)
		draw_multiline_string(ThemeDB.fallback_font, Vector2(850, 490), LocaleManager.t("ACADEMY_WORKSHOP_TEXT"), HORIZONTAL_ALIGNMENT_LEFT, 880, 36, 3, UI.TEXT)
		UI.button(self, Rect2(850, 640, 860, 96), LocaleManager.t("ACADEMY_OPEN"), true, academy._time, 48)
