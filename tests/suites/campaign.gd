extends "res://tests/suite.gd"
## The seven chapters from the map to the last one, by keyboard and by gamepad, and the rules of the final boss.

const CHAPTER := "res://scenes/campaign/campaign_chapter.tscn"

## Presses whatever chapter `number` asks for, one step per call
func _play(game: Node, number: int) -> void:
	match number:
		1:
			if game._morse_index < 10 and absf(game._morse_beats[game._morse_index] - game._game_timer) < 0.05:
				await tap(KEY_SPACE)
		2:
			if game._radio_targets:
				var off: float = game._radio_targets[0] - game._radio_freq
				key(KEY_D, off > 1.0)
				key(KEY_A, off < -1.0)
				if absf(off) < 1.5 and game._radio_lock_timer <= 0.0:
					key(KEY_D, false)
					key(KEY_A, false)
					await tap(KEY_SPACE)
		3:
			await taps([KEY_LEFT, KEY_LEFT, KEY_UP, KEY_SPACE, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_DOWN, KEY_DOWN, KEY_SPACE, KEY_TAB])
		4:
			for i in game.QUIZ_ANSWERS[game._quiz_index]:
				await tap(KEY_DOWN)
			await taps([KEY_ENTER, KEY_ENTER])
		5:
			await taps([KEY_LEFT, KEY_DOWN, KEY_DOWN, KEY_RIGHT, KEY_ENTER])
		6:
			var off: float = wrapf(game._dish_targets[game._dish_current] - game._dish_angles[game._dish_current], -180.0, 180.0)
			key(KEY_D, off > 0.0)
			key(KEY_A, off < 0.0)
		7:
			await _dodge_and_install(game, KEY_SPACE, KEY_A, KEY_D)

## Steps to the nearest free spot while a paper is about to land, installs the rest of the time
func _dodge_and_install(game: Node, install: Key, left: Key, right: Key) -> void:
	var near: Array = game._boss_papers.filter(func(paper: Dictionary) -> bool: return paper.y > 0.66 and paper.y < 0.97)
	if not near.any(func(paper: Dictionary) -> bool: return absf(paper.x - game._boss_player_x) < 0.085):
		key(install, true)
		return
	key(install, false)
	await frames(2)
	var best := 99
	for step in range(-12, 13):
		var x: float = game._boss_player_x + step * 0.05
		if x > 0.04 and x < 0.96 and absi(step) < absi(best) \
				and near.all(func(paper: Dictionary) -> bool: return absf(paper.x - x) > 0.09):
			best = step
	if best != 99:
		for i in absi(best):
			await tap(right if best > 0 else left)

func test_whole_campaign_with_the_keyboard() -> void:
	for number in range(1, 8):
		var map := await go("res://scenes/campaign/campaign_mode.tscn")
		for i in number - 1:
			await tap(KEY_DOWN)
		await tap(KEY_ENTER)
		if not await arrives("campaign_chapter"):
			return
		var game := scene()
		ok(map != game and game._chapter == number, "chapter %d opens" % number)
		var taps_left := 40
		while game._state == game.State.INTRO and taps_left > 0:
			await tap(KEY_ENTER)
			taps_left -= 1
		var spent := 0.0
		while game._state == game.State.GAMEPLAY and spent < 80.0:
			await _play(game, number)
			await frames()
			spent += get_process_delta_time()
		release_all()
		taps_left = 40
		while game._state == game.State.OUTRO and taps_left > 0:
			await tap(KEY_ENTER)
			taps_left -= 1
		ok(game._state == game.State.RESULTS and number in Progression.campaign_chapters_complete,
			"chapter %d completed, %.0f of %.0f" % [number, game._score, game._max_score])
		await seconds(1.0)  # A screen may ignore keys for a moment when it appears
		await tap(KEY_ENTER)
		await arrives("campaign_mode")
	ok(Progression.campaign_chapters_complete.size() == 7 and Progression.signal_points == 7 * 150, "7 of 7, rewarded once each")

func _chapter(number: int) -> Node:
	CampaignData.current_chapter = number
	var game := await go(CHAPTER)
	await frames(3)
	game._start_gameplay()
	await frames(2)
	return game

func test_campaign_with_a_gamepad() -> void:
	plug(0)
	var game := await _chapter(1)
	while game._game_active:
		if game._morse_index < 10 and absf(game._morse_beats[game._morse_index] - game._game_timer) < 0.05:
			await press(0, JOY_BUTTON_A)
		await frames()
	ok(game._score == 10.0, "chapter 1 on the beat: %d of 10" % game._score)
	game = await _chapter(1)
	await until(func() -> bool: return not game._game_active, "chapter 1 to end by itself", 60.0)
	ok(game._score == 0.0, "chapter 1 untouched scores 0")
	game = await _chapter(2)
	stick(0, JOY_AXIS_LEFT_X, -1.0)
	await until(func() -> bool: return game._radio_freq < 0.5, "the low end of the dial")
	stick(0, JOY_AXIS_LEFT_X, 1.0)
	while game._game_active and game._radio_found < 5 and game._radio_freq < 99.9:
		if game._radio_lock_timer <= 0.0 and game._radio_targets.any(func(target: float) -> bool: return absf(game._radio_freq - target) < 1.0):
			await press(0, JOY_BUTTON_A)
		await frames()
	stick(0, JOY_AXIS_LEFT_X, 0.0)
	ok(game._radio_found == 5, "chapter 2: %d of 5 stations" % game._radio_found)
	game = await _chapter(3)
	game._tower_cursor = Vector2i(2, 2)
	await press(0, JOY_BUTTON_A)
	game._tower_cursor = Vector2i(6, 3)
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_Y)
	ok(game._tower_grid.size() == 1, "chapter 3: Y takes the last tower back")
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_X)
	ok(game._score == 4.0 and game._state == game.State.OUTRO, "chapter 3: X ends with %d of 4" % game._score)
	game = await _chapter(6)
	stick(0, JOY_AXIS_LEFT_X, 1.0)
	await until(func() -> bool: return not game._game_active, "the dishes", 60.0)
	stick(0, JOY_AXIS_LEFT_X, 0.0)
	ok(game._score == 3.0, "chapter 6: %d of 3 dishes" % game._score)
	game = await _chapter(7)
	button(0, JOY_BUTTON_A, true)
	await seconds(0.5)
	ok(game._boss_installing and game._boss_antenna_progress > 0.0, "boss: held A installs")
	button(0, JOY_BUTTON_A, false)
	await frames(3)
	var x: float = game._boss_player_x
	await press(0, JOY_BUTTON_DPAD_LEFT)
	ok(game._boss_player_x < x, "boss: the pad dodges")
	game = await _chapter(4)
	for question in 5:
		while game._quiz_selected != game.QUIZ_ANSWERS[game._quiz_index]:
			await press(0, JOY_BUTTON_DPAD_DOWN)
		await press(0, JOY_BUTTON_A)
		await press(0, JOY_BUTTON_A)
	ok(game._score == 5.0, "chapter 4: %d of 5" % game._score)

func _boss() -> Node:
	Progression.campaign_chapters_complete.clear()
	return await _chapter(7)

func test_boss_rules() -> void:
	Engine.time_scale = 4.0
	var game := await _boss()
	await tap(KEY_SPACE)
	await until(func() -> bool: return not game._game_active, "the end", 200.0)
	ok(game._boss_antenna_progress < 1.0 and game._state == game.State.RESULTS, "one tap does not win: %.2f" % game._boss_antenna_progress)
	ok(not 7 in Progression.campaign_chapters_complete and Progression.signal_points == 0 and Progression.knowledge_tokens == 0,
		"losing completes and pays nothing")
	await seconds(2.0)  # Engine time runs four times faster here
	await tap(KEY_ENTER)
	ok(game._state == game.State.GAMEPLAY and game._boss_time_left > 55 and game._boss_hits == 0, "ENTER tries again")
	for start: float in [0.5, 0.05, 0.95]:
		game = await _boss()
		game._boss_player_x = start
		key(KEY_SPACE, true)
		var best := 0.0
		while game._game_active:
			await frames()
			best = maxf(best, game._boss_antenna_progress)
		key(KEY_SPACE, false)
		ok(best < 1.0 and not 7 in Progression.campaign_chapters_complete,
			"holding without dodging does not win (from %.2f: best %.2f, %d hits)" % [start, best, game._boss_hits])
	game = await _boss()
	key(KEY_SPACE, true)
	await frames(3)
	var x: float = game._boss_player_x
	await taps([KEY_A, KEY_D, KEY_D])
	ok(game._boss_player_x == x, "installing, it cannot move")
	key(KEY_SPACE, false)
	await frames(3)
	await tap(KEY_A)
	ok(game._boss_player_x < x, "released, it can")
	game = await _boss()
	key(KEY_SPACE, true)
	await frames(3)
	var progress := 0.0
	while game._boss_hits == 0 and game._game_active:
		progress = game._boss_antenna_progress
		await frames()
	ok(game._boss_antenna_progress < progress, "a hit takes progress away (%.3f -> %.3f)" % [progress, game._boss_antenna_progress])
	key(KEY_SPACE, false)
	Engine.time_scale = 2.0
	for attempt in 2:
		game = await _boss()
		while game._game_active:
			await _dodge_and_install(game, KEY_SPACE, KEY_A, KEY_D)
			await frames()
		key(KEY_SPACE, false)
		ok(game._boss_antenna_progress >= 1.0 and game._boss_time_left > 0,
			"dodging wins, in %.1f s with %d hits" % [60.0 - game._boss_time_left, game._boss_hits])
	Engine.time_scale = 1.0
	while game._state == game.State.OUTRO:
		await tap(KEY_ENTER)
	ok(7 in Progression.campaign_chapters_complete and Progression.signal_points == 150 and Progression.knowledge_tokens == 20,
		"winning completes and pays")
