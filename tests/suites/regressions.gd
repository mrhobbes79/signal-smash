extends "res://tests/suite.gd"
## Defects found by the final review of 2026-12-27. Each test states what should happen.
## Not here: the freeze of the first run on High quality needs a real renderer. The quit on a held ESC is in held_esc.gd.

const SAVE := "user://signal_smash_save.json"

## Chapter 7, with the antenna about to be ready and no paper to spoil it
func _boss(progress: float) -> Node:
	CampaignData.current_chapter = 7
	var game := await go("res://scenes/campaign/campaign_chapter.tscn")
	game._start_gameplay()
	game._boss_antenna_progress = progress
	game._boss_paper_timer = -99.0
	return game

func test_holding_the_install_key_does_not_skip_the_campaign_ending() -> void:
	for code: Key in [KEY_SPACE, KEY_ENTER]:
		var game := await _boss(0.95)
		var name := OS.get_keycode_string(code)
		key(code, true)
		await until(func() -> bool: return game._state != game.State.GAMEPLAY, "the antenna to be ready")
		await repeat(code, 2.0)
		var kept: bool = is_instance_valid(game) and game._state == game.State.OUTRO and game._dialog_index == 0
		ok(kept, "%s held after winning: the ending is still on its first line (%s)" % [name,
			"state %d, line %d" % [game._state, game._dialog_index] if is_instance_valid(game) else "the screen is gone"])
		key(code, false)
		if not kept:
			continue
		await seconds(1.0)
		for i in 6:
			if game._state == game.State.OUTRO:
				await tap(code)
		ok(game._state == game.State.RESULTS, "%s pressed again goes through the ending" % name)

func test_holding_enter_does_not_restart_a_lost_boss_fight() -> void:
	var game := await _boss(0.1)
	game._boss_time_left = 0.5
	key(KEY_ENTER, true)
	await until(func() -> bool: return game._state != game.State.GAMEPLAY, "the time to run out")
	await repeat(KEY_ENTER, 2.0)
	ok(game._state == game.State.RESULTS, "ENTER held after losing: the result stays on screen (state %d)" % game._state)

func test_pad_special_works_in_the_air() -> void:
	plug(0)
	var stage := await fight()
	stage._hazard_area.monitoring = false
	var fighter: Node = stage._fighter2
	for moment in ["Jump", "Fall"]:
		await ground(stage)
		await press(0, JOY_BUTTON_A)
		await until(func() -> bool: return state(fighter) == moment, "P2 in " + moment, 3.0)
		await press(0, JOY_BUTTON_Y)
		ok(fighter.special_cooldown > 0.0, "Y while in %s fires the special (cooldown %.1f)" % [moment, fighter.special_cooldown])
		await seconds(1.5)

func test_pads_keep_their_player_after_reconnecting() -> void:
	plug(0)  # P2
	plug(1)  # P1
	var stage := await fight()
	unplug(0)
	unplug(1)
	await frames(3)
	plug(1)
	plug(0)
	await frames(3)
	ok(InputManager.get_device(0) == 1 and InputManager.get_device(1) == 0,
		"both drop and come back in the other order: P1=pad%d P2=pad%d (were 1 and 0)" % [InputManager.get_device(0), InputManager.get_device(1)])
	ok(stage._fighter1.device_id == 1 and stage._fighter2.device_id == 0, "and so the fighters")

## The good value is only in the backup: reading the file with a wrong type must not end up erasing it
func test_a_field_of_the_wrong_type_does_not_lose_progress() -> void:
	var good := JSON.stringify({"version": 1, "phase": 3, "sp": 2500, "kt": 90, "wins": 20, "tutorial_shown": true})
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(good.replace("2500", "\"x\""))
	FileAccess.open(SAVE + ".bak", FileAccess.WRITE).store_string(good)
	var progress: Node = load("res://scripts/core/progression_manager.gd").new()
	progress.load_game()
	var loaded: int = progress.signal_points
	progress.save_game()
	progress.save_game()
	var kept := Array(DirAccess.get_files_at("user://")).any(func(file: String) -> bool:
		return file.begins_with("signal_smash_save") and "2500" in FileAccess.get_file_as_string("user://" + file))
	ok(loaded == 2500 or kept, "after two saves the 2500 points still exist (loaded %d, in a file: %s)" % [loaded, kept])
	progress.free()

## Presses ESC until the mini-games are left behind. Returns where that leads
func _back_out() -> String:
	for i in 4:
		if scene_name() != "minigame_test":
			break
		await tap(KEY_ESCAPE)
		await frames(3)
	return scene_name()

func test_back_from_an_academy_minigame_returns_to_the_academy() -> void:
	for played in [false, true]:
		await go("res://scenes/main/training_academy.tscn")
		await tap(KEY_ENTER)
		if not await arrives("minigame_test"):
			return
		if played:
			await tap(KEY_ENTER)
			await seconds(0.5)
		var reached := await _back_out()
		ok(reached == "training_academy", "%s: ESC leads back to the academy (%s)" % ["after playing" if played else "from the goal screen", reached])
	await go(GRID)
	var reached := await _back_out()
	ok(reached == "main_menu", "the grid opened from the menu still leads to the menu (%s)" % reached)
