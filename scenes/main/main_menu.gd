extends Control
## SIGNAL SMASH — Main Menu
## Animated title and mode selection. ENTER or SPACE opens the selected option.

const UI = preload("res://scenes/ui/ui_kit.gd")

const OptionsPanel = preload("res://scenes/ui/options_panel.gd")
const ConferenceScript = preload("res://scenes/main/conference_mode.gd")

const OPTIONS: Array[Array] = [
	["MENU_VERSUS", "res://scenes/main/character_select.tscn"],
	["MENU_CONFERENCE", "res://scenes/main/conference_mode.tscn"],
	["MENU_ACADEMY", "res://scenes/main/training_academy.tscn"],
	["MENU_CAMPAIGN", "res://scenes/campaign/campaign_mode.tscn"],
	["MENU_MINIGAME", "res://scenes/minigames/minigame_test.tscn"],
	["MENU_CREW", "res://scenes/main/crew_creator.tscn"],
	["MENU_EDITOR", "res://scenes/community/minigame_editor.tscn"],
	["MENU_OPTIONS", ""],  # Opens over this screen
]

var _selected_index: int = 0
var _time: float = 0.0
var _idle_time: float = 0.0
const ATTRACT_AFTER: float = 45.0  ## Seconds without input before the demo starts by itself
var _draw_node: Control
var _options: Control
var _is_asking_quit: bool = false
var _quit_chosen: bool = false  ## Starts on "no"

func _ready() -> void:
	# Auto-redirect to tutorial on very first launch
	if Progression.total_fights == 0 and Progression.signal_points == 0 and not Progression.tutorial_shown:
		set_process(false)
		set_process_unhandled_input(false)
		# Deferred: the tree is still adding this scene
		get_tree().change_scene_to_file.call_deferred("res://scenes/main/tutorial.tscn")
		return

	# Custom draw layer
	_draw_node = _MenuDraw.new()
	_draw_node.menu = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)
	_options = OptionsPanel.new()
	add_child(_options)

	AudioManager.play_music_menu()

func _process(delta: float) -> void:
	_time += delta
	_idle_time += delta
	if _idle_time >= ATTRACT_AFTER:
		ConferenceScript.is_attract = true
		get_tree().change_scene_to_file("res://scenes/main/conference_mode.tscn")
	_draw_node.queue_redraw()

func _input(_event: InputEvent) -> void:
	_idle_time = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and _options.visible:
		_options.handle_key(event.keycode)
	elif event is InputEventKey and event.pressed and _is_asking_quit:
		_handle_quit_key(event.keycode)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_W:
				_selected_index = (_selected_index - 1 + OPTIONS.size()) % OPTIONS.size()
				AudioManager.play_sfx("menu_move")
			KEY_DOWN, KEY_S:
				_selected_index = (_selected_index + 1) % OPTIONS.size()
				AudioManager.play_sfx("menu_move")
			KEY_ENTER, KEY_SPACE:
				AudioManager.play_sfx("menu_select")
				_select_item()
			KEY_F10:
				LocaleManager.cycle_language()
				AudioManager.play_sfx("equip")
			KEY_ESCAPE:
				_is_asking_quit = true
				_quit_chosen = false
				AudioManager.play_sfx("menu_move")

func _handle_quit_key(keycode: Key) -> void:
	match keycode:
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			_quit_chosen = not _quit_chosen
			AudioManager.play_sfx("menu_move")
		KEY_ENTER, KEY_SPACE:
			if _quit_chosen:
				get_tree().quit()
			_is_asking_quit = false
			AudioManager.play_sfx("menu_back")
		KEY_ESCAPE:
			_is_asking_quit = false
			AudioManager.play_sfx("menu_back")

func _select_item() -> void:
	if OPTIONS[_selected_index][0] == "MENU_OPTIONS":
		_options.open()
		return
	AudioManager.stop_music()
	get_tree().change_scene_to_file(OPTIONS[_selected_index][1])


class _MenuDraw extends Control:
	var menu: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		var t: float = menu._time
		var center: float = s.x / 2.0
		UI.background(self, t)
		if menu._options.visible:
			return

		# Crew at both sides of the menu
		UI.pose(self, "MORXEL", "attack", Vector2(280, 330 + sin(t * 1.7) * 12.0), 500)
		UI.pose(self, "ING. VERO", "win", Vector2(330, 720 + sin(t * 1.5 + 1.0) * 12.0), 520)
		UI.pose(self, "DON AURELIO", "win", Vector2(s.x - 280, 330 + sin(t * 1.6 + 2.0) * 12.0), 520, true)
		UI.pose(self, "RICO", "attack", Vector2(s.x - 310, 730 + sin(t * 1.4 + 3.0) * 12.0), 500, true)

		# Title
		var logo_size := Vector2(626, 300) * (1.0 + sin(t * 2.0) * 0.008)
		draw_texture_rect(UI.LOGO, Rect2(Vector2(center, 162) - logo_size / 2.0, logo_size), false)
		UI.title(self, Vector2(center - 400, 352), LocaleManager.t("GAME_SUBTITLE"), 34, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 800)

		# Options
		var row_h: float = 58.0
		for i in range(OPTIONS.size()):
			var y: float = 382.0 + i * row_h
			var label: String = LocaleManager.t(OPTIONS[i][0])
			if i == menu._selected_index:
				var grow: float = 12.0 + sin(t * 5.0) * 5.0
				UI.panel(self, Rect2(center - 330 - grow, y, 660 + grow * 2.0, row_h - 10), UI.INK, UI.SUN, 5.0)
				draw_string(UI.display_font(), Vector2(center - 310, y + 38), label, HORIZONTAL_ALIGNMENT_CENTER, 620,
					UI.fit(label, 36, 620, UI.display_font()), UI.INK)
			else:
				UI.panel(self, Rect2(center - 290, y, 580, row_h - 10), Color(UI.PINK, 0.9), Color(UI.INK, 0.85), 2.0)
				UI.title(self, Vector2(center - 270, y + 35), label, 30, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 540)

		# What the selected option does, and the rank and record of P1
		UI.panel(self, Rect2(center - 470, 858, 940, 92), UI.CYAN, Color(UI.INK, 0.92), 2.0)
		UI.text(self, Vector2(center - 430, 895), LocaleManager.t(OPTIONS[menu._selected_index][0] + "_DESC"), 24, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 870)

		UI.text(self, Vector2(center - 430, 934), "%s: %s   |   %d SP   |   %d KT   |   %s" % [
			LocaleManager.t("RANK"), LocaleManager.t("RANK_%d" % Progression.current_phase),
			Progression.signal_points, Progression.knowledge_tokens,
			LocaleManager.t("RECORD") % [Progression.total_wins, Progression.total_losses]],
			24, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 870)

		UI.footer(self, [
			["↑↓ / Stick %s   |   ENTER / A %s   |   ESC / B %s   |   F10 %s: %s" % [LocaleManager.t("MENU_NAV"), LocaleManager.t("MENU_SELECT"),
				LocaleManager.t("MENU_QUIT"), LocaleManager.t("SETTINGS_LANGUAGE"), LocaleManager.get_language_name()], UI.TEXT],
			["%s   |   Rigel Open Labs   |   v0.1" % LocaleManager.t("MENU_COMMUNITY"), UI.SOFT],
		])
		if menu._is_asking_quit:
			draw_rect(Rect2(Vector2.ZERO, s), Color(UI.INK, 0.8))
			UI.title(self, Vector2(160, 440), LocaleManager.t("QUIT_ASK"), 100, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)
			UI.button(self, Rect2(center - 480, 540, 440, 96), LocaleManager.t("QUIT_NO"), not menu._quit_chosen, t, 48)
			UI.button(self, Rect2(center + 40, 540, 440, 96), LocaleManager.t("QUIT_YES"), menu._quit_chosen, t, 48)
