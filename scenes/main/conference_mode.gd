extends Control
## CONFERENCE DEMO — Runs by itself on a booth screen after one key press.
## Semifinal 1 → Semifinal 2 → Final → Champion.
## The fights are simulated with random scores: nobody plays them.

const UI = preload("res://scenes/ui/ui_kit.gd")

const CHARACTERS := GameManager.CHARACTER_DATA
const COLORS: Array[Color] = [Color("#6FA3FF"), Color("#C79BFF"), Color("#FFAA4D"), Color("#4DE8AE")]

## Started by an idle menu: runs once and any key returns
static var is_attract: bool = false
const ATTRACT_CHAMPION_TIME: float = 8.0

enum Phase { WAITING, COUNTDOWN, SEMI1, MINI1, SEMI2, MINI2, FINAL, MINI_FINAL, CHAMPION }

var _phase: Phase = Phase.WAITING
var _countdown: float = 3.0
var _time: float = 0.0
var _round_timer: float = 0.0
var _champion_timer: float = 0.0

## Bracket: [semi1_p1, semi1_p2, semi2_p1, semi2_p2]
var _bracket: Array[int] = [0, 1, 2, 3]
var _semi1_winner: int = -1
var _semi2_winner: int = -1
var _final_winner: int = -1

## Simulated fight scores (since we can't run actual fights inline)
var _fight_scores: Array[float] = [0.0, 0.0]
var _fight_timer: float = 0.0
const FIGHT_DURATION: float = 10.0

var _draw_node: Control

func _ready() -> void:
	_draw_node = _ConferenceDraw.new()
	_draw_node.conf = self
	_draw_node.set_anchors_preset(PRESET_FULL_RECT)
	_draw_node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	if AudioManager:
		AudioManager.play_music_monterrey()
	if is_attract:
		_phase = Phase.COUNTDOWN

func _exit_tree() -> void:
	is_attract = false

func _input(event: InputEvent) -> void:
	if is_attract and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_go_to_menu()

func _go_to_menu() -> void:
	if AudioManager:
		AudioManager.stop_music()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _process(delta: float) -> void:
	_time += delta
	_draw_node.queue_redraw()

	match _phase:
		Phase.COUNTDOWN:
			_countdown -= delta
			if _countdown <= 0.0:
				_start_fight(Phase.SEMI1, _bracket[0], _bracket[1])
		Phase.SEMI1, Phase.SEMI2, Phase.FINAL:
			_update_fight(delta)
		Phase.MINI1, Phase.MINI2, Phase.MINI_FINAL:
			_round_timer -= delta
			if _round_timer <= 0.0:
				_advance_from_mini()
		Phase.CHAMPION:
			_champion_timer += delta
			if is_attract and _champion_timer > ATTRACT_CHAMPION_TIME:
				_go_to_menu()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return

	match _phase:
		Phase.WAITING:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				_phase = Phase.COUNTDOWN
				_countdown = 3.0
				if AudioManager:
					AudioManager.play_sfx("fight_start")
			elif event.keycode == KEY_ESCAPE:
				_go_to_menu()
		Phase.CHAMPION:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				# Back to the start screen
				_phase = Phase.WAITING
				_semi1_winner = -1
				_semi2_winner = -1
				_final_winner = -1
				_champion_timer = 0.0
			elif event.keycode == KEY_ESCAPE:
				_go_to_menu()

func _start_fight(phase: Phase, p1_idx: int, p2_idx: int) -> void:
	_phase = phase
	_fight_scores = [0.0, 0.0]
	_fight_timer = 0.0
	if AudioManager:
		AudioManager.play_sfx("countdown")

func _update_fight(delta: float) -> void:
	_fight_timer += delta

	# Simulate fight — random scoring with momentum
	_fight_scores[0] += randf_range(0.5, 2.0) * delta * 10.0
	_fight_scores[1] += randf_range(0.5, 2.0) * delta * 10.0

	# Random big hits
	if randi() % 120 == 0:
		var target: int = randi() % 2
		_fight_scores[target] += randf_range(5, 15)
		if AudioManager:
			AudioManager.play_sfx("hit_light")

	if _fight_timer >= FIGHT_DURATION:
		_end_fight()

func _end_fight() -> void:
	var winner_local: int = 0 if _fight_scores[0] >= _fight_scores[1] else 1

	if AudioManager:
		AudioManager.play_sfx("round_end")

	match _phase:
		Phase.SEMI1:
			_semi1_winner = _bracket[0] if winner_local == 0 else _bracket[1]
			_phase = Phase.MINI1
			_round_timer = 3.0
		Phase.SEMI2:
			_semi2_winner = _bracket[2] if winner_local == 0 else _bracket[3]
			_phase = Phase.MINI2
			_round_timer = 3.0
		Phase.FINAL:
			_final_winner = _semi1_winner if winner_local == 0 else _semi2_winner
			_phase = Phase.CHAMPION
			_champion_timer = 0.0
			if AudioManager:
				AudioManager.play_sfx("victory")

func _advance_from_mini() -> void:
	match _phase:
		Phase.MINI1:
			_start_fight(Phase.SEMI2, _bracket[2], _bracket[3])
		Phase.MINI2:
			_start_fight(Phase.FINAL, _semi1_winner, _semi2_winner)
		Phase.MINI_FINAL:
			pass

func _get_fight_players() -> Array[int]:
	match _phase:
		Phase.SEMI1: return [_bracket[0], _bracket[1]]
		Phase.SEMI2: return [_bracket[2], _bracket[3]]
		Phase.FINAL: return [_semi1_winner, _semi2_winner]
	return [0, 1]


class _ConferenceDraw extends Control:
	var conf: Node

	func _draw() -> void:
		UI.background(self, conf._time)
		UI.header(self, LocaleManager.t("MENU_CONFERENCE"))

		match conf._phase:
			Phase.WAITING:
				_draw_waiting()
			Phase.COUNTDOWN:
				_centered(560, str(maxi(ceili(conf._countdown), 1)), 260, UI.SUN)
			Phase.SEMI1, Phase.SEMI2, Phase.FINAL:
				_draw_fight()
			Phase.MINI1, Phase.MINI2, Phase.MINI_FINAL:
				_draw_break()
			Phase.CHAMPION:
				_draw_champion()

		_draw_bracket()
		if conf.is_attract:
			UI.panel(self, Rect2(get_viewport_rect().size.x - 830, 14, 780, 62), UI.INK, UI.SUN)
			UI.ink_title(self, Vector2(get_viewport_rect().size.x - 800, 58), LocaleManager.t("ATTRACT_PLAY"), 38, HORIZONTAL_ALIGNMENT_CENTER, 720)
		var help: String = {Phase.WAITING: "CONF_START_HELP", Phase.CHAMPION: "CONF_AGAIN"}.get(conf._phase, "CONF_NOTE")
		UI.footer(self, [[LocaleManager.t(help), UI.TEXT]])

	## Title centered on the screen, with its baseline at `y`
	func _centered(y: float, string: String, size: int, color: Color) -> void:
		UI.title(self, Vector2(160, y), string, size, color, HORIZONTAL_ALIGNMENT_CENTER, get_viewport_rect().size.x - 320)

	func _name(index: int) -> String:
		return CHARACTERS[index]["name"]

	func _draw_waiting() -> void:
		var s := get_viewport_rect().size
		for i in range(4):
			UI.pose(self, _name(i), "attack" if i % 2 == 0 else "win", Vector2(s.x * (0.13 + i * 0.245), 400 + sin(conf._time * 1.6 + i) * 10.0), 480, i > 1)
		UI.panel(self, Rect2(s.x / 2.0 - 620, 545, 1240, 170), UI.CYAN)
		_centered(622, LocaleManager.t("CONF_PRESS_START"), 52 + int(sin(conf._time * 4.0) * 2.0), UI.SUN)
		_centered(686, LocaleManager.t("CONF_NOTE"), 32, UI.TEXT)

	func _draw_fight() -> void:
		var s := get_viewport_rect().size
		var players: Array[int] = conf._get_fight_players()
		var t: float = conf._time
		_centered(170, _round_name(conf._phase), 48, UI.TEXT)

		for side in range(2):
			var player: int = players[side]
			var direction: float = 1.0 if side == 0 else -1.0
			# Each fighter lunges at the other now and then
			var lunge: float = maxf(sin(t * 4.2 + side * 2.4), 0.0) * 90.0 if conf._fight_timer > 0.5 else 0.0
			var x: float = s.x / 2.0 - direction * (380.0 - lunge)
			UI.pose(self, _name(player), "attack", Vector2(x, 450), 430, side == 1)
			var px: float = 110.0 if side == 0 else s.x - 750.0
			UI.panel(self, Rect2(px, 700, 620, 120), COLORS[player])
			UI.title(self, Vector2(px + 40, 748), _name(player), 38, COLORS[player])
			UI.text(self, Vector2(px + 330, 746), LocaleManager.t("CONF_SCORE") % conf._fight_scores[side], 28, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 260)
			UI.bar(self, Rect2(px + 26, 768, 560, 28), conf._fight_scores[side] / 200.0, COLORS[player])

		_centered(450, "VS", 110, UI.SUN)
		_centered(780, str(ceili(maxf(FIGHT_DURATION - conf._fight_timer, 0.0))), 72, UI.TEXT)

	func _round_name(phase: Phase) -> String:
		if phase == Phase.FINAL:
			return LocaleManager.t("CONF_GRAND_FINAL")
		return "%s %d" % [LocaleManager.t("CONF_SEMIFINAL"), 1 if phase == Phase.SEMI1 else 2]

	func _draw_break() -> void:
		var after_first: bool = conf._phase == Phase.MINI1
		var winner: int = conf._semi1_winner if after_first else conf._semi2_winner
		UI.pose(self, _name(winner), "win", Vector2(get_viewport_rect().size.x / 2.0, 480), 480)
		_centered(210, LocaleManager.t("CONF_WINS") % _name(winner), 80, UI.SUN)
		var next: Array = [conf._bracket[2], conf._bracket[3]] if after_first else [conf._semi1_winner, conf._semi2_winner]
		_centered(790, LocaleManager.t("CONF_NEXT") % [_round_name(Phase.SEMI2 if after_first else Phase.FINAL),
			_name(next[0]), _name(next[1])], 38, UI.TEXT)

	func _draw_champion() -> void:
		var champion: int = conf._final_winner
		UI.pose(self, _name(champion), "win", Vector2(get_viewport_rect().size.x / 2.0, 460), 500)
		_centered(180, LocaleManager.t("CONF_CHAMPION"), 60, UI.TEXT)
		_centered(800, _name(champion), 90, COLORS[champion])

	func _draw_bracket() -> void:
		var s := get_viewport_rect().size
		UI.panel(self, Rect2(110, 850, s.x - 240, 140), UI.PINK)
		UI.title(self, Vector2(150, 892), LocaleManager.t("CONF_BRACKET"), 28, UI.SUN)
		var b: Array[int] = conf._bracket
		_draw_match(Vector2(150, 930), b[0], b[1], conf._semi1_winner)
		_draw_match(Vector2(150, 970), b[2], b[3], conf._semi2_winner)
		if conf._semi1_winner >= 0 and conf._semi2_winner >= 0:
			UI.text(self, Vector2(1040, 892), LocaleManager.t("CONF_GRAND_FINAL"), 26, UI.SUN)
			_draw_match(Vector2(1040, 940), conf._semi1_winner, conf._semi2_winner, conf._final_winner)

	func _draw_match(pos: Vector2, a: int, b: int, winner: int) -> void:
		for i in range(2):
			var player: int = [a, b][i]
			var color: Color = COLORS[player] if winner in [-1, player] else Color("#9A8FB8")
			UI.text(self, pos + Vector2(i * 330, 0), ("%s ★" if winner == player else "%s") % _name(player), 26, color)
		UI.text(self, pos + Vector2(260, 0), "vs", 24, UI.SOFT)
