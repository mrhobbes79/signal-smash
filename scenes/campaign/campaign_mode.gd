extends Control
## SIGNAL SMASH — Campaign Mode: Don Aurelio's Story
## 7-chapter solo campaign through the history of wireless technology.
## NOC Dashboard aesthetic with vertical timeline chapter select.

const UI = preload("res://scenes/ui/ui_kit.gd")

var _selected_index: int = 0
var _time: float = 0.0
var _draw_node: Control

## The texts are in the translations: CHAPTER_1_NAME, CHAPTER_1_DESC...
const ERAS: Array[String] = ["1900", "1920", "1960", "1990", "2000", "2010", "2020"]

func _ready() -> void:
	_draw_node = _CampaignDraw.new()
	_draw_node.hub = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_W:
				_selected_index = (_selected_index - 1 + ERAS.size()) % ERAS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_DOWN, KEY_S:
				_selected_index = (_selected_index + 1) % ERAS.size()
				if AudioManager:
					AudioManager.play_sfx("menu_move")
			KEY_ENTER, KEY_SPACE:
				if AudioManager:
					AudioManager.play_sfx("menu_select")
				_start_chapter()
			KEY_ESCAPE:
				if AudioManager:
					AudioManager.play_sfx("menu_move")
				get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _start_chapter() -> void:
	var chapter_num: int = _selected_index + 1
	# Store which chapter to play
	CampaignData.current_chapter = chapter_num
	if AudioManager:
		AudioManager.stop_music()
	get_tree().change_scene_to_file("res://scenes/campaign/campaign_chapter.tscn")

func is_chapter_complete(chapter_num: int) -> bool:
	if Progression:
		return chapter_num in Progression.campaign_chapters_complete
	return false


class _CampaignDraw extends Control:
	var hub: Node

	func _draw() -> void:
		UI.background(self, hub._time)
		UI.header(self, LocaleManager.t("CAMPAIGN_TITLE"))
		UI.portrait(self, "DON AURELIO", Vector2(1610, 970 + sin(hub._time * 1.6) * 6.0), 800)

		var y: float = 122.0
		for i in range(ERAS.size()):
			var is_selected: bool = i == hub._selected_index
			var is_complete: bool = hub.is_chapter_complete(i + 1)
			var row := Rect2(50, y, 1240, 170 if is_selected else 96)
			UI.panel(self, row, UI.INK if is_selected else UI.PINK, UI.SUN if is_selected else Color(UI.INK, 0.9), 5.0 if is_selected else 2.0)
			var chapter_name: String = "%d. %s" % [i + 1, LocaleManager.t("CHAPTER_%d_NAME" % (i + 1))]
			if is_selected:
				UI.ink_title(self, row.position + Vector2(56, 64), chapter_name, 48, HORIZONTAL_ALIGNMENT_LEFT, 850)
				UI.ink_title(self, row.position + Vector2(900, 62), ERAS[i] + ("  ✓" if is_complete else ""), 44, HORIZONTAL_ALIGNMENT_RIGHT, 300)
				draw_multiline_string(ThemeDB.fallback_font, row.position + Vector2(46, 106), LocaleManager.t("CHAPTER_%d_DESC" % (i + 1)), HORIZONTAL_ALIGNMENT_LEFT, 1140, 30, 2, UI.INK)
			else:
				UI.title(self, row.position + Vector2(56, 60), chapter_name, 38, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 850)
				UI.title(self, row.position + Vector2(900, 60), ERAS[i] + ("  ✓" if is_complete else ""), 36, UI.GOOD if is_complete else UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 300)
			y += row.size.y + 14

		var completed: int = range(1, ERAS.size() + 1).filter(hub.is_chapter_complete).size()
		UI.panel(self, Rect2(1330, 122, 520, 76), UI.GOOD)
		UI.title(self, Vector2(1360, 174), LocaleManager.t("CAMPAIGN_PROGRESS") % [completed, ERAS.size()], 34, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER, 470)
		UI.footer(self, [[LocaleManager.t("CAMPAIGN_KEYS"), UI.TEXT]])
