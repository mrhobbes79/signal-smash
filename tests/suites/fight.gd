extends "res://tests/suite.gd"
## Rules of the fight: countdown, stun, FULL SIGNAL, rounds, specials, platforms and time scale.

func test_countdown_locks_the_fighters() -> void:
	var stage := await go(FIGHT)
	var p1: Node = stage._fighter1
	var p2: Node = stage._fighter2
	await seconds(0.5)
	var start := [p1.position.x, p2.position.x]
	var codes := [KEY_A, KEY_RIGHT, KEY_SPACE, KEY_SHIFT, KEY_J, KEY_L, KEY_Q, KEY_K]
	for code: Key in codes:
		key(code, true)
	var acted := 0
	var held := true
	while stage._countdown_active:
		await frames()
		if stage._countdown_active and (state(p1) != "Idle" or state(p2) != "Idle" or p1.special_cooldown > 0.0 or p2.special_cooldown > 0.0):
			acted += 1
		if held and stage._countdown_step == 3:
			held = false
			key(KEY_A, false)
			key(KEY_RIGHT, false)
	await seconds(0.2)
	ok(acted == 0, "nobody acts during 3-2-1 (%d frames)" % acted)
	ok(absf(p1.position.x - start[0]) < 0.01 and absf(p2.position.x - start[1]) < 0.01,
		"and nobody moved: %s %s" % [p1.position, p2.position])

func test_next_round_starts_still() -> void:
	var stage := await fight()
	key(KEY_RIGHT, true)
	await frames(5)
	stage._fighter1.trigger_ko()
	await until(func() -> bool: return stage._round == 2, "round 2")
	key(KEY_RIGHT, false)
	await seconds(1.0)
	await until(func() -> bool: return not stage._countdown_active, "the countdown of round 2")
	var p2: Node = stage._fighter2
	ok(absf(p2.position.x - 3.0) < 0.01 and p2.signal_percent == 100.0, "P2 waits at its spot: %s" % p2.position)

func test_full_signal_stops_the_rival() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	await ground(stage)
	var p2: Node = stage._fighter2
	key(KEY_LEFT, true)
	await seconds(0.1)
	ok(p2.velocity.x < -1.0, "P2 is walking (%.1f)" % p2.velocity.x)
	await full_signal(stage)
	key(KEY_LEFT, false)
	var at: float = p2.position.x
	# Only up to the hit: the knockback moves P2 more than a metre in one physics frame
	var walked := 0.0
	while stage._combo_phase < 2:
		walked = maxf(walked, absf(p2.position.x - at))
		await frames()
	ok(walked < 0.3, "P2 does not walk on by itself (%.2f m)" % walked)

func test_stunned_or_down_cannot_act() -> void:
	for i in 2:
		var stage := await fight()
		stage._hazard_area.monitoring = false
		await ground(stage)
		var fighter: Node = [stage._fighter1, stage._fighter2][i]
		var codes: Array = [[KEY_SPACE, KEY_J, KEY_Q, KEY_E], [KEY_SHIFT, KEY_L, KEY_K, KEY_O]][i]
		fighter.take_damage(50, fighter.position + Vector3(0.5, 0, 0), 0.5)
		fighter.combo_meter = 100.0
		fighter.hitstun_timer = 1.0
		await frames(3)
		var states: Array = []
		for code: Key in codes:
			await tap(code)
			states.append(state(fighter))
		ok(states == ["Hit", "Hit", "Hit", "Hit"] and stage._combo_attacker == null and fighter.special_cooldown <= 0.0,
			"P%d stunned does nothing %s" % [i + 1, states])
		await ground(stage)
		fighter.combo_meter = 100.0
		fighter.trigger_ko()
		await frames(3)
		states = []
		for code: Key in codes:
			await tap(code)
			states.append(state(fighter))
		ok(states == ["KO", "KO", "KO", "KO"] and stage._combo_attacker == null, "P%d down does nothing %s" % [i + 1, states])

func test_keyboard_jumps_and_attacks() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	for i in 2:
		await ground(stage)
		var fighter: Node = [stage._fighter1, stage._fighter2][i]
		var jump: Key = [KEY_SPACE, KEY_SHIFT][i]
		var attack: Key = [KEY_J, KEY_L][i]
		await tap(jump)
		await seconds(0.1)
		await tap(jump)
		ok(not fighter.can_double_jump and state(fighter) == "Jump", "P%d double jump" % (i + 1))
		await seconds(1.6)
		await tap(attack)
		ok(state(fighter) == "Attack", "P%d attacks" % (i + 1))
		await tap(jump)
		ok(state(fighter) == "Attack", "P%d cannot jump out of an attack" % (i + 1))
		await seconds(0.6)
		await tap(jump)
		await seconds(0.1)
		await tap(attack)
		ok(state(fighter) == "Attack", "P%d attacks in the air" % (i + 1))
		await seconds(1.0)

func test_attack_damages_the_rival() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	await ground(stage)
	stage._fighter2.position.x = stage._fighter1.position.x + 0.9
	await frames(5)
	await tap(KEY_J)
	await seconds(0.3)
	# Vero takes 8.32 (Rico, PWR 6) times 0.92 (DEF 7)
	ok(is_equal_approx(stage._fighter2.damage_accumulated, 8.32 * 0.92), "one swing, one hit: %.2f" % stage._fighter2.damage_accumulated)
	ok(stage._stats[0].hits == 1 and is_equal_approx(stage._fighter1.combo_meter, stage._fighter1.COMBO_HIT_CHARGE),
		"counted, and the meter charges (%s)" % stage._fighter1.combo_meter)

func test_full_signal_hits_once_at_any_frame_rate() -> void:
	GameMgr.p2_char_index = 1  # ING. VERO, DEF 7: takes 92%
	for deltas: Array in [[8], [16], [50], [16, 17], [8, 50, 16, 33], [3000]]:
		var stage := await fight()
		stage._hazard_area.monitoring = false
		stage.set_process(false)
		stage._fighter1.combo_meter = 100.0
		stage._trigger_combo(stage._fighter1, stage._fighter2)
		var step := 0
		while stage._combo_attacker and step < 2000:
			stage._process(deltas[step % deltas.size()] / 1000.0)
			step += 1
		ok(is_equal_approx(stage._fighter2.damage_accumulated, 35 * 0.92) and not stage._fighter1.controls_locked,
			"frames of %s ms: %.1f of damage, once" % [deltas, stage._fighter2.damage_accumulated])

func test_knocked_out_by_full_signal_stays_down() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	await ground(stage)
	stage._fighter2.damage_accumulated = 80.0
	await full_signal(stage)
	await until(func() -> bool: return stage._round_over, "the knock out")
	var revived := 0
	var spent := 0.0
	while stage._round == 1 and spent < 10.0:
		await frames()
		spent += get_process_delta_time()
		if stage._round == 1 and stage._fighter2.signal_percent > 0.0:
			revived += 1
	ok(revived == 0 and spent > 2.3, "the loser stays down while it is announced (%.1f s, %d frames up)" % [spent, revived])
	await until(func() -> bool: return not stage._countdown_active, "round 2")
	await frames(3)
	await tap(KEY_L)
	ok(state(stage._fighter2) == "Attack", "and fights again in round 2")
	await seconds(0.6)
	stage._fighter2.trigger_ko()
	await seconds(1.0)
	stage._fighter1.take_damage(500, Vector3.ZERO, 1)
	ok(stage._fighter1.signal_percent > 0.0 and stage._p1_round_wins == 2, "the winner cannot be hit any more")

func test_rounds_on_the_hud_and_results() -> void:
	var stage := await fight()
	var hud: Node = stage._spectator_hud
	ok(hud.visible and hud.round_number == 1 and hud.round_wins == ([0, 0] as Array[int]), "HUD from the start")
	stage._fighter2.trigger_ko()
	await frames(3)
	ok(hud.round_wins == ([1, 0] as Array[int]), "round counted %s" % [hud.round_wins])
	await until(func() -> bool: return stage._round == 2 and not stage._countdown_active, "round 2")
	ok(hud.round_number == 2 and stage._fighter2.signal_percent == 100.0, "round 2 starts with both as new")
	stage._fighter1.trigger_ko()
	await until(func() -> bool: return stage._round == 3 and not stage._countdown_active, "round 3")
	stage._fighter2.trigger_ko()
	await arrives("victory_screen")
	ok(Progression.total_fights == 1 and Progression.total_wins == 1 and Progression.last_fight_result.p1_rounds == 2,
		"2-1: one fight won %s" % Progression.last_fight_result)

func test_perfect_only_without_damage() -> void:
	# name, P1 is hurt in round 1, who loses each round (H: the damage is healed first), perfect
	var cases := [["2-1 hurt in R1", true, "LWW", false], ["2-0 hurt in R1", true, "WW", false],
		["2-0 untouched", false, "WW", true], ["2-1 lost a round untouched", false, "LWW", false], ["2-0 healed", true, "HW", false]]
	for case: Array in cases:
		var stage := await fight()
		stage._hazard_area.monitoring = false
		Progression.last_fight_result = {}
		for i in case[2].length():
			if i == 0 and case[1]:
				stage._fighter1.take_damage(15, stage._fighter1.position - Vector3(1, 0, 0), 0.1)
				await frames(3)
			if case[2][i] == "H":
				stage._fighter1.damage_accumulated = 0.0
				stage._fighter1.signal_percent = 100.0
				await frames(2)
			await win_round(stage, stage._fighter1 if case[2][i] == "L" else stage._fighter2)
		await frames(3)
		ok(Progression.last_fight_result.get("perfect") == case[3], "%s: perfect=%s" % [case[0], Progression.last_fight_result.get("perfect")])

func _modifiers(fighter: Node) -> Array:
	return [snappedf(fighter.equip_range_mod, 0.001), snappedf(fighter.equip_speed_mod, 0.001),
		snappedf(fighter.equip_power_mod, 0.001), fighter.get_node("Model/Hitbox").scale.snappedf(0.001), fighter.special_shield_active]

func test_specials_do_not_stack() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	for fighter: Node in [stage._fighter1, stage._fighter2]:
		var base := _modifiers(fighter)
		var left: PackedStringArray = []
		for special in ["long_range_beam", "massive_mimo", "stable_link", "gps_sync", "beam_focus", "edge_routing", "quick_link", "fast_routing", "other"]:
			fighter.equip_specials.assign([special])
			for i in 3:
				fighter.activate_special()
				await frames(2)
				fighter.reset_fighter()
				await frames()
			if _modifiers(fighter) != base or fighter.is_invulnerable():
				left.append("%s %s" % [special, _modifiers(fighter)])
		ok(left.is_empty(), "P%d: nothing left after 3 rounds of each special %s" % [fighter.player_id, left])
	# And when it runs out by itself
	var rico: Node = stage._fighter1
	rico.equip_specials.clear()
	ok(not await attack_reaches(rico, stage._fighter2, 1.45), "Rico does not reach 1.45 m")
	await seconds(0.3)
	rico.reset_fighter()
	rico.activate_special()
	ok(await attack_reaches(rico, stage._fighter2, 1.45), "with Long Range Beam it does")
	await until(func() -> bool: return rico.equip_range_mod <= 0.0, "the end of the special", 5.0)
	ok(rico.get_node("Model/Hitbox").scale.is_equal_approx(Vector3.ONE * rico.get_hitbox_scale())
		and not await attack_reaches(rico, stage._fighter2, 1.45), "and after it, not again")

func test_special_shields_do_not_cancel_each_other() -> void:
	var stage := await fight()
	stage._hazard_area.monitoring = false
	var fighter: Node = stage._fighter1
	fighter.equip_specials.assign(["fast_routing"])
	fighter.activate_special()
	await frames(2)
	fighter.take_damage(10, Vector3.ZERO, 1)
	ok(fighter.damage_accumulated == 0.0, "Fast Routing protects")
	fighter.is_invincible = true
	fighter.special_active_timer = 0.01
	await seconds(0.1)
	fighter.take_damage(10, Vector3.ZERO, 1)
	ok(fighter.is_invincible and fighter.damage_accumulated == 0.0, "its end keeps any other protection")
	fighter.is_invincible = false
	fighter.take_damage(10, Vector3.ZERO, 1)
	ok(is_equal_approx(fighter.damage_accumulated, 10.0 * (1.0 - fighter.get_defense_reduction())), "without any, damage")
	fighter.reset_fighter()
	fighter.equip_specials.assign(["gps_sync"])
	fighter.activate_special()
	fighter.special_active_timer = 1.0
	fighter.combo_meter = 100.0
	stage._trigger_combo(fighter, stage._fighter2)
	await seconds(1.5)
	ok(stage._combo_attacker == fighter and fighter.is_invincible, "a special ends during the combo: still protected")
	await until(func() -> bool: return stage._combo_attacker == null, "the end of the combo")
	ok(not fighter.is_invincible, "and not after it")

func test_platforms_are_one_way() -> void:
	var stage := await fight(0)
	stage._hazard_area.monitoring = false
	for i in 2:
		var fighter: Node = [stage._fighter1, stage._fighter2][i]
		var jump: Key = [KEY_SPACE, KEY_SHIFT][i]
		var drop: Key = [KEY_S, KEY_DOWN][i]
		await ground(stage)
		fighter.position = Vector3(5, 0.05, 0)
		await seconds(0.2)
		await tap(jump)
		await seconds(1.2)
		ok(absf(fighter.position.y - 2.2) < 0.02 and fighter.is_on_floor(), "P%d jumps through and lands on top (y=%.2f)" % [i + 1, fighter.position.y])
		var low := 9.0
		var high := -9.0
		for frame in 120:
			await physics_frames()
			low = minf(low, fighter.position.y)
			high = maxf(high, fighter.position.y)
		ok(high - low < 0.003, "P%d stands without shaking (%.4f m)" % [i + 1, high - low])
		key(drop, true)
		await frames(3)
		key(drop, false)
		await seconds(0.8)
		ok(absf(fighter.position.y) < 0.02, "P%d drops through (y=%.2f)" % [i + 1, fighter.position.y])

func test_time_scale_is_normal_after_leaving() -> void:
	for how in ["results", "free"]:
		var stage := await fight()
		stage._trigger_hit_stop()
		ok(Engine.time_scale < 1.0, "hit stop slows the game")
		if how == "results":
			get_tree().change_scene_to_file("res://scenes/main/victory_screen.tscn")
		else:
			stage.queue_free()
		await frames(3)
		ok(Engine.time_scale == 1.0, "leaving by %s: time scale %.2f" % [how, Engine.time_scale])
		Engine.time_scale = 1.0

func test_every_arena_has_its_hazard() -> void:
	for arena in GameMgr.ARENA_DATA.size():
		GameMgr.selected_arena = arena
		var stage := await go(FIGHT)
		ok(stage._hazard_antenna != null and stage._hazard_area != null and GameMgr.get_arena().hazard == "rotating_antenna"
			and get_tree().get_nodes_in_group("one_way_platforms").size() > 0, "%s: antenna and platforms" % GameMgr.get_arena().name)
