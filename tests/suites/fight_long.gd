extends "res://tests/suite.gd"
## Slower rules, over every character and arena: stats, reach, facing, camera, platforms, equipment and a whole match.

const SPECIALS := ["long_range_beam", "gps_sync", "beam_focus", "quick_link", "fast_routing"]

func _effective(fighter: Node) -> Array:
	return [fighter.get_move_speed(), fighter.get_damage_multiplier(), fighter.get_hitbox_scale(),
		fighter.get_defense_reduction(), fighter.get_node("Model/Hitbox").scale]

func test_character_stats_change_the_fight() -> void:
	var data := GameMgr.CHARACTER_DATA
	var select := await go("res://scenes/main/character_select.tscn")
	var in_select: Array = select.CHARACTERS.map(func(c: Dictionary) -> Dictionary: return c.stats)
	var academy := await go("res://scenes/main/training_academy.tscn")
	ok(in_select == academy.CHARACTERS.map(func(c: Dictionary) -> Dictionary: return c.stats)
		and in_select == data.map(func(c: Dictionary) -> Dictionary: return c.stats), "select, academy and fight show one source")
	var ran := {}
	var flew := {}
	var dealt := {}
	var taken := {}
	var hitbox := {}
	for i in 4:
		GameMgr.p1_char_index = i
		GameMgr.p2_char_index = 0 if i else 1
		var stage := await fight()
		stage._hazard_area.monitoring = false
		var fighter: Node = stage._fighter1
		var target: Node = stage._fighter2
		await ground(stage)
		target.position = Vector3(0, 0.05, -3)
		fighter.position = Vector3(-6, 0.05, 2.5)
		await seconds(0.2)
		var from: float = fighter.position.x
		key(KEY_D, true)
		await physics_frames(30)
		ran[i] = fighter.position.x - from
		key(KEY_D, false)
		await seconds(0.2)
		fighter.position = Vector3(-6, 3.0, 2.5)
		fighter.velocity = Vector3.ZERO
		fighter.state_machine._on_state_transition("fall")
		key(KEY_D, true)
		await physics_frames(20)
		flew[i] = fighter.position.x + 6.0
		key(KEY_D, false)
		await seconds(0.6)
		hitbox[i] = fighter.get_node("Model/Hitbox").scale.x
		fighter.reset_fighter()
		fighter.take_damage(10, fighter.position + Vector3(1, 0, 0), 0.1)
		taken[i] = fighter.damage_accumulated
		await ground(stage)
		target.stats = {}
		await attack_reaches(fighter, target, 0.9)
		dealt[i] = target.damage_accumulated
		var base := _effective(fighter)
		var stuck: PackedStringArray = []
		for special in SPECIALS:
			fighter.reset_fighter()
			fighter.equip_specials.assign([special])
			fighter.activate_special()
			await frames(2)
			var during := _effective(fighter)
			fighter.special_active_timer = 0.01
			await seconds(0.1)
			if during == base or _effective(fighter) != base:
				stuck.append(special)
		ok(stuck.is_empty(), "%s: each special changes it and goes back %s" % [data[i].name, stuck])
	print("  ran %s\n  air %s\n  dealt %s\n  taken %s\n  hitbox %s" % [ran, flew, dealt, taken, hitbox])
	ok(ran[3] > ran[2] * 1.15 and flew[3] > flew[2] * 1.1, "MorXel is faster than Don Aurelio, on the floor and in the air")
	ok(dealt[2] > dealt[3] and taken[2] < taken[3], "Don Aurelio hits harder and takes less than MorXel")
	ok(hitbox[1] > hitbox[2], "Vero has a longer reach than Don Aurelio")

func _reach(stage: Node, attacker: Node, target: Node, side: float) -> float:
	var reached := 0.0
	var distance := 0.9
	while distance < 1.8:
		if await attack_reaches(attacker, target, distance * side):
			reached = distance
		await seconds(0.3)
		distance += 0.04
	return reached

func test_reach_by_character_and_side() -> void:
	var reached := {}
	for i in [1, 2]:  # Vero, Don Aurelio
		GameMgr.p1_char_index = i
		GameMgr.p2_char_index = 0
		var stage := await fight()
		stage._hazard_area.monitoring = false
		await ground(stage)
		reached[i] = await _reach(stage, stage._fighter1, stage._fighter2, 1.0)
		var left := await _reach(stage, stage._fighter1, stage._fighter2, -1.0)
		ok(is_equal_approx(reached[i], left), "%s reaches the same to both sides: %.2f / %.2f" % [GameMgr.get_p1().name, reached[i], left])
	ok(reached[1] > reached[2], "Vero %.2f m > Don Aurelio %.2f m" % [reached[1], reached[2]])

func _faces_the_rival(fighter: Node) -> bool:
	var toward: float = signf(fighter.rival.global_position.x - fighter.global_position.x)
	return signf(fighter.get_node("Model/Body").global_basis.z.x) == toward and fighter.facing_right == (toward > 0.0)

func test_fighters_face_each_other() -> void:
	for i in 4:
		GameMgr.p1_char_index = i
		GameMgr.p2_char_index = (i + 1) % 4
		var stage := await go(FIGHT)
		await frames(3)
		stage._hazard_area.monitoring = false
		var at_start := _faces_the_rival(stage._fighter1) and _faces_the_rival(stage._fighter2)
		await until(func() -> bool: return not stage._countdown_active, "the countdown")
		stage._fighter1.position = Vector3(2, 0.05, 2.5)
		stage._fighter2.position = Vector3(-2, 0.05, 2.5)
		await seconds(0.3)
		var crossed := _faces_the_rival(stage._fighter1) and _faces_the_rival(stage._fighter2)
		await win_round(stage, stage._fighter2)
		await frames(3)
		ok(at_start and crossed and _faces_the_rival(stage._fighter1) and _faces_the_rival(stage._fighter2),
			"%s and %s: at the start, after crossing and in round 2" % [GameMgr.get_p1().name, GameMgr.get_p2().name])
		key(KEY_A, true)
		await seconds(0.15)
		var runs_left: bool = not stage._fighter1.facing_right
		key(KEY_A, false)
		await seconds(0.1)
		ok(runs_left and _faces_the_rival(stage._fighter1), "it looks where it runs, and back at the rival when it stops")

func _in_frame(stage: Node, fighter: Node) -> bool:
	var feet: Vector2 = stage._camera.unproject_position(fighter.global_position)
	var head: Vector2 = stage._camera.unproject_position(fighter.global_position + Vector3(0, 1.7, 0))
	return feet.x > 0.0 and feet.x < 1920.0 and feet.y < 1080.0 and head.y > 132.0  # Under the HUD bars

func test_camera_keeps_both_fighters() -> void:
	var codes := [KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SHIFT]
	for arena in GameMgr.ARENA_DATA.size():
		var stage := await fight(arena)
		stage._hazard_area.monitoring = false
		var rng := RandomNumberGenerator.new()
		rng.seed = arena
		var held := {}
		var seen := 0
		var lost := 0
		for frame in 600:
			if frame % 12 == 0:
				var code: Key = codes[rng.randi() % codes.size()]
				if held.has(code):
					held.erase(code)
					key(code, false)
				else:
					held[code] = true
					key(code, true)
			await frames()
			for fighter: Node in [stage._fighter1, stage._fighter2]:
				fighter.position.x = clampf(fighter.position.x, -5.5, 5.5)
				fighter.position.z = clampf(fighter.position.z, -2.7, 2.7)
				fighter.signal_percent = 100.0
				seen += 1
				lost += int(not _in_frame(stage, fighter))
		for code: Key in held:
			key(code, false)
		ok(lost * 100 < seen, "%s: out of the picture %d of %d" % [GameMgr.get_arena().name, lost, seen])

func test_platforms_hold_a_fast_fall() -> void:
	for arena in GameMgr.ARENA_DATA.size():
		var stage := await fight(arena)
		stage._hazard_area.monitoring = false
		var fighter: Node = stage._fighter1
		var through: Array = []
		var platforms := get_tree().get_nodes_in_group("one_way_platforms")
		for platform: Node3D in platforms:
			fighter.reset_fighter()
			fighter.position = platform.position + Vector3(0, 7, 0)
			fighter.velocity = Vector3(0, -25, 0)
			await physics_frames(60)
			if not fighter.is_on_floor() or fighter.position.y < platform.position.y:
				through.append(platform.position)
		ok(not platforms.is_empty() and through.is_empty(), "%s: %d platforms stop a fall at 25 m/s %s" % [GameMgr.get_arena().name, platforms.size(), through])

func test_equipment_specials_go_back_to_its_values() -> void:
	var loadout := await go("res://scenes/main/loadout_screen.tscn")
	var slots: Array = loadout._slot_names.map(func(slot: String) -> Array: return loadout._items_by_type[slot])
	for i in slots[0].size():
		var equipment := {"radio": slots[0][i], "antenna": slots[1][i % slots[1].size()], "router": slots[2][i % slots[2].size()]}
		GameMgr.p1_equipment = equipment
		GameMgr.p2_equipment = equipment
		var stage := await fight()
		for fighter: Node in [stage._fighter1, stage._fighter2]:
			var own: Array = fighter.equip_specials.duplicate()
			var base := _effective(fighter)
			var wrong: PackedStringArray = []
			for special: String in (own if own else SPECIALS):
				fighter.equip_specials.assign([special])
				for round in 3:
					fighter.activate_special()
					await frames(2)
					fighter.reset_fighter()
					await frames()
				if _effective(fighter) != base or fighter.is_invulnerable():
					wrong.append(special)
			ok(wrong.is_empty(), "P%d with %s: back to the equipment values %s" % [fighter.player_id, own, wrong])

## Both walk to the other, jump, attack and use the combo until somebody wins the match
func test_a_whole_match_can_be_played() -> void:
	var controls := [[KEY_A, KEY_D, KEY_J, KEY_SPACE, KEY_E, KEY_Q], [KEY_LEFT, KEY_RIGHT, KEY_L, KEY_SHIFT, KEY_O, KEY_K]]
	var stage := await fight()
	var fighters := [stage._fighter1, stage._fighter2]
	var walking := [KEY_NONE, KEY_NONE]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var frame := 0
	while scene_name() == "fight_test" and frame < 30000:
		if not stage._countdown_active and not stage._round_over:
			for p in 2:
				var me: Node = fighters[p]
				if frame % 14 == p * 7:
					if walking[p]:
						key(walking[p], false)
					walking[p] = controls[p][1 if me.rival.global_position.x > me.global_position.x else 0]
					key(walking[p], true)
				if frame % 24 == p * 11:
					var code: Key = controls[p][4] if me.combo_meter >= 100 else controls[p][[2, 2, 2, 3, 5][rng.randi() % 5]]
					key(code, true)
					key(code, false)
		frame += 1
		await frames()
	release_all()
	ok(scene_name() == "victory_screen", "the match ends by itself (%d frames) %s" % [frame, Progression.last_fight_result])
	ok(Progression.total_fights == 1 and Engine.time_scale == 1.0, "and is recorded once")
