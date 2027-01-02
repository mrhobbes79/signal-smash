extends Control
## SIGNAL SMASH — Custom Company Crew Creator
## Players create their own WISP company crew.
## Enter company name, select color and emblem, preview and save.

const UI = preload("res://scenes/ui/ui_kit.gd")

var _time: float = 0.0
var _draw_node: Control

# Input state
var _company_name: String = ""
var _color_index: int = 0
var _emblem_index: int = 0
var _active_field: int = 0  # 0=name, 1=color, 2=emblem
var _saved: bool = false
var _save_flash: float = 0.0

const MAX_NAME_LEN: int = 20

func _ready() -> void:
	# Custom draw layer
	_draw_node = _CrewDraw.new()
	_draw_node.creator = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Load existing crew data if present (prefer persisted Progression data)
	if Progression and Progression.crew_name != "":
		_company_name = Progression.crew_name
		_color_index = Progression.crew_color_index
		_emblem_index = Progression.crew_emblem_index
		# Sync back to GameMgr
		if GameMgr:
			GameMgr.custom_crew_name = _company_name
			GameMgr.custom_crew_color = GameMgr.CREW_COLORS[clampi(_color_index, 0, GameMgr.CREW_COLORS.size() - 1)]
			GameMgr.custom_crew_emblem = _emblem_index
	elif GameMgr:
		_company_name = GameMgr.custom_crew_name
		_color_index = GameMgr.CREW_COLORS.find(GameMgr.custom_crew_color)
		if _color_index < 0:
			_color_index = 0
		_emblem_index = GameMgr.custom_crew_emblem

func _process(delta: float) -> void:
	_time += delta
	if _save_flash > 0.0:
		_save_flash -= delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return

	# Text input mode — when typing company name, capture ALL letters first
	if _active_field == 0:
		match event.keycode:
			KEY_UP:
				_active_field = 2
				if AudioManager:
					AudioManager.play_sfx("menu_move")
				return
			KEY_DOWN:
				_active_field = 1
				if AudioManager:
					AudioManager.play_sfx("menu_move")
				return
			KEY_BACKSPACE:
				if _company_name.length() > 0:
					_company_name = _company_name.substr(0, _company_name.length() - 1)
				return
			KEY_ENTER:
				_save_crew()
				return
			KEY_ESCAPE:
				if AudioManager:
					AudioManager.play_sfx("menu_move")
				get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
				return
			_:
				# ALL other keys go to text input (including WASD!)
				_handle_text_input(event)
				return

	# Color/Emblem field navigation
	match event.keycode:
		KEY_LEFT, KEY_A:
			if _active_field == 1:
				_color_index = (_color_index - 1 + GameMgr.CREW_COLORS.size()) % GameMgr.CREW_COLORS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			elif _active_field == 2:
				_emblem_index = (_emblem_index - 1 + GameMgr.CREW_EMBLEMS.size()) % GameMgr.CREW_EMBLEMS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
		KEY_RIGHT, KEY_D:
			if _active_field == 1:
				_color_index = (_color_index + 1) % GameMgr.CREW_COLORS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			elif _active_field == 2:
				_emblem_index = (_emblem_index + 1) % GameMgr.CREW_EMBLEMS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
		KEY_UP, KEY_W:
			_active_field = (_active_field - 1 + 3) % 3
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_DOWN, KEY_S:
			_active_field = (_active_field + 1) % 3
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_ENTER:
			_save_crew()
		KEY_ESCAPE:
			if AudioManager:
				AudioManager.play_sfx("menu_move")
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _handle_text_input(event: InputEventKey) -> void:
	if _company_name.length() >= MAX_NAME_LEN:
		return
	var unicode: int = event.unicode
	if unicode >= 32 and unicode <= 126:
		_company_name += char(unicode).to_upper()

func _save_crew() -> void:
	if _company_name.strip_edges().is_empty():
		return
	if GameMgr:
		GameMgr.custom_crew_name = _company_name.strip_edges()
		GameMgr.custom_crew_color = GameMgr.CREW_COLORS[_color_index]
		GameMgr.custom_crew_emblem = _emblem_index
	# Persist crew data to save file
	if Progression:
		Progression.crew_name = _company_name.strip_edges()
		Progression.crew_color_index = _color_index
		Progression.crew_emblem_index = _emblem_index
		Progression.save_game()
	_saved = true
	_save_flash = 2.0
	if AudioManager:
		AudioManager.play_sfx("menu_select")
	print("[CREW] Saved: %s (color %d, emblem %s)" % [_company_name, _color_index, GameMgr.CREW_EMBLEMS[_emblem_index]])

func _get_current_color() -> Color:
	if GameMgr:
		return GameMgr.CREW_COLORS[_color_index]
	return Color.WHITE

func _get_current_emblem() -> String:
	if GameMgr:
		return GameMgr.CREW_EMBLEMS[_emblem_index]
	return "circle"


class _CrewDraw extends Control:
	var creator: Node

	func _draw() -> void:
		var t: float = creator._time
		var color: Color = creator._get_current_color()
		UI.background(self, t)
		UI.header(self, LocaleManager.t("MENU_CREW"))

		# Name
		var box := _draw_field(0, 140, 190, "CREW_NAME")
		var typed: String = creator._company_name
		if creator._active_field == 0 and fmod(t, 1.0) < 0.5:
			typed += "_"
		draw_rect(Rect2(box.position + Vector2(36, 78), Vector2(930, 84)), Color("#2B1650"))
		if typed.is_empty():
			UI.text(self, box.position + Vector2(56, 136), LocaleManager.t("CREW_TYPE"), 40, UI.SOFT)
		else:
			UI.title(self, box.position + Vector2(56, 138), typed, 52, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 890)

		# Color
		box = _draw_field(1, 356, 210, "CREW_COLOR")
		for i in range(GameMgr.CREW_COLORS.size()):
			var swatch := Rect2(box.position + Vector2(36 + i * 78, 90), Vector2(68, 86))
			draw_rect(swatch, GameMgr.CREW_COLORS[i])
			if i == creator._color_index:
				draw_rect(swatch.grow(6), UI.TEXT, false, 7.0)

		# Emblem
		box = _draw_field(2, 592, 300, "CREW_EMBLEM")
		for i in range(GameMgr.CREW_EMBLEMS.size()):
			var cell := Rect2(box.position + Vector2(36 + i * 117, 86), Vector2(108, 108))
			var is_chosen: bool = i == creator._emblem_index
			draw_rect(cell, UI.SUN if is_chosen else Color("#2B1650"))
			_draw_emblem(cell.get_center().x, cell.get_center().y, 32.0, GameMgr.CREW_EMBLEMS[i], UI.INK if is_chosen else UI.TEXT)
		UI.title(self, box.position + Vector2(36, 260), LocaleManager.t("EMBLEM_" + creator._get_current_emblem().to_upper()), 38, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 930)

		# How it looks
		var card := Rect2(1160, 140, 680, 752)
		UI.panel(self, card, color, Color(UI.INK, 0.94), 10.0)
		draw_circle(card.position + Vector2(350, 300), 216, UI.INK)
		draw_circle(card.position + Vector2(350, 300), 204, color)
		draw_circle(card.position + Vector2(350, 300), 176, UI.INK)
		_draw_emblem(card.position.x + 350, card.position.y + 300, 104.0, creator._get_current_emblem(), color)
		var crew_name: String = creator._company_name
		UI.title(self, card.position + Vector2(40, 620), crew_name if crew_name else LocaleManager.t("CREW_YOURS"), 76, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 600)
		draw_rect(Rect2(card.position + Vector2(50, 664), Vector2(580, 22)), color)

		if creator._save_flash > 0.0:
			UI.panel(self, Rect2(1190, 906, 600, 66), UI.INK, Color(UI.GOOD, clampf(creator._save_flash * 2.0, 0.0, 1.0)))
			UI.ink_title(self, Vector2(1220, 953), LocaleManager.t("CREW_SAVED"), 40, HORIZONTAL_ALIGNMENT_CENTER, 550)
		UI.footer(self, [[LocaleManager.t("CREW_KEYS"), UI.TEXT], [LocaleManager.t("CREW_PAD"), UI.SOFT]])

	func _draw_field(index: int, y: float, height: float, label: String) -> Rect2:
		var box := Rect2(60, y, 1004, height)
		var is_active: bool = creator._active_field == index
		UI.card(self, box, UI.SUN if is_active else Color(UI.PINK, 0.8))
		UI.title(self, box.position + Vector2(36, 54), ("▶ " if is_active else "") + LocaleManager.t(label), 36, UI.SUN if is_active else UI.TEXT)
		return box

	func _draw_emblem(cx: float, cy: float, size: float, emblem: String, color: Color) -> void:
		match emblem:
			"circle":
				draw_circle(Vector2(cx, cy), size, color)
			"square":
				draw_rect(Rect2(cx - size, cy - size, size * 2, size * 2), color)
			"triangle":
				var points := PackedVector2Array([
					Vector2(cx, cy - size),
					Vector2(cx - size, cy + size),
					Vector2(cx + size, cy + size),
				])
				draw_colored_polygon(points, color)
			"star":
				# 5-point star approximation
				var star_points := PackedVector2Array()
				for i in range(10):
					var angle: float = -PI / 2.0 + i * PI / 5.0
					var r: float = size if i % 2 == 0 else size * 0.4
					star_points.append(Vector2(cx + cos(angle) * r, cy + sin(angle) * r))
				draw_colored_polygon(star_points, color)
			"antenna":
				draw_line(Vector2(cx, cy + size), Vector2(cx, cy - size), color, 4.0)
				draw_line(Vector2(cx - size * 0.5, cy - size * 0.3), Vector2(cx, cy - size), color, 3.0)
				draw_line(Vector2(cx + size * 0.5, cy - size * 0.3), Vector2(cx, cy - size), color, 3.0)
				draw_circle(Vector2(cx, cy - size), 5.0, color)
			"signal":
				# Signal wave arcs
				for i in range(3):
					var r: float = size * 0.4 * (i + 1)
					draw_arc(Vector2(cx, cy), r, -PI / 3.0, PI / 3.0, 12, color, 3.0)
				draw_circle(Vector2(cx, cy), 5.0, color)
			"router":
				draw_rect(Rect2(cx - size, cy - size * 0.4, size * 2, size * 0.8), color)
				# Antennas
				draw_line(Vector2(cx - size * 0.5, cy - size * 0.4), Vector2(cx - size * 0.7, cy - size), color, 3.0)
				draw_line(Vector2(cx + size * 0.5, cy - size * 0.4), Vector2(cx + size * 0.7, cy - size), color, 3.0)
				# LED dots
				for i in range(3):
					draw_circle(Vector2(cx - size * 0.5 + i * size * 0.5, cy), 3.0, Color.WHITE)
			"tower":
				# Tower lattice
				draw_line(Vector2(cx - size * 0.3, cy + size), Vector2(cx, cy - size), color, 3.0)
				draw_line(Vector2(cx + size * 0.3, cy + size), Vector2(cx, cy - size), color, 3.0)
				# Cross bars
				for i in range(3):
					var bar_y: float = cy + size - (size * 2.0 / 3.0) * (i + 0.5)
					var bar_hw: float = size * 0.3 * (1.0 - float(i) * 0.25)
					draw_line(Vector2(cx - bar_hw, bar_y), Vector2(cx + bar_hw, bar_y), color, 2.0)
				# Blinking light
				draw_circle(Vector2(cx, cy - size), 4.0, Color("#EF4444"))
