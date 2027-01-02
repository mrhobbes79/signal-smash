extends "res://tests/suite.gd"
## Rules that follow the clock and not the frames: run.sh runs this suite without --fixed-fps.

## Milliseconds until the game is at normal speed again
func _frozen_for() -> float:
	var from := Time.get_ticks_usec()
	while Engine.time_scale < 1.0 and Time.get_ticks_usec() - from < 3_000_000:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 1000.0

func test_hit_stop_lasts_in_real_time() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	var lasted: Array = []
	for i in 6:
		await frames(4)
		stage._trigger_hit_stop()
		lasted.append(snappedf(await _frozen_for(), 0.1))
	# 50 ms of the clock. In game time, slowed to 0.05, it would be a second
	ok(lasted.min() >= 45.0 and lasted.max() < 400.0, "hit stop of 50 ms: %s" % [lasted])
	await ground(stage)
	stage._fighter2.position.x = stage._fighter1.position.x + 0.9
	await frames(3)
	await tap(KEY_J)
	var frozen := Engine.time_scale < 1.0
	if not frozen:
		await until(func() -> bool: return Engine.time_scale < 1.0, "the hit stop of a real blow", 1.0)
	var real := await _frozen_for()
	ok(real < 400.0, "a real blow freezes and lets go (%.1f ms)" % real)
	stage._trigger_hit_stop()
	await frames()
	stage._trigger_hit_stop()
	await seconds(0.25)
	ok(Engine.time_scale == 1.0, "two blows in a row end at normal speed")

## The climb slips when tapped too fast, by the clock: these steps wait 0.3 s of it.
## `climb` and `secure` take the player number
func _race(game: Node, climb: Callable, secure: Callable) -> void:
	var from := Time.get_ticks_msec()
	while game._base.is_running and (game._player_height[1] < 100.0 or game._player_height[2] < 100.0):
		for player in [1, 2]:
			if game._player_height[player] in [20.0, 45.0, 70.0]:
				await secure.call(player)
			if game._player_height[player] < 100.0:
				await climb.call(player)
		await seconds(0.3)
	ok(game._player_height[1] == 100.0 and game._player_height[2] == 100.0 and game._base.is_running,
		"both reach 100 in %.1f s of %.0f" % [(Time.get_ticks_msec() - from) / 1000.0, game._base.duration_seconds])

func test_tower_climb_can_be_won() -> void:
	var grid := await minigame(3)
	await _race(grid._minigame,
		func(player: int) -> void: await tap([KEY_J, KEY_L][player - 1]),
		func(player: int) -> void: await tap([KEY_SPACE, KEY_SHIFT][player - 1]))

func test_tower_climb_penalties() -> void:
	var grid := await minigame(3)
	var game: Node = grid._minigame
	for i in 5:
		await tap(KEY_J)
		await tap(KEY_L)
		await seconds(0.3)
	ok(game._player_height[1] == 5.0 and game._player_height[2] == 5.0,
		"passing a checkpoint without securing falls back: %.0f %.0f" % [game._player_height[1], game._player_height[2]])
	await tap(KEY_J)
	await tap(KEY_J)
	await tap(KEY_L)
	await tap(KEY_L)
	ok(game._player_height[1] < 10.0 and game._player_height[2] < 10.0,
		"tapping too fast slips: %.0f %.0f" % [game._player_height[1], game._player_height[2]])

func test_tower_climb_with_gamepads() -> void:
	plug(0)  # P2
	plug(1)  # P1
	var grid := await minigame(3)
	await _race(grid._minigame,
		func(player: int) -> void: await press(1 if player == 1 else 0, JOY_BUTTON_X),
		func(player: int) -> void: await press(1 if player == 1 else 0, JOY_BUTTON_A))
