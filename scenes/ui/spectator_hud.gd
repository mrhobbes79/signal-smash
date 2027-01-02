extends CanvasLayer
## Fight HUD. Always shows name, signal, damage, combo meter and rounds of both players.
## TAB adds the NOC panel: latency graph, packet loss, throughput and commentary.

const UI = preload("res://scenes/ui/ui_kit.gd")

## Set by the fight scene
var fighter1: CharacterBody3D
var fighter2: CharacterBody3D
var round_number: int = 1
var max_rounds: int = 3
var round_wins: Array[int] = [0, 0]
var noc_visible: bool = false

var _uptime: float = 0.0
var _draw_node: Control
var _names: Array[String] = []
var _shown_signal: Array[float] = [100.0, 100.0]  # Follows the signal with a delay: the pale part of the bar

## Commentary line of the NOC panel
var _commentary_text: String = ""
var _commentary_timer: float = 0.0
var _commentary_queue: Array[String] = []
var _last_signal: Array[float] = [100.0, 100.0]
var _name_lift: float = 0.0  # Name of P2 over the name of P1 when they are side by side
var _off_screen_time: Array[float] = [0.0, 0.0]

## Big callout over the fight
var _callout_text: String = ""
var _callout_timer: float = 0.0
var _callout_color: Color = UI.SUN
const CALLOUT_TIME: float = 1.6

## Latency graph data, one list per player
var _latency: Array[Array] = [[], []]
const GRAPH_POINTS: int = 60

func _ready() -> void:
	layer = 15
	_names = [GameMgr.get_p1()["name"], GameMgr.get_p2()["name"]]
	_draw_node = _HudDraw.new()
	_draw_node.hud = self
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw_node)

	for i in range(GRAPH_POINTS):
		_latency[0].append(randf_range(2, 8))
		_latency[1].append(randf_range(3, 10))

func _process(delta: float) -> void:
	_uptime += delta
	_commentary_timer -= delta
	_callout_timer -= delta

	for i in range(2):
		var signal_percent: float = _fighter(i).signal_percent
		_shown_signal[i] = maxf(move_toward(_shown_signal[i], signal_percent, delta * 40.0), signal_percent)
		# Simulated latency: a lower signal has higher spikes
		_latency[i].append(randf_range(1, 5) + (100.0 - signal_percent) * 0.2)
		_latency[i].pop_front()

	for i in range(2):
		_off_screen_time[i] = _off_screen_time[i] + delta if is_off_screen(i) else 0.0
	_check_events()
	_draw_node.queue_redraw()

func _fighter(index: int) -> CharacterBody3D:
	return fighter1 if index == 0 else fighter2

func screen_position(index: int) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(_fighter(index).global_position + Vector3(0, 0.9, 0))

func is_off_screen(index: int) -> bool:
	return _fighter(index).signal_percent > 0.0 and not get_viewport().get_visible_rect().has_point(screen_position(index))

func _check_events() -> void:
	for i in range(2):
		var signal_percent: float = _fighter(i).signal_percent
		var lost: float = _last_signal[i] - signal_percent
		var words := {"name": _names[i], "rival": _names[1 - i], "damage": roundi(lost)}
		if signal_percent <= 0.0 and _last_signal[i] > 0.0:
			_add_commentary("COMMENT_KO_", 2, words)
			AudioManager.play_sfx("announce_ko")
			_callout_timer = 0.0  # The result takes its place
		elif signal_percent <= 25.0 and _last_signal[i] > 25.0:
			_add_commentary("COMMENT_CRITICAL_", 2, words)
			_show_callout(LocaleManager.t("CALLOUT_CRITICAL"), UI.BAD)
		elif lost > 10.0:
			_add_commentary("COMMENT_HIT_", 5, words)
			if lost >= 20.0 and not (fighter1.combo_active or fighter2.combo_active):  # FULL SIGNAL has its own banner
				_show_callout(LocaleManager.t("CALLOUT_%d" % randi_range(1, 6)), UI.SUN)
				AudioManager.play_sfx("announce_hype")
		_last_signal[i] = signal_percent

	if _commentary_timer <= 0.0 and _commentary_queue.size() > 0:
		_commentary_text = _commentary_queue.pop_front()
		_commentary_timer = 3.0

## Queues one of the `count` lines whose key starts with `prefix`
func _add_commentary(prefix: String, count: int, words: Dictionary) -> void:
	_commentary_queue.append(LocaleManager.t(prefix + str(randi_range(1, count))).format(words))

func _show_callout(text: String, color: Color) -> void:
	_callout_text = text
	_callout_timer = CALLOUT_TIME
	_callout_color = color

static func signal_color(pct: float) -> Color:
	if pct > 70.0:
		return UI.GOOD
	elif pct > 30.0:
		return UI.SUN
	return UI.BAD


## Inner class that handles all custom drawing
class _HudDraw extends Control:
	var hud: Node

	const PANEL_W: float = 660.0
	const COLORS: Array[Color] = [UI.P1, UI.P2]

	func _draw() -> void:
		_draw_names()
		for i in range(2):
			_draw_player(i)
			if hud._off_screen_time[i] > 0.1:
				_draw_marker(i)
		_draw_round()
		if hud.noc_visible:
			_draw_noc_panel()
		else:
			UI.text(self, Vector2(36, get_viewport_rect().size.y - 22), LocaleManager.t("HUD_KEYS"), 24, UI.TEXT)
		if hud._callout_timer > 0.0:
			var age: float = hud.CALLOUT_TIME - hud._callout_timer
			var size: int = int(56.0 * (1.0 + maxf(0.15 - age, 0.0) * 4.0))
			var alpha: float = minf(hud._callout_timer * 3.0, 1.0)
			var y: float = 800.0 if hud.noc_visible else 950.0
			var width: float = UI.display_font().get_string_size(hud._callout_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 120.0  # Grows with the text when it pops in
			UI.panel(self, Rect2(950.0 - width / 2.0, y - size, width, size * 1.36), Color(hud._callout_color, alpha), Color(UI.INK, 0.9 * alpha))
			UI.title(self, Vector2(160, y), hud._callout_text, size, Color(hud._callout_color, alpha), HORIZONTAL_ALIGNMENT_CENTER, 1600)

	func _draw_player(i: int) -> void:
		var fighter: CharacterBody3D = hud._fighter(i)
		var is_left: bool = i == 0
		var x: float = 130.0 if is_left else get_viewport_rect().size.x - 150.0 - PANEL_W
		var align := HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT
		var far_align := HORIZONTAL_ALIGNMENT_RIGHT if is_left else HORIZONTAL_ALIGNMENT_LEFT
		var signal_percent: float = fighter.signal_percent

		UI.panel(self, Rect2(x, 16, PANEL_W, 116), COLORS[i], Color(UI.INK, 0.85))

		# Name and signal
		UI.title(self, Vector2(x + 50, 52), "P%d %s" % [i + 1, hud._names[i]], 32, COLORS[i], align, PANEL_W - 60)
		UI.title(self, Vector2(x + 50, 52), "%s %d%%" % [LocaleManager.t("FIGHT_SIGNAL").to_upper(), ceili(signal_percent)],
			30, hud.signal_color(signal_percent), far_align, PANEL_W - 60)
		var bar := Rect2(x + 34, 62, PANEL_W - 40, 28)
		UI.bar(self, bar, 1.0, Color("#3A2A5C"))
		_mirrored_bar(bar, hud._shown_signal[i] / 100.0, Color("#FFE3EC"), is_left)
		_mirrored_bar(bar, signal_percent / 100.0, hud.signal_color(signal_percent), is_left)

		# Combo meter
		var meter := Rect2(x + 26, 96, PANEL_W - 40, 30)
		var is_full: bool = fighter.combo_meter >= fighter.COMBO_MAX
		UI.bar(self, meter, 1.0, Color("#3A2A5C"))
		_mirrored_bar(meter, fighter.combo_meter / fighter.COMBO_MAX,
			UI.SUN.lerp(Color.WHITE, (sin(hud._uptime * 10.0) + 1.0) / 2.0) if is_full else Color("#B0157C"), is_left)
		if is_full:
			UI.ink_title(self, meter.position + Vector2(20, 24), LocaleManager.t("HUD_COMBO_READY") % ("B" if fighter.device_id >= 0 else ["E", "O"][i]),
				25, HORIZONTAL_ALIGNMENT_CENTER, meter.size.x - 40)
		else:
			UI.text(self, meter.position + Vector2(20, 24), "COMBO %d%%" % int(fighter.combo_meter), 24, UI.TEXT, align, meter.size.x - 40)

		# Portrait, over the outer end of the panel
		UI.head(self, hud._names[i], Vector2(78.0 if is_left else get_viewport_rect().size.x - 78.0, 75), 64, COLORS[i], not is_left)

	## Names over the fighters. Drawn here and not in the 3D scene, so the haze does not touch them
	func _draw_names() -> void:
		var fight: Node = hud.get_parent()
		if fight._round_over or (fight._combo_attacker and fight._combo_phase == 2):
			return
		var camera := get_viewport().get_camera_3d()
		var spots: Array[Vector2] = []
		for i in range(2):
			spots.append(camera.unproject_position(hud._fighter(i).global_position + Vector3(0, 2.05, 0)))
		var is_close: bool = absf(spots[0].x - spots[1].x) < 300.0 and absf(spots[0].y - spots[1].y) < 40.0
		hud._name_lift = move_toward(hud._name_lift, 40.0 if is_close else 0.0, get_process_delta_time() * 300.0)
		spots[1].y -= hud._name_lift
		for i in range(2):
			if hud._off_screen_time[i] == 0.0:
				UI.title(self, Vector2(spots[i].x - 200, maxf(spots[i].y + 10.0, 172.0)), "P%d %s" % [i + 1, hud._names[i]], 30, COLORS[i], HORIZONTAL_ALIGNMENT_CENTER, 400)

	## Head of a fighter at the edge of the screen, with an arrow to where it is
	func _draw_marker(i: int) -> void:
		const RADIUS: float = 54.0
		var target: Vector2 = hud.screen_position(i)
		var s := get_viewport_rect().size
		var at := target.clamp(Vector2(140, 285), s - Vector2(140, 240))
		var way: Vector2 = (target - at).normalized()
		var side := way.orthogonal() * 26.0
		var base := at + way * (RADIUS + 8.0)
		draw_colored_polygon([base + way * 44.0, base + side * 1.4, base - side * 1.4], UI.INK)
		draw_colored_polygon([base + way * 32.0, base + side, base - side], COLORS[i])
		UI.head(self, hud._names[i], at, RADIUS, COLORS[i], way.x < 0.0)

	## The bars empty towards the outer edge of the screen
	func _mirrored_bar(rect: Rect2, ratio: float, color: Color, is_left: bool) -> void:
		if ratio <= 0.0:
			return
		var width: float = rect.size.x * minf(ratio, 1.0)
		var x: float = rect.position.x if is_left else rect.end.x - width
		draw_colored_polygon(UI.slanted(Rect2(x, rect.position.y, width, rect.size.y)), color)

	func _draw_round() -> void:
		var center: float = get_viewport_rect().size.x / 2.0
		UI.panel(self, Rect2(center - 118, 16, 212, 116), UI.SUN, Color(UI.INK, 0.9))
		UI.title(self, Vector2(center - 100, 64), "%s %d/%d" % [LocaleManager.t("NOC_ROUND"), hud.round_number, hud.max_rounds],
			32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 190)
		# Rounds won by each player, towards their side
		for i in range(2):
			for j in range(hud.max_rounds / 2 + 1):
				var pos := Vector2(center + (34.0 + j * 36.0) * (-1.0 if i == 0 else 1.0), 100)
				draw_circle(pos, 14, UI.TEXT)
				draw_circle(pos, 11, COLORS[i] if j < hud.round_wins[i] else Color("#5C4A80"))

	func _draw_noc_panel() -> void:
		var s := get_viewport_rect().size
		var y: float = s.y - 236.0
		UI.panel(self, Rect2(20, y, s.x - 80, 220), UI.CYAN)
		UI.title(self, Vector2(90, y + 36), LocaleManager.t("NOC_DASHBOARD"), 26, UI.CYAN)
		UI.text(self, Vector2(s.x - 620, y + 36), "%s %02d:%02d" % [LocaleManager.t("NOC_UPTIME"), int(hud._uptime) / 60, int(hud._uptime) % 60],
			24, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 520)

		for i in range(2):
			var x: float = 80.0 + i * 890.0
			var signal_percent: float = hud._fighter(i).signal_percent
			UI.text(self, Vector2(x, y + 72), "P%d   %s %d   %s %.1f%%   %s %d Mbps" % [i + 1, LocaleManager.t("FIGHT_DAMAGE").to_upper(), roundi(hud._fighter(i).damage_accumulated),
				LocaleManager.t("NOC_PKT_LOSS"), (100.0 - signal_percent) * 0.4, LocaleManager.t("NOC_THROUGHPUT"), roundi(signal_percent * 10.0)],
				24, COLORS[i], HORIZONTAL_ALIGNMENT_LEFT, 850)
			_draw_graph(Rect2(x, y + 86, 840, 80), hud._latency[i], COLORS[i])
			UI.text(self, Vector2(x + 10, y + 114), "%s (ms)" % LocaleManager.t("NOC_LATENCY"), 24, UI.SOFT)
		if hud._commentary_timer > 0.0:
			UI.text(self, Vector2(60, y + 204), hud._commentary_text, 28, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, s.x - 170)

	func _draw_graph(rect: Rect2, data: Array, color: Color) -> void:
		draw_rect(rect, Color("#2B1650"))
		var points: PackedVector2Array = []
		for i in range(data.size()):
			points.append(rect.position + Vector2(rect.size.x * i / (data.size() - 1), rect.size.y * (1.0 - clampf(data[i], 0.0, 30.0) / 30.0)))
		draw_polyline(points, color, 2.0, true)
