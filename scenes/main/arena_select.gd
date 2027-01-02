extends Control
## Arena Select Screen — Pick an arena and the weather before the fight.

const UI = preload("res://scenes/ui/ui_kit.gd")

const COLS: int = 5

var _selected: int = 0
var _time: float = 0.0
var _draw_node: Control

func _ready() -> void:
	_draw_node = _ArenaDraw.new()
	_draw_node.screen = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Play arena select music
	if AudioManager:
		AudioManager.play_music_select()

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return

	var count: int = GameMgr.ARENA_DATA.size()
	var weather_count: int = GameMgr.WEATHER_NAMES.size()

	match event.keycode:
		KEY_LEFT, KEY_A:
			_selected = (_selected - 1 + count) % count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_RIGHT, KEY_D:
			_selected = (_selected + 1) % count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_UP:
			_selected = (_selected - COLS + count) % count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_DOWN:
			_selected = (_selected + COLS) % count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_W, KEY_PAGEUP when not _is_indoor():
			GameMgr.selected_weather = (GameMgr.selected_weather - 1 + weather_count) % weather_count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_S, KEY_PAGEDOWN when not _is_indoor():
			GameMgr.selected_weather = (GameMgr.selected_weather + 1) % weather_count
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_ENTER, KEY_SPACE:
			GameMgr.selected_arena = _selected
			if _is_indoor():
				GameMgr.selected_weather = 0
			Unlocks.record_arena_visit(GameMgr.get_arena()["city"])
			if AudioManager:
				AudioManager.play_sfx("menu_select")
				AudioManager.stop_music()
			get_tree().change_scene_to_file("res://scenes/main/versus_card.tscn")
		KEY_ESCAPE:
			get_tree().change_scene_to_file("res://scenes/main/loadout_screen.tscn")
		KEY_R:
			# Random arena
			_selected = randi() % count
			if AudioManager:
				AudioManager.play_sfx("equip")


func _is_indoor() -> bool:
	return GameMgr.ARENA_DATA[_selected].get("indoor", false)


class _ArenaDraw extends Control:
	var screen: Node

	func _draw() -> void:
		if screen == null:
			return

		var s := get_viewport_rect().size
		var t: float = screen._time
		var arenas: Array = GameMgr.ARENA_DATA
		UI.background(self, t)
		UI.header(self, LocaleManager.t("ARENA_TITLE"))

		var gap: float = 18.0
		var grid := Rect2(40, 124, s.x - 80, 744)
		var rows: int = ceili(float(arenas.size()) / COLS)
		var card_w: float = (grid.size.x - gap * (COLS - 1)) / COLS
		var card_h: float = (grid.size.y - gap * (rows - 1)) / rows

		for i in range(arenas.size()):
			var arena: Dictionary = arenas[i]
			var cx: float = grid.position.x + (i % COLS) * (card_w + gap)
			var cy: float = grid.position.y + (i / COLS) * (card_h + gap)
			var is_sel: bool = i == screen._selected

			draw_texture_rect(UI.ARENAS[i], Rect2(cx, cy, card_w, card_h), false)

			# Name and city
			draw_rect(Rect2(cx, cy + card_h - 84, card_w, 84), Color(UI.INK, 0.88))
			UI.title(self, Vector2(cx + 14, cy + card_h - 46), UI.arena_name(arena), 28, UI.SUN if is_sel else UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, card_w - 32)
			UI.text(self, Vector2(cx + 14, cy + card_h - 16), arena["city"], 24, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, card_w - 32)
			if is_sel:
				var grow: float = 5.0 + sin(t * 5.0) * 2.0
				draw_rect(Rect2(cx, cy, card_w, card_h).grow(grow), UI.INK, false, 14.0)
				draw_rect(Rect2(cx, cy, card_w, card_h).grow(grow), UI.SUN, false, 8.0)
			else:
				draw_rect(Rect2(cx, cy, card_w, card_h), UI.INK, false, 4.0)

		# Weather, hazard and the way out of here
		if screen._is_indoor():
			UI.panel(self, Rect2(40, 886, 560, 80), UI.SOFT)
			UI.text(self, Vector2(80, 936), LocaleManager.t("ARENA_INDOOR"), 32, UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER, 490)
		else:
			UI.panel(self, Rect2(40, 886, 560, 80), UI.PINK)
			UI.title(self, Vector2(80, 938), "%s:  ▲ %s ▼" % [LocaleManager.t("ARENA_WEATHER"),
				LocaleManager.t("WEATHER_%d" % GameMgr.selected_weather)], 36, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 490)
		UI.panel(self, Rect2(640, 886, 560, 80), UI.CYAN)
		UI.text(self, Vector2(680, 936), "%s: %s" % [LocaleManager.t("ARENA_HAZARD"),
			LocaleManager.t("HAZARD_" + arenas[screen._selected]["hazard"].to_upper())], 32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 490)
		UI.button(self, Rect2(1246, 880, 610, 92), LocaleManager.t("ARENA_FIGHT"), true, t, 50)

		UI.footer(self, [[LocaleManager.t("ARENA_KEYS"), UI.TEXT], [LocaleManager.t("ARENA_PAD"), UI.SOFT]])
