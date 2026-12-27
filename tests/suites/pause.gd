extends "res://tests/suite.gd"
## The pause menu freezes the fight at any moment, with keyboard or gamepad, and leaving it breaks nothing.

## Everything that must not move while paused
func _snapshot(stage: Node) -> Array:
	return [stage._fighter1.global_position, stage._fighter2.global_position, stage._fighter1.velocity,
		stage._countdown_timer, stage._countdown_step, stage._hazard_antenna.rotation, stage._combo_phase,
		stage._combo_phase_timer, stage._round_over_timer, stage._fighter2.state_machine.states["ko"]._timer,
		stage._fighter1.special_cooldown, stage._camera.position, stage._spectator_hud._uptime]

func _pause_and_go_on(stage: Node, moment: String) -> void:
	await tap(KEY_ESCAPE)
	ok(get_tree().paused and stage._pause_menu.visible, moment + ": paused")
	var before := _snapshot(stage)
	await seconds(0.6)
	ok(_snapshot(stage) == before and Engine.time_scale == 1.0, moment + ": everything stands still, menu at normal speed")
	await tap(KEY_ESCAPE)
	await frames(3)
	ok(not get_tree().paused and not stage._pause_menu.visible and not InputManager.menu_input_enabled, moment + ": goes on")

func test_pause_at_any_moment() -> void:
	GameMgr.p2_char_index = 1  # ING. VERO takes 92%
	var stage := await go(FIGHT)
	await seconds(0.5)
	await _pause_and_go_on(stage, "countdown")
	await until(func() -> bool: return not stage._countdown_active, "the countdown")
	ok(stage._fighter1.can_act(), "the countdown ends as usual")
	key(KEY_D, true)
	await seconds(0.1)
	await _pause_and_go_on(stage, "running")
	key(KEY_D, false)
	stage._fighter1.position.x = -3
	stage._trigger_hit_stop()
	await _pause_and_go_on(stage, "hit stop")
	await until(func() -> bool: return Engine.time_scale == 1.0, "normal speed", 2.0)
	await ground(stage)
	await full_signal(stage)
	for phase in 4:
		await until(func() -> bool: return stage._combo_phase >= phase, "combo phase %d" % phase)
		await frames(5)
		await _pause_and_go_on(stage, "combo phase %d" % phase)
	await until(func() -> bool: return stage._combo_attacker == null, "the end of the combo")
	ok(is_equal_approx(stage._fighter2.damage_accumulated, 35 * 0.92), "the combo hits once after four pauses (%.1f)" % stage._fighter2.damage_accumulated)
	stage._fighter2.trigger_ko()
	await seconds(0.5)
	await _pause_and_go_on(stage, "knock out")
	await until(func() -> bool: return stage._round == 2, "round 2")
	await frames(3)
	ok(stage._fighter2.signal_percent == 100.0 and stage._p1_round_wins == 1, "next round as usual")
	await until(func() -> bool: return not stage._countdown_active, "the countdown")
	stage._fighter1.damage_accumulated = 20.0
	stage._fighter1.signal_percent = 80.0
	await tap(KEY_R)
	ok(stage._fighter1.signal_percent == 80.0 and not get_tree().paused, "R does nothing")
	await tap(KEY_ESCAPE)
	await tap(KEY_SPACE)
	await frames(4)
	ok(not get_tree().paused and state(stage._fighter1) == "Idle", "SPACE resumes without jumping")

func test_pause_with_a_gamepad() -> void:
	plug(0)  # P2
	var stage := await fight()
	stage._hazard_area.monitoring = false
	await ground(stage)
	await press(0, JOY_BUTTON_START)
	ok(get_tree().paused and stage._pause_menu.visible, "START pauses")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	ok(stage._pause_menu._selected == 1, "the pad goes down")
	await press(0, JOY_BUTTON_A)
	ok(stage._pause_menu._showing_controls, "A opens the controls")
	await press(0, JOY_BUTTON_B)
	ok(not stage._pause_menu._showing_controls and get_tree().paused, "B goes back")
	stick(0, JOY_AXIS_LEFT_Y, -1.0)
	await frames(3)
	stick(0, JOY_AXIS_LEFT_Y, 0.0)
	await frames(3)
	ok(stage._pause_menu._selected == 0, "the stick goes up")
	await press(0, JOY_BUTTON_A)
	await frames(4)
	ok(not get_tree().paused and state(stage._fighter2) == "Idle" and state(stage._fighter1) == "Idle",
		"A resumes without a jump: %s %s" % [state(stage._fighter1), state(stage._fighter2)])
	stage._fighter2.combo_meter = 100
	await press(0, JOY_BUTTON_START)
	await press(0, JOY_BUTTON_B)
	await frames(4)
	ok(stage._combo_attacker == null and not get_tree().paused, "B resumes without firing the combo")

func _choose_exit(stage: Node, device := -1) -> void:
	var last: int = stage._pause_menu.OPTIONS.size() - 1
	for i in last:
		if device < 0:
			await tap(KEY_DOWN)
		else:
			await press(device, JOY_BUTTON_DPAD_DOWN)
	ok(stage._pause_menu.OPTIONS[stage._pause_menu._selected] == "PAUSE_EXIT", "exit is the last option")
	if device < 0:
		await tap(KEY_ENTER)
	else:
		await press(device, JOY_BUTTON_A)
	await frames(4)

func test_leaving_from_the_pause_during_a_special() -> void:
	for phase in 4:
		for device in [-1, 0]:
			if device == 0:
				plug(0)
			var stage := await fight(phase)
			await ground(stage)
			await full_signal(stage)
			await until(func() -> bool: return stage._combo_phase >= phase, "combo phase %d" % phase)
			await frames(3)
			if device < 0:
				await tap(KEY_ESCAPE)
			else:
				await press(device, JOY_BUTTON_START)
			await _choose_exit(stage, device)
			ok(scene_name() == "main_menu" and not get_tree().paused and Engine.time_scale == 1.0 and InputManager.menu_input_enabled
				and not "fight" in str(AudioManager._music_wanted),
				"phase %d, %s: menu at normal speed, no fight music (%s)" % [phase, "pad" if device == 0 else "keys", AudioManager._music_wanted])
			if device == 0:
				unplug(0)
			var next := await fight()
			ok(next._fighter1.can_act() and next._fighter2.can_act() and next._fighter1.combo_meter == 0
				and not next._fighter1.is_invincible, "and the next fight starts clean")
