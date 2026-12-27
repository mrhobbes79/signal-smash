extends Control
## Split-screen presentation of both fighters before the fight. Any key skips it.
## FightLoading shows it again, with a bar, while the fight gets ready.

const UI = preload("res://scenes/ui/ui_kit.gd")

const DURATION: float = 2.8
const SETTLED: float = 0.6  ## Both halves and the VS are in place
const NOTE_AFTER: float = 1.5  ## Seconds of loading before it says why it takes long

var _time: float = 0.0
var _is_leaving: bool = false
var progress: float = -1.0  ## Of the loading, from 0 to 1. Negative: only the presentation

func _ready() -> void:
	if progress >= 0.0:
		_time = SETTLED
		return
	AudioManager.play_sfx("fight_start")

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= DURATION and progress < 0.0:
		_go_to_fight()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _time > 0.3 and progress < 0.0:
		_go_to_fight()

func _go_to_fight() -> void:
	if not _is_leaving:
		_is_leaving = true
		get_tree().change_scene_to_file("res://scenes/fighters/fight_test.tscn")

func _draw() -> void:
	var s := get_viewport_rect().size
	# Each half slides in from its side
	var slide: float = 1.0 - ease(clampf(_time / 0.35, 0.0, 1.0), 0.3)
	_draw_half(0, GameMgr.get_p1(), -slide * s.x, s)
	_draw_half(1, GameMgr.get_p2(), slide * s.x, s)

	if slide == 0.0:
		draw_line(Vector2(s.x / 2.0 + 150, -20), Vector2(s.x / 2.0 - 150, s.y + 20), UI.INK, 34.0, true)
		draw_line(Vector2(s.x / 2.0 + 150, -20), Vector2(s.x / 2.0 - 150, s.y + 20), UI.TEXT, 14.0, true)
		var size: int = int(260.0 * (1.0 + maxf(0.55 - _time, 0.0) * 3.0))
		UI.title(self, Vector2(s.x / 2.0 - 500, s.y / 2.0 + size * 0.34), "VS", size, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, 980)

	draw_rect(Rect2(0, s.y - 92, s.x, 92), UI.INK)
	draw_rect(Rect2(0, s.y - 92, s.x, 6), UI.SUN)
	if progress >= 0.0:
		_draw_progress(s)
		return
	var place: String = UI.arena_name(GameMgr.get_arena())
	if GameMgr.selected_weather > 0:
		place += "   |   " + LocaleManager.t("WEATHER_%d" % GameMgr.selected_weather)
	UI.title(self, Vector2(100, s.y - 28), place, 48, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 200)

func _draw_progress(s: Vector2) -> void:
	UI.title(self, Vector2(60, s.y - 28), "%s  %d%%" % [LocaleManager.t("LOADING"), minf(progress, 1.0) * 100.0], 48, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 480)
	UI.bar(self, Rect2(570, s.y - 62, s.x - 640, 36), progress, UI.SUN)
	if _time > SETTLED + NOTE_AFTER:
		UI.panel(self, Rect2(s.x / 2.0 - 500, 14, 980, 62), UI.CYAN)
		UI.text(self, Vector2(s.x / 2.0 - 470, 56), LocaleManager.t("LOADING_FIRST"), 32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 920)

func _draw_half(side: int, character: Dictionary, offset: float, s: Vector2) -> void:
	var is_left: bool = side == 0
	var center: float = s.x / 2.0 + offset
	var outer: float = offset if is_left else s.x + offset
	var color: Color = UI.player_color(side + 1)
	var dark: Color = Color(character["color"]).darkened(0.55)
	draw_polygon(PackedVector2Array([Vector2(outer, 0), Vector2(center + 150, 0), Vector2(center - 150, s.y), Vector2(outer, s.y)]),
		PackedColorArray([dark, character["color"], character["color"], dark]))
	# Speed lines towards the center
	for i in range(14):
		var y: float = fposmod(i * 83.0 + 40.0, s.y - 100)
		var x: float = fposmod(i * 211.0 + _time * 900.0, 900.0)
		var start: float = outer + (x if is_left else -x)
		if absf(start - s.x / 2.0) > 330.0:
			draw_line(Vector2(start, y), Vector2(start + (150.0 if is_left else -150.0), y), Color(1, 1, 1, 0.16), 6.0)
	UI.pose(self, character["name"], "attack", Vector2(s.x * (0.25 if is_left else 0.75) + offset + sin(_time * 3.0) * 6.0, 430), 700, not is_left)
	var x: float = (50.0 if is_left else s.x / 2.0 + 60.0) + offset
	var align := HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT
	UI.title(self, Vector2(x, 850), "P%d" % (side + 1), 70, color, align, 800)
	UI.title(self, Vector2(x, 940), character["name"], 96, UI.TEXT, align, 780)
