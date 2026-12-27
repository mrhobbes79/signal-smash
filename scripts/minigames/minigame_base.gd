class_name MiniGameBase
extends Node3D
## Base class for all mini-games. Implement _on_start, _on_update, and _on_player_input.
## Emits game_completed with results dict when finished.

signal game_completed(results: Dictionary)
## results format: { player_id: { "score": float, "buff_stat": String, "buff_value": int } }

@export var game_name: String = "Mini-Game"
@export var concept_taught: String = ""
@export var duration_seconds: float = 30.0
@export var buff_stat: String = "range"
@export var buff_value: int = 10

var player_ids: Array = []
var scores: Dictionary = {}  # { player_id: float }
var time_remaining: float = 0.0
var is_running: bool = false
var is_finished: bool = false

## P2 key tracking for just-pressed detection
var _p2_prev_keys: Dictionary = {}

## Returns true only on rising edge (key was not pressed last frame, is pressed now)
func _p2_just_pressed(keycode: int) -> bool:
	var currently_pressed: bool = Input.is_key_pressed(keycode)
	var was_pressed: bool = _p2_prev_keys.get(keycode, false)
	_p2_prev_keys[keycode] = currently_pressed
	return currently_pressed and not was_pressed

## Mini-game music index (0=Vivaldi/Antenna, 1=Bach/Spectrum, 2=Mozart/Cable)
@export var music_index: int = 0

## Called by the framework to start the mini-game
func start(p_player_ids: Array) -> void:
	player_ids = p_player_ids
	scores.clear()
	for pid in player_ids:
		scores[pid] = 0.0
	time_remaining = duration_seconds
	is_running = true
	is_finished = false
	# Play classical background music
	if AudioManager:
		AudioManager.play_music_minigame(music_index)
	_on_start()

## Override in subclass — set up mini-game visuals and state
func _on_start() -> void:
	pass

## Override in subclass — update mini-game logic
func _on_update(_delta: float) -> void:
	pass

## Override in subclass — handle player-specific input
func _on_player_input(_player_id: int, _action: String, _value: float) -> void:
	pass

func _process(delta: float) -> void:
	if not is_running:
		return

	time_remaining -= delta
	_on_update(delta)

	# Read input for each player
	_read_player_inputs()

	if time_remaining <= 0.0:
		_finish()

func _read_player_inputs() -> void:
	# P1 inputs (WASD + Space)
	if 1 in player_ids:
		var p1_x: float = Input.get_axis("move_left", "move_right")
		var p1_y: float = Input.get_axis("move_forward", "move_back")
		if absf(p1_x) > 0.1:
			_on_player_input(1, "horizontal", p1_x)
		if absf(p1_y) > 0.1:
			_on_player_input(1, "vertical", p1_y)
		if Input.is_action_just_pressed("jump"):
			_on_player_input(1, "confirm", 1.0)
		if Input.is_action_just_pressed("attack"):
			_on_player_input(1, "action", 1.0)

	# P2 inputs (Arrow keys + Shift)
	if 2 in player_ids:
		var p2_x: float = 0.0
		var p2_y: float = 0.0
		if Input.is_key_pressed(KEY_LEFT):
			p2_x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			p2_x += 1.0
		if Input.is_key_pressed(KEY_UP):
			p2_y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			p2_y += 1.0
		if absf(p2_x) > 0.1:
			_on_player_input(2, "horizontal", p2_x)
		if absf(p2_y) > 0.1:
			_on_player_input(2, "vertical", p2_y)
		if _p2_just_pressed(KEY_SHIFT):
			_on_player_input(2, "confirm", 1.0)
		if _p2_just_pressed(KEY_CTRL) or _p2_just_pressed(KEY_L):
			_on_player_input(2, "action", 1.0)

func _finish() -> void:
	is_running = false
	is_finished = true
	time_remaining = 0.0

	# Stop music
	if AudioManager:
		AudioManager.stop_music()

	# Determine winner (handle ties)
	var winner_id: int = -1
	var best_score: float = -INF  # Scores can be negative
	var is_tie: bool = false
	for pid in scores:
		if scores[pid] > best_score:
			best_score = scores[pid]
			winner_id = pid
			is_tie = false
		elif scores[pid] == best_score and winner_id != -1:
			is_tie = true

	if is_tie:
		winner_id = -1  # No winner on tie

	# Build results
	var results: Dictionary = {}
	for pid in scores:
		var is_winner: bool = (pid == winner_id and winner_id > 0)
		results[pid] = {
			"score": scores[pid],
			"buff_stat": buff_stat,
			"buff_value": buff_value if is_winner else int(buff_value / 2.0),
			"is_winner": is_winner,
		}

	if is_tie:
		print("[MINI] %s complete! TIE at %.0f pts" % [game_name, best_score])
	else:
		print("[MINI] %s complete! Winner: P%d (%.0f pts)" % [game_name, winner_id, best_score])
	_on_finish(winner_id)

	# Wait a moment then emit completion
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(self):
		return
	game_completed.emit(results)

## Override in subclass for custom finish behavior
func _on_finish(_winner_id: int) -> void:
	pass

func add_score(player_id: int, amount: float) -> void:
	if player_id in scores:
		scores[player_id] += amount
