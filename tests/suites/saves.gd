extends "res://tests/suite.gd"
## Saved games: nothing is lost when a file is cut, corrupted or has wrong values.

const SAVE := "user://signal_smash_save.json"
const UNLOCKS := "user://signal_smash_unlockables.json"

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
