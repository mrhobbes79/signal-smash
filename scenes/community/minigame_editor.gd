extends Control
## SIGNAL SMASH — Community Mini-Game Editor
## Grid-based editor where players can create custom mini-games.
## Place obstacles, set start/end positions, choose game type, save as JSON.

const UI = preload("res://scenes/ui/ui_kit.gd")

const OBSTACLE_COLOR := Color("#6366F1")
const START_COLOR := Color("#22C55E")
const END_COLOR := Color("#EF4444")
const ITEM_COLOR := Color("#FBBF24")

const GRID_W: int = 16
const GRID_H: int = 12
const CELL_SIZE: float = 66.0

const GAME_TYPES := ["race", "collect"]
const GAME_TYPE_DESCS := ["EDITOR_RACE", "EDITOR_COLLECT"]  # Translation keys

# Limits of a shared file. A full grid takes under 2 KB
const MAX_FILE_BYTES: int = 16384
const MAX_TEXT: int = 64

var _time: float = 0.0
var _draw_node: Control

# Editor state
var _cursor_x: int = 0
var _cursor_y: int = 0
var _grid: Array = []  # 2D array: 0=empty, 1=obstacle, 2=start, 3=end, 4=item
var _game_type_index: int = 0
var _mode: int = 0  # 0=edit, 1=type_select, 2=file_list, 3=playing
var _saved_files: Array[String] = []
var _selected_file_index: int = 0
var _status_msg: String = ""
var _status_timer: float = 0.0
var _minigame_name: String = "CUSTOM_01"
var _show_help: bool = true

# Play test state: the grid itself is never modified
var _play_pos: Vector2i
var _play_items: Array[Vector2i] = []  # Items still to collect

func _ready() -> void:
	# Initialize grid
	_grid.resize(GRID_H)
	for y in range(GRID_H):
		_grid[y] = []
		_grid[y].resize(GRID_W)
		for x in range(GRID_W):
			_grid[y][x] = 0

	# Default start and end positions
	_grid[1][1] = 2  # start
	_grid[GRID_H - 2][GRID_W - 2] = 3  # end

	# Custom draw layer
	_draw_node = _EditorDraw.new()
	_draw_node.editor = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	_load_file_list()

func _process(delta: float) -> void:
	_time += delta
	if _status_timer > 0.0:
		_status_timer -= delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE:
				if _mode != 0:
					_mode = 0
					if AudioManager:
						AudioManager.play_sfx("menu_move")
				else:
					get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
			KEY_H:
				_show_help = not _show_help
			_:
				if _mode == 0:
					_handle_edit_input(event)
				elif _mode == 1:
					_handle_type_select_input(event)
				elif _mode == 2:
					_handle_file_list_input(event)
				elif _mode == 3:
					_handle_play_input(event)

func _handle_edit_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_UP, KEY_W:
			_cursor_y = maxi(_cursor_y - 1, 0)
		KEY_DOWN, KEY_S:
			_cursor_y = mini(_cursor_y + 1, GRID_H - 1)
		KEY_LEFT, KEY_A:
			_cursor_x = maxi(_cursor_x - 1, 0)
		KEY_RIGHT, KEY_D:
			_cursor_x = mini(_cursor_x + 1, GRID_W - 1)
		KEY_ENTER, KEY_SPACE:
			_toggle_cell()
		KEY_1:
			_set_cell(2)  # start
		KEY_2:
			_set_cell(3)  # end
		KEY_3:
			_set_cell(4)  # item
		KEY_BACKSPACE, KEY_DELETE:
			_grid[_cursor_y][_cursor_x] = 0
		KEY_T:
			_mode = 1  # type select
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_F5:
			_save_minigame()
		KEY_F6:
			_mode = 2  # file list
			_load_file_list()
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_F7:
			_play_test()
		KEY_C:
			_clear_grid()

func _handle_type_select_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_LEFT, KEY_A:
			_game_type_index = (_game_type_index - 1 + GAME_TYPES.size()) % GAME_TYPES.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_RIGHT, KEY_D:
			_game_type_index = (_game_type_index + 1) % GAME_TYPES.size()
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_ENTER:
			_mode = 0
			if AudioManager:
				AudioManager.play_sfx("menu_select")

func _handle_file_list_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_UP, KEY_W:
			_selected_file_index = maxi(_selected_file_index - 1, 0)
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_DOWN, KEY_S:
			_selected_file_index = mini(_selected_file_index + 1, maxi(0, _saved_files.size() - 1))
			if AudioManager:
				AudioManager.play_sfx("menu_move")
		KEY_ENTER:
			if _saved_files.size() > 0 and _selected_file_index >= 0 and _selected_file_index < _saved_files.size():
				_load_minigame(_saved_files[_selected_file_index])
				_mode = 0
				if AudioManager:
					AudioManager.play_sfx("menu_select")

func _toggle_cell() -> void:
	var current: int = _grid[_cursor_y][_cursor_x]
	if current == 0:
		_grid[_cursor_y][_cursor_x] = 1  # obstacle
	elif current == 1:
		_grid[_cursor_y][_cursor_x] = 0
	else:
		_grid[_cursor_y][_cursor_x] = 0
	if AudioManager:
		AudioManager.play_sfx("equip")

func _set_cell(cell_type: int) -> void:
	# For start/end, clear existing first
	if cell_type == 2 or cell_type == 3:
		for y in range(GRID_H):
			for x in range(GRID_W):
				if _grid[y][x] == cell_type:
					_grid[y][x] = 0
	_grid[_cursor_y][_cursor_x] = cell_type
	if AudioManager:
		AudioManager.play_sfx("equip")

func _clear_grid() -> void:
	for y in range(GRID_H):
		for x in range(GRID_W):
			_grid[y][x] = 0
	_grid[1][1] = 2
	_grid[GRID_H - 2][GRID_W - 2] = 3
	_show_status(LocaleManager.t("EDITOR_CLEARED"))

func _save_minigame() -> void:
	var dir_path := "user://custom_minigames/"
	DirAccess.make_dir_recursive_absolute(dir_path)

	var file_name := _minigame_name.validate_filename()  # No separators: it cannot leave the folder
	var data := {
		"name": file_name,
		"type": GAME_TYPES[_game_type_index],
		"grid_w": GRID_W,
		"grid_h": GRID_H,
		"grid": [],
	}
	for y in range(GRID_H):
		var row := []
		for x in range(GRID_W):
			row.append(_grid[y][x])
		data["grid"].append(row)

	var file_path := dir_path + file_name + ".json"
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
		_show_status(LocaleManager.t("EDITOR_SAVED") % file_name)
		_load_file_list()
	else:
		_show_status(LocaleManager.t("EDITOR_SAVE_ERROR"))

func _load_file_list() -> void:
	_saved_files.clear()
	var dir_path := "user://custom_minigames/"
	var dir := DirAccess.open(dir_path)
	if dir:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if file_name.ends_with(".json"):
				_saved_files.append(file_name.get_basename())
			file_name = dir.get_next()
		dir.list_dir_end()
	_saved_files.sort()

func _load_minigame(file_name: String) -> void:
	var data: Variant = _read_minigame("user://custom_minigames/" + file_name + ".json")
	if data == null:
		_show_status(LocaleManager.t("EDITOR_LOAD_ERROR"))
		return

	_minigame_name = file_name  # Never the "name" inside: the file is saved back over itself
	_game_type_index = maxi(GAME_TYPES.find(data.get("type", "race")), 0)
	var grid_data: Array = data["grid"]
	for y in range(grid_data.size()):
		for x in range(grid_data[y].size()):
			_grid[y][x] = int(grid_data[y][x])

	_show_status(LocaleManager.t("EDITOR_LOADED") % file_name)

## A shared file can hold anything: null unless all of it has the shape of a mini-game
static func _read_minigame(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_FILE_BYTES:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	for key in ["name", "type"]:
		var text: Variant = data.get(key, "")
		if not text is String or text.length() > MAX_TEXT:
			return null
	var grid: Variant = data.get("grid")
	if not grid is Array or grid.size() > GRID_H:
		return null
	for row: Variant in grid:
		if not row is Array or row.size() > GRID_W:
			return null
		for cell: Variant in row:
			if not cell is float or not cell in [0.0, 1.0, 2.0, 3.0, 4.0]:
				return null
	return data

func _play_test() -> void:
	var starts := _find_cells(2)
	_play_items = _find_cells(4)
	if starts.is_empty():
		_show_status(LocaleManager.t("EDITOR_NO_START"))
	elif GAME_TYPES[_game_type_index] == "race" and _find_cells(3).is_empty():
		_show_status(LocaleManager.t("EDITOR_NO_END"))
	elif GAME_TYPES[_game_type_index] == "collect" and _play_items.is_empty():
		_show_status(LocaleManager.t("EDITOR_NO_ITEMS"))
	else:
		_play_pos = starts[0]
		_mode = 3
		_show_status(LocaleManager.t(GAME_TYPE_DESCS[_game_type_index]))

func _find_cells(cell_type: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(GRID_H):
		for x in range(GRID_W):
			if _grid[y][x] == cell_type:
				cells.append(Vector2i(x, y))
	return cells

func _handle_play_input(event: InputEventKey) -> void:
	var target: Vector2i = _play_pos
	match event.keycode:
		KEY_UP, KEY_W:
			target.y -= 1
		KEY_DOWN, KEY_S:
			target.y += 1
		KEY_LEFT, KEY_A:
			target.x -= 1
		KEY_RIGHT, KEY_D:
			target.x += 1
		_:
			return
	if not Rect2i(0, 0, GRID_W, GRID_H).has_point(target) or _grid[target.y][target.x] == 1:
		if AudioManager:
			AudioManager.play_sfx("hit_light")
		return
	_play_pos = target
	_play_items.erase(target)
	if AudioManager:
		AudioManager.play_sfx("menu_move")

	var won: bool = _play_items.is_empty()
	if GAME_TYPES[_game_type_index] == "race":
		won = _grid[target.y][target.x] == 3
	if won:
		_mode = 0
		_show_status(LocaleManager.t("EDITOR_WIN"))
		if AudioManager:
			AudioManager.play_sfx("victory")

func _show_status(msg: String) -> void:
	_status_msg = msg
	_status_timer = 3.0
	print("[EDITOR] %s" % msg)


class _EditorDraw extends Control:
	const ORIGIN := Vector2(50, 130)
	const TOOLS: Array[Array] = [
		["ENTER", "EDITOR_TOOL_WALL", OBSTACLE_COLOR], ["1", "EDITOR_TOOL_START", START_COLOR], ["2", "EDITOR_TOOL_END", END_COLOR],
		["3", "EDITOR_TOOL_ITEM", ITEM_COLOR], ["DEL", "EDITOR_TOOL_ERASE", UI.TEXT], ["C", "EDITOR_TOOL_CLEAR", UI.TEXT],
		["T", "EDITOR_TOOL_TYPE", UI.TEXT], ["F5", "EDITOR_TOOL_SAVE", UI.TEXT], ["F6", "EDITOR_TOOL_LOAD", UI.TEXT], ["F7", "EDITOR_TOOL_TEST", UI.SUN],
	]
	var editor: Node

	func _draw() -> void:
		var is_playing: bool = editor._mode == 3
		UI.background(self, editor._time)
		UI.header(self, LocaleManager.t("MENU_EDITOR"))
		_draw_grid(is_playing)

		# Tools
		var panel := Rect2(1140, 130, 730, 792)
		UI.card(self, panel, UI.CYAN)
		UI.title(self, panel.position + Vector2(30, 56), "%s: %s" % [LocaleManager.t("EDITOR_TYPE"), LocaleManager.t(GAME_TYPE_DESCS[editor._game_type_index])], 34, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, 670)
		for i in range(TOOLS.size()):
			var y: float = panel.position.y + 88 + i * 68
			draw_rect(Rect2(panel.position.x + 30, y, 136, 56), TOOLS[i][2])
			UI.ink_title(self, Vector2(panel.position.x + 34, y + 41), TOOLS[i][0], 34, HORIZONTAL_ALIGNMENT_CENTER, 124)
			UI.text(self, Vector2(panel.position.x + 190, y + 40), LocaleManager.t(TOOLS[i][1]), 32, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 510)

		if editor._status_timer > 0.0:
			UI.panel(self, Rect2(1130, 934, 710, 62), UI.INK, Color(UI.SUN, minf(editor._status_timer * 2.0, 1.0)))
			UI.ink_title(self, Vector2(1160, 978), editor._status_msg, 34, HORIZONTAL_ALIGNMENT_CENTER, 660)
		UI.footer(self, [[LocaleManager.t("EDITOR_PLAY_KEYS" if is_playing else "EDITOR_KEYS"), UI.TEXT]])

		if editor._mode == 1:
			_draw_types()
		elif editor._mode == 2:
			_draw_files()
		if editor._show_help:
			_draw_help()

	func _draw_grid(is_playing: bool) -> void:
		draw_rect(Rect2(ORIGIN - Vector2(8, 8), Vector2(GRID_W, GRID_H) * CELL_SIZE + Vector2(16, 16)), UI.INK)
		for y in range(GRID_H):
			for x in range(GRID_W):
				var cell := Rect2(ORIGIN + Vector2(x, y) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE)).grow(-2)
				var value: int = editor._grid[y][x]
				draw_rect(cell, [Color("#2B1650"), OBSTACLE_COLOR, START_COLOR, END_COLOR, Color("#2B1650")][value])
				if value == 2 or value == 3:
					UI.ink_title(self, cell.position + Vector2(4, 44), LocaleManager.t("EDITOR_START_LETTER" if value == 2 else "EDITOR_END_LETTER"), 40, HORIZONTAL_ALIGNMENT_CENTER, 52)
				elif value == 4 and (not is_playing or Vector2i(x, y) in editor._play_items):
					draw_circle(cell.get_center(), 20, ITEM_COLOR)
		if is_playing:
			UI.head(self, "RICO", ORIGIN + (Vector2(editor._play_pos) + Vector2(0.5, 0.5)) * CELL_SIZE, 28, UI.P1)
		else:
			draw_rect(Rect2(ORIGIN + Vector2(editor._cursor_x, editor._cursor_y) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE)), UI.SUN, false, 7.0)

	## Dimmed screen with a panel in the middle; returns where its content starts
	func _draw_dialog(title: String, keys: String) -> Vector2:
		var s := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, s), Color(UI.INK, 0.8))
		UI.panel(self, Rect2(360, 160, 1180, 740), UI.SUN)
		UI.title(self, Vector2(440, 250), LocaleManager.t(title), 60, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, 1000)
		UI.title(self, Vector2(430, 860), LocaleManager.t(keys), 32, UI.CYAN, HORIZONTAL_ALIGNMENT_CENTER, 1020)
		return Vector2(440, 340)

	func _draw_types() -> void:
		var pos := _draw_dialog("EDITOR_TYPE", "EDITOR_TYPE_KEYS")
		for i in range(GAME_TYPES.size()):
			UI.button(self, Rect2(pos + Vector2(0, i * 140), Vector2(980, 110)), LocaleManager.t(GAME_TYPE_DESCS[i]), i == editor._game_type_index, editor._time, 46)

	func _draw_files() -> void:
		var pos := _draw_dialog("EDITOR_TOOL_LOAD", "EDITOR_FILE_KEYS")
		if editor._saved_files.is_empty():
			UI.text(self, pos, LocaleManager.t("EDITOR_NO_FILES"), 40, UI.TEXT)
		var first: int = maxi(editor._selected_file_index - 5, 0)  # Keeps the selected one in view
		for i in range(first, mini(first + 6, editor._saved_files.size())):
			UI.button(self, Rect2(pos + Vector2(0, (i - first) * 78 - 30), Vector2(980, 66)), editor._saved_files[i], i == editor._selected_file_index, editor._time, 36)

	func _draw_help() -> void:
		var pos := _draw_dialog("EDITOR_HELP", "EDITOR_HELP_KEYS")
		for i in range(4):
			UI.title(self, pos + Vector2(0, i * 120), "%d." % (i + 1), 56, UI.SUN)
			draw_multiline_string(ThemeDB.fallback_font, pos + Vector2(80, i * 120 - 8), LocaleManager.t("EDITOR_HELP_%d" % (i + 1)), HORIZONTAL_ALIGNMENT_LEFT, 920, 36, 2, UI.TEXT)
