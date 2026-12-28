extends "res://tests/suite.gd"
## Screens: tutorial, main menu, the way to a fight and back, attract demo, conference, crew, editor and music.

const MENU := "res://scenes/main/main_menu.tscn"

func test_fresh_profile_starts_with_the_tutorial() -> void:
	Progression.tutorial_shown = false
	get_tree().change_scene_to_file(MENU)
	await arrives("tutorial")
	var keys := [KEY_ENTER, KEY_SPACE, KEY_D, KEY_SPACE, KEY_J, KEY_Q, KEY_ENTER, KEY_ENTER]
	for i in keys.size():
		ok(scene_name() == "tutorial" and scene()._current_step == i, "step %d" % (i + 1))
		await tap(keys[i])
	await arrives("main_menu")

func test_tutorial_with_gamepads() -> void:
	for pads in [1, 2]:
		plug(pads - 1)
		var device: int = pads - 1
		var tutorial := await go("res://scenes/main/tutorial.tscn")
		await press(device, JOY_BUTTON_A)
		ok(tutorial._current_step == 1, "pad %d: A goes one step (%d)" % [pads, tutorial._current_step])
		for which: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y]:
			await press(device, which)
		ok(tutorial._current_step == 6, "  up to the combo step (%d)" % tutorial._current_step)
		await press(device, JOY_BUTTON_A)
		await press(device, JOY_BUTTON_A)
		await arrives("main_menu")

func test_menu_opens_every_option_in_three_languages() -> void:
	var options: Array = load("res://scenes/main/main_menu.gd").OPTIONS
	ok(options.size() == 8, "8 options")
	for language: String in LANGUAGES:
		LocaleManager.set_language(language)
		for i in options.size():
			var menu := await go(MENU)
			for step in i:
				await tap(KEY_S)
			await tap(KEY_ENTER)
			await frames(3)
			if options[i][1] == "":
				ok(menu._options.visible, "%s: %s opens over the menu" % [language, options[i][0]])
				await tap(KEY_ESCAPE)
				ok(not menu._options.visible and scene_name() == "main_menu", "  and ESC closes it, not the game")
			else:
				ok(scene().scene_file_path == options[i][1], "%s: %s -> %s" % [language, options[i][0], scene_name()])

func test_licenses_can_be_read_from_the_options() -> void:
	var menu := await go(MENU)
	menu._options.open()
	await taps([KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_RIGHT, KEY_ENTER])
	var view: RichTextLabel = menu._options._licenses
	ok(view != null and view.visible and view.get_parsed_text().contains("Godot Engine"), "the last button opens the notices")
	var scroll := view.get_v_scroll_bar()
	ok(scroll.value == 0 and scroll.max_value > scroll.page * 3, "from the top, and longer than the screen")
	await tap(KEY_DOWN)
	var line := scroll.value
	ok(line > 0, "down scrolls (%d)" % line)
	await tap(KEY_PAGEDOWN)
	ok(scroll.value > line * 2, "page down goes further (%d)" % scroll.value)
	await taps([KEY_PAGEUP, KEY_UP])
	ok(scroll.value == 0, "and back to the top (%d)" % scroll.value)
	await tap(KEY_ESCAPE)
	ok(not view.visible and menu._options.visible, "ESC goes back to the options")
	await tap(KEY_ESCAPE)
	ok(not menu._options.visible and scene_name() == "main_menu", "and ESC closes them")
	plug(0)
	menu._options.open()
	for i in 4:
		await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	ok(view.visible, "with a gamepad too")
	await press(0, JOY_BUTTON_RIGHT_SHOULDER)
	ok(scroll.value > 0, "RB turns the page")
	await press(0, JOY_BUTTON_B)
	ok(not view.visible and menu._options.visible, "B goes back")
	menu._options.open()
	ok(not view.visible, "the panel never reopens on the notices")

func _end_match(loser: Node) -> void:
	var stage := scene()
	for i in 2:
		await win_round(stage, loser)
	await arrives("victory_screen")
	await seconds(1.2)

func test_keyboard_from_menu_to_fight_and_rematch() -> void:
	var menu := await go(MENU)
	ok(menu.OPTIONS[menu._selected_index][0] == "MENU_VERSUS", "versus is selected")
	await tap(KEY_ENTER)
	await arrives("character_select")
	await tap(KEY_D)
	await tap(KEY_SPACE)
	ok(scene()._p1_ready, "P1 ready")
	await taps([KEY_RIGHT, KEY_SHIFT])
	await arrives("loadout_screen")
	ok(GameMgr.p1_char_index == 1 and GameMgr.p2_char_index == 2, "the chosen fighters: %d %d" % [GameMgr.p1_char_index, GameMgr.p2_char_index])
	await taps([KEY_D, KEY_SPACE, KEY_SHIFT])
	await arrives("arena_select")
	ok(GameMgr.p1_equipment.radio != null, "the chosen equipment is kept")
	await taps([KEY_RIGHT, KEY_ENTER])
	await arrives("versus_card")
	ok(GameMgr.selected_arena == 1, "the chosen arena")
	await arrives("fight_test")
	await until(func() -> bool: return not scene()._countdown_active, "the countdown")
	await _end_match(scene()._fighter2)
	ok(Progression.total_fights == 1 and Progression.total_wins == 1, "one win counted")
	await tap(KEY_ENTER)
	await arrives("versus_card")
	await arrives("fight_test")
	var stage := scene()
	ok(stage._round == 1 and stage._p1_round_wins == 0 and stage._fighter1.signal_percent == 100.0
		and stage._stats[0].hits == 0 and Engine.time_scale == 1.0, "the rematch starts clean")
	await until(func() -> bool: return not stage._countdown_active, "the countdown")
	ok(stage._fighter1.can_act() and stage._fighter2.can_act(), "and can be played")
	await _end_match(stage._fighter1)
	ok(Progression.total_fights == 2 and Progression.total_losses == 1, "one loss counted")
	await taps([KEY_DOWN, KEY_ENTER])
	await arrives("character_select")
	await tap(KEY_ESCAPE)
	await arrives("main_menu")
	var saved := JSON.new()
	saved.parse(FileAccess.get_file_as_string("user://signal_smash_save.json"))
	ok(saved.data.fights == 2, "both on disk")

func test_arena_select() -> void:
	var select := await go("res://scenes/main/arena_select.tscn")
	var seen := {0: true}
	for i in 9:
		await tap(KEY_RIGHT)
		seen[select._selected] = true
	ok(seen.size() == 10, "right walks the 10")
	await tap(KEY_RIGHT)
	ok(select._selected == 0, "and goes round")
	await tap(KEY_DOWN)
	ok(select._selected == 5, "down changes row")
	await tap(KEY_UP)
	await tap(KEY_LEFT)
	ok(select._selected == 9, "left to the last")
	for arena in 10:
		select = await go("res://scenes/main/arena_select.tscn")
		for step in arena:
			await tap(KEY_RIGHT)
		await tap(KEY_ENTER)
		await frames(4)
		ok(scene_name() == "versus_card" and GameMgr.selected_arena == arena, "arena %d can be played" % arena)
	GameMgr.selected_weather = 2
	select = await go("res://scenes/main/arena_select.tscn")
	select._selected = 7  # Indoors
	await tap(KEY_S)
	ok(GameMgr.selected_weather == 2, "indoors W/S does not change the weather")
	await tap(KEY_ENTER)
	await frames(3)
	ok(scene_name() == "versus_card" and GameMgr.selected_weather == 0, "and the fight has none")
	await seconds(3.2)
	ok(scene_name() == "fight_test", "the VS card goes on by itself")
	await go("res://scenes/main/versus_card.tscn")
	await seconds(0.4)
	await tap(KEY_SPACE)
	await frames(3)
	ok(scene_name() == "fight_test", "or with a key")

func test_attract_demo() -> void:
	var menu := await go(MENU)
	menu._idle_time = 44.9
	await seconds(0.05)
	await tap(KEY_DOWN)
	await seconds(0.3)
	ok(scene_name() == "main_menu", "a key starts the wait again")
	menu._idle_time = 44.95
	await seconds(0.3)
	ok(scene_name() == "conference_mode" and scene()._phase == 1, "an idle menu starts the demo")
	await seconds(1.0)
	await tap(KEY_J)
	await frames(4)
	ok(scene_name() == "main_menu" and not load("res://scenes/main/conference_mode.gd").is_attract, "any key returns")
	scene()._idle_time = 45.0
	await frames(4)
	plug(0)
	await press(0, JOY_BUTTON_X)
	await frames(4)
	ok(scene_name() == "main_menu", "any pad button too")
	scene()._idle_time = 45.0
	await frames(4)
	var demo := scene()
	demo._phase = demo.Phase.CHAMPION
	demo._final_winner = 0
	demo._semi1_winner = 0
	demo._semi2_winner = 2
	await seconds(8.3)
	ok(scene_name() == "main_menu", "when it ends it returns")

func test_conference_runs_to_a_champion() -> void:
	var demo := await go("res://scenes/main/conference_mode.tscn")
	await tap(KEY_J)
	ok(scene_name() == "conference_mode" and demo._phase == demo.Phase.WAITING, "it waits for ENTER, other keys do not close it")
	await tap(KEY_ENTER)
	var steps := 0
	while demo._phase != demo.Phase.CHAMPION and steps < 600:
		demo._countdown = minf(demo._countdown, 0.05)
		demo._fight_timer = 99.0
		demo._round_timer = minf(demo._round_timer, 0.05)
		await frames()
		steps += 1
	ok(demo._phase == demo.Phase.CHAMPION and demo._final_winner >= 0, "semifinals, final and champion")
	await tap(KEY_ENTER)
	ok(demo._phase == demo.Phase.WAITING, "ENTER starts over")
	await tap(KEY_ESCAPE)
	await arrives("main_menu")

func test_crew_name_takes_every_letter() -> void:
	var crew := await go("res://scenes/main/crew_creator.tscn")
	crew._company_name = ""
	crew._active_field = 0
	for letter in "wisp SWAT":
		await tap(letter.to_upper().unicode_at(0), letter.unicode_at(0))
	ok(crew._company_name == "WISP SWAT", "W, A, S and D are letters here: '%s'" % crew._company_name)
	await tap(KEY_DOWN)
	ok(crew._active_field == 1, "down to the color")
	var color: int = crew._color_index
	await tap(KEY_D, "d".unicode_at(0))
	ok(crew._color_index != color, "D changes it")
	await tap(KEY_S, "s".unicode_at(0))
	ok(crew._active_field == 2, "S to the emblem")
	await taps([KEY_ENTER])
	ok(Progression.crew_name == "WISP SWAT" and Progression.crew_color_index == crew._color_index, "ENTER saves it")
	await taps([KEY_UP, KEY_UP])
	ok(crew._active_field == 0 and crew._company_name == "WISP SWAT", "back to the name, intact")

func test_editor_can_play_what_it_builds() -> void:
	LocaleManager.set_language("en")
	var editor := await go("res://scenes/community/minigame_editor.tscn")
	editor._show_help = false
	ok(editor.GAME_TYPES == ["race", "collect"], "types %s" % [editor.GAME_TYPES])
	for y in 12:
		for x in 16:
			editor._grid[y][x] = 0
	editor._grid[1][1] = 2  # Start
	editor._grid[1][4] = 3  # Goal
	editor._grid[1][3] = 1
	editor._grid[0][1] = 1
	var drawn: Array = editor._grid.duplicate(true)
	await tap(KEY_F7)
	ok(editor._mode == 3, "F7 plays the race")
	await tap(KEY_UP)
	ok(editor._play_pos == Vector2i(1, 1), "a wall above blocks")
	await taps([KEY_D, KEY_D])
	ok(editor._play_pos == Vector2i(2, 1), "a wall ahead blocks")
	await taps([KEY_1, KEY_ENTER, KEY_C])
	ok(editor._grid == drawn, "editing keys do nothing while playing")
	await taps([KEY_S, KEY_RIGHT, KEY_RIGHT, KEY_UP])
	ok(editor._mode == 0 and "WIN" in editor._status_msg and editor._grid == drawn, "reaching the goal: " + editor._status_msg)
	await taps([KEY_F7, KEY_DOWN, KEY_ESCAPE])
	ok(editor._mode == 0 and scene_name() == "minigame_editor" and editor._grid == drawn, "ESC goes back to editing")
	await tap(KEY_F7)
	for i in 5:
		await tap(KEY_LEFT)
	ok(editor._play_pos == Vector2i(0, 1), "the border stops")
	await tap(KEY_ESCAPE)
	editor._game_type_index = 1
	await tap(KEY_F7)
	ok(editor._mode == 0 and "item" in editor._status_msg.to_lower(), "collect without items: " + editor._status_msg)
	editor._grid[1][2] = 4
	editor._grid[2][1] = 4
	drawn = editor._grid.duplicate(true)
	await taps([KEY_F7, KEY_RIGHT])
	ok(editor._mode == 3, "one item left")
	await taps([KEY_LEFT, KEY_DOWN])
	ok(editor._mode == 0 and "WIN" in editor._status_msg and editor._grid == drawn, "all collected")
	editor._game_type_index = 0
	editor._grid[1][4] = 0
	await tap(KEY_F7)
	ok(editor._mode == 0, "no race without a goal: " + editor._status_msg)
	editor._grid[1][4] = 3
	editor._grid[1][1] = 0
	await tap(KEY_F7)
	ok(editor._mode == 0, "no race without a start: " + editor._status_msg)
	DirAccess.make_dir_recursive_absolute("user://custom_minigames")
	FileAccess.open("user://custom_minigames/OLD.json", FileAccess.WRITE).store_string(JSON.stringify({"name": "OLD", "type": "survive", "grid": drawn}))
	editor._load_minigame("OLD")
	ok(editor._game_type_index == 0 and editor._grid == drawn, "an old 'survive' file opens as a race")
	await tap(KEY_F7)
	ok(editor._mode == 3, "and can be played")

func test_music_is_generated_off_the_main_thread() -> void:
	var calls: Array = [["play_music_menu", []], ["play_music_select", []], ["play_music_loadout", []]]
	for arena in ["monterrey", "cdmx", "rio", "dallas", "bogota", "buenos_aires", "miami", "expo"]:
		calls.append(["play_music_fight", [arena]])
	for i in 3:
		calls.append(["play_music_minigame", [i]])
	var names: Array = []
	var slowest := 0.0
	for call: Array in calls:
		var from := Time.get_ticks_usec()
		AudioManager.callv(call[0], call[1])
		slowest = maxf(slowest, (Time.get_ticks_usec() - from) / 1000.0)
		names.append(AudioManager._music_wanted)
		AudioManager.stop_music()
	ok(slowest < 250.0, "asking for a track does not wait for it (%.1f ms)" % slowest)
	await until_clock(func() -> bool: return AudioManager._music_tasks.is_empty(), "the tracks")
	await frames(3)
	ok(not AudioManager._music_player.playing and not AudioManager._is_music_playing, "stopped before they were ready: silence")
	var odd: PackedStringArray = []
	var made_again: PackedStringArray = []
	for i in calls.size():
		var track: AudioStreamWAV = AudioManager._music_cache.get(names[i])
		if track == null or track.get_length() < 3.0 or track.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			odd.append(names[i])
		AudioManager.callv(calls[i][0], calls[i][1])
		await frames()
		if AudioManager._music_player.stream != track or not AudioManager._music_tasks.is_empty() or not AudioManager._music_player.playing:
			made_again.append(names[i])
		AudioManager.stop_music()
	ok(odd.is_empty(), "every track is long enough and loops %s" % odd)
	ok(made_again.is_empty(), "the second time it plays at once %s" % made_again)
	AudioManager._music_cache.clear()
	AudioManager.play_music_fight("rio")
	AudioManager.play_music_menu()
	await until_clock(func() -> bool: return AudioManager._music_tasks.is_empty(), "two tracks")
	await frames(3)
	ok(AudioManager._music_player.playing and AudioManager._music_player.stream == AudioManager._music_cache["_gen_menu_ambient"],
		"two in a row: only the last one plays")
