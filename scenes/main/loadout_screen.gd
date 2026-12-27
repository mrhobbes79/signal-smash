extends Control
## Loadout Locker — Equip vendor gear before fighting.
## Each player picks equipment for 3 slots.
## Continues when both players are ready.

const UI = preload("res://scenes/ui/ui_kit.gd")

const SLOT_COLORS := {
	"radio": Color("#6FA3FF"),
	"antenna": Color("#FFB84D"),
	"router": Color("#3DF58C"),
}

const EquipmentLoaderScript = preload("res://scripts/equipment/equipment_loader.gd")

var _all_equipment: Array = []
var _slot_names: Array[String] = ["radio", "antenna", "router"]

# P1 state
var _p1_slot_index: int = 0  # Which slot is selected (0=radio, 1=antenna, 2=router)
var _p1_item_index: Dictionary = { "radio": 0, "antenna": 0, "router": 0 }
var _p1_equipped: Dictionary = { "radio": null, "antenna": null, "router": null }
var _p1_ready: bool = false

# P2 state
var _p2_slot_index: int = 0
var _p2_item_index: Dictionary = { "radio": 0, "antenna": 0, "router": 0 }
var _p2_equipped: Dictionary = { "radio": null, "antenna": null, "router": null }
var _p2_ready: bool = false

# Items per slot type
var _items_by_type: Dictionary = {}

var _time: float = 0.0
var _draw_node: Control

func _ready() -> void:
	# Load all equipment
	_all_equipment = EquipmentLoaderScript.load_all_equipment()
	for slot in _slot_names:
		_items_by_type[slot] = EquipmentLoaderScript.filter_by_type(_all_equipment, slot)
		# Add "None" option at beginning
		_items_by_type[slot].insert(0, null)

	_draw_node = _LoadoutDraw.new()
	_draw_node.screen = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Play loadout music
	if AudioManager:
		AudioManager.play_music_loadout()

func _process(delta: float) -> void:
	_time += delta
	InputManager.lone_pad_as_p1 = _p2_ready and not _p1_ready
	_draw_node.queue_redraw()

func _exit_tree() -> void:
	InputManager.lone_pad_as_p1 = false

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return

	# P1 (WASD + Space)
	if not _p1_ready:
		var slot: String = _slot_names[_p1_slot_index]
		match event.keycode:
			KEY_W:
				_p1_slot_index = (_p1_slot_index - 1 + 3) % 3
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_S:
				_p1_slot_index = (_p1_slot_index + 1) % 3
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_A:
				_p1_item_index[slot] = (_p1_item_index[slot] - 1 + _items_by_type[slot].size()) % _items_by_type[slot].size()
				_p1_equipped[slot] = _items_by_type[slot][_p1_item_index[slot]]
				if AudioManager:
					AudioManager.play_sfx("equip")
			KEY_D:
				_p1_item_index[slot] = (_p1_item_index[slot] + 1) % _items_by_type[slot].size()
				_p1_equipped[slot] = _items_by_type[slot][_p1_item_index[slot]]
				if AudioManager:
					AudioManager.play_sfx("equip")
			KEY_SPACE:
				_p1_ready = true
				if AudioManager:
					AudioManager.play_sfx("signal_lock")

	# P2 (Arrows + Shift)
	if not _p2_ready:
		var slot2: String = _slot_names[_p2_slot_index]
		match event.keycode:
			KEY_UP:
				_p2_slot_index = (_p2_slot_index - 1 + 3) % 3
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_DOWN:
				_p2_slot_index = (_p2_slot_index + 1) % 3
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_LEFT:
				_p2_item_index[slot2] = (_p2_item_index[slot2] - 1 + _items_by_type[slot2].size()) % _items_by_type[slot2].size()
				_p2_equipped[slot2] = _items_by_type[slot2][_p2_item_index[slot2]]
				if AudioManager:
					AudioManager.play_sfx("equip")
			KEY_RIGHT:
				_p2_item_index[slot2] = (_p2_item_index[slot2] + 1) % _items_by_type[slot2].size()
				_p2_equipped[slot2] = _items_by_type[slot2][_p2_item_index[slot2]]
				if AudioManager:
					AudioManager.play_sfx("equip")
			KEY_SHIFT:
				_p2_ready = true
				if AudioManager:
					AudioManager.play_sfx("signal_lock")

	# ESC
	if event.keycode == KEY_ESCAPE:
		if _p1_ready or _p2_ready:
			_p1_ready = false
			_p2_ready = false
		else:
			get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")

	# Both ready — store equipment and go to fight
	if _p1_ready and _p2_ready:
		GameMgr.p1_equipment = _p1_equipped.duplicate()
		GameMgr.p2_equipment = _p2_equipped.duplicate()
		if AudioManager:
			AudioManager.play_sfx("fight_start")
			AudioManager.stop_music()
		get_tree().change_scene_to_file("res://scenes/main/arena_select.tscn")

func _get_total_stats(equipped: Dictionary) -> Dictionary:
	var totals := { "range": 0, "speed": 0, "stability": 0, "power": 0 }
	for slot in equipped:
		var item = equipped[slot]
		if item != null:
			totals["range"] += item.stat_range
			totals["speed"] += item.stat_speed
			totals["stability"] += item.stat_stability
			totals["power"] += item.stat_power
	return totals


class _LoadoutDraw extends Control:
	var screen: Node

	func _draw() -> void:
		UI.background(self, screen._time)
		UI.header(self, LocaleManager.t("LOADOUT_TITLE"))
		_draw_player_panel(0, 36.0, GameMgr.get_p1(), screen._p1_slot_index, screen._p1_equipped, screen._p1_ready, screen._p1_item_index)
		_draw_player_panel(1, 974.0, GameMgr.get_p2(), screen._p2_slot_index, screen._p2_equipped, screen._p2_ready, screen._p2_item_index)
		UI.join_prompt(self, screen._time, screen._p1_ready, screen._p2_ready, "LOADOUT_READY_P2")
		UI.footer(self, [[LocaleManager.t("LOADOUT_P1_KEYS"), UI.P1], [LocaleManager.t("LOADOUT_P2_KEYS"), UI.P2]])

	func _draw_player_panel(player: int, x: float, character: Dictionary, active_slot: int, equipped: Dictionary,
			is_ready: bool, item_indices: Dictionary) -> void:
		var color: Color = [UI.P1, UI.P2][player]
		var width: float = 884.0
		UI.panel(self, Rect2(x, 128, width, 736), color)
		UI.head(self, character["name"], Vector2(x + 92, 182), 44, color, player == 1)
		UI.title(self, Vector2(x + 154, 198), "P%d %s" % [player + 1, character["name"]], 42, color, HORIZONTAL_ALIGNMENT_LEFT, 440)
		if is_ready:
			UI.title(self, Vector2(x + 600, 198), LocaleManager.t("SELECT_READY"), 42, UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, 260)

		for i in range(screen._slot_names.size()):
			_draw_slot(player, Rect2(x + 26, 236 + i * 176, width - 40, 166), screen._slot_names[i], i == active_slot and not is_ready,
				equipped, item_indices[screen._slot_names[i]])

		# Total of the three slots
		var totals: Dictionary = screen._get_total_stats(equipped)
		UI.title(self, Vector2(x + 26, 834), LocaleManager.t("LOADOUT_TOTAL"), 28, UI.SUN)
		_draw_stats(Vector2(x + 150, 834), {"RNG": totals["range"], "SPD": totals["speed"], "DEF": totals["stability"], "PWR": totals["power"]}, 24)

	func _draw_stats(pos: Vector2, stats: Dictionary, size: int) -> void:
		for stat in stats:
			var value: int = stats[stat]
			var string: String = "%s %+d" % [LocaleManager.t("STAT_" + stat), value]
			UI.text(self, pos, string, size, UI.GOOD if value > 0 else (UI.BAD if value < 0 else UI.SOFT))
			pos.x += ThemeDB.fallback_font.get_string_size(string, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 28.0

	func _draw_slot(player: int, rect: Rect2, slot: String, is_active: bool, equipped: Dictionary, index: int) -> void:
		var item: Equipment = equipped[slot]
		var color: Color = SLOT_COLORS[slot]
		draw_rect(rect, Color("#2B1650"))
		draw_rect(rect, UI.SUN if is_active else Color(color, 0.5), false, 6.0 if is_active else 2.0)

		# Icon
		var icon := Rect2(rect.position + Vector2(14, 14), Vector2(138, 138))
		draw_rect(icon, UI.INK)
		var center: Vector2 = icon.get_center()
		var icon_color: Color = item.color if item else Color(color, 0.25)
		var icon_accent: Color = color if item else Color(color, 0.2)
		match slot:
			"radio": _draw_radio_icon(center.x, center.y, 138, icon_color, icon_accent)
			"antenna": _draw_antenna_icon(center.x, center.y, 138, icon_color, icon_accent)
			"router": _draw_router_icon(center.x, center.y, 138, icon_color, icon_accent)

		var x: float = icon.end.x + 18
		var width: float = rect.end.x - x - 16
		var y: float = rect.position.y
		UI.title(self, Vector2(x, y + 34), LocaleManager.t("SLOT_" + slot.to_upper()), 26, color)
		var count: String = "◀ %d/%d ▶" % [index, screen._items_by_type[slot].size() - 1]
		UI.text(self, Vector2(x, y + 34), count, 24, UI.SUN if is_active else UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, width)
		if item == null:
			UI.text(self, Vector2(x, y + 78), LocaleManager.t("LOADOUT_EMPTY"), 28, UI.TEXT)
			UI.text(self, Vector2(x, y + 116), LocaleManager.t("LOADOUT_BROWSE") % ["A/D", "←/→"][player], 22, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, width)
			return

		UI.text(self, Vector2(x, y + 68), "%s %s   (%s)" % [item.vendor, item.model_name, LocaleManager.t("RARITY_" + item.rarity.to_upper())],
			26, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, width)
		var stats := {"RNG": item.stat_range, "SPD": item.stat_speed, "DEF": item.stat_stability, "PWR": item.stat_power}
		for stat in stats.keys():
			if stats[stat] == 0:
				stats.erase(stat)
		_draw_stats(Vector2(x, y + 98), stats, 24)
		if item.special_passive != "":
			UI.text(self, Vector2(x, y + 126), LocaleManager.t("LOADOUT_SPECIAL") % [["Q", "K"][player],
				LocaleManager.t("SPECIAL_" + item.special_passive.to_upper())], 24, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, width)
		UI.text(self, Vector2(x, y + 153), LocaleManager.t(item.description), 24, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, width)

	## ═══════════ EQUIPMENT ICONS ═══════════

	func _draw_radio_icon(cx: float, cy: float, sz: float, col: Color, accent: Color) -> void:
		## Radio — Dish/sector antenna with signal waves
		var r: float = sz * 0.3
		# Dish base (rectangle)
		draw_rect(Rect2(cx - r * 0.2, cy + r * 0.3, r * 0.4, r * 0.8), Color(col, 0.8))
		# Dish reflector (arc shape via thick lines)
		var dish_r: float = r * 1.1
		for a in range(-40, 41, 8):
			var rad: float = deg_to_rad(float(a) - 90)
			var x1: float = cx + cos(rad) * dish_r * 0.9
			var y1: float = cy - sin(rad) * dish_r * 0.6 - r * 0.2
			var x2: float = cx + cos(rad) * dish_r
			var y2: float = cy - sin(rad) * dish_r * 0.7 - r * 0.2
			draw_line(Vector2(x1, y1), Vector2(x2, y2), col, 2.5)
		# Feed horn (small circle at center)
		draw_circle(Vector2(cx, cy - r * 0.2), r * 0.15, accent)
		# Signal waves
		for w in range(3):
			var wave_r: float = r * 0.4 + w * r * 0.3
			var wave_alpha: float = 0.7 - w * 0.2
			draw_arc(Vector2(cx, cy - r * 0.2), wave_r, deg_to_rad(-45), deg_to_rad(45), 8, Color(accent, wave_alpha), 1.5)

	func _draw_antenna_icon(cx: float, cy: float, sz: float, col: Color, accent: Color) -> void:
		## Antenna — Panel antenna with mounting bracket
		var r: float = sz * 0.3
		# Panel body (tall rectangle)
		draw_rect(Rect2(cx - r * 0.5, cy - r * 1.0, r * 1.0, r * 1.6), col)
		# Panel inner (darker)
		draw_rect(Rect2(cx - r * 0.35, cy - r * 0.8, r * 0.7, r * 1.2), Color(col, 0.6))
		# Mounting pole
		draw_rect(Rect2(cx - r * 0.08, cy + r * 0.6, r * 0.16, r * 0.6), Color(0.5, 0.5, 0.5))
		# Bracket arms
		draw_line(Vector2(cx - r * 0.4, cy + r * 0.7), Vector2(cx - r * 0.08, cy + r * 0.9), Color(0.6, 0.6, 0.6), 2.0)
		draw_line(Vector2(cx + r * 0.4, cy + r * 0.7), Vector2(cx + r * 0.08, cy + r * 0.9), Color(0.6, 0.6, 0.6), 2.0)
		# Signal indicator LEDs
		for i in range(3):
			var led_y: float = cy - r * 0.6 + i * r * 0.4
			var led_col: Color = accent if i < 2 else Color(1, 0.3, 0.3)
			draw_circle(Vector2(cx, led_y), r * 0.08, led_col)
		# Connector at bottom
		draw_rect(Rect2(cx - r * 0.12, cy + r * 1.15, r * 0.24, r * 0.12), accent)

	func _draw_router_icon(cx: float, cy: float, sz: float, col: Color, accent: Color) -> void:
		## Router — Box with ports and status LEDs
		var r: float = sz * 0.3
		# Router body
		draw_rect(Rect2(cx - r * 1.1, cy - r * 0.4, r * 2.2, r * 1.0), col)
		# Top edge (slight 3D effect)
		draw_rect(Rect2(cx - r * 1.1, cy - r * 0.4, r * 2.2, r * 0.15), Color(col, 1.2 if col.v > 0.3 else 0.8))
		# Status LEDs row
		for i in range(4):
			var lx: float = cx - r * 0.7 + i * r * 0.45
			var led_col: Color
			if i == 0:
				led_col = Color(0.2, 1.0, 0.2)  # Power = green
			elif i < 3:
				led_col = accent  # Activity
			else:
				led_col = Color(1.0, 0.6, 0.1)  # Warning
			draw_circle(Vector2(lx, cy - r * 0.15), r * 0.08, led_col)
		# Ethernet ports (bottom row)
		for i in range(4):
			var px: float = cx - r * 0.7 + i * r * 0.45
			draw_rect(Rect2(px - r * 0.1, cy + r * 0.15, r * 0.2, r * 0.2), Color(0.15, 0.15, 0.2))
			draw_rect(Rect2(px - r * 0.1, cy + r * 0.15, r * 0.2, r * 0.2), Color(0.3, 0.3, 0.35), false, 1.0)
		# Small antennas on top
		draw_line(Vector2(cx - r * 0.6, cy - r * 0.4), Vector2(cx - r * 0.7, cy - r * 1.0), Color(0.5, 0.5, 0.5), 2.0)
		draw_circle(Vector2(cx - r * 0.7, cy - r * 1.0), r * 0.06, accent)
		draw_line(Vector2(cx + r * 0.6, cy - r * 0.4), Vector2(cx + r * 0.7, cy - r * 1.0), Color(0.5, 0.5, 0.5), 2.0)
		draw_circle(Vector2(cx + r * 0.7, cy - r * 1.0), r * 0.06, accent)
