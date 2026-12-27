extends Node
## Checks of the options panel, the settings file, the automatic quality and the flash limit. Run by checks.sh; needs no window.

var failed := 0
var edges_lost: PackedStringArray = []

func ok(condition: bool, what: String) -> void:
	print("PASS " if condition else "FAIL ", what)
	failed += int(not condition)

func frames(count := 4) -> void:
	for i in count:
		await get_tree().process_frame

func tap(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)

func pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)

func saved(key: String) -> Variant:
	var settings := ConfigFile.new()
	settings.load(VisualQuality.SETTINGS_PATH)
	return settings.get_value("visual", key)

func go(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await frames(6)
	return get_tree().current_scene

func _ready() -> void:
	await frames()
	get_tree().current_scene = null  # Stays when the scene changes
	process_mode = PROCESS_MODE_ALWAYS
	Progression.tutorial_shown = true
	if "sets" in OS.get_cmdline_user_args():
		await check_sets()
		print("CHECKS failed=%d" % failed)
		get_tree().quit(failed)
		return
	DirAccess.remove_absolute(VisualQuality.SETTINGS_PATH)
	VisualQuality._static_init()
	ok(VisualQuality.level == VisualQuality.MEDIUM and VisualQuality.is_auto, "medium and automatic by default")

	# Automatic quality
	ok(not should_lower(17.0, 60.0), "60 Hz screen at 60 fps keeps the level")
	ok(should_lower(22.0, 60.0) and should_lower(16.0, 120.0) and should_lower(22.0, -1.0), "slow frames lower it")
	VisualQuality.is_auto = false
	ok(not should_lower(40.0, 60.0), "a level chosen by the player stays")
	VisualQuality.is_auto = true

	# Main menu, keyboard
	var menu := await go("res://scenes/main/main_menu.tscn")
	await tap(KEY_UP)
	await tap(KEY_UP)
	await tap(KEY_DOWN)
	ok(menu.OPTIONS[menu._selected_index][0] == "MENU_OPTIONS", "options is the last row of the main menu")
	await tap(KEY_ENTER)
	ok(menu._options.visible, "ENTER opens the options")
	await tap(KEY_RIGHT)
	ok(VisualQuality.level == VisualQuality.LOW and not VisualQuality.is_auto, "automatic is the first value, low the next")
	await tap(KEY_RIGHT)
	await tap(KEY_RIGHT)
	ok(VisualQuality.level == VisualQuality.HIGH and not VisualQuality.is_auto and saved("level") == VisualQuality.HIGH, "right: high, saved")
	await tap(KEY_RIGHT)
	ok(VisualQuality.level == VisualQuality.HIGH, "right again stays on high")
	await tap(KEY_DOWN)
	await tap(KEY_SPACE)
	ok(VisualQuality.reduced_motion and saved("reduced_motion") == true, "reduced motion on, saved")
	await tap(KEY_ESCAPE)
	ok(not menu._options.visible and get_tree().current_scene == menu, "ESC closes the panel, not the game")
	VisualQuality.level = VisualQuality.LOW
	VisualQuality.reduced_motion = false
	VisualQuality._static_init()
	ok(VisualQuality.level == VisualQuality.HIGH and VisualQuality.reduced_motion and not VisualQuality.is_auto, "the next session reads them back")

	await check_sets()

	# Pause, gamepad
	InputManager._on_joy_connection_changed(0, true)
	var fight := await go("res://scenes/fighters/fight_test.tscn")
	while fight._countdown_active:
		await frames()
	await pad(JOY_BUTTON_START)
	var pause: Node = fight._pause_menu
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	ok(pause._options.visible and get_tree().paused, "gamepad opens the options from the pause")
	for i in 3:
		await pad(JOY_BUTTON_DPAD_LEFT)
	ok(VisualQuality.is_auto and VisualQuality.level == VisualQuality.MEDIUM and saved("is_auto") == true, "back to automatic, at medium")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	ok(VisualQuality.level == VisualQuality.LOW and not fight._look.env.glow_enabled, "low applies to the paused fight")
	ok(is_equal_approx(get_viewport().scaling_3d_scale, 0.75), "3D resolution at 75%")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	ok(VisualQuality.frame_counter and fight._visual._counter.visible, "frame counter on")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	ok(not pause._options.visible and pause.visible, "back returns to the pause menu")
	await pad(JOY_BUTTON_START)
	await frames(6)
	ok(not get_tree().paused, "START resumes")

	# Effects are reused: hits, landings and a KO add no nodes
	var nodes: int = fight.find_children("*", "", true, false).size()
	for i in 12:
		fight._visual.hit(Vector3.ZERO, fight._fighter1)
		fight._visual.fx.dust(Vector3.ZERO, Color.WHITE, 1.0)
		fight._visual.fx.ko(Vector3.ZERO, Color.WHITE)
		fight._visual.specials.play(GameMgr.get_p1()["name"], fight._fighter1, fight._fighter2, Color.WHITE)
		await frames(3)
	ok(fight.find_children("*", "", true, false).size() == nodes, "effects create no nodes (%d)" % nodes)

	# Reduced motion
	fight._camera_push = 0.0
	fight._camera_shake_strength = 0.0
	fight._trigger_push()
	fight._trigger_shake(0.5)
	ok(fight._camera_push == 0.0 and fight._camera_shake_strength == 0.0, "reduced motion: no push and no shake")
	fight._fighter1.combo_meter = 100.0
	var before: Vector3 = fight._camera.position
	fight._trigger_combo(fight._fighter1, fight._fighter2)
	var nearest: float = before.z
	var white := 0.0
	var banners := 0
	while fight._combo_attacker:
		await frames(1)
		if fight._combo_phase < 2:
			nearest = minf(nearest, fight._camera.position.z)
		white = maxf(white, fight._combo_flash_rect.color.a)
		banners += int(fight._combo_phase == 2 and fight._spectator_hud._callout_timer > 0.0)
	ok(banners == 0, "FULL SIGNAL is the only banner")
	ok(nearest > 7.6 and white == 0.0, "reduced motion: the special does not move in (%.1f m) nor flash" % nearest)
	fight._fighter2.trigger_ko()
	await frames(3)
	before = fight._camera.position
	await get_tree().create_timer(1.0).timeout
	ok(fight._camera.position.distance_to(before) < 0.01, "reduced motion: no move to the winner")
	fight._visual.fx._card(Vector3.ZERO, Color.WHITE, 1.0, 1.0)
	ok(is_equal_approx(fight._visual.fx._cards[posmod(fight._visual.fx._ci - 1, 6)].b, 0.4), "reduced motion: impacts at 40%")

	# Flash limit: both fighters hitting as fast as they can, plus KOs, for three seconds
	await get_tree().create_timer(0.5).timeout
	var starts: Array[int] = []
	var end := Time.get_ticks_msec() + 3000
	var turn := 0
	while Time.get_ticks_msec() < end:
		await frames(1)
		turn += 1
		var wait: int = FxPool.claim_flash(turn % 40 == 0)
		var at: int = Time.get_ticks_msec() + wait
		if wait >= 0 and (starts.is_empty() or at - starts[-1] > 60):
			starts.append(at)
	var worst := 0
	for start in starts:
		worst = maxi(worst, starts.filter(func(other: int) -> bool: return other >= start and other < start + 1000).size())
	ok(worst <= 3 and starts.size() >= 7, "at most %d flashes in any second" % worst)
	InputManager._on_joy_connection_changed(0, false)
	print("CHECKS failed=%d" % failed)
	get_tree().quit(failed)

func should_lower(p95: float, refresh: float) -> bool:
	return VisualDirector.should_lower(p95, refresh)

## Points of the set taller than SetKit.LOW in front of SetKit.FRONT, also inside merged meshes.
## A support is right while it stays under a platform.
func covering_points(scenery: Node, stage: Node) -> Array[Vector3]:
	var decks: Array[AABB] = []
	for body in get_tree().get_nodes_in_group("one_way_platforms"):
		if stage.is_ancestor_of(body):
			var size: Vector3 = body.get_child(0).mesh.get_aabb().size
			decks.append(AABB(body.global_position - Vector3(size.x / 2.0, 20.0, size.z / 2.0), Vector3(size.x, 20.1, size.z)).grow(0.08))  # And the trim on its edge
	var wrong: Array[Vector3] = []
	for node in scenery.find_children("*", "GeometryInstance3D", true, false):
		var places: Array[Transform3D] = []
		var mesh: Mesh
		if node is MeshInstance3D:
			mesh = node.mesh
			places.append(node.global_transform)
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			for place: Transform3D in node.get_meta("places"):
				places.append(node.global_transform * place)
		if mesh == null:
			continue
		var points := mesh.get_faces()
		for place in places:
			var box: AABB = place * mesh.get_aabb()
			if box.end.z < SetKit.FRONT or box.end.y < SetKit.LOW:
				continue
			for point in points:
				var at := place * point
				if at.z > SetKit.FRONT and at.y > SetKit.LOW and absf(at.x) < 30.0:
					if not (node.has_meta("deck") and decks.any(func(deck: AABB) -> bool: return deck.has_point(at))):
						wrong.append(at.snapped(Vector3.ONE * 0.1))
	return wrong

## No prop covers a fighter
func check_sets() -> void:
	for arena in 10:
		for weather in 3:
			GameMgr.selected_arena = arena
			GameMgr.selected_weather = weather
			var stage := await go("res://scenes/fighters/fight_test.tscn")
			var scenery: Node = stage.get_node_or_null("Set")
			if scenery == null:
				if weather == 0:
					print("SKIP arena %d has no set yet" % arena)
				continue
			var wrong := covering_points(scenery, stage)
			ok(wrong.is_empty(), "arena %d, weather %d: nothing tall in front of the fight %s" % [arena, weather, wrong.slice(0, 4)])
			if weather == 0:
				edges_lost.clear()
				var covered := await covered_spots(stage)
				ok(edges_lost.is_empty(), "arena %d: every platform keeps its edge over a fighter %s" % [arena, edges_lost])
				ok(covered.is_empty(), "arena %d: nothing opaque over a fighter at the start and on each platform %s" % [arena, covered])
	GameMgr.selected_arena = 0
	GameMgr.selected_weather = 0

## Puts P1 at the start and on, under and behind each platform, waits for the fade, and looks for triangles between
## the camera and its body. The hazard is part of the game and does not count
func covered_spots(stage: Node) -> PackedStringArray:
	stage._end_countdown()
	stage._countdown_step = 9
	stage._hazard_area.monitoring = false
	var spots := {"start": Vector3(-3, 0.05, 0), "start P2": Vector3(3, 0.05, 0)}
	for body in get_tree().get_nodes_in_group("one_way_platforms"):
		if stage.is_ancestor_of(body):
			spots["on " + str(body.position)] = Vector3(body.position.x, body.get_meta("top_y") + 0.03, 0)
			spots["under " + str(body.position)] = Vector3(body.position.x, 0.05, 0)
			spots["behind " + str(body.position)] = Vector3(body.position.x, 0.05, -2.3)
	var found: PackedStringArray = []
	for spot in spots:
		for i in 45:
			stage._fighter1.global_position = spots[spot]
			stage._fighter1.velocity = Vector3.ZERO
			stage._fighter2.global_position = spots[spot] + Vector3(2.2 if spots[spot].x < 0.0 else -2.2, 0, 0)
			stage._fighter2.velocity = Vector3.ZERO
			await get_tree().physics_frame
		var eye: Vector3 = stage._camera.global_position
		if spot.begins_with("under"):
			var edges := stage.find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool:
				return mesh.has_meta("edge") and mesh.get_meta("deck").x == spots[spot].x and mesh.is_visible_in_tree() and mesh.transparency < 0.6)
			if edges.is_empty():
				edges_lost.append(spot)
		for node: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
			if not node.is_visible_in_tree() or node.transparency > 0.5 or node.mesh == null or stage._hazard_antenna.is_ancestor_of(node) \
					or stage._fighter1.is_ancestor_of(node) or stage._fighter2.is_ancestor_of(node) or stage._visual.is_ancestor_of(node):
				continue
			var box: AABB = node.global_transform * node.mesh.get_aabb()
			for height: float in [0.3, 0.9, 1.5, 1.7]:
				var body_point: Vector3 = stage._fighter1.global_position + Vector3(0, height, 0)
				if not box.intersects_segment(eye, body_point):
					continue
				var faces := node.mesh.get_faces()
				for f in range(0, faces.size(), 3):
					if Geometry3D.segment_intersects_triangle(eye, body_point, node.global_transform * faces[f], node.global_transform * faces[f + 1], node.global_transform * faces[f + 2]) != null:
						found.append("%s at %.1f m" % [spot, height])
						break
	return found
