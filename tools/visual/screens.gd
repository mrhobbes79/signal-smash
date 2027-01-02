extends Node
## Captures of the menus and of the fight options, for a review. Args: the folder, and the language (es by default).
##   cp tools/visual/screens.* <tree>/zz/ and run res://zz/screens.tscn -- <folder> en

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Progression.tutorial_shown = true
	LocaleManager._current_language = args[1] if args.size() > 1 else "es"
	VisualQuality.choose(0)
	VisualQuality.reduced_motion = false
	GameMgr.p1_char_index = 3
	GameMgr.p2_char_index = 2
	Progression.last_fight_result = {"won": true, "perfect": false, "sp_earned": 150, "kt_earned": 0, "phase_before": 1, "p1_rounds": 2, "p2_rounds": 1,
		"stats": [{"hits": 12, "combos": 1}, {"hits": 9, "combos": 0}]}
	for screen: Array in [["menu", "main/main_menu"], ["seleccion", "main/character_select"], ["equipo", "main/loadout_screen"], ["arenas", "main/arena_select"],
			["versus", "main/versus_card"], ["resultados", "main/victory_screen"], ["academia", "main/training_academy"], ["tutorial", "main/tutorial"],
			["campana", "campaign/campaign_mode"], ["minijuego", "minigames/minigame_test"]]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var scene: Node = load("res://scenes/%s.tscn" % screen[1]).instantiate()
		viewport.add_child(scene)
		if screen[0] == "minijuego":
			scene._current_scene_idx = 3
			scene._start_minigame()
		for i in 70:
			await get_tree().process_frame
		await _snap(viewport, args[0], screen[0])
		if screen[0] == "menu":
			scene._options.open()
			await _snap(viewport, args[0], "opciones")
		viewport.free()
	get_tree().quit()

func _snap(viewport: SubViewport, folder: String, file: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("%s/%s.png" % [folder, file])
