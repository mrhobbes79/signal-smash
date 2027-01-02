extends Node
# Capture and measuring harness. Same script for before/ and after/. Runs the real fight scene in an off-screen 1080p viewport.
# Args after "--": out=<dir> mode=shots|perf|video tag=<name> arena=0 weather=0 p1=0 p2=1 q=<0..2> rm=<0|1> scale=1.0
var a := {"out": "", "mode": "shots", "tag": "x", "arena": "0", "weather": "0", "p1": "0", "p2": "1", "q": "-1", "rm": "0", "scale": "", "only": "", "x": "2.0", "w": "1920", "h": "1080"}
var vp: SubViewport
var f: Node3D

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2: a[kv[0]] = kv[1]
	seed(7)
	AudioServer.set_bus_mute(0, true)
	if ResourceLoader.exists("res://scripts/visual/visual_quality.gd"):
		var q: Variant = load("res://scripts/visual/visual_quality.gd")
		if int(a.q) >= 0: q.level = int(a.q)
		q.reduced_motion = a.rm == "1"
		if "frame_counter" in q: q.frame_counter = false
	GameMgr.selected_arena = int(a.arena); GameMgr.selected_weather = int(a.weather)
	GameMgr.p1_char_index = int(a.p1); GameMgr.p2_char_index = int(a.p2)
	vp = SubViewport.new()
	vp.size = Vector2i(int(a.w), int(a.h)); vp.own_world_3d = true
	vp.size_2d_override = Vector2i(1920, 1080); vp.size_2d_override_stretch = true   # as the window of the game: another size, same coordinates
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X   # same as project.godot (anti_aliasing/quality/msaa_3d=1)
	add_child(vp)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var t0 := Time.get_ticks_usec()
	f = load("res://scenes/fighters/fight_test.tscn").instantiate()
	vp.add_child(f)
	print("LOAD_MS %.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	while f.find_children("*", "FightLoading", false, false): await get_tree().process_frame   # the fight is built behind it
	if a.scale != "": vp.scaling_3d_scale = float(a.scale)
	await fr(3)
	f._countdown_step = 9; f._end_countdown()
	f._storm_flash_timer = 999.0
	await fr(60)
	match a.mode:
		"shots": await shots()
		"perf": await perf()
		"video": await video()
		"bench": await bench()
		"check": await check()
		"read": await read()
		"special": await special()
		"equip": await equip()
		"wide": await wide()
		"decks": await decks()
		"heavy": await heavy()
		"under": await under()
		"edges": await edges()
	print("DONE"); get_tree().quit()

var _last := 0
func fr(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		if a.mode != "perf":   # hit-stop runs on the wall clock: keep real time close to 60 fps
			var rest := 15000 - (Time.get_ticks_usec() - _last)
			if rest > 0 and rest <= 15000: OS.delay_usec(rest)
			_last = Time.get_ticks_usec()

func shot(n: String) -> void:
	if a.only != "" and not n in a.only.split(","): return
	await RenderingServer.frame_post_draw
	var p := "%s/%s_%s.png" % [a.out, a.tag, n]
	var hs: int = maxi(0, f._hit_stop_end_ms - Time.get_ticks_msec()) if f._hit_stop_end_ms > 0 else 0
	vp.get_texture().get_image().save_png(p); print("SHOT ", p)
	if hs > 0: f._hit_stop_end_ms = Time.get_ticks_msec() + hs
	if a.only != "" and n == a.only.split(",")[-1]: print("DONE"); get_tree().quit()

func place(p1: Vector3, p2: Vector3) -> void:
	for x in [[f._fighter1, p1], [f._fighter2, p2]]:
		x[0].reset_fighter(); x[0].global_position = x[1]; x[0].velocity = Vector3.ZERO
	f._hazard_antenna.rotation_degrees.y = 200.0
	Engine.time_scale = 1.0

func state(who: Node, s: String) -> void: who.state_machine._on_state_transition(s)

func hit() -> void:
	# the game's own path: attack state opens the hitbox and the signal applies damage, effect and hit-stop
	state(f._fighter1, "attack")

func shots() -> void:
	place(Vector3(-2.2, 0.05, 0.4), Vector3(2.2, 0.05, 0.4)); await fr(80); await shot("01_stance")
	# contact frame: P1 punches P2 at real range
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await fr(70)
	f._fighter2.damage_accumulated = 25.0; hit()
	for i in 40:
		await fr(1)
		if f._fighter2.damage_accumulated > 25.0: break
	await fr(1); await shot("02_plate"); await fr(1); await shot("02_contact")
	await fr(9); await shot("03_knockback")
	# jump in, land
	place(Vector3(-1.6, 3.6, 0.6), Vector3(2.4, 0.05, 0.4)); f._fighter1.velocity = Vector3(3.0, -6, 0); state(f._fighter1, "fall")
	for i in 90:
		await fr(1)
		if f._fighter1.is_on_floor(): break
	await fr(6); await shot("04_landing")
	# KO
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await fr(60)
	f._fighter2.damage_accumulated = 95.0; f._fighter2.signal_percent = 5.0; hit()
	for i in 40:
		await fr(1)
		if f._fighter2.signal_percent <= 0.0: break
	await fr(8); await shot("05_ko"); await fr(24); await shot("05_ko_crowd")   # half a second later the audience is up
	f._round_over = false; f._round_over_timer = 99.0; f._round_winner = null; f._announce("", 10, Color.WHITE, 0.0)
	f._p1_round_wins = 0; await fr(30)
	# full signal combo
	place(Vector3(-2.0, 0.05, 0.6), Vector3(2.0, 0.05, 0.6)); f._round_over = false; f._round_winner = null; await fr(50)
	f._set_controls_locked(false)   # as in a round: with them locked the special does not start
	f._fighter1.combo_meter = 100.0; f._trigger_combo(f._fighter1, f._fighter2)
	for i in 200:
		await fr(1)
		if f._combo_phase == 1: break
	await fr(28); await shot("06_special")
	for i in 200:
		await fr(1)
		if f._combo_phase == 2: break
	await fr(7); await shot("07_special_end")

func special() -> void:
	# FULL SIGNAL of P1, one frame every sixth of a second
	place(Vector3(-2.0, 0.05, 0.6), Vector3(2.0, 0.05, 0.6)); await fr(80); await shot("s_idle")
	f._fighter1.combo_meter = 100.0; f._trigger_combo(f._fighter1, f._fighter2)
	while f._combo_phase == 0: await fr(1)
	await fr(2); await shot("plate")   # the name on its way in
	for i in 5: await fr(10); await shot("s%d" % i)
	while f._combo_phase == 1: await fr(1)
	await fr(1); await shot("blow")
	for i in 8: await fr(3 if i < 4 else 6); await shot("e%d" % i)   # the ending

func under() -> void:
	# Both fighters under the two lowest platforms, once these faded
	var decks: Array = get_tree().get_nodes_in_group("one_way_platforms").filter(func(b): return f.is_ancestor_of(b))
	decks.sort_custom(func(m, n): return m.position.y < n.position.y)
	var xs := [decks[0].position.x, decks[1].position.x]; xs.sort()
	place(Vector3(xs[0], 0.05, 0.3), Vector3(xs[1], 0.05, 0.3)); await fr(110); await shot("under")

func edges() -> void:
	f._spectator_hud.visible = false
	# How much the edge of each platform differs from what is behind it, with a fighter under it. RGB distance, 0 to 100
	for body in get_tree().get_nodes_in_group("one_way_platforms"):
		if not f.is_ancestor_of(body): continue
		var c: Vector3 = body.position; var size: Vector3 = body.get_child(0).mesh.get_aabb().size
		place(Vector3(c.x, 0.05, 0.3), Vector3(c.x + (2.5 if c.x < 0.0 else -2.5), 0.05, 0.3)); await fr(80)
		var mine := f.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.has_meta("edge") and m.get_meta("deck").is_equal_approx(c))
		Engine.time_scale = 0.0; await RenderingServer.frame_post_draw
		var with := vp.get_texture().get_image()
		for m in mine: m.visible = false
		await fr(2); await RenderingServer.frame_post_draw
		var without := vp.get_texture().get_image()
		for m in mine: m.visible = true
		var total := 0.0; var n := 0   # the best of its two lines; a platform out of the picture has no edge to see
		for i in 60:   # the front edge
			var p: Vector2 = f._camera.unproject_position(c + Vector3(lerpf(-0.47, 0.47, i / 59.0) * size.x, 0.14, size.z / 2.0 + 0.04)); var q := Vector2i(p)
			if q.x < 0 or q.y < 0 or q.x >= with.get_width() or q.y >= with.get_height(): continue
			var best := 0.0
			for row in range(-3, 8):
				var u := with.get_pixel(q.x, clampi(q.y + row, 0, 1079)); var v := without.get_pixel(q.x, clampi(q.y + row, 0, 1079))
				best = maxf(best, Vector3(u.r - v.r, u.g - v.g, u.b - v.b).length() / sqrt(3.0) * 100.0)
			total += best; n += 1
		print("EDGE arena=%s weather=%s x=%.1f y=%.1f pieces=%d difference=%.0f %s" % [a.arena, a.weather, c.x, c.y, mine.size(), total / maxi(n, 1), "out of the picture" if n == 0 else ("" if total / n >= 10.0 and mine.size() == 1 else "LOST")])
		Engine.time_scale = 1.0

func wide() -> void:
	# The farthest the camera goes in play: gaps in the scenery show here
	place(Vector3(-5.8, 0.05, 0.6), Vector3(5.8, 0.05, -0.6)); await fr(110); await shot("wide")

func decks() -> void:
	# P1 standing on each platform, the other on the floor
	f._hazard_area.monitoring = false
	var i := 0
	for body in get_tree().get_nodes_in_group("one_way_platforms"):
		if not f.is_ancestor_of(body): continue
		var c: Vector3 = body.position
		place(Vector3(c.x, body.get_meta("top_y") + 0.05, c.z), Vector3(c.x + (3.0 if c.x < 0.0 else -3.0), 0.05, 1.5)); await fr(90); await shot("deck%d" % i); i += 1

func heavy() -> void:
	# With p1=2, whose blows are heavy: the public cheers, less than in a KO
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await fr(70)
	hit()
	for i in 40:
		await fr(1)
		if f._fighter2.damage_accumulated > 0.0: break
	await fr(22); await shot("heavy")

func equip() -> void:
	# Special of the equipment (Q) of both fighters
	place(Vector3(-1.6, 0.05, 0.6), Vector3(1.6, 0.05, 0.6)); await fr(60)
	for x in [f._fighter1, f._fighter2]: x.activate_special()
	await fr(20); await shot("q")

func perf() -> void:
	# scripted brawl: both fighters move and hit each other so effects are included
	for i in 240: await fr(1)
	var g: Array[float] = []; var c: Array[float] = []; var wall: Array[float] = []
	var dc := 0; var pr := 0
	var rid := vp.get_viewport_rid(); var last := Time.get_ticks_usec(); var t := 0.0; var next := 0.0
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6))
	while t < 12.0:
		await fr(1)
		var now := Time.get_ticks_usec(); var d := (now - last) / 1000.0; last = now; t += d / 1000.0
		wall.append(d); g.append(RenderingServer.viewport_get_measured_render_time_gpu(rid)); c.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		dc = maxi(dc, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		pr = maxi(pr, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		if t > next:
			next = t + 1.2; place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); hit()
	print("PERF tag=%s q=%s  frames=%d | wall_ms p50=%.2f p95=%.2f p99=%.2f | gpu_ms p50=%.2f p95=%.2f | cpu_render_ms p50=%.2f | draws=%d prims=%d | vram_mb=%.0f tex_mb=%.0f" % [a.tag, a.q, wall.size(), pc(wall, .5), pc(wall, .95), pc(wall, .99), pc(g, .5), pc(g, .95), pc(c, .5), dc, pr,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])

func bench() -> void:
	# uncapped: consecutive draws at full GPU load, no vsync, no 120 Hz limit of the display. ms per frame = render cost, CPU and GPU overlapped.
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await fr(200)
	var rid := vp.get_viewport_rid(); var res: Array[float] = []; var g: Array[float] = []
	for r in 24:
		if r % 2 == 0: place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); hit(); await fr(9)
		else: await fr(20)
		var t := Time.get_ticks_usec()
		for i in 60:
			if "_visual" in f and f._visual:      # force_draw does not run _process: advance clouds, and hold the blur on as if a launch never ended
				f._visual.look._process(1.0 / 60.0)
				if f._visual.blur: f._visual.blur.push([Rect2i(620, 260, 620, 460)] as Array[Rect2i], [Vector2(-52, 14)] as Array[Vector2], [Vector3(960, 540, 150)] as Array[Vector3])
			RenderingServer.force_draw(false, 1.0 / 60.0)
		res.append((Time.get_ticks_usec() - t) / 60000.0); g.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	print("BENCH tag=%s q=%s scale=%s | ms_per_frame best=%.2f p50=%.2f max=%.2f | gpu_ts p50=%.2f | draws=%d prims=%d" % [a.tag, a.q, a.scale, pc(res, .1), pc(res, .5), pc(res, 1.0), pc(g, .5),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])

func read() -> void:
	# two frames of a frozen scene, with and without fighters, plus their screen boxes: readability.py compares them
	place(Vector3(-float(a.x), 0.05, 0.6), Vector3(float(a.x), 0.05, 0.6)); await fr(70); Engine.time_scale = 0.0; await fr(3)
	var c: Camera3D = f._camera
	for q in 2:
		var g: Vector3 = [f._fighter1, f._fighter2][q].global_position; var a1 := c.unproject_position(g + Vector3(0, 2.0, 0)); var a2 := c.unproject_position(g + Vector3(0, 0.12, 0))
		print("BOX %s_%s %d %d %d %d %d" % [a.tag, a.arena, q, a1.x - 75, a1.y - 6, 150, a2.y - a1.y + 6])
	f._spectator_hud.visible = false   # the names are drawn there
	await fr(2); await shot("on")
	for x in [f._fighter1, f._fighter2]:
		for m in x.find_children("*", "GeometryInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY   # body gone, shadow stays: only the silhouette is compared
	await fr(2); await shot("off"); Engine.time_scale = 1.0

func check() -> void:
	# same inputs in before/ and after/: positions, damage and hitbox must match, the upgrade only draws
	place(Vector3(-4.0, 0.05, 0.6), Vector3(3.0, 0.05, 0.6)); f._hazard_antenna.process_mode = Node.PROCESS_MODE_DISABLED; f._hazard_area.monitoring = false; await fr(30)
	var tr: PackedStringArray = []; var f1: Node = f._fighter1
	Input.action_press("move_right"); await phys(26, tr); state(f1, "jump"); await phys(50, tr); state(f1, "attack"); await phys(30, tr); Input.action_release("move_right"); await phys(20, tr)
	print("TRACE moves=%d hash=%d end=%s" % [tr.size(), hash(",".join(tr)), f1.global_position.snapped(Vector3.ONE * 0.001)])
	var hb: Node3D = f1.get_node("Model/Hitbox"); print("HITBOX local=%s scale=%s shape=%s" % [hb.position, hb.scale, hb.get_child(0).shape.size])
	place(Vector3(-0.75, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await phys(20, tr); f._fighter2.damage_accumulated = 25.0; state(f1, "attack")
	for i in 40:
		await get_tree().physics_frame
		if f._fighter2.damage_accumulated > 25.0: break
	print("HIT damage=%.2f velocity=%s combo=%.1f" % [f._fighter2.damage_accumulated, f._fighter2.velocity.snapped(Vector3.ONE * 0.01), f1.combo_meter])
	print("REDUCED shake=%.3f" % f._camera_shake_strength)
	if "_visual" in f: print("PARTS rigs=%d limbs=%d blur=%s" % [f._visual.rigs.size(), f._visual.rigs[0].limbs.size(), f._visual.blur != null])

func phys(n: int, tr: PackedStringArray) -> void:
	for i in n: await get_tree().physics_frame; tr.append(str(f._fighter1.global_position.snapped(Vector3.ONE * 0.001)))

func pc(v: Array[float], q: float) -> float:
	var s := v.duplicate(); s.sort(); return s[int((s.size() - 1) * q)]

func video() -> void:
	# frame strip of one exchange for motion review
	place(Vector3(-0.9, 0.05, 0.6), Vector3(0.65, 0.05, 0.6)); await fr(60); f._fighter2.damage_accumulated = 40.0; hit()
	for i in 24:
		await fr(1); await shot("f%02d" % i)
