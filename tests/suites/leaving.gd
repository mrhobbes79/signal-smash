extends "res://tests/suite.gd"
## Leaving a screen in the middle of whatever it waits for. The exported game does not check what scripts use: code that goes
## on without its screen closes it. Here that is an error of the engine, and run.sh counts them.

const MENU := "res://scenes/main/main_menu.tscn"

## The screen goes and what it was waiting for ends without it. The engine does the same for part of a frame in every change
## of scene; here it lasts, so that every wait ends in it
func _leave(moment: String) -> void:
	var left := scene()
	await get_tree().physics_frame  # As a key of the player: before what waits for the next frame
	get_tree().root.remove_child(left)
	get_tree().current_scene = null
	await seconds(2.5)
	left.free()
	await go(MENU)
	ok(scene_name() == "main_menu" and not get_tree().paused and Engine.time_scale == 1.0, "leaving: " + moment)

func test_versus_card() -> void:
	for wait in [0.0, 1.0, 2.75]:
		await go("res://scenes/main/versus_card.tscn")
		await seconds(wait)
		if scene_name() == "versus_card":
			await _leave("versus card, %.2f s" % wait)

func test_fight() -> void:
	await go(FIGHT)
	await _leave("countdown")
	for who in GameMgr.CHARACTER_DATA.size():
		GameMgr.p1_char_index = who
		for phase in 4:
			var stage := await fight()
			await ground(stage)
			await full_signal(stage)
			await until(func() -> bool: return stage._combo_phase >= phase, "phase %d" % phase)
			await _leave("special of character %d, phase %d" % [who, phase])
	var stage := await fight()
	await ground(stage)
	await tap(KEY_J)
	await _leave("a blow")
	stage = await fight()
	stage._fighter2.trigger_ko()
	await seconds(0.3)
	await _leave("a knock out")

func test_pause_that_closes() -> void:
	var stage := await fight()
	await tap(KEY_ESCAPE)
	stage._pause_menu._close()
	await _leave("the pause as it closes")

func test_the_victory_screen_on_its_way() -> void:
	for wait in [0.0, 1.0]:
		var stage := await fight()
		stage._p1_round_wins = 1
		stage._fighter2.trigger_ko()
		await until(func() -> bool: return stage._match_over, "the end of the match")
		await seconds(wait)
		await _leave("end of the match, %.1f s" % wait)
	var stage := await fight()
	stage._p1_round_wins = 1
	stage._fighter2.trigger_ko()
	await arrives("victory_screen")
	await _leave("the victory screen")

func test_attract_demo() -> void:
	load("res://scenes/main/conference_mode.gd").is_attract = true
	var demo := await go("res://scenes/main/conference_mode.tscn")
	for phase: String in demo.Phase:
		load("res://scenes/main/conference_mode.gd").is_attract = true
		demo = await go("res://scenes/main/conference_mode.tscn")
		if await until(func() -> bool: return demo._phase >= demo.Phase[phase], phase, 120.0):
			await _leave("demo, " + phase)

func test_minigames() -> void:
	for index in 12:
		var grid := await go(GRID)
		var title: String = grid.get_key(index)
		grid._current_scene_idx = index
		grid._start_minigame()
		await _leave(title + " as it opens")
		grid = await minigame(index)
		await seconds(1.0)
		await _leave(title)
		grid = await minigame(index)
		base_of(grid)._finish()
		await _leave(title + " when it ends")
	var grid := await minigame(8)
	grid._minigame._round_timer = 0.0
	await frames(3)
	await _leave("the auction, between two rounds")

func test_campaign() -> void:
	for chapter in range(1, 8):
		CampaignData.current_chapter = chapter
		var game := await go("res://scenes/campaign/campaign_chapter.tscn")
		await _leave("chapter %d, first lines" % chapter)
		CampaignData.current_chapter = chapter
		game = await go("res://scenes/campaign/campaign_chapter.tscn")
		game._start_gameplay()
		await seconds(1.0)
		await _leave("chapter %d" % chapter)
