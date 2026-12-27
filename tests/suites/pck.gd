extends "res://tests/suite.gd"
## Runs inside an exported .pck, away from the project: run.sh exports it. The CSV is not packed, its path comes in SS_CSV.

func test_every_key_in_three_languages() -> void:
	ok(OS.has_environment("SS_CSV") and not FileAccess.file_exists(CSV), "the texts come from the pack")
	var rows := csv_rows()
	for i in LANGUAGES.size():
		LocaleManager.set_language(LANGUAGES[i])
		var loaded: int = LocaleManager._translations[LANGUAGES[i]].get_translated_message_list().size()
		var wrong: PackedStringArray = []
		for row in rows:
			if LocaleManager.t(row[0]).strip_edges() != row[i + 1].strip_edges():
				wrong.append(row[0])
		ok(rows.size() > 500 and loaded == rows.size() and wrong.is_empty(),
			"%s: %d of %d keys %s" % [LANGUAGES[i], loaded, rows.size(), wrong.slice(0, 5)])

func test_menu_opens_in_each_language() -> void:
	for language: String in LANGUAGES:
		LocaleManager.set_language(language)
		await go("res://scenes/main/main_menu.tscn")
		ok(scene_name() == "main_menu", "menu in " + language)

func test_the_game_data_is_packed() -> void:
	var items := EquipmentLoader.load_all_equipment()
	ok(items.size() > 0, "%d equipment items" % items.size())
	for arena in GameMgr.ARENA_DATA.size():
		ok(load("res://assets/ui/arenas/arena_%d.webp" % arena) != null, "thumbnail %d" % arena)
		GameMgr.selected_arena = arena
		var stage := await go(FIGHT)
		ok(stage != null and stage._fighter1 != null and get_tree().get_nodes_in_group("one_way_platforms").size() > 0, "arena %d builds" % arena)
