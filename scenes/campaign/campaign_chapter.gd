extends Control
## SIGNAL SMASH — Campaign Chapter Gameplay
## Self-contained mini-game per chapter with story intro/outro dialog.
## Uses CanvasLayer + custom _draw() for 2D gameplay rendering.

const UI = preload("res://scenes/ui/ui_kit.gd")

enum State { INTRO, GAMEPLAY, OUTRO, RESULTS }

var _state: int = State.INTRO
var _time: float = 0.0
var _chapter: int = 1
var _draw_node: Control
var _input_from: float = 0.0  ## Second from which the keys count again
const NEW_SCREEN_PAUSE: float = 0.6  ## So that the last key of the game does not skip the ending

## Dialog
var _dialog_lines: Array[String] = []
var _dialog_index: int = 0
var _typewriter_pos: int = 0
var _typewriter_timer: float = 0.0
const TYPEWRITER_SPEED: float = 0.03

## Gameplay state (shared across chapters)
var _score: float = 0.0
var _max_score: float = 0.0
var _game_timer: float = 0.0
var _game_active: bool = false

## Chapter-specific state
# Ch1: Morse code
var _morse_beats: Array[float] = []  ## Second at which each beat reaches the mark
var _morse_index: int = 0
var _morse_window: float = 0.3
var _morse_flash_timer: float = 0.0
var _morse_result: String = ""

# Ch2: Radio tuning
var _radio_freq: float = 50.0
var _radio_targets: Array[float] = []
var _radio_found: int = 0
var _radio_lock_timer: float = 0.0
var _radio_time_left: float = 30.0
var _radio_signal_strength: float = 0.0

# Ch3: Tower placement
var _tower_grid: Array[Vector2i] = []  ## placed towers
var _tower_cities: Array[Vector2i] = [Vector2i(1, 1), Vector2i(3, 2), Vector2i(5, 3), Vector2i(7, 4)]
var _tower_budget: int = 5
var _tower_cursor: Vector2i = Vector2i(4, 2)
var _tower_connected: Array[bool] = [false, false, false, false]

# Ch4: Quiz
var _quiz_index: int = 0
var _quiz_selected: int = 0
var _quiz_answered: bool = false
var _quiz_correct_count: int = 0
const QUIZ_ANSWERS: Array[int] = [1, 1, 3, 2, 1]  ## Texts: QUIZ_1, QUIZ_1_A...

# Ch5: Resource allocation
var _resource_tokens: Array[int] = [3, 3, 4]  ## DSL, Cable, Wireless (10 total)
var _resource_cursor: int = 0
var _resource_submitted: bool = false
const RESOURCE_TOTAL: int = 10
const RESOURCE_OPTIMAL: Array[int] = [2, 3, 5]  ## Best allocation

# Ch6: Dish alignment
var _dish_angles: Array[float] = [0.0, 0.0, 0.0]
var _dish_targets: Array[float] = [45.0, 120.0, 270.0]
var _dish_current: int = 0
var _dish_aligned: Array[bool] = [false, false, false]
var _dish_time_left: float = 45.0
var _dish_tolerance: float = 5.0

# Ch7: Boss fight
var _boss_time_left: float = 60.0
var _boss_player_x: float = 0.5  ## 0-1 normalized
var _boss_papers: Array[Dictionary] = []  ## {x: float, y: float}
var _boss_paper_timer: float = 0.0
var _boss_hits: int = 0
var _boss_antenna_progress: float = 0.0
var _boss_installing: bool = false
var _boss_aimed: bool = false  ## Every other paper falls on the player
var _boss_lost: bool = false
const BOSS_INSTALL_TIME: float = 20.0  ## Seconds holding SPACE to finish the antenna
const BOSS_HIT_COST: float = 0.15      ## Progress lost per hit; more than what is installed between two aimed papers

## Story lines per chapter: STORY_1_INTRO_1..., STORY_1_OUTRO_1...
const INTRO_LINES: int = 3
const OUTRO_LINES: int = 2

## SP/KT rewards per chapter
const CHAPTER_SP: int = 150
const CHAPTER_KT: int = 20

func _ready() -> void:
	_chapter = CampaignData.current_chapter if CampaignData else 1
	_chapter = clampi(_chapter, 1, 7)

	_draw_node = _ChapterDraw.new()
	_draw_node.chapter = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	# Start with intro dialog
	_start_intro()

func _get_story(part: String, count: int) -> Array[String]:
	var lines: Array[String] = []
	for i in range(count):
		lines.append(LocaleManager.t("STORY_%d_%s_%d" % [_chapter, part, i + 1]))
	return lines

func _start_intro() -> void:
	_state = State.INTRO
	_dialog_lines = _get_story("INTRO", INTRO_LINES)
	_dialog_index = 0
	_typewriter_pos = 0
	_typewriter_timer = 0.0

func _start_gameplay() -> void:
	_state = State.GAMEPLAY
	_game_active = true
	_game_timer = 0.0
	_score = 0.0
	_init_chapter_gameplay()

func _init_chapter_gameplay() -> void:
	match _chapter:
		1:
			_morse_beats = []
			var beat: float = 2.5
			for gap in [0.0, 1.0, 0.6, 1.4, 0.6, 1.0, 0.6, 1.4, 0.6, 1.0]:
				beat += gap
				_morse_beats.append(beat)
			_morse_index = 0
			_max_score = 10.0
			_morse_result = ""
		2:
			_radio_targets = [22.0, 41.0, 63.0, 78.0, 92.0]
			_radio_found = 0
			_radio_freq = 50.0
			_radio_time_left = 30.0
			_radio_lock_timer = 0.0
			_max_score = 5.0
		3:
			_tower_grid = []
			_tower_budget = 5
			_tower_cursor = Vector2i(4, 2)
			_tower_connected = [false, false, false, false]
			_max_score = 4.0
		4:
			_quiz_index = 0
			_quiz_selected = 0
			_quiz_answered = false
			_quiz_correct_count = 0
			_max_score = 5.0
		5:
			_resource_tokens = [3, 3, 4]
			_resource_cursor = 0
			_resource_submitted = false
			_max_score = 100.0
		6:
			_dish_angles = [0.0, 0.0, 0.0]
			_dish_targets = [45.0, 120.0, 270.0]
			_dish_current = 0
			_dish_aligned = [false, false, false]
			_dish_time_left = 45.0
			_max_score = 3.0
		7:
			_boss_time_left = 60.0
			_boss_player_x = 0.5
			_boss_papers = []
			_boss_paper_timer = 0.0
			_boss_hits = 0
			_boss_antenna_progress = 0.0
			_boss_installing = false
			_boss_lost = false
			_max_score = 100.0

func _start_outro() -> void:
	_state = State.OUTRO
	_input_from = _time + NEW_SCREEN_PAUSE
	_game_active = false
	_dialog_lines = _get_story("OUTRO", OUTRO_LINES)
	_dialog_index = 0
	_typewriter_pos = 0
	_typewriter_timer = 0.0

func _show_results() -> void:
	_state = State.RESULTS
	_input_from = _time + NEW_SCREEN_PAUSE
	if _boss_lost:
		return
	# Mark chapter complete and award rewards (only on first completion)
	if Progression:
		if _chapter not in Progression.campaign_chapters_complete:
			Progression.campaign_chapters_complete.append(_chapter)
			Progression.signal_points += CHAPTER_SP
			Progression.knowledge_tokens += CHAPTER_KT
		Progression.save_game()

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

	match _state:
		State.INTRO, State.OUTRO:
			_update_typewriter(delta)
		State.GAMEPLAY:
			_update_gameplay(delta)

func _update_typewriter(delta: float) -> void:
	if _dialog_index >= _dialog_lines.size():
		return
	var current_line: String = _dialog_lines[_dialog_index]
	if _typewriter_pos < current_line.length():
		_typewriter_timer += delta
		if _typewriter_timer >= TYPEWRITER_SPEED:
			_typewriter_timer -= TYPEWRITER_SPEED
			_typewriter_pos += 1

func _update_gameplay(delta: float) -> void:
	if not _game_active:
		return
	_game_timer += delta

	match _chapter:
		1: _update_ch1_morse(delta)
		2: _update_ch2_radio(delta)
		3: pass  ## Turn-based, handled in input
		4: pass  ## Turn-based, handled in input
		5: pass  ## Turn-based, handled in input
		6: _update_ch6_dish(delta)
		7: _update_ch7_boss(delta)

## ═══════════ CHAPTER UPDATES ═══════════

func _update_ch1_morse(delta: float) -> void:
	_morse_flash_timer = maxf(_morse_flash_timer - delta, 0.0)
	if _morse_index < _morse_beats.size() and _game_timer > _morse_beats[_morse_index] + _morse_window:
		_morse_result += "X"  # It went by without a tap
		_morse_index += 1
	if _morse_index >= _morse_beats.size():
		_game_active = false
		_score = 0.0
		for c in _morse_result:
			if c == "O":
				_score += 1.0
		_start_outro()

## Held left or right, with the keys of either player (a gamepad presses them too)
func _get_turn() -> int:
	return int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))

func _update_ch2_radio(delta: float) -> void:
	_radio_time_left -= delta
	_radio_freq = clampf(_radio_freq + _get_turn() * 25.0 * delta, 0.0, 100.0)
	_radio_lock_timer = maxf(_radio_lock_timer - delta, 0.0)
	# Calculate signal strength to nearest target
	_radio_signal_strength = 0.0
	for tgt in _radio_targets:
		var dist: float = absf(_radio_freq - tgt)
		if dist < 5.0:
			_radio_signal_strength = maxf(_radio_signal_strength, 1.0 - dist / 5.0)
	if _radio_time_left <= 0.0:
		_game_active = false
		_score = float(_radio_found)
		_start_outro()

func _update_ch6_dish(delta: float) -> void:
	_dish_time_left -= delta
	if not _dish_aligned[_dish_current]:
		_dish_angles[_dish_current] = fposmod(_dish_angles[_dish_current] + _get_turn() * 80.0 * delta, 360.0)
	# Check alignment
	if not _dish_aligned[_dish_current]:
		var diff: float = absf(_dish_angles[_dish_current] - _dish_targets[_dish_current])
		if diff <= _dish_tolerance:
			_dish_aligned[_dish_current] = true
			_score += 1.0
			if AudioManager:
				AudioManager.play_sfx("menu_select")
			# Auto-advance to next unaligned dish
			for i in range(3):
				if not _dish_aligned[i]:
					_dish_current = i
					break
	# Check completion
	var all_aligned: bool = _dish_aligned[0] and _dish_aligned[1] and _dish_aligned[2]
	if all_aligned or _dish_time_left <= 0.0:
		_game_active = false
		_start_outro()

func _update_ch7_boss(delta: float) -> void:
	_boss_time_left -= delta
	_boss_paper_timer += delta

	# Spawn papers
	if _boss_paper_timer >= 0.6:
		_boss_paper_timer = 0.0
		_boss_aimed = not _boss_aimed
		_boss_papers.append({"x": _boss_player_x if _boss_aimed else randf(), "y": 0.0})

	# Move papers down
	var to_remove: Array[int] = []
	for i in range(_boss_papers.size()):
		_boss_papers[i]["y"] += 0.4 * get_process_delta_time()
		# Check collision with player
		if _boss_papers[i]["y"] > 0.85 and _boss_papers[i]["y"] < 0.95:
			if absf(_boss_papers[i]["x"] - _boss_player_x) < 0.08:
				_boss_hits += 1
				_boss_antenna_progress = maxf(_boss_antenna_progress - BOSS_HIT_COST, 0.0)
				if i not in to_remove:
					to_remove.append(i)
				if AudioManager:
					AudioManager.play_sfx("menu_move")
		if _boss_papers[i]["y"] > 1.0:
			if i not in to_remove:
				to_remove.append(i)

	to_remove.reverse()
	for i in to_remove:
		if i < _boss_papers.size():
			_boss_papers.remove_at(i)

	# Installing antenna (hold SPACE)
	_boss_installing = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	if _boss_installing:
		_boss_antenna_progress += delta / BOSS_INSTALL_TIME

	# Win/lose
	if _boss_antenna_progress >= 1.0:
		_game_active = false
		_score = maxf(0.0, 100.0 - _boss_hits * 10.0)
		_start_outro()
	elif _boss_time_left <= 0.0:
		_game_active = false
		_score = maxf(0.0, _boss_antenna_progress * 100.0 - _boss_hits * 10.0)
		_boss_lost = true  # The outro tells a victory: go straight to the results
		_show_results()

## ═══════════ INPUT ═══════════

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _time < _input_from:
		return

	match _state:
		State.INTRO:
			_handle_dialog_input(event.keycode)
		State.GAMEPLAY:
			_handle_gameplay_input(event)
		State.OUTRO:
			_handle_dialog_input_outro(event.keycode)
		State.RESULTS:
			if _boss_lost and event.keycode == KEY_ENTER:
				_start_gameplay()
			elif event.keycode == KEY_ENTER or event.keycode == KEY_ESCAPE:
				get_tree().change_scene_to_file("res://scenes/campaign/campaign_mode.tscn")

func _handle_dialog_input(keycode: int) -> void:
	if keycode == KEY_ENTER or keycode == KEY_SPACE:
		if _dialog_index < _dialog_lines.size():
			var current_line: String = _dialog_lines[_dialog_index]
			if _typewriter_pos < current_line.length():
				_typewriter_pos = current_line.length()
			else:
				_dialog_index += 1
				_typewriter_pos = 0
				_typewriter_timer = 0.0
				if _dialog_index >= _dialog_lines.size():
					_start_gameplay()
	elif keycode == KEY_ESCAPE:
		_start_gameplay()

func _handle_dialog_input_outro(keycode: int) -> void:
	if keycode == KEY_ENTER or keycode == KEY_SPACE:
		if _dialog_index < _dialog_lines.size():
			var current_line: String = _dialog_lines[_dialog_index]
			if _typewriter_pos < current_line.length():
				_typewriter_pos = current_line.length()
			else:
				_dialog_index += 1
				_typewriter_pos = 0
				_typewriter_timer = 0.0
				if _dialog_index >= _dialog_lines.size():
					_show_results()
	elif keycode == KEY_ESCAPE:
		_show_results()

func _handle_gameplay_input(event: InputEventKey) -> void:
	if not _game_active:
		return

	match _chapter:
		1: _input_ch1_morse(event)
		2: _input_ch2_radio(event)
		3: _input_ch3_tower(event)
		4: _input_ch4_quiz(event)
		5: _input_ch5_resource(event)
		6: _input_ch6_dish(event)
		7: _input_ch7_boss(event)

func _input_ch1_morse(event: InputEventKey) -> void:
	if event.keycode not in [KEY_SPACE, KEY_ENTER] or _morse_index >= _morse_beats.size():
		return
	var early: float = _morse_beats[_morse_index] - _game_timer
	if early > _morse_window * 2.0:
		return
	_morse_result += "O" if early < _morse_window else "X"
	_morse_flash_timer = 0.2
	_morse_index += 1
	AudioManager.play_sfx("align_beep" if early < _morse_window else "hit_light")

func _input_ch2_radio(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ENTER, KEY_SPACE:
			if _radio_lock_timer <= 0.0:
				# Check if near a target
				for i in range(_radio_targets.size()):
					if absf(_radio_freq - _radio_targets[i]) < 3.0:
						_radio_found += 1
						_radio_targets.remove_at(i)
						_radio_lock_timer = 0.5
						if AudioManager:
							AudioManager.play_sfx("menu_select")
						break

func _input_ch3_tower(event: InputEventKey) -> void:
	match event.keycode:
		KEY_LEFT, KEY_A:
			_tower_cursor.x = maxi(0, _tower_cursor.x - 1)
		KEY_RIGHT, KEY_D:
			_tower_cursor.x = mini(8, _tower_cursor.x + 1)
		KEY_UP, KEY_W:
			_tower_cursor.y = maxi(0, _tower_cursor.y - 1)
		KEY_DOWN, KEY_S:
			_tower_cursor.y = mini(5, _tower_cursor.y + 1)
		KEY_SPACE, KEY_ENTER:
			if _tower_budget > 0 and _tower_cursor not in _tower_grid:
				_tower_grid.append(_tower_cursor)
				_tower_budget -= 1
				_check_tower_connections()
				if AudioManager:
					AudioManager.play_sfx("menu_select")
		KEY_BACKSPACE, KEY_Q, KEY_K:
			# Remove last tower
			if _tower_grid.size() > 0:
				_tower_grid.pop_back()
				_tower_budget += 1
				_check_tower_connections()
		KEY_TAB, KEY_J, KEY_L:
			# Finish / submit
			_game_active = false
			_score = 0.0
			for c in _tower_connected:
				if c:
					_score += 1.0
			_start_outro()

func _check_tower_connections() -> void:
	## Check if cities are connected through tower chain
	## Simple: city is connected if a tower is within 2 grid units
	for i in range(_tower_cities.size()):
		_tower_connected[i] = false
		for t in _tower_grid:
			var dist: float = Vector2(t).distance_to(Vector2(_tower_cities[i]))
			if dist <= 2.5:
				_tower_connected[i] = true
				break

func _input_ch4_quiz(event: InputEventKey) -> void:
	if _quiz_answered:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_quiz_index += 1
			_quiz_selected = 0
			_quiz_answered = false
			if _quiz_index >= QUIZ_ANSWERS.size():
				_game_active = false
				_score = float(_quiz_correct_count)
				_start_outro()
		return

	match event.keycode:
		KEY_UP, KEY_W:
			_quiz_selected = (_quiz_selected - 1 + 4) % 4
		KEY_DOWN, KEY_S:
			_quiz_selected = (_quiz_selected + 1) % 4
		KEY_ENTER, KEY_SPACE:
			_quiz_answered = true
			var correct_idx: int = QUIZ_ANSWERS[_quiz_index]
			if _quiz_selected == correct_idx:
				_quiz_correct_count += 1
				_score += 100.0
			else:
				_score = maxf(0.0, _score - 20.0)
			if AudioManager:
				AudioManager.play_sfx("menu_select")

func _input_ch5_resource(event: InputEventKey) -> void:
	if _resource_submitted:
		return
	match event.keycode:
		KEY_UP, KEY_W:
			_resource_cursor = (_resource_cursor - 1 + 3) % 3
		KEY_DOWN, KEY_S:
			_resource_cursor = (_resource_cursor + 1) % 3
		KEY_RIGHT, KEY_D:
			var total: int = _resource_tokens[0] + _resource_tokens[1] + _resource_tokens[2]
			if total < RESOURCE_TOTAL:
				_resource_tokens[_resource_cursor] += 1
		KEY_LEFT, KEY_A:
			if _resource_tokens[_resource_cursor] > 0:
				_resource_tokens[_resource_cursor] -= 1
		KEY_ENTER, KEY_SPACE:
			_resource_submitted = true
			# Score based on how close to optimal
			var diff: float = 0.0
			for i in range(3):
				diff += absf(float(_resource_tokens[i] - RESOURCE_OPTIMAL[i]))
			_score = maxf(0.0, 100.0 - diff * 15.0)
			_game_active = false
			_start_outro()

func _input_ch6_dish(event: InputEventKey) -> void:
	if _dish_aligned[_dish_current]:
		# Switch to next unaligned
		for i in range(3):
			if not _dish_aligned[i]:
				_dish_current = i
				break
		return
	match event.keycode:
		KEY_TAB, KEY_J, KEY_L:
			# Cycle through dishes
			_dish_current = (_dish_current + 1) % 3

func _input_ch7_boss(event: InputEventKey) -> void:
	if _boss_installing:
		return
	match event.keycode:
		KEY_LEFT, KEY_A:
			_boss_player_x = maxf(0.05, _boss_player_x - 0.05)
		KEY_RIGHT, KEY_D:
			_boss_player_x = minf(0.95, _boss_player_x + 0.05)


## ═══════════ DRAW ═══════════

class _ChapterDraw extends Control:
	var chapter: Node

	func _draw() -> void:
		var s := get_viewport_rect().size
		UI.background(self, chapter._time)
		match chapter._state:
			State.INTRO, State.OUTRO:
				_draw_dialog(s)
			State.GAMEPLAY:
				UI.header(self, LocaleManager.t("CHAPTER_%d_NAME" % chapter._chapter))
				UI.panel(self, Rect2(60, 124, s.x - 150, 84), UI.CYAN)
				UI.title(self, Vector2(110, 180), LocaleManager.t("CHAPTER_%d_GOAL" % chapter._chapter), 40, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 250)
				call("_draw_ch%d" % chapter._chapter, s)
				UI.footer(self, [[LocaleManager.t("CHAPTER_%d_KEYS" % chapter._chapter), UI.TEXT]])
			State.RESULTS:
				if chapter._boss_lost:
					_draw_boss_lost(s)
				else:
					_draw_results(s)

	func _draw_dialog(s: Vector2) -> void:
		UI.header(self, "%s %d: %s" % [LocaleManager.t("CHAPTER"), chapter._chapter, LocaleManager.t("CHAPTER_%d_NAME" % chapter._chapter)])
		UI.portrait(self, "DON AURELIO", Vector2(330, 1000), 820)
		var box := Rect2(600, 330, 1230, 420)
		UI.panel(self, box, UI.SUN)
		UI.title(self, box.position + Vector2(70, 76), "DON AURELIO", 44, UI.SUN)
		if chapter._dialog_index < chapter._dialog_lines.size():
			var line: String = chapter._dialog_lines[chapter._dialog_index].substr(0, chapter._typewriter_pos)
			draw_multiline_string(ThemeDB.fallback_font, box.position + Vector2(64, 160), line, HORIZONTAL_ALIGNMENT_LEFT, 1110, 44, 4, UI.TEXT)
		for i in range(chapter._dialog_lines.size()):
			draw_circle(box.position + Vector2(76 + i * 44, 376), 12, UI.GOOD if i < chapter._dialog_index else (UI.SUN if i == chapter._dialog_index else Color("#5C4A80")))
		UI.footer(self, [[LocaleManager.t("STORY_KEYS"), UI.TEXT]])

	## Big figure with its label, in the lower part of the screen
	func _draw_figure(x: float, label: String, value: String, color: Color) -> void:
		UI.card(self, Rect2(x, 850, 420, 140), color)
		UI.text(self, Vector2(x + 26, 892), LocaleManager.t(label), 30, UI.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 370)
		UI.title(self, Vector2(x + 26, 966), value, 64, color, HORIZONTAL_ALIGNMENT_LEFT, 370)

	func _draw_ch1(s: Vector2) -> void:
		# The beats travel to the mark
		var mark := Vector2(480, 520)
		draw_rect(Rect2(0, mark.y - 90, s.x, 180), Color(UI.INK, 0.85))
		draw_rect(Rect2(0, mark.y - 4, s.x, 8), UI.SOFT)
		for i in range(chapter._morse_index, chapter._morse_beats.size()):
			var x: float = mark.x + (chapter._morse_beats[i] - chapter._game_timer) * 420.0
			if x < s.x + 60:
				draw_circle(Vector2(x, mark.y), 44, UI.INK)
				draw_circle(Vector2(x, mark.y), 36, UI.SUN)
		draw_arc(mark, 62, 0, TAU, 48, UI.CYAN, 12.0, true)
		if chapter._morse_flash_timer > 0.0:
			var is_hit: bool = chapter._morse_result.ends_with("O")
			draw_circle(mark, 58, Color(UI.GOOD if is_hit else UI.BAD, 0.8))
		for i in range(chapter._morse_beats.size()):
			var spot := Vector2(s.x / 2.0 - 450 + i * 100, 760)
			draw_circle(spot, 34, UI.INK)
			if i < chapter._morse_result.length():
				draw_circle(spot, 27, UI.GOOD if chapter._morse_result[i] == "O" else UI.BAD)
				UI.ink_title(self, spot + Vector2(-26, 14), "✓" if chapter._morse_result[i] == "O" else "✕", 38, HORIZONTAL_ALIGNMENT_CENTER, 50)

	func _draw_ch2(s: Vector2) -> void:
		var dial := Rect2(120, 420, s.x - 240, 110)
		draw_rect(dial, UI.INK)
		draw_rect(dial, UI.CYAN, false, 5.0)
		for i in range(51):
			draw_rect(Rect2(dial.position.x + dial.size.x * i / 50.0 - 2, dial.position.y, 4, 60 if i % 5 == 0 else 34), UI.SOFT)
		var x: float = dial.position.x + chapter._radio_freq / 100.0 * dial.size.x
		draw_rect(Rect2(x - 8, dial.position.y - 40, 16, dial.size.y + 80), UI.INK)
		draw_rect(Rect2(x - 5, dial.position.y - 36, 10, dial.size.y + 72), UI.SUN)
		UI.title(self, Vector2(x - 200, 350), "%d MHz" % chapter._radio_freq, 56, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 400)
		var strength: float = chapter._radio_signal_strength
		UI.title(self, Vector2(460, 660), LocaleManager.t("FIGHT_SIGNAL").to_upper(), 40, UI.TEXT)
		UI.bar(self, Rect2(460, 690, 1000, 70), strength, UI.GOOD if strength > 0.4 else UI.SUN)
		_draw_figure(480, "CHAPTER_STATIONS", "%d / 5" % chapter._radio_found, UI.GOOD)
		_draw_figure(1020, "CHAPTER_TIME", str(ceili(maxf(chapter._radio_time_left, 0.0))), UI.SUN if chapter._radio_time_left > 10.0 else UI.BAD)

	func _draw_ch3(s: Vector2) -> void:
		var cell := Vector2(150, 96)
		var origin := Vector2((s.x - cell.x * 9.0) / 2.0, 244)
		for x in range(9):
			for y in range(6):
				draw_rect(Rect2(origin + Vector2(x, y) * cell, cell).grow(-3), Color(UI.INK, 0.8))
		for tower in chapter._tower_grid:
			# Reach of the tower, and its links to the cities it covers
			var center: Vector2 = origin + (Vector2(tower) + Vector2(0.5, 0.5)) * cell
			for city in chapter._tower_cities:
				if Vector2(tower).distance_to(Vector2(city)) <= 2.5:
					draw_dashed_line(center, origin + (Vector2(city) + Vector2(0.5, 0.5)) * cell, UI.CYAN, 6.0, 14.0)
		for i in range(chapter._tower_cities.size()):
			var center: Vector2 = origin + (Vector2(chapter._tower_cities[i]) + Vector2(0.5, 0.5)) * cell
			draw_circle(center, 42, UI.INK)
			draw_circle(center, 36, UI.GOOD if chapter._tower_connected[i] else UI.SUN)
			UI.ink_title(self, center + Vector2(-34, 16), "ABCD"[i], 44, HORIZONTAL_ALIGNMENT_CENTER, 64)
		for tower in chapter._tower_grid:
			var base: Vector2 = origin + (Vector2(tower) + Vector2(0.5, 0.85)) * cell
			draw_colored_polygon(PackedVector2Array([base + Vector2(-20, 0), base + Vector2(20, 0), base + Vector2(0, -66)]), UI.CYAN)
			draw_circle(base + Vector2(0, -68), 10, UI.BAD)
		draw_rect(Rect2(origin + Vector2(chapter._tower_cursor) * cell, cell), UI.SUN, false, 8.0)
		_draw_figure(480, "CHAPTER_TOWERS", str(chapter._tower_budget), UI.CYAN)
		_draw_figure(1020, "CHAPTER_CITIES", "%d / 4" % chapter._tower_connected.count(true), UI.GOOD)

	func _draw_ch4(s: Vector2) -> void:
		if chapter._quiz_index >= chapter.QUIZ_ANSWERS.size():
			return
		var key: String = "QUIZ_%d" % (chapter._quiz_index + 1)
		UI.card(self, Rect2(160, 240, s.x - 320, 130), UI.SUN)
		UI.title(self, Vector2(200, 322), "%d/5  %s" % [chapter._quiz_index + 1, LocaleManager.t(key)], 48, UI.SUN, HORIZONTAL_ALIGNMENT_LEFT, s.x - 400)
		for i in range(4):
			var option := Rect2(160, 400 + i * 108, s.x - 320, 92)
			var is_selected: bool = i == chapter._quiz_selected
			var fill: Color = UI.SUN if is_selected else UI.INK
			if chapter._quiz_answered and i == chapter.QUIZ_ANSWERS[chapter._quiz_index]:
				fill = UI.GOOD
			elif chapter._quiz_answered and is_selected:
				fill = UI.BAD
			draw_rect(option, fill)
			var string: String = "%s)  %s" % ["ABCD"[i], LocaleManager.t(key + "_" + "ABCD"[i])]
			if fill == UI.INK:
				UI.text(self, option.position + Vector2(40, 60), string, 40, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, option.size.x - 80)
			else:
				UI.ink_title(self, option.position + Vector2(40, 62), string, 44, HORIZONTAL_ALIGNMENT_LEFT, option.size.x - 80)
		UI.title(self, Vector2(160, 900), LocaleManager.t("CHAPTER_RIGHT") % chapter._quiz_correct_count, 44, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)
		if chapter._quiz_answered:
			UI.title(self, Vector2(160, 970), LocaleManager.t("STORY_NEXT"), 40, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)

	func _draw_ch5(s: Vector2) -> void:
		var colors: Array[Color] = [Color("#6FA3FF"), UI.BAD, UI.GOOD]
		var total: int = 0
		for i in range(3):
			total += chapter._resource_tokens[i]
			var row := Rect2(160, 250 + i * 190, s.x - 320, 164)
			UI.card(self, row, UI.SUN if i == chapter._resource_cursor else Color(colors[i], 0.6))
			UI.title(self, row.position + Vector2(40, 98), LocaleManager.t(["CHAPTER_DSL", "CHAPTER_CABLE", "CHAPTER_WIRELESS"][i]), 52, colors[i], HORIZONTAL_ALIGNMENT_LEFT, 420)
			for j in range(chapter.RESOURCE_TOTAL):
				draw_rect(Rect2(row.position + Vector2(490 + j * 88, 44), Vector2(76, 76)), colors[i] if j < chapter._resource_tokens[i] else Color("#2B1650"))
			UI.title(self, row.position + Vector2(1390, 108), str(chapter._resource_tokens[i]), 72, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 160)
		_draw_figure(480, "CHAPTER_TOKENS", str(chapter.RESOURCE_TOTAL - total), UI.SUN)
		UI.card(self, Rect2(940, 850, 500, 140), UI.CYAN)
		draw_multiline_string(ThemeDB.fallback_font, Vector2(966, 900), LocaleManager.t("CHAPTER_5_HINT"), HORIZONTAL_ALIGNMENT_LEFT, 450, 32, 2, UI.TEXT)

	func _draw_ch6(s: Vector2) -> void:
		for i in range(3):
			var center := Vector2(s.x / 2.0 + (i - 1) * 540.0, 490)
			var is_aligned: bool = chapter._dish_aligned[i]
			var color: Color = UI.GOOD if is_aligned else (UI.SUN if i == chapter._dish_current else UI.SOFT)
			draw_circle(center, 190, UI.INK)
			draw_arc(center, 190, 0, TAU, 96, color, 9.0, true)
			var target: float = deg_to_rad(chapter._dish_targets[i])
			draw_arc(center, 164, target - 0.14, target + 0.14, 12, UI.CYAN, 40.0)
			var direction := Vector2.from_angle(deg_to_rad(chapter._dish_angles[i]))
			draw_line(center, center + direction * 150.0, color, 14.0, true)
			draw_circle(center + direction * 150.0, 20, color)
			UI.title(self, center + Vector2(-220, 252), "%s %d: %d°" % [LocaleManager.t("SLOT_ANTENNA"), i + 1, chapter._dish_angles[i]], 38, color, HORIZONTAL_ALIGNMENT_CENTER, 440)
			if is_aligned:
				UI.title(self, center + Vector2(-220, 310), LocaleManager.t("MG_LOCKED"), 44, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, 440)
		_draw_figure(750, "CHAPTER_TIME", str(ceili(maxf(chapter._dish_time_left, 0.0))), UI.SUN if chapter._dish_time_left > 15.0 else UI.BAD)

	func _draw_ch7(s: Vector2) -> void:
		var floor_y: float = s.y * 0.9
		UI.panel(self, Rect2(s.x / 2.0 - 330, 226, 630, 90), UI.BAD, Color("#5A0A28"))
		UI.title(self, Vector2(s.x / 2.0 - 300, 288), LocaleManager.t("BOSS_NAME"), 54, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, 580)
		draw_rect(Rect2(0, floor_y + 10, s.x, s.y - floor_y), Color(UI.INK, 0.8))

		# His paperwork falls from under the sign to the floor
		for paper in chapter._boss_papers:
			var center := Vector2(paper["x"] * s.x, lerpf(320.0, floor_y, clampf(paper["y"] / 0.9, 0.0, 1.0)))
			draw_rect(Rect2(center - Vector2(34, 42), Vector2(68, 84)), UI.INK)
			draw_rect(Rect2(center - Vector2(29, 37), Vector2(58, 74)), UI.TEXT)
			for i in range(3):
				draw_rect(Rect2(center + Vector2(-20, -24 + i * 14), Vector2(40, 5)), Color("#8E7FB5"))
			UI.ink_title(self, center + Vector2(-26, 32), "§", 30, HORIZONTAL_ALIGNMENT_CENTER, 50)

		var player := Vector2(chapter._boss_player_x * s.x, floor_y + 14)
		UI.portrait(self, "DON AURELIO", player, 210)
		if chapter._boss_installing:
			UI.title(self, player + Vector2(-250, -220), LocaleManager.t("BOSS_INSTALLING"), 36, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, 500)

		UI.card(self, Rect2(40, 226, 520, 170), UI.GOOD)
		UI.title(self, Vector2(66, 278), "%s %d%%" % [LocaleManager.t("SLOT_ANTENNA"), chapter._boss_antenna_progress * 100.0], 40, UI.GOOD)
		UI.bar(self, Rect2(62, 300, 460, 40), chapter._boss_antenna_progress, UI.GOOD)
		UI.text(self, Vector2(66, 380), LocaleManager.t("BOSS_HITS") % chapter._boss_hits, 28, UI.TEXT)
		UI.card(self, Rect2(s.x - 360, 226, 320, 170), UI.SUN)
		UI.text(self, Vector2(s.x - 334, 272), LocaleManager.t("CHAPTER_TIME"), 30, UI.SOFT)
		UI.title(self, Vector2(s.x - 334, 366), str(ceili(maxf(chapter._boss_time_left, 0.0))), 84, UI.SUN if chapter._boss_time_left > 20.0 else UI.BAD)

	func _draw_results(s: Vector2) -> void:
		UI.portrait(self, "DON AURELIO", Vector2(420, 1000), 820)
		UI.title(self, Vector2(740, 330), LocaleManager.t("CHAPTER_DONE"), 100, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 1100)
		UI.panel(self, Rect2(850, 400, 880, 330), UI.CYAN)
		UI.title(self, Vector2(900, 500), "%s: %d / %d" % [LocaleManager.t("CHAPTER_SCORE"), chapter._score, chapter._max_score], 60, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 790)
		UI.title(self, Vector2(900, 610), "+%d SP     +%d KT" % [chapter.CHAPTER_SP, chapter.CHAPTER_KT], 64, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, 790)
		UI.text(self, Vector2(900, 690), LocaleManager.t("CHAPTER_ONCE"), 28, UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER, 790)
		UI.button(self, Rect2(890, 780, 780, 100), LocaleManager.t("CHAPTER_CONTINUE"), true, chapter._time, 48)

	func _draw_boss_lost(s: Vector2) -> void:
		UI.background(self, chapter._time, Color("#2A0A5E"), Color("#7A0F3C"))
		UI.title(self, Vector2(160, 420), LocaleManager.t("BOSS_LOST"), 150, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)
		UI.title(self, Vector2(160, 540), LocaleManager.t("BOSS_LOST_NOTE") % roundi(chapter._boss_antenna_progress * 100.0), 48, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 320)
		UI.button(self, Rect2(s.x / 2.0 - 480, 640, 930, 100), LocaleManager.t("BOSS_RETRY"), true, chapter._time, 48)
		UI.footer(self, [[LocaleManager.t("BOSS_EXIT"), UI.TEXT]])
