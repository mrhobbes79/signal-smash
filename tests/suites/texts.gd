extends "res://tests/suite.gd"
## The three languages are complete, and every key the game asks for exists.

const NOT_KEYS := ["CUSTOM_01"]  # Default name of a mini-game in the editor

func _keys_in_csv() -> Dictionary:
	var known := {}
	for row in csv_rows():
		known[row[0]] = true
	return known

## "%s %d" in the same order, and the same {names}
func _placeholders(regex: RegEx, text: String) -> Array:
	var positional: Array = []
	var named: Array = []
	for found in regex.search_all(text):
		(named if found.get_string().begins_with("{") else positional).append(found.get_string())
	named.sort()
	return positional + named

func test_csv_is_complete() -> void:
	var regex := RegEx.create_from_string("%[-+0-9.]*[sdf%]|\\{[a-z_]+\\}")
	var rows := csv_rows()
	var seen := {}
	var incomplete: PackedStringArray = []
	var repeated: PackedStringArray = []
	var different: PackedStringArray = []
	for row in rows:
		if seen.has(row[0]):
			repeated.append(row[0])
		seen[row[0]] = true
		if row.size() != 4 or row.has(""):
			incomplete.append(row[0])
			continue
		var english := _placeholders(regex, row[1])
		if _placeholders(regex, row[2]) != english or _placeholders(regex, row[3]) != english:
			different.append(row[0])
	ok(rows.size() > 500, "%d keys" % rows.size())
	ok(incomplete.is_empty(), "every key has EN, ES and PT %s" % incomplete)
	ok(repeated.is_empty(), "no key twice %s" % repeated)
	ok(different.is_empty(), "same placeholders in the three languages %s" % different)

func test_game_shows_the_csv_texts() -> void:
	var rows := csv_rows()
	for i in LANGUAGES.size():
		LocaleManager.set_language(LANGUAGES[i])
		var wrong: PackedStringArray = []
		for row in rows:
			if LocaleManager.t(row[0]).strip_edges() != row[i + 1].strip_edges():
				wrong.append(row[0])
		ok(wrong.is_empty(), "%s: %d keys as in the CSV %s" % [LANGUAGES[i], rows.size(), wrong.slice(0, 5)])
	ok(LocaleManager.t("NOT_A_KEY") == "NOT_A_KEY", "a missing key shows itself")

func test_keys_written_in_the_code_exist() -> void:
	var regex := RegEx.create_from_string("\"([A-Z][A-Z0-9]+_[A-Z0-9_]*[A-Z0-9])\"")
	var known := _keys_in_csv()
	var missing := {}
	var folders := ["res://scenes", "res://scripts"]
	var scripts := 0
	while folders:
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			if sub != "art_test":
				folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			scripts += 1
			for found in regex.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				if not known.has(found.get_string(1)) and found.get_string(1) not in NOT_KEYS:
					missing[found.get_string(1)] = file
	ok(scripts > 50 and missing.is_empty(), "%d scripts, keys without text: %s" % [scripts, missing])

func test_keys_built_at_run_time_exist() -> void:
	var wanted: PackedStringArray = []
	for item in EquipmentLoader.load_all_equipment():
		wanted.append_array([item.description, "RARITY_" + item.rarity.to_upper(), "SLOT_" + item.type.to_upper()])
		if item.special_passive:
			wanted.append("SPECIAL_" + item.special_passive.to_upper())
	for mini in load("res://scenes/main/training_academy.gd").MINIGAMES:
		var name: String = mini.key.to_upper()
		for suffix in ["NAME", "GOAL", "LEARN"]:
			wanted.append("MINI_%s_%s" % [name, suffix])
		wanted.append_array(["MINI_KEYS_%s_P1" % name, "MINI_KEYS_%s_P2" % name])
	for i in range(1, 9):
		wanted.append_array(["TUTORIAL_%d_TITLE" % i, "TUTORIAL_%d_TEXT" % i])
	for i in range(1, 8):
		for part in ["NAME", "DESC", "GOAL", "KEYS"]:
			wanted.append("CHAPTER_%d_%s" % [i, part])
		for line in range(1, 4):
			wanted.append("STORY_%d_INTRO_%d" % [i, line])
		for line in range(1, 3):
			wanted.append("STORY_%d_OUTRO_%d" % [i, line])
	for i in range(1, 6):
		wanted.append_array(["RANK_%d" % i, "CASE_%d_COMPLAINT" % i, "QUIZ_%d" % i, "COMMENT_HIT_%d" % i])
		for part in ["CLUE_1", "CLUE_2", "CLUE_3", "OPTION_1", "OPTION_2", "OPTION_3", "OPTION_4"]:
			wanted.append("CASE_%d_%s" % [i, part])
		for answer in ["A", "B", "C", "D"]:
			wanted.append("QUIZ_%d_%s" % [i, answer])
	for i in range(1, 7):
		wanted.append("CALLOUT_%d" % i)
	for i in range(1, 3):
		wanted.append_array(["COMMENT_KO_%d" % i, "COMMENT_CRITICAL_%d" % i])
	for i in 3:
		wanted.append_array(["WEATHER_%d" % i, "QUALITY_%d" % i])
	for item in Unlockables.UNLOCKABLES:
		wanted.append("UNLOCK_" + item.id.to_upper())
	for emblem in GameMgr.CREW_EMBLEMS:
		wanted.append("EMBLEM_" + emblem.to_upper())
	for arena in GameMgr.ARENA_DATA:
		if arena.has("name_key"):
			wanted.append(arena.name_key)
	for character in GameMgr.CHARACTER_DATA:
		wanted.append_array([character.role, character.catchphrase, character.combo])
	for option in load("res://scenes/main/main_menu.gd").OPTIONS:
		wanted.append_array([option[0], option[0] + "_DESC"])
	var known := _keys_in_csv()
	var missing: PackedStringArray = []
	for wanted_key in wanted:
		if not known.has(wanted_key):
			missing.append(wanted_key)
	ok(wanted.size() > 300 and missing.is_empty(), "%d built keys, without text: %s" % [wanted.size(), missing])

func test_language_is_saved() -> void:
	await go("res://scenes/main/main_menu.tscn")
	await tap(KEY_F10)
	ok(LocaleManager.get_language() == "pt", "F10 in the menu goes from es to pt (%s)" % LocaleManager.get_language())
	var next_session: Node = LocaleManager.get_script().new()
	add_child(next_session)
	ok(next_session.get_language() == "pt", "the next session starts in pt (%s)" % next_session.get_language())
	next_session.free()

func test_the_expo_arenas_in_three_languages() -> void:
	var ui := load("res://scenes/ui/ui_kit.gd")
	for language: String in LANGUAGES:
		LocaleManager.set_language(language)
		var shown: Array = [7, 8, 9].map(func(i: int) -> String: return ui.arena_name(GameMgr.ARENA_DATA[i]))
		ok(shown == ["Expo WISP", "Gala WISP", "Expo Monterrey"], "%s: %s" % [language, shown])

## The builds take scenes, scripts and data: no real brand, model or association there, but the tribute of the menu
func test_no_real_brands_or_associations() -> void:
	var regex := RegEx.create_from_string("(?i)cambium|ubiquiti|mikrotik|mimosa|telrad|epmp\\b|cnpilot|\\bpmp 450|airmax|airfiber|litebeam|edgerouter|\\bhap ac|\\bmant 30|ccr2004|\\ba5x\\b|n5-360|breezecompact|cpe 8000|\\baradial|wispa|wispmx|abrint")
	var folders := ["res://scenes", "res://scripts", "res://data"]
	var read := 0
	var found: PackedStringArray = []
	while folders:
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			var path := folder.path_join(file)
			if regex.search(path):
				found.append(path)
			if file.get_extension() not in ["gd", "tscn", "json", "csv", "gdshader", "glsl"]:
				continue
			read += 1
			for line in FileAccess.get_file_as_string(path).split("\n"):
				var match := regex.search(line)
				if match and not line.begins_with("MENU_COMMUNITY,"):
					found.append("%s: %s" % [path.trim_prefix("res://"), match.get_string()])
	ok(read > 60 and found.is_empty(), "%d files read, %d old names %s" % [read, found.size(), found])
