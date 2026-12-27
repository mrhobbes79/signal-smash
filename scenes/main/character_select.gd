extends Control
## Character Select Screen
## Each player picks a character independently. Continues when both are ready.

const UI = preload("res://scenes/ui/ui_kit.gd")

const CHARACTERS := GameManager.CHARACTER_DATA

var _p1_index: int = 0
var _p2_index: int = 1
var _p1_ready: bool = false
var _p2_ready: bool = false
var _time: float = 0.0
var _draw_node: Control

func _is_locked(index: int) -> bool:
	return not Progression.is_character_unlocked(CHARACTERS[index]["name"])

func _ready() -> void:
	_draw_node = _SelectDraw.new()
	_draw_node.sel = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Play character select music
	if AudioManager:
		AudioManager.play_music_select()

func _process(delta: float) -> void:
	_time += delta
	InputManager.lone_pad_as_p1 = _p2_ready and not _p1_ready
	_draw_node.queue_redraw()

func _exit_tree() -> void:
	InputManager.lone_pad_as_p1 = false

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return

	# P1 controls (WASD + Space)
	if not _p1_ready:
		match event.keycode:
			KEY_A:
				_p1_index = (_p1_index - 1 + CHARACTERS.size()) % CHARACTERS.size()
				var safety: int = 0
				while _is_locked(_p1_index) and safety < CHARACTERS.size():
					_p1_index = (_p1_index - 1 + CHARACTERS.size()) % CHARACTERS.size()
					safety += 1
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_D:
				_p1_index = (_p1_index + 1) % CHARACTERS.size()
				var safety: int = 0
				while _is_locked(_p1_index) and safety < CHARACTERS.size():
					_p1_index = (_p1_index + 1) % CHARACTERS.size()
					safety += 1
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_SPACE:
				_p1_ready = true
				if AudioManager:
					AudioManager.play_sfx("signal_lock")

	# P2 controls (Arrows + Shift)
	if not _p2_ready:
		match event.keycode:
			KEY_LEFT:
				_p2_index = (_p2_index - 1 + CHARACTERS.size()) % CHARACTERS.size()
				var safety: int = 0
				while _is_locked(_p2_index) and safety < CHARACTERS.size():
					_p2_index = (_p2_index - 1 + CHARACTERS.size()) % CHARACTERS.size()
					safety += 1
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_RIGHT:
				_p2_index = (_p2_index + 1) % CHARACTERS.size()
				var safety: int = 0
				while _is_locked(_p2_index) and safety < CHARACTERS.size():
					_p2_index = (_p2_index + 1) % CHARACTERS.size()
					safety += 1
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_SHIFT:
				_p2_ready = true
				if AudioManager:
					AudioManager.play_sfx("signal_lock")

	# Cancel ready
	if event.keycode == KEY_ESCAPE:
		if _p1_ready or _p2_ready:
			_p1_ready = false
			_p2_ready = false
		else:
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

	# Both ready — store selections and go to loadout screen
	if _p1_ready and _p2_ready:
		if _p1_index == _p2_index:
			# Same character selected — bump P2 to next available
			_p2_index = (_p2_index + 1) % CHARACTERS.size()
			var safety: int = 0
			while (_is_locked(_p2_index) or _p2_index == _p1_index) and safety < CHARACTERS.size():
				_p2_index = (_p2_index + 1) % CHARACTERS.size()
				safety += 1
			_p2_ready = false
			if AudioManager:
				AudioManager.play_sfx("menu_move")
			return
		if AudioManager:
			AudioManager.play_sfx("menu_select")
		GameMgr.p1_char_index = _p1_index
		GameMgr.p2_char_index = _p2_index
		get_tree().change_scene_to_file("res://scenes/main/loadout_screen.tscn")


class _SelectDraw extends Control:
	var sel: Node

	func _draw() -> void:
		UI.background(self, sel._time)
		UI.header(self, LocaleManager.t("SELECT_TITLE"))

		# The chosen cards go last: their glow overlaps the others
		var order: Array = range(sel.CHARACTERS.size()).filter(func(i: int) -> bool: return i not in [sel._p1_index, sel._p2_index])
		for i in order + [sel._p2_index, sel._p1_index]:
			_draw_card(i, Rect2(58 + i * 454, 128, 408, 730))

		UI.join_prompt(self, sel._time, sel._p1_ready, sel._p2_ready)
		UI.footer(self, [[LocaleManager.t("SELECT_P1_KEYS"), UI.P1], [LocaleManager.t("SELECT_P2_KEYS"), UI.P2]])

	func _draw_card(i: int, card: Rect2) -> void:
		var character: Dictionary = sel.CHARACTERS[i]
		var is_locked: bool = sel._is_locked(i)
		var chosen: Array[bool] = [i == sel._p1_index, i == sel._p2_index]
		var ready: Array[bool] = [sel._p1_ready, sel._p2_ready]
		var colors: Array[Color] = [UI.P1, UI.P2]
		var left: float = card.position.x + 36
		var inner: float = card.size.x - 66

		# The edge has the color of the player that is on it, or both
		var edge: Color = Color(character["color"]).lightened(0.25)
		if chosen[0] or chosen[1]:
			var glow: Rect2 = card.grow(11.0 + sin(sel._time * 6.0) * 3.0)
			draw_colored_polygon(UI.slanted(glow), colors[0] if chosen[0] else colors[1])
			if chosen[0] and chosen[1]:
				draw_colored_polygon(UI.slanted(Rect2(glow.get_center().x, glow.position.y, glow.size.x / 2.0, glow.size.y)), colors[1])
			edge = UI.INK
		UI.panel(self, card, edge, UI.INK)
		draw_colored_polygon(UI.slanted(Rect2(card.position + Vector2(10, 10), Vector2(card.size.x - 20, 372))), Color(character["color"]).darkened(0.35))
		UI.portrait(self, character["name"], card.position + Vector2(card.size.x / 2.0 + 8, 386 + (sin(sel._time * 4.0) * 5.0 if chosen[0] or chosen[1] else 0.0)),
			376, false, Color(0.05, 0.02, 0.1) if is_locked else Color.WHITE)
		if is_locked:
			UI.title(self, Vector2(left, card.position.y + 220), LocaleManager.t("SELECT_COMING_SOON"), 40, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, inner)

		for p in range(2):
			if chosen[p]:
				var tag: String = "P%d" % (p + 1) if not ready[p] else "P%d %s" % [p + 1, LocaleManager.t("SELECT_READY")]
				var tag_w: float = UI.display_font().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 36
				var tag_x: float = card.position.x + 16 if p == 0 else card.end.x - tag_w - 6
				var tag_y: float = card.position.y + (18 if p == 0 or not chosen[0] else 72)
				UI.panel(self, Rect2(tag_x, tag_y, tag_w, 46), UI.INK, UI.GOOD if ready[p] else colors[p], 3.0)
				draw_string(UI.display_font(), Vector2(tag_x + 18, tag_y + 35), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.INK)

		# Name, role, stats and quote
		var y: float = card.position.y + 434
		UI.title(self, Vector2(left, y), character["name"], 44, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, inner)
		UI.text(self, Vector2(left, y + 34), LocaleManager.t(character["role"]), 24, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, inner)
		var row: float = y + 74
		for stat in character["stats"]:
			UI.text(self, Vector2(left - 8, row), LocaleManager.t("STAT_" + stat), 20, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 128)
			UI.bar(self, Rect2(left + 128, row - 17, inner - 146, 20), character["stats"][stat] / 10.0, UI.CYAN)
			row += 36
		UI.text(self, Vector2(left - 12, card.end.y - 20), "\"%s\"" % LocaleManager.t(character["catchphrase"]), 22, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, inner)
