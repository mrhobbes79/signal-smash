class_name GameManager
extends Node
## Game manager for SIGNAL SMASH.
## Handles game state, selected characters, and global configuration.

enum GameState { MENU, CHARACTER_SELECT, FIGHTING, MINI_GAME, VICTORY, SPECTATOR }

## Character stats: STAT_NEUTRAL plays like the base values, each point adds or removes STAT_STEP
const STAT_NEUTRAL: int = 5
const STAT_STEP: float = 0.04

## role, catchphrase and combo are translation keys
const CHARACTER_DATA := [
	{
		"name": "RICO",
		"color": Color("#2563EB"),
		"secondary": Color("#1E40AF"),
		"accent": Color("#FCD34D"),
		"role": "CHAR_RICO_ROLE",
		"stats": {"SPD": 7, "PWR": 6, "RNG": 7, "DEF": 5},
		"catchphrase": "CHAR_RICO_PHRASE",
		"combo": "COMBO_RICO",
	},
	{
		"name": "ING. VERO",
		"color": Color("#7C3AED"),
		"secondary": Color("#4C1D95"),
		"accent": Color("#06B6D4"),
		"role": "CHAR_VERO_ROLE",
		"stats": {"SPD": 5, "PWR": 5, "RNG": 8, "DEF": 7},
		"catchphrase": "CHAR_VERO_PHRASE",
		"combo": "COMBO_VERO",
	},
	{
		"name": "DON AURELIO",
		"color": Color("#92400E"),
		"secondary": Color("#5C2D0E"),
		"accent": Color("#D97706"),
		"role": "CHAR_AURELIO_ROLE",
		"stats": {"SPD": 3, "PWR": 9, "RNG": 5, "DEF": 9},
		"catchphrase": "CHAR_AURELIO_PHRASE",
		"combo": "COMBO_AURELIO",
	},
	{
		"name": "MORXEL",
		"color": Color("#059669"),
		"secondary": Color("#064E3B"),
		"accent": Color("#10B981"),
		"role": "CHAR_MORXEL_ROLE",
		"stats": {"SPD": 9, "PWR": 8, "RNG": 6, "DEF": 2},
		"catchphrase": "CHAR_MORXEL_PHRASE",
		"combo": "COMBO_MORXEL",
	},
]

# Custom Company Crew
var custom_crew_name: String = ""
var custom_crew_color: Color = Color.WHITE
var custom_crew_emblem: int = 0
const CREW_COLORS := [Color("#EF4444"), Color("#F59E0B"), Color("#22C55E"), Color("#3B82F6"), Color("#8B5CF6"), Color("#EC4899"), Color("#06B6D4"), Color("#84CC16"), Color("#F97316"), Color("#6366F1"), Color("#14B8A6"), Color("#E11D48")]
const CREW_EMBLEMS := ["circle", "square", "triangle", "star", "antenna", "signal", "router", "tower"]

var current_state: GameState = GameState.MENU
var player_count: int = 0

# Selected character indices (set by character_select, read by fight_test)
var p1_char_index: int = 0
var p2_char_index: int = 1

# Equipped items per player (set by loadout_screen, read by fight_test)
# Keys: "radio", "antenna", "router" — values: Equipment resource or null
var p1_equipment: Dictionary = { "radio": null, "antenna": null, "router": null }
var p2_equipment: Dictionary = { "radio": null, "antenna": null, "router": null }

# Selected arena
var selected_arena: int = 0

# Weather variant: 0=Normal, 1=Night, 2=Storm
var selected_weather: int = 0
const WEATHER_NAMES := ["Normal", "Night", "Storm"]

const ARENA_DATA := [
	{
		"name": "Azotea Monterrey",
		"name_key": "ARENA_ROOFTOP",
		"city": "Monterrey",
		"color": Color("#EA580C"),
		"accent": Color("#FCD34D"),
		"sky_top": Color("#FF8C42"),
		"sky_bot": Color("#C04000"),
		"hazard": "rotating_antenna",
		"music": "monterrey",
	},
	{
		"name": "Torre CDMX",
		"name_key": "ARENA_TOWER",
		"city": "CDMX",
		"color": Color("#64748B"),
		"accent": Color("#3B82F6"),
		"sky_top": Color("#94A3B8"),
		"sky_bot": Color("#CBD5E1"),
		"hazard": "rotating_antenna",
		"music": "cdmx",
	},
	{
		"name": "Favela Rio",
		"name_key": "ARENA_FAVELA",
		"city": "Rio de Janeiro",
		"color": Color("#16A34A"),
		"accent": Color("#FDE047"),
		"sky_top": Color("#38BDF8"),
		"sky_bot": Color("#86EFAC"),
		"hazard": "rotating_antenna",
		"music": "rio",
	},
	{
		"name": "Data Center Dallas",
		"indoor": true,  # No weather
		"name_key": "ARENA_DATA_CENTER",
		"city": "Dallas",
		"color": Color("#1E293B"),
		"accent": Color("#06B6D4"),
		"sky_top": Color("#0F172A"),
		"sky_bot": Color("#1E293B"),
		"hazard": "rotating_antenna",
		"music": "dallas",
	},
	{
		"name": "Selva Bogotá",
		"name_key": "ARENA_JUNGLE",
		"city": "Bogotá",
		"color": Color("#166534"),
		"accent": Color("#A3E635"),
		"sky_top": Color("#6B7280"),
		"sky_bot": Color("#D1FAE5"),
		"hazard": "rotating_antenna",
		"music": "bogota",
	},
	{
		"name": "Pampa Buenos Aires",
		"name_key": "ARENA_PAMPA",
		"city": "Buenos Aires",
		"color": Color("#78716C"),
		"accent": Color("#F59E0B"),
		"sky_top": Color("#9CA3AF"),
		"sky_bot": Color("#FDE68A"),
		"hazard": "rotating_antenna",
		"music": "buenos_aires",
	},
	{
		"name": "Beach Miami",
		"name_key": "ARENA_BEACH",
		"city": "Miami",
		"color": Color("#F472B6"),
		"accent": Color("#FB923C"),
		"sky_top": Color("#F97316"),
		"sky_bot": Color("#EC4899"),
		"hazard": "rotating_antenna",
		"music": "miami",
	},
	{
		"name": "Expo WISP",
		"name_key": "ARENA_EXPO_WISP",
		"indoor": true,  # No weather
		"city": "WISP",
		"color": Color("#1D4ED8"),
		"accent": Color("#FFFFFF"),
		"sky_top": Color("#1E3A8A"),
		"sky_bot": Color("#3B82F6"),
		"hazard": "rotating_antenna",
		"music": "expo",
	},
	{
		"name": "Gala WISP",
		"name_key": "ARENA_GALA_WISP",
		"indoor": true,  # No weather
		"city": "Dallas",
		"color": Color("#7C3AED"),
		"accent": Color("#FBBF24"),
		"sky_top": Color("#4C1D95"),
		"sky_bot": Color("#7C3AED"),
		"hazard": "rotating_antenna",
		"music": "expo",
	},
	{
		"name": "Expo Monterrey",
		"name_key": "ARENA_EXPO_MTY",
		"city": "Nuevo León",
		"color": Color("#DC2626"),
		"accent": Color("#16A34A"),
		"sky_top": Color("#991B1B"),
		"sky_bot": Color("#DC2626"),
		"hazard": "rotating_antenna",
		"music": "monterrey",
	},
]

func get_arena() -> Dictionary:
	if selected_arena < 0 or selected_arena >= ARENA_DATA.size():
		return ARENA_DATA[0]
	return ARENA_DATA[selected_arena]

func get_char_data(index: int) -> Dictionary:
	if index < 0 or index >= CHARACTER_DATA.size():
		return CHARACTER_DATA[0]
	return CHARACTER_DATA[index]

func get_p1() -> Dictionary:
	return CHARACTER_DATA[p1_char_index]

func get_p2() -> Dictionary:
	return CHARACTER_DATA[p2_char_index]

## Get total equipment stat modifiers for a player's loadout
func get_equipment_modifiers(equipment: Dictionary) -> Dictionary:
	var mods := { "range": 0, "speed": 0, "stability": 0, "power": 0 }
	for slot in equipment:
		var item = equipment[slot]
		if item != null:
			mods["range"] += item.stat_range
			mods["speed"] += item.stat_speed
			mods["stability"] += item.stat_stability
			mods["power"] += item.stat_power
	return mods

## Get all special passives from equipment
func get_equipment_specials(equipment: Dictionary) -> Array[String]:
	var specials: Array[String] = []
	for slot in equipment:
		var item = equipment[slot]
		if item != null and item.special_passive != "":
			specials.append(item.special_passive)
	return specials

func _ready() -> void:
	print("SIGNAL SMASH — Game Manager initialized")
