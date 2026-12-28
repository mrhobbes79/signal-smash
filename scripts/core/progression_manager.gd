class_name ProgressionManager
extends Node
## Manages player career progression, currencies, unlocks, and save/load.
## 5 Phases: Rookie → Técnico → Senior → Ingeniero → Leyenda

## ═══════════ CONSTANTS ═══════════

enum Phase { ROOKIE = 1, TECNICO = 2, SENIOR = 3, INGENIERO = 4, LEYENDA = 5 }

const PHASE_NAMES := {
	Phase.ROOKIE: "Rookie",
	Phase.TECNICO: "Técnico",
	Phase.SENIOR: "Senior",
	Phase.INGENIERO: "Ingeniero",
	Phase.LEYENDA: "Leyenda",
}

const PHASE_COLORS := {
	Phase.ROOKIE: Color("#9CA3AF"),
	Phase.TECNICO: Color("#3B82F6"),
	Phase.SENIOR: Color("#F59E0B"),
	Phase.INGENIERO: Color("#8B5CF6"),
	Phase.LEYENDA: Color("#EF4444"),
}

## SP required to advance to next phase
const PHASE_SP_REQUIREMENTS := {
	Phase.ROOKIE: 0,
	Phase.TECNICO: 500,
	Phase.SENIOR: 2000,
	Phase.INGENIERO: 5000,
	Phase.LEYENDA: 12000,
}

## KT (Knowledge Tokens) required for each phase
const PHASE_KT_REQUIREMENTS := {
	Phase.ROOKIE: 0,
	Phase.TECNICO: 0,
	Phase.SENIOR: 50,
	Phase.INGENIERO: 200,
	Phase.LEYENDA: 500,
}

## Wins required for each phase
const PHASE_WIN_REQUIREMENTS := {
	Phase.ROOKIE: 0,
	Phase.TECNICO: 3,
	Phase.SENIOR: 15,
	Phase.INGENIERO: 40,
	Phase.LEYENDA: 80,
}

## Characters unlocked per phase (all unlocked for demo — gate later for full release)
const PHASE_CHARACTER_UNLOCKS := {
	Phase.ROOKIE: ["RICO", "ING. VERO", "DON AURELIO", "MORXEL"],
	Phase.TECNICO: ["RICO", "ING. VERO", "DON AURELIO", "MORXEL"],
	Phase.SENIOR: ["RICO", "ING. VERO", "DON AURELIO", "MORXEL"],
	Phase.INGENIERO: ["RICO", "ING. VERO", "DON AURELIO", "MORXEL"],
	Phase.LEYENDA: ["RICO", "ING. VERO", "DON AURELIO", "MORXEL"],
}

## Vendors available per phase
const PHASE_VENDOR_UNLOCKS := {
	Phase.ROOKIE: ["Cambalache", "Ubicuo"],
	Phase.TECNICO: ["Cambalache", "Ubicuo"],
	Phase.SENIOR: ["Cambalache", "Ubicuo", "Microtaco"],
	Phase.INGENIERO: ["Cambalache", "Ubicuo", "Microtaco", "Michelada", "Telerayo"],
	Phase.LEYENDA: ["Cambalache", "Ubicuo", "Microtaco", "Michelada", "Telerayo"],
}

## SP rewards
const SP_FIGHT_WIN: int = 100
const SP_FIGHT_LOSS: int = 25
const SP_PERFECT_WIN: int = 200  ## No damage taken
const SP_MINIGAME_WIN: int = 75
const SP_MINIGAME_LOSE: int = 30

## KT rewards (mini-games only)
const KT_MINIGAME_WIN: int = 15
const KT_MINIGAME_LOSE: int = 5

## ═══════════ STATE ═══════════

var current_phase: int = Phase.ROOKIE
var signal_points: int = 0
var knowledge_tokens: int = 0
var total_wins: int = 0
var total_losses: int = 0
var total_fights: int = 0
var total_minigames: int = 0
var best_minigame_scores: Dictionary = {}  ## { "minigame_name": float }
var campaign_chapters_complete: Array[int] = []
var tutorial_shown: bool = false

## Custom crew data (persisted)
var crew_name: String = ""
var crew_color_index: int = 0
var crew_emblem_index: int = 0

## Fight result from last match (read by victory screen)
var last_fight_result: Dictionary = {}

const SAVE_PATH: String = "user://signal_smash_save.json"

## ═══════════ LIFECYCLE ═══════════

func _ready() -> void:
	load_game()
	print("[PROGRESSION] Phase: %s | SP: %d | KT: %d | Wins: %d" % [
		PHASE_NAMES[current_phase], signal_points, knowledge_tokens, total_wins])

## ═══════════ QUERIES ═══════════

func get_phase_name() -> String:
	return PHASE_NAMES.get(current_phase, "Unknown")

func get_phase_color() -> Color:
	return PHASE_COLORS.get(current_phase, Color.WHITE)

func is_character_unlocked(char_name: String) -> bool:
	var unlocked: Array = PHASE_CHARACTER_UNLOCKS.get(current_phase, [])
	return char_name in unlocked

func is_vendor_unlocked(vendor_name: String) -> bool:
	var unlocked: Array = PHASE_VENDOR_UNLOCKS.get(current_phase, [])
	return vendor_name in unlocked

func get_unlocked_characters() -> Array:
	return PHASE_CHARACTER_UNLOCKS.get(current_phase, ["RICO", "ING. VERO"])

func get_next_phase_requirements() -> Dictionary:
	var next: int = mini(current_phase + 1, Phase.LEYENDA)
	if current_phase >= Phase.LEYENDA:
		return {"sp": 0, "kt": 0, "wins": 0, "maxed": true}
	return {
		"sp": PHASE_SP_REQUIREMENTS[next],
		"kt": PHASE_KT_REQUIREMENTS[next],
		"wins": PHASE_WIN_REQUIREMENTS[next],
		"maxed": false,
	}

func get_phase_progress() -> float:
	## Returns 0.0-1.0 progress toward next phase
	if current_phase >= Phase.LEYENDA:
		return 1.0
	var reqs := get_next_phase_requirements()
	var sp_prog: float = clampf(float(signal_points) / maxf(reqs["sp"], 1), 0.0, 1.0)
	var kt_prog: float = 1.0 if reqs["kt"] == 0 else clampf(float(knowledge_tokens) / maxf(reqs["kt"], 1), 0.0, 1.0)
	var win_prog: float = clampf(float(total_wins) / maxf(reqs["wins"], 1), 0.0, 1.0)
	return (sp_prog + kt_prog + win_prog) / 3.0

func can_advance_phase() -> bool:
	if current_phase >= Phase.LEYENDA:
		return false
	var reqs := get_next_phase_requirements()
	return signal_points >= reqs["sp"] and knowledge_tokens >= reqs["kt"] and total_wins >= reqs["wins"]

## ═══════════ ACTIONS ═══════════

func record_fight_win(damage_taken: float) -> Dictionary:
	total_wins += 1
	total_fights += 1
	var perfect: bool = damage_taken <= 0.01
	var sp_earned: int = SP_PERFECT_WIN if perfect else SP_FIGHT_WIN
	signal_points += sp_earned

	last_fight_result = {
		"won": true,
		"perfect": perfect,
		"sp_earned": sp_earned,
		"kt_earned": 0,
		"damage_taken": damage_taken,
	}

	_check_phase_advance()
	save_game()
	return last_fight_result

func record_fight_loss(damage_dealt: float) -> Dictionary:
	total_losses += 1
	total_fights += 1
	signal_points += SP_FIGHT_LOSS

	last_fight_result = {
		"won": false,
		"perfect": false,
		"sp_earned": SP_FIGHT_LOSS,
		"kt_earned": 0,
		"damage_dealt": damage_dealt,
	}

	save_game()
	return last_fight_result

func record_minigame_result(minigame_name: String, score: float, is_winner: bool) -> Dictionary:
	total_minigames += 1
	var sp: int = SP_MINIGAME_WIN if is_winner else SP_MINIGAME_LOSE
	var kt: int = KT_MINIGAME_WIN if is_winner else KT_MINIGAME_LOSE

	signal_points += sp
	knowledge_tokens += kt

	# Track best scores
	if minigame_name not in best_minigame_scores or score > best_minigame_scores[minigame_name]:
		best_minigame_scores[minigame_name] = score

	var result := {
		"won": is_winner,
		"sp_earned": sp,
		"kt_earned": kt,
		"score": score,
	}

	_check_phase_advance()
	save_game()
	return result

func _check_phase_advance() -> void:
	if can_advance_phase():
		current_phase = mini(current_phase + 1, Phase.LEYENDA)
		print("[PROGRESSION] ★ PHASE UP! Now: %s" % get_phase_name())
		if AudioManager:
			AudioManager.play_sfx("victory")

## ═══════════ SAVE / LOAD ═══════════

func save_game() -> void:
	var data := {
		"version": 1,
		"phase": current_phase,
		"sp": signal_points,
		"kt": knowledge_tokens,
		"wins": total_wins,
		"losses": total_losses,
		"fights": total_fights,
		"minigames": total_minigames,
		"best_scores": best_minigame_scores,
		"campaign_complete": campaign_chapters_complete,
		"tutorial_shown": tutorial_shown,
		"crew_name": crew_name,
		"crew_color_index": crew_color_index,
		"crew_emblem_index": crew_emblem_index,
	}
	write_save(SAVE_PATH, data)

func load_game() -> void:
	var data := read_save(SAVE_PATH, {
		"phase": TYPE_FLOAT, "sp": TYPE_FLOAT, "kt": TYPE_FLOAT, "wins": TYPE_FLOAT, "losses": TYPE_FLOAT, "fights": TYPE_FLOAT,
		"minigames": TYPE_FLOAT, "best_scores": [TYPE_DICTIONARY, TYPE_FLOAT], "campaign_complete": [TYPE_ARRAY, TYPE_FLOAT], "tutorial_shown": TYPE_BOOL,
		"crew_name": TYPE_STRING, "crew_color_index": TYPE_FLOAT, "crew_emblem_index": TYPE_FLOAT,
	})
	current_phase = _get_int(data, "phase", Phase.LEYENDA, Phase.ROOKIE)
	signal_points = _get_int(data, "sp")
	knowledge_tokens = _get_int(data, "kt")
	total_wins = _get_int(data, "wins")
	total_losses = _get_int(data, "losses")
	total_fights = _get_int(data, "fights")
	total_minigames = _get_int(data, "minigames")
	best_minigame_scores = {}
	var scores: Variant = data.get("best_scores")
	if scores is Dictionary:
		for key in scores:
			if scores[key] is float:
				best_minigame_scores[key] = scores[key]
	campaign_chapters_complete = []
	var chapters: Variant = data.get("campaign_complete")
	if chapters is Array:
		for ch in chapters:
			if ch is float and ch >= 1.0 and ch <= 7.0 and int(ch) not in campaign_chapters_complete:
				campaign_chapters_complete.append(int(ch))
	tutorial_shown = data.get("tutorial_shown") is bool and data["tutorial_shown"]
	crew_name = data["crew_name"].left(20) if data.get("crew_name") is String else ""  # MAX_NAME_LEN of the crew creator
	crew_color_index = _get_int(data, "crew_color_index", GameManager.CREW_COLORS.size() - 1)
	crew_emblem_index = _get_int(data, "crew_emblem_index", GameManager.CREW_EMBLEMS.size() - 1)

## A value of the wrong type counts as missing; numbers are kept inside the range
func _get_int(data: Dictionary, key: String, highest: int = 999_999_999, lowest: int = 0) -> int:
	var value: Variant = data.get(key)
	return int(clampf(value, lowest, highest)) if value is float else lowest

## ═══════════ SAVE FILES (shared with Unlockables) ═══════════
## path = current save, path.bak = the previous one, path.damagedN = files that were unreadable or had a wrong value, as found

## Reads a save, or its backup if the save is missing or damaged. Returns {} if there is neither.
## types = { key: TYPE_* }, or [TYPE_* of the list, TYPE_* of what is inside]. JSON only has TYPE_FLOAT for the numbers
static func read_save(path: String, types: Dictionary = {}) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var data: Variant = _parse_save(candidate)
		if data != null:
			return _repair(path, candidate, data, types)
		_set_aside(candidate)
	return {}

## A value of the wrong type comes from the backup, if it is good there. The file found is kept apart and a good one written
static func _repair(path: String, found: String, data: Dictionary, types: Dictionary) -> Dictionary:
	var wrong: Array = types.keys().filter(func(key: String) -> bool: return key in data and not _is_type(data[key], types[key]))
	if wrong.is_empty():
		return data
	var backup: Variant = _parse_save(path + ".bak") if FileAccess.file_exists(path + ".bak") else null
	for key: String in wrong:
		if backup and _is_type(backup.get(key), types[key]):
			data[key] = backup[key]
		elif types[key] is Array and typeof(data[key]) == types[key][0]:  # Only something inside: the rest is good
			for i: Variant in (data[key].keys() if data[key] is Dictionary else range(data[key].size() - 1, -1, -1)):
				if typeof(data[key][i]) != types[key][1]:
					if data[key] is Dictionary:
						data[key].erase(i)
					else:
						data[key].remove_at(i)
		else:
			data.erase(key)
	if _set_aside(found):
		write_save(path, data)
	return data

static func _is_type(value: Variant, type: Variant) -> bool:
	if type is Array:
		return typeof(value) == type[0] and (value.values() if value is Dictionary else value).all(
			func(inside: Variant) -> bool: return typeof(inside) == type[1])
	return typeof(value) == type

## Writes to a temporary file first, so a crash never leaves a half-written save
static func write_save(path: String, data: Dictionary) -> void:
	var temp_path: String = path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
	if _parse_save(temp_path) == null:
		push_warning("[SAVE] Could not write %s" % temp_path)
		return
	if FileAccess.file_exists(path):
		var kept: bool
		if _parse_save(path) == null:
			kept = _set_aside(path)
		else:
			kept = DirAccess.rename_absolute(path, path + ".bak") == OK
		if not kept:
			push_warning("[SAVE] Could not back up %s, not overwriting it" % path)
			return
	if DirAccess.rename_absolute(temp_path, path) != OK:
		push_warning("[SAVE] Could not replace %s" % path)

## The saved Dictionary, or null if the file is unreadable
static func _parse_save(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return null
	return json.data

static func _set_aside(path: String) -> bool:
	var number: int = 1
	while FileAccess.file_exists("%s.damaged%d" % [path, number]):
		number += 1
	push_warning("[SAVE] %s is damaged, kept as .damaged%d" % [path, number])
	return DirAccess.rename_absolute(path, "%s.damaged%d" % [path, number]) == OK
