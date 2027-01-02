extends Node3D
## Weather Dodge Mini-Game
## Active signal link that degrades with weather events.
## Players adjust transmission power to maintain link quality.
## Too much power = interference, too little = link drops.
##
## Teaches: Link budgets, weather fade margins, power control

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const LINK_MAX: float = 100.0
const POWER_ADJUST_SPEED: float = 60.0  # Units per second
const SCORE_PER_SECOND: float = 20.0    # Points per second while link > 50%
const FIELD_WIDTH: float = 1280.0       # Weather positions use this width; drawing scales it to the screen
const WEATHER_SCROLL_SPEED: float = 80.0 # Field units per second

var _base: Node3D

# Per-player state
var _player_power: Dictionary = {}       # { pid: float } — current power (0-100)
var _player_link: Dictionary = {}        # { pid: float } — link quality (0-100)

# Weather system
var _weather_events: Array[Dictionary] = []  # { type, intensity, x_pos, width }
var _weather_spawn_timer: float = 0.0
var _weather_types: Array[Dictionary] = [
	{ "name": "RAIN", "color": Color("#3B82F6"), "intensity_range": Vector2(0.2, 0.5) },
	{ "name": "SNOW", "color": Color("#E2E8F0"), "intensity_range": Vector2(0.3, 0.6) },
	{ "name": "SOLAR FLARE", "color": Color("#F59E0B"), "intensity_range": Vector2(0.5, 0.9) },
]

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Weather Dodge"
	_base.concept_taught = "Link budgets, weather fade margins, power control"
	_base.duration_seconds = 45.0
	_base.buff_stat = "stability"
	_base.buff_value = 15
	_base.music_index = 3
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_start_game()

func _start_game() -> void:
	_weather_events.clear()
	_weather_spawn_timer = 1.0
	for pid in _base.player_ids:
		_player_power[pid] = 50.0
		_player_link[pid] = 100.0

	_build_environment()

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1E293B")
	env.ambient_light_color = Color("#94A3B8")
	env.ambient_light_energy = 0.3
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 0.6
	add_child(sun)

func _process(delta: float) -> void:
	if not _base.is_running:
		return

	# Spawn weather events
	_weather_spawn_timer -= delta
	if _weather_spawn_timer <= 0.0:
		_spawn_weather()
		_weather_spawn_timer = randf_range(1.5, 3.5)

	# Scroll weather events
	for i in range(_weather_events.size() - 1, -1, -1):
		_weather_events[i]["x_pos"] -= WEATHER_SCROLL_SPEED * delta
		if _weather_events[i]["x_pos"] + _weather_events[i]["width"] < 0:
			_weather_events.remove_at(i)

	# Process player inputs
	_process_inputs(delta)

	# Update link quality and scores
	for pid in _base.player_ids:
		_update_link(pid, delta)

func _spawn_weather() -> void:
	var type_idx: int = randi() % _weather_types.size()
	var wt: Dictionary = _weather_types[type_idx]
	var intensity: float = randf_range(wt["intensity_range"].x, wt["intensity_range"].y)
	var event := {
		"type": wt["name"],
		"color": wt["color"],
		"intensity": intensity,
		"x_pos": FIELD_WIDTH + 50.0,
		"width": randf_range(120.0, 250.0),
	}
	_weather_events.append(event)

func _process_inputs(delta: float) -> void:
	# P1 (WASD)
	if 1 in _base.player_ids:
		var p1_v: float = Input.get_axis("move_back", "move_forward")
		_player_power[1] += p1_v * POWER_ADJUST_SPEED * delta
		_player_power[1] = clampf(_player_power[1], 0.0, 100.0)

	# P2 (Arrows)
	if 2 in _base.player_ids:
		var p2_v: float = 0.0
		if Input.is_key_pressed(KEY_UP):
			p2_v += 1.0
		if Input.is_key_pressed(KEY_DOWN):
			p2_v -= 1.0
		_player_power[2] += p2_v * POWER_ADJUST_SPEED * delta
		_player_power[2] = clampf(_player_power[2], 0.0, 100.0)

func _get_weather_intensity_at(x_center: float) -> float:
	## Returns combined weather intensity hitting the given x position
	var total: float = 0.0
	for event in _weather_events:
		var ex: float = event["x_pos"]
		var ew: float = event["width"]
		if x_center >= ex and x_center <= ex + ew:
			total += event["intensity"]
	return clampf(total, 0.0, 1.0)

func _update_link(pid: int, delta: float) -> void:
	# P1 manages left link (x = 25%), P2 manages right link (x = 75%)
	var link_x: float = FIELD_WIDTH * 0.25 if pid == 1 else FIELD_WIDTH * 0.75
	var weather_intensity: float = _get_weather_intensity_at(link_x)

	# Sweet spot: power should be roughly (40 + weather_intensity * 50)
	var ideal_power: float = 40.0 + weather_intensity * 50.0
	var power_diff: float = absf(_player_power[pid] - ideal_power)

	# Too high = interference penalty, too low = fade penalty
	var penalty: float = 0.0
	if _player_power[pid] > ideal_power + 10.0:
		# Interference — over-power
		penalty = (_player_power[pid] - ideal_power - 10.0) * 0.8
	elif _player_power[pid] < ideal_power - 10.0:
		# Under-powered — link fade
		penalty = (ideal_power - 10.0 - _player_power[pid]) * 1.2

	# Link quality trends toward (100 - penalty), smoothly
	var target_link: float = clampf(LINK_MAX - penalty, 0.0, LINK_MAX)
	_player_link[pid] = lerpf(_player_link[pid], target_link, delta * 3.0)

	# Score if link > 50%
	if _player_link[pid] > 50.0:
		_base.add_score(pid, SCORE_PER_SECOND * delta)

# ═══════════ DRAWING via CanvasLayer ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _WeatherDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _WeatherDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		var sky := Rect2(0, area.position.y + 24, area.size.x, 300)
		draw_rect(sky, Color(UI.INK, 0.7))
		for event in game._weather_events:
			var x: float = event["x_pos"] * area.size.x / game.FIELD_WIDTH
			var width: float = event["width"] * area.size.x / game.FIELD_WIDTH
			var color: Color = event["color"]
			draw_rect(Rect2(x, sky.position.y, width, sky.size.y), Color(color, 0.35 + event["intensity"] * 0.4))
			UI.title(self, Vector2(x + 10, sky.get_center().y), LocaleManager.t("MG_" + event["type"].replace(" ", "_")), 40, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, width - 20)
			UI.text(self, Vector2(x + 10, sky.get_center().y + 50), "%d%%" % (event["intensity"] * 100), 36, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, width - 20)

		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var antenna_x: float = area.size.x * (0.25 if pid == 1 else 0.75)
			draw_rect(Rect2(antenna_x - 5, sky.position.y, 10, sky.size.y + 40), color)
			UI.title(self, Vector2(antenna_x + 16, sky.position.y + 44), LocaleManager.t("MG_LINK_OF") % pid, 32, color)

			var card := Rect2(antenna_x - 445, sky.end.y + 40, 890, 480)
			var x: float = card.position.x + 36
			var width: float = card.size.x - 72
			UI.card(self, card, color)
			var link: float = game._player_link[pid]
			var is_up: bool = link > 50.0
			UI.title(self, Vector2(x, card.position.y + 60), "%s %d%%" % [LocaleManager.t("FIGHT_SIGNAL").to_upper(), link], 44, UI.GOOD if is_up else UI.BAD)
			UI.title(self, Vector2(x, card.position.y + 60), LocaleManager.t("MG_SCORING" if is_up else "MG_NO_LINK"), 36, UI.GOOD if is_up else UI.BAD, HORIZONTAL_ALIGNMENT_RIGHT, width)
			UI.bar(self, Rect2(x - 12, card.position.y + 80, width, 56), link / 100.0, UI.GOOD if link > 70.0 else (UI.SUN if is_up else Color("#FF5C6C")))

			# Power, with the zone to stay in
			var power: float = game._player_power[pid]
			var ideal: float = 40.0 + game._get_weather_intensity_at(game.FIELD_WIDTH * (0.25 if pid == 1 else 0.75)) * 50.0
			var slider := Rect2(x, card.position.y + 270, width, 60)
			UI.title(self, Vector2(x, card.position.y + 240), "%s %d" % [LocaleManager.t("MG_POWER"), power], 40, UI.CYAN)
			draw_rect(slider, Color("#2B1650"))
			draw_rect(Rect2(x + width * (ideal - 10.0) / 100.0, slider.position.y, width * 0.2, slider.size.y), Color(UI.GOOD, 0.75))
			draw_rect(Rect2(x + width * power / 100.0 - 9, slider.position.y - 16, 18, slider.size.y + 32), UI.INK)
			draw_rect(Rect2(x + width * power / 100.0 - 5, slider.position.y - 12, 10, slider.size.y + 24), UI.TEXT)
			var advice: String = "MG_POWER_OK"
			if absf(power - ideal) > 10.0:
				advice = "MG_POWER_UP" if power < ideal else "MG_POWER_DOWN"
			UI.title(self, Vector2(x, card.position.y + 416), LocaleManager.t(advice), 40, UI.GOOD if advice == "MG_POWER_OK" else UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, width)
