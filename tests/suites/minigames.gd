extends "res://tests/suite.gd"
## The twelve mini-games: they start, can be left, fit in their time, record the result and play with gamepads.
## Tower Climb depends on the clock: it is in realtime.gd.

## The opaque grid behind the mini-game
func _background(grid: Node) -> bool:
	return grid._draw_node.get_parent().visible

func test_grid_starts_backs_out_and_times_out() -> void:
	for i in 12:
		for back: Key in [KEY_ESCAPE, KEY_R]:
			var grid := await minigame(i)
			var name: String = grid.get_key(i)
			ok(not _background(grid) and base_of(grid).is_running and AudioManager._is_music_playing, name + ": runs, grid hidden, music")
			await tap(back)
			await frames(5)
			ok(_background(grid) and grid._selecting and grid._minigame == null and not AudioManager._is_music_playing,
				"%s: %s goes back to the grid without music" % [name, OS.get_keycode_string(back)])
		var grid := await minigame(i)
		base_of(grid).time_remaining = 0.05
		await seconds(2.6)
		ok(_background(grid) and grid._minigame == null, grid.get_key(i) + ": out of time goes back to the grid")
	var grid := await go(GRID)
	grid._start_minigame()
	grid._return_to_grid()
	await frames(10)
	ok(grid._minigame == null and grid._selecting, "leaving in the same frame as the start")
	grid._start_minigame()
	grid._return_to_grid()
	grid._start_minigame()
	await frames(10)
	ok(grid._minigame != null and base_of(grid).is_running, "leaving and starting again at once")

func test_academy_opens_every_minigame() -> void:
	var minigames: Array = load("res://scenes/main/training_academy.gd").MINIGAMES
	ok(minigames.size() == 12, "the academy lists %d" % minigames.size())
	for i in minigames.size():
		var academy := await go("res://scenes/main/training_academy.tscn")
		academy._minigame_index = i
		await tap(KEY_ENTER)
		await frames(5)
		await tap(KEY_ENTER)
		await frames(15)
		var grid := scene()
		ok(grid.get("_minigame") != null and grid._minigame.scene_file_path == minigames[i].scene and base_of(grid).is_running
			and not _background(grid), "academy -> " + minigames[i].key)
		await tap(KEY_ESCAPE)
		ok(grid._selecting and _background(grid), "  ESC shows the grid")
	await go("res://scenes/main/main_menu.tscn")
	var grid := await go(GRID)
	await frames(10)
	ok(grid._selecting and grid._minigame == null, "the grid from the menu starts nothing by itself")

## Holds the key up to near the value, then taps. keys: up, down, next octet, send
func _solve_ip(game: Node, player: int, keys: Array) -> void:
	var target: Array = game._puzzles[game._player_puzzle_index[player]].octets
	var base: Node = game._base
	for octet in 4:
		var value := func() -> int: return game._player_octets[player][octet]
		if target[octet] >= 20:
			key(keys[0], true)
			while value.call() < target[octet] - 5 and base.is_running:
				await frames()
			key(keys[0], false)
			await frames(4)
		while value.call() != target[octet] and base.is_running:
			var code: Key = keys[0] if value.call() < target[octet] else keys[1]
			key(code, true)
			await seconds(0.05)
			key(code, false)
			await frames(3)  # Ten taps a second
		if octet < 3:
			await tap(keys[2])
	await tap(keys[3])

func test_ip_puzzle_fits_in_time() -> void:
	for player in [1, 2]:
		var keys: Array = [[KEY_W, KEY_S, KEY_D, KEY_J], [KEY_UP, KEY_DOWN, KEY_RIGHT, KEY_L]][player - 1]
		var grid := await minigame(6)
		var game: Node = grid._minigame
		key(keys[0], true)
		await seconds(0.15)
		key(keys[0], false)
		await frames(3)
		ok(game._player_octets[player][0] == 1, "P%d: a 150 ms tap adds exactly 1 (%d)" % [player, game._player_octets[player][0]])
		key(keys[1], true)
		await frames()
		key(keys[1], false)
		await frames(3)
		ok(game._player_octets[player][0] == 0, "P%d: a one frame tap takes 1" % player)
		grid = await minigame(6)
		game = grid._minigame
		var total: float = game._base.time_remaining
		var first := 999.0
		while game._player_completed[player] < 5 and game._base.is_running:
			await _solve_ip(game, player, keys)
			print("  P%d puzzle %d at %.1f s" % [player, game._player_completed[player], total - game._base.time_remaining])
			first = minf(first, total - game._base.time_remaining)
		ok(first <= 10.0, "P%d: first puzzle in %.1f s (10 at most)" % [player, first])
		ok(game._player_completed[player] == 5 and game._base.scores[player] == 500,
			"P%d: the 5 puzzles fit, %.1f s of %.0f" % [player, total - game._base.time_remaining, total])

func test_sniper_counts_every_tap() -> void:
	var grid := await minigame(1)
	var game: Node = grid._minigame
	for player in [1, 2]:
		game._player_cursor[player] = 0
		var keys: Array = [[KEY_D, KEY_A], [KEY_RIGHT, KEY_LEFT]][player - 1]
		for direction in 2:
			for i in 10:
				await frames()
				key(keys[direction], true)
				await frames(3)
				key(keys[direction], false)
				await frames(2)
			var expected: int = [10, 0][direction]
			ok(game._player_cursor[player] == expected, "P%d: ten taps move ten (%d)" % [player, game._player_cursor[player]])

func test_negative_scores_pick_a_winner() -> void:
	for case: Array in [[-20.0, -40.0, 1], [-40.0, -20.0, 2], [-20.0, -20.0, -1], [0.0, 0.0, -1], [5.0, -3.0, 1]]:
		var base: Node = load("res://scripts/minigames/minigame_base.gd").new()
		add_child(base)
		base.start([1, 2])
		base.scores = {1: case[0], 2: case[1]}
		var results: Array = []
		base.game_completed.connect(func(result: Dictionary) -> void: results.append(result))
		base._finish()
		await seconds(2.1)
		var winner := -1
		for player in results[0]:
			if results[0][player].is_winner:
				winner = player
		ok(winner == case[2], "%s against %s: winner %d" % [case[0], case[1], winner])
		base.free()

func test_weather_hits_where_it_is_drawn() -> void:
	var grid := await minigame(7)
	var game: Node = grid._minigame
	game._weather_events.clear()
	game._spawn_weather()
	game._weather_spawn_timer = 9999.0
	var event: Dictionary = game._weather_events[0]
	var field: float = game.FIELD_WIDTH  # Drawn stretched to the screen
	ok(event.x_pos >= field, "weather comes in from the right edge (x=%.0f of %.0f)" % [event.x_pos, field])
	for player in [2, 1]:
		var line: float = field * [0.25, 0.75][player - 1]
		var disagreements := 0
		for x in range(-400, 2000, 7):
			event.x_pos = float(x)
			var drawn: bool = line >= x and line <= x + event.width
			game._player_link[player] = 100.0
			game._player_power[player] = 40.0
			event.intensity = 0.9
			game._update_link(player, 0.1)
			disagreements += int((game._player_link[player] < 100.0) != drawn)
		ok(disagreements == 0, "P%d loses signal exactly while the band is over it (%d off)" % [player, disagreements])

func test_results_are_recorded() -> void:
	var keys: Array = load("res://scenes/main/training_academy.gd").MINIGAMES.map(func(m: Dictionary) -> String: return m.key)
	for i in 12:
		var grid := await minigame(i)
		var played: int = Progression.total_minigames
		base_of(grid).scores = {1: 120.0 + i, 2: 50.0}
		base_of(grid).time_remaining = 0.01
		await seconds(2.4)
		# Some keep scoring until the clock stops
		ok(Progression.total_minigames == played + 1 and Progression.best_minigame_scores.get(grid.get_key(i), 0.0) >= 120.0 + i
			and grid.get_key(i) in keys, grid.get_key(i) + ": recorded with the academy's name")
		if i == 9:
			ok("emote_ping" in Unlocks.unlocked and LocaleManager.t("UNLOCK_EMOTE_PING") in str(grid._unlock_text),
				"the 10th mini-game unlocks, by name: %s" % grid._unlock_text)
	ok(Progression.knowledge_tokens == 180, "12 wins give 180 KT (%d)" % Progression.knowledge_tokens)
	var grid := await minigame(0)
	var tokens: int = Progression.knowledge_tokens
	base_of(grid).scores = {1: 5.0, 2: 50.0}
	base_of(grid).time_remaining = 0.01
	await seconds(2.4)
	ok(Progression.knowledge_tokens == tokens + 5 and Progression.best_minigame_scores.antenna_align == 120.0,
		"a loss gives 5 KT and keeps the best score")
	var saved: Node = load("res://scripts/core/progression_manager.gd").new()
	saved.load_game()
	ok(saved.total_minigames == 13 and saved.knowledge_tokens == tokens + 5, "and it is on disk")
	saved.free()
	grid = await minigame(0)
	var count: int = Progression.total_minigames
	base_of(grid).scores[1] = 999.0
	await tap(KEY_ESCAPE)
	await seconds(2.4)
	ok(Progression.total_minigames == count, "leaving with ESC records nothing")
	grid = await minigame(0)
	base_of(grid).scores[1] = 999.0
	base_of(grid).time_remaining = 0.01
	await seconds(0.5)
	await tap(KEY_ESCAPE)
	await seconds(2.4)
	ok(Progression.total_minigames == count, "ESC on the result screen neither")

func test_arenas_wins_and_ranks_unlock() -> void:
	for arena in GameMgr.ARENA_DATA.size():
		var select := await go("res://scenes/main/arena_select.tscn")
		select._selected = arena
		await tap(KEY_ENTER)
		await frames(3)
	ok(Unlocks.arenas_visited.size() >= 9 and "rio_de_janeiro" in Unlocks.arenas_visited, "arenas visited %s" % [Unlocks.arenas_visited.keys()])
	Unlocks.arenas_visited = {}
	await go("res://scenes/main/arena_select.tscn")
	await tap(KEY_ESCAPE)
	ok(Unlocks.arenas_visited == {}, "ESC in the arena list visits nothing")
	Unlocks.record_arena_visit("Miami")
	Progression.last_fight_result = Progression.record_fight_win(5.0)
	var results := await go("res://scenes/main/victory_screen.tscn")
	await frames(5)
	ok(LocaleManager.t("UNLOCK_UNIFORM_MIAMI") in str(results._unlock_text), "the results screen says it: %s" % results._unlock_text)
	results = await go("res://scenes/main/victory_screen.tscn")
	ok(str(results._unlock_text) == "", "only once")
	var phases: Array = []
	for i in 130:
		Progression.record_fight_win(5.0)
		if i % 3 == 0:
			Progression.record_minigame_result("cable_run", 200.0, true)
		if phases.is_empty() or phases.back() != Progression.current_phase:
			phases.append(Progression.current_phase)
	Unlocks.check_unlocks()
	ok(phases == [1, 2, 3, 4, 5] and "title_leyenda" in Unlocks.unlocked, "ranks go up one by one %s, and give titles" % [phases])

## Every mini-game answers to the pad of each player, and not as the other one. Gamepads: 1 is P1, 0 is P2
func test_gamepads_play_every_minigame() -> void:
	plug(0)
	plug(1)
	for player in [1, 2]:
		var pad: int = 1 if player == 1 else 0
		var other: int = 3 - player
		var grid := await minigame(1)
		var game: Node = grid._minigame
		for which: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
			game._change_timer = 99.0
			game._player_locked_channel[player] = -1
			game._player_lock_timer[player] = 0.0
			button(pad, which, true)
			await seconds(1.2)
			button(pad, which, false)
			await frames(2)
			ok(game._player_locked_channel[player] >= 0, "sniper P%d locks with button %d" % [player, which])
		var cursor: int = game._player_cursor[player]
		var rival: int = game._player_cursor[other]
		await press(pad, JOY_BUTTON_DPAD_LEFT)
		ok(game._player_cursor[player] == cursor - 1 and game._player_cursor[other] == rival, "sniper P%d moves only its cursor" % player)
		grid = await minigame(8)
		game = grid._minigame
		stick(pad, JOY_AXIS_LEFT_Y, -1.0)
		await seconds(0.3)
		stick(pad, JOY_AXIS_LEFT_Y, 0.0)
		await frames(3)
		ok(game._player_bid[player] > 5 and not game._player_bid_locked[player], "auction P%d raises the bid" % player)
		await press(pad, JOY_BUTTON_A)
		ok(game._player_bid_locked[player] and not game._player_bid_locked[other], "auction P%d confirms with A" % player)
		grid = await minigame(9)
		game = grid._minigame
		await press(pad, JOY_BUTTON_DPAD_DOWN)
		ok(game._player_selection[player] == 1 and game._player_selection[other] == 0, "troubleshooter P%d goes down" % player)
		await press(pad, JOY_BUTTON_A)
		ok(game._player_answered[player] and not game._player_answered[other], "troubleshooter P%d confirms with A" % player)
		grid = await minigame(5)
		game = grid._minigame
		await press(pad, JOY_BUTTON_DPAD_DOWN)
		var lane: int = 1 + (0 if player == 1 else 4)
		for which: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
			var before: Variant = game._firewall_state[lane]
			await press(pad, which)
			ok(game._firewall_state[lane] != before, "firewall P%d switches with button %d" % [player, which])
		grid = await minigame(11)
		game = grid._minigame
		await press(pad, JOY_BUTTON_A)
		ok(game._player_spectrum[player][0] and not game._player_spectrum[other].has(true), "CBRS P%d bids" % player)
		await press(pad, JOY_BUTTON_X)
		ok(game._player_mode[player] == 1, "CBRS P%d changes mode" % player)
		await press(pad, JOY_BUTTON_A)
		ok(game._player_cells_deployed[player] == 1 and game._player_cells_deployed[other] == 0, "CBRS P%d deploys" % player)
		grid = await minigame(10)
		game = grid._minigame
		await press(pad, JOY_BUTTON_DPAD_RIGHT)
		game._pending_traffic[player] = 50.0
		await press(pad, JOY_BUTTON_A)
		ok(game._player_active_band[player] == 2 and game._player_packets_routed[player] == 1
			and game._player_packets_routed[other] == 0, "WiFi 7 P%d routes" % player)
		grid = await minigame(6)
		game = grid._minigame
		await press(pad, JOY_BUTTON_DPAD_UP)
		await press(pad, JOY_BUTTON_DPAD_RIGHT)
		ok(game._player_octets[player][0] == 1 and game._player_selected_octet[player] == 1 and game._player_octets[other][0] == 0,
			"IP puzzle P%d moves" % player)
		await press(pad, JOY_BUTTON_A)
		ok(game._base.scores[player] == -20.0 and game._base.scores[other] == 0.0, "IP puzzle P%d sends" % player)
		grid = await minigame(2)
		game = grid._minigame
		for y in 8:
			for x in 10:
				if game._grid[y][x] == 1:
					game._grid[y][x] = 0
		stick(pad, JOY_AXIS_LEFT_X, 1.0)
		await until(func() -> bool: return game._player_selecting[player] or not game._base.is_running, "the cable to reach the end")
		stick(pad, JOY_AXIS_LEFT_X, 0.0)
		await frames(3)
		await press(pad, JOY_BUTTON_A)
		ok(game._player_finished[player] and not game._player_finished[other], "cable run P%d finishes" % player)
		for case: Array in [[0, "_player_elevation"], [4, "_paddle_y"], [7, "_player_power"]]:
			grid = await minigame(case[0])
			game = grid._minigame
			game.get(case[1])[player] = 20.0
			await frames(2)
			var mine: float = game.get(case[1])[player]
			stick(pad, JOY_AXIS_LEFT_Y, -1.0)
			await seconds(0.2)
			stick(pad, JOY_AXIS_LEFT_Y, 0.0)
			ok(game.get(case[1])[player] != mine, "%s P%d: %.0f -> %.0f with the stick" % [grid.get_key(case[0]), player, mine, game.get(case[1])[player]])

func test_the_button_that_starts_is_not_a_press() -> void:
	plug(0)
	plug(1)
	for player in [1, 2]:
		var pad: int = 1 if player == 1 else 0
		for i in [5, 8, 9, 11]:
			var grid := await go(GRID)
			grid._current_scene_idx = i
			grid._showing_goal = true
			await frames()
			button(pad, JOY_BUTTON_A, true)
			await frames(20)
			button(pad, JOY_BUTTON_A, false)
			await until(func() -> bool: return grid._minigame != null and base_of(grid).is_running, "the mini-game")
			await frames(4)
			var game: Node = grid._minigame
			var untouched := false
			match i:
				5: untouched = not game._firewall_state.has(false)
				8: untouched = not game._player_bid_locked[player]
				9: untouched = not game._player_answered[player]
				11: untouched = not game._player_spectrum[player].has(true)
			ok(untouched, "%s P%d: the A that starts it does nothing inside" % [grid.get_key(i), player])
