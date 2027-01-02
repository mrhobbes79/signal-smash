extends "res://tests/suite.gd"
## Saved games, settings and shared mini-games: nothing is lost or run when a file is cut, corrupted, crafted or has wrong values.

const SAVE := "user://signal_smash_save.json"
const UNLOCKS := "user://signal_smash_unlockables.json"
const EDITOR := "res://scenes/community/minigame_editor.tscn"
const MINIGAMES := "user://custom_minigames/"

const GOOD := {"version": 1, "phase": 2, "sp": 2500, "kt": 90, "wins": 20, "losses": 4, "fights": 24, "minigames": 8,
	"best_scores": {"cable_run": 230.0}, "campaign_complete": [1, 2, 3], "tutorial_shown": true,
	"crew_name": "WISPS", "crew_color_index": 1, "crew_emblem_index": 1}
const GOOD_UNLOCKS := {"version": 1, "unlocked": ["title_rookie_installer", "emote_gg"], "arenas_visited": {"miami": true}}

var _loaded: Array[Node] = []

func _exit_tree() -> void:
	for node in _loaded:
		node.free()

func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func _wipe_saves() -> void:
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with("signal_smash_"):
			DirAccess.remove_absolute("user://" + file)

## Some save file keeps exactly this content
func _is_kept(text: String) -> bool:
	return Array(DirAccess.get_files_at("user://")).any(
		func(file: String) -> bool: return file.begins_with("signal_smash_") and _read("user://" + file) == text)

func _load_progress() -> Node:
	var progress: Node = load("res://scripts/core/progression_manager.gd").new()
	progress.load_game()
	_loaded.append(progress)
	return progress

func _load_unlocks() -> Node:
	var unlocks: Node = load("res://scripts/systems/unlockables.gd").new()
	add_child(unlocks)
	return unlocks

func test_a_good_save_is_loaded_and_backed_up() -> void:
	var good := JSON.stringify(GOOD)
	_write(SAVE, good)
	_write(UNLOCKS, JSON.stringify(GOOD_UNLOCKS))
	var progress := _load_progress()
	ok([progress.current_phase, progress.signal_points, progress.knowledge_tokens, progress.total_wins, progress.total_losses,
		progress.total_fights, progress.total_minigames, progress.campaign_chapters_complete, progress.crew_name, progress.tutorial_shown,
		progress.best_minigame_scores] == [2, 2500, 90, 20, 4, 24, 8, [1, 2, 3], "WISPS", true, {"cable_run": 230.0}], "every field loads")
	var unlocks := _load_unlocks()
	ok(unlocks.unlocked.has("title_rookie_installer") and unlocks.unlocked.has("emote_gg") and unlocks.arenas_visited.has("miami"),
		"unlocks load %s" % [unlocks.unlocked])
	progress.save_game()
	ok(_load_progress().signal_points == 2500 and _read(SAVE + ".bak") == good, "saving keeps the previous file as backup")
	progress.signal_points = 6000
	progress.save_game()
	var backup := JSON.new()
	backup.parse(_read(SAVE + ".bak"))
	ok(backup.data.sp == 2500 and _load_progress().signal_points == 6000, "the backup is always the one before")

func test_fields_of_the_wrong_type() -> void:
	_write(SAVE, '{"phase":99,"sp":-5,"kt":"mil","wins":[1],"losses":null,"fights":1e999,"minigames":{"a":1},"best_scores":[1,2],"campaign_complete":{"x":1},"tutorial_shown":"yes","crew_name":7,"crew_color_index":900,"crew_emblem_index":-3}')
	var progress := _load_progress()
	ok(progress.current_phase == 5 and progress.signal_points == 0 and progress.knowledge_tokens == 0 and progress.total_wins == 0
		and progress.total_losses == 0 and progress.total_fights >= 0 and progress.total_minigames == 0, "numbers stay valid")
	ok(progress.best_minigame_scores == {} and progress.campaign_chapters_complete.is_empty() and progress.tutorial_shown == false
		and progress.crew_name == "", "lists, flags and texts fall back")
	ok(progress.crew_color_index >= 0 and progress.crew_color_index < GameMgr.CREW_COLORS.size() and progress.crew_emblem_index == 0,
		"crew indices in range %d %d" % [progress.crew_color_index, progress.crew_emblem_index])
	progress.record_fight_win(1.0)
	ok(_load_progress().total_wins == 1, "and the game goes on")
	_wipe_saves()
	_write(SAVE, '{"phase":0,"best_scores":{"ip_puzzle":"x","cable_run":230,"y":null},"campaign_complete":[1,1,"2",99,3,null],"crew_name":"%s"}' % "A".repeat(5000))
	progress = _load_progress()
	ok(progress.current_phase == 1 and progress.best_minigame_scores == {"cable_run": 230.0}
		and progress.campaign_chapters_complete == ([1, 3] as Array[int]) and progress.crew_name.length() <= 20,
		"mixed lists keep what is valid: %s %s" % [progress.best_minigame_scores, progress.campaign_chapters_complete])

func test_damaged_files_are_recovered_and_kept() -> void:
	var good := JSON.stringify(GOOD)
	for damaged in [good.substr(0, 120), "", "[1,2,3]", "not json", "null", "42"]:
		var name: String = damaged.left(12).c_escape()
		_wipe_saves()
		_write(SAVE, damaged)
		_write(SAVE + ".bak", good)
		var progress := _load_progress()
		var loaded: int = progress.signal_points
		progress.signal_points += 1
		for i in 3:
			progress.save_game()
		ok(loaded == 2500 and _load_progress().signal_points == 2501 and _is_kept(damaged), "'%s' with backup: recovered and kept" % name)
		_wipe_saves()
		_write(SAVE, damaged)
		progress = _load_progress()
		loaded = progress.signal_points
		for i in 3:
			progress.save_game()
		ok(loaded == 0 and progress.current_phase == 1 and _is_kept(damaged), "'%s' alone: starts from zero and is kept" % name)

func test_saving_never_overwrites_what_it_cannot_read() -> void:
	_write(SAVE, "broken A")
	_write(SAVE + ".bak", "broken B")
	var progress := _load_progress()
	for i in 3:
		progress.save_game()
	ok(_is_kept("broken A") and _is_kept("broken B"), "file and backup damaged: both kept")
	_write(SAVE, "broken C")
	_load_progress().save_game()
	_write(SAVE, "broken D")
	_load_progress().save_game()
	ok(_is_kept("broken A") and _is_kept("broken C") and _is_kept("broken D"), "later damage does not overwrite earlier copies")
	var good := JSON.stringify(GOOD)
	_wipe_saves()
	_write(SAVE + ".bak", good)
	ok(_load_progress().signal_points == 2500, "cut between the two renames: the backup loads")
	_wipe_saves()
	_write(SAVE, good)
	_write(SAVE + ".tmp", '{"sp":')
	ok(_load_progress().signal_points == 2500, "a half written temporary file does no harm")
	_wipe_saves()
	progress = _load_progress()
	_write(SAVE, "turned bad while playing")
	progress.save_game()
	ok(_is_kept("turned bad while playing"), "saving sets aside a file that turned bad")

## Cut or overwritten every 7 bytes, with and without backup
func test_damage_anywhere_in_the_file() -> void:
	var good := JSON.stringify(GOOD, "\t")
	var raw := good.to_utf8_buffer()
	var not_recovered := 0
	var lost := 0
	var cases := 0
	for with_backup in [true, false]:
		for at in range(0, raw.size(), 7):
			for cut in [true, false]:
				_wipe_saves()
				var bytes := raw.slice(0, at)
				if not cut:
					bytes = raw.duplicate()
					for i in range(at, mini(at + 9, raw.size())):
						bytes[i] = 0x7B if i % 2 else 0x21
				FileAccess.open(SAVE, FileAccess.WRITE).store_buffer(bytes)
				if with_backup:
					_write(SAVE + ".bak", good)
				var progress: Node = load("res://scripts/core/progression_manager.gd").new()
				progress.load_game()
				cases += 1
				var json := JSON.new()
				var readable: bool = not bytes.is_empty() and json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary
				if with_backup and not readable and progress.signal_points != 2500:
					not_recovered += 1
				progress.record_fight_win(1.0)
				progress.record_fight_win(1.0)
				var kept := Array(DirAccess.get_files_at("user://")).any(
					func(file: String) -> bool: return FileAccess.get_file_as_bytes("user://" + file) == bytes)
				if not readable and not kept:
					lost += 1
				progress.free()
	ok(cases > 100 and not_recovered == 0 and lost == 0, "%d damaged files: %d not recovered, %d lost" % [cases, not_recovered, lost])

func test_damaged_unlocks() -> void:
	var good := JSON.stringify(GOOD_UNLOCKS)
	for damaged in ["", "{", "[]"]:
		_wipe_saves()
		_write(UNLOCKS, damaged)
		_write(UNLOCKS + ".bak", good)
		var unlocks := _load_unlocks()
		unlocks.record_arena_visit("Miami")
		unlocks.record_arena_visit("CDMX")
		ok("emote_gg" in unlocks.unlocked and _is_kept(damaged), "'%s': recovered and kept" % damaged)
		unlocks.free()
	_wipe_saves()
	_write(UNLOCKS, '{"unlocked":{"a":1},"arenas_visited":["x"]}')
	var unlocks := _load_unlocks()
	ok(unlocks.arenas_visited == {}, "crossed types")
	unlocks.free()
	_wipe_saves()
	_write(UNLOCKS, '{"unlocked":["emote_gg",5,"nothing","emote_gg"],"arenas_visited":{"rio_de_janeiro":true}}')
	unlocks = _load_unlocks()
	ok(unlocks.unlocked.count("emote_gg") == 1 and not "nothing" in unlocks.unlocked and "uniform_rio" in unlocks.unlocked,
		"unknown and repeated ids dropped %s" % [unlocks.unlocked])
	unlocks.free()
	_wipe_saves()
	unlocks = _load_unlocks()
	unlocks.record_arena_visit("Rio de Janeiro")
	unlocks.check_unlocks()
	ok("uniform_rio" in unlocks.unlocked, "visiting Rio unlocks its uniform")
	unlocks.free()

func _editor() -> Node:
	DirAccess.make_dir_recursive_absolute(MINIGAMES)
	var editor := await go(EDITOR)
	editor._show_help = false
	return editor

## Files under `folder`, without the mini-games and what the engine writes
func _files_outside(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		if sub not in ["custom_minigames", "logs", "shader_cache", "vulkan"]:
			found.append_array(_files_outside(folder.path_join(sub)))
	return found

func test_a_shared_minigame_cannot_write_outside_its_folder() -> void:
	_write(SAVE, "owner save")
	var editor := await _editor()
	# Everything that ".." can reach from the folder, inside the sandbox
	var reachable := OS.get_user_data_dir().get_base_dir().get_base_dir().get_base_dir()
	var before := _files_outside(reachable)
	for crafted: String in ["../signal_smash_save", "../../../../escaped"]:
		_write(MINIGAMES + "friend.json", JSON.stringify({"name": crafted, "type": "race", "grid": []}))
		await taps([KEY_F6, KEY_ENTER, KEY_F5])
		ok(_read(SAVE) == "owner save" and _files_outside(reachable) == before and editor._minigame_name == "friend",
			"a file that calls itself %s is saved as friend (%s)" % [crafted, editor._status_msg])
	for crafted: String in ["../signal_smash_save", "../../escaped", "..\\..\\escaped", "/escaped", "sub/escaped", "..", ""]:
		editor._minigame_name = crafted
		editor._save_minigame()
		ok(_read(SAVE) == "owner save" and _files_outside(reachable) == before and DirAccess.get_directories_at(MINIGAMES).is_empty(),
			"saving as '%s' stays in the folder" % crafted.c_escape())

func test_a_bad_minigame_file_is_refused() -> void:
	var editor := await _editor()
	var row := []
	row.resize(17)
	row.fill(0)
	var rows := []
	rows.resize(13)
	rows.fill([])
	var bad := {"not JSON": "{", "a list at the root": "[1,2]", "a number at the root": "42", "nothing": "null",
		"no grid": "{}", "grid not a list": '{"grid":5}', "row not a list": '{"grid":[1]}', "13 rows": JSON.stringify({"grid": rows}),
		"17 cells": JSON.stringify({"grid": [row]}), "cell not a number": '{"grid":[[[1]]]}', "cell as text": '{"grid":[["1"]]}',
		"cell 5": '{"grid":[[5]]}', "cell 99": '{"grid":[[99]]}', "cell -9": '{"grid":[[-9]]}', "cell 1.5": '{"grid":[[1.5]]}',
		"cell 1e999": '{"grid":[[1e999]]}', "type not text": '{"type":5,"grid":[]}', "name not text": '{"name":5,"grid":[]}',
		"a name too long": JSON.stringify({"name": "A".repeat(200), "grid": []}),
		"a type too long": JSON.stringify({"type": "A".repeat(200), "grid": []}),
		"a file too big": '{"grid":[]}' + " ".repeat(100000), "lists too deep": "[".repeat(10000)}
	editor._grid[5][5] = 1
	var drawn: Array = editor._grid.duplicate(true)
	for what: String in bad:
		_write(MINIGAMES + "bad.json", bad[what])
		editor._grid = drawn.duplicate(true)
		editor._game_type_index = 1
		editor._status_msg = ""
		editor._load_minigame("bad")
		await frames(2)  # The grid is drawn with what was loaded
		ok(editor._grid == drawn and editor._game_type_index == 1 and editor._minigame_name == "CUSTOM_01"
			and editor._status_msg == LocaleManager.t("EDITOR_LOAD_ERROR"), "%s: refused with a message (%s)" % [what, editor._status_msg])
	var messages := {}
	for language: String in LANGUAGES:
		LocaleManager.set_language(language)
		editor._load_minigame("bad")
		messages[editor._status_msg] = true
	ok(messages.size() == 3 and not messages.has("EDITOR_LOAD_ERROR"), "the message is in the three languages %s" % [messages.keys()])
	editor._grid[2][3] = 4
	editor._game_type_index = 1
	drawn = editor._grid.duplicate(true)
	editor._save_minigame()
	editor._clear_grid()
	editor._game_type_index = 0
	editor._load_minigame("CUSTOM_01")
	ok(editor._grid == drawn and editor._game_type_index == 1, "what the editor saves, it opens")

## The language of a new session
func _next_language() -> String:
	var next: Node = LocaleManager.get_script().new()
	add_child(next)
	var language: String = next.get_language()
	next.free()
	return language

func test_options_and_language_are_read_without_building_objects() -> void:
	# As ConfigFile wrote them, plus a line with an object: it must never be built
	var old_visual := '[visual]\n\nlevel=2\nis_auto=false\nreduced_motion=true\nframe_counter=true\nextra=Object(Node,"name":"x")\n'
	_write("user://visual.cfg", old_visual)
	_write("user://language.cfg", '[locale]\n\nlanguage="pt"\n')
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	VisualQuality._static_init()
	var language := _next_language()
	ok(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "no object was built from the old file")
	ok(VisualQuality.level == VisualQuality.HIGH and not VisualQuality.is_auto and VisualQuality.reduced_motion
		and VisualQuality.frame_counter and language == "pt", "the first launch keeps the old options and language")
	VisualQuality.choose(1)
	VisualQuality.commit(get_tree())
	LocaleManager.set_language("en")
	VisualQuality.level = VisualQuality.HIGH
	VisualQuality._static_init()
	ok(VisualQuality.level == VisualQuality.LOW and VisualQuality.reduced_motion and _next_language() == "en", "the new files win")
	ok(JSON.parse_string(_read("user://visual.json")) is Dictionary and JSON.parse_string(_read("user://language.json")) is Dictionary
		and _read("user://visual.cfg") == old_visual, "saved as JSON, the old files untouched")
	for damaged: String in ["", "[1]", "not json", '{"level":"2","is_auto":5,"reduced_motion":[],"language":5}']:
		_write("user://visual.json", damaged)
		_write("user://language.json", damaged)
		VisualQuality._static_init()
		ok(VisualQuality.level == VisualQuality.MEDIUM and VisualQuality.is_auto and not VisualQuality.reduced_motion
			and _next_language() == "es", "'%s': the default options" % damaged.c_escape())

## Saves of 1.0 count the visits to the last three arenas under the names they had then
func test_a_save_from_before_the_renames_is_kept_whole() -> void:
	_write(SAVE, JSON.stringify(GOOD))
	_write(UNLOCKS, JSON.stringify({"version": 1, "unlocked": ["emote_gg"],
		"arenas_visited": {"wispa": true, "wispa_dallas": true, "wispmx": true}}))
	var progress := _load_progress()
	ok([progress.signal_points, progress.total_wins, progress.campaign_chapters_complete, progress.crew_name] == [2500, 20, [1, 2, 3], "WISPS"],
		"progress loads as it was")
	var unlocks := _load_unlocks()
	ok("emote_gg" in unlocks.unlocked and unlocks.arenas_visited.size() == 3, "unlocks and visits load %s" % [unlocks.arenas_visited.keys()])
	for i in [7, 8, 9]:
		unlocks.record_arena_visit(GameMgr.ARENA_DATA[i]["city"])
	unlocks.check_unlocks()
	ok(unlocks.unlocked.filter(func(id: String) -> bool: return id.begins_with("uniform_")).is_empty(),
		"the renamed arenas unlock no uniform, as before %s" % [unlocks.unlocked])
	progress.record_fight_win(1.0)
	ok(Array(DirAccess.get_files_at("user://")).all(func(file: String) -> bool: return not ".damaged" in file), "nothing is set aside")
