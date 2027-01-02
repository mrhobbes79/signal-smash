extends Node3D
## Bandwidth Auction Mini-Game
## Auction bidding on spectrum blocks with varying quality.
## Players bid strategically — overspend on junk or miss a gem.
##
## Teaches: Spectrum licensing, cost-benefit analysis, auction strategy

const MiniGameBaseScript = preload("res://scripts/minigames/minigame_base.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")

const TOTAL_ROUNDS: int = 8
const ROUND_DURATION: float = 5.0
const STARTING_BUDGET: float = 500.0
const BID_ADJUST_SPEED: float = 80.0  # Units per second

var _base: Node3D

# Auction state
var _current_round: int = 0
var _round_timer: float = 0.0
var _round_active: bool = false

# Current block
var _block_quality: int = 0         # 1-5 stars
var _block_freq: String = ""        # Display label
var _block_color: Color = Color.WHITE

# Per-player state
var _player_budget: Dictionary = {}   # { pid: float }
var _player_bid: Dictionary = {}      # { pid: float }
var _player_bid_locked: Dictionary = {} # { pid: bool }
var _player_won_blocks: Dictionary = {} # { pid: Array of { quality, freq, color } }

# History
var _auction_results: Array[Dictionary] = []  # { round, quality, winner, bid }

# Frequency labels
var _freq_labels: Array[String] = [
	"900 MHz", "2.4 GHz", "3.5 GHz", "5 GHz", "6 GHz",
	"11 GHz", "24 GHz", "60 GHz", "5.8 GHz", "3.65 GHz",
]
var _p2_prev_keys := {}

func _p2_just_pressed(key: int) -> bool:
	var currently: bool = Input.is_key_pressed(key)
	var was: bool = _p2_prev_keys.get(key, false)
	_p2_prev_keys[key] = currently
	return currently and not was

var _block_colors: Array[Color] = [
	Color("#EF4444"), Color("#F59E0B"), Color("#22C55E"),
	Color("#3B82F6"), Color("#8B5CF6"), Color("#EC4899"),
	Color("#06B6D4"), Color("#10B981"), Color("#F97316"), Color("#6366F1"),
]

func _ready() -> void:
	_base = Node3D.new()
	_base.set_script(MiniGameBaseScript)
	_base.game_name = "Bandwidth Auction"
	_base.concept_taught = "Spectrum licensing, cost-benefit, auction strategy"
	_base.duration_seconds = 45.0
	_base.buff_stat = "power"
	_base.buff_value = 20
	_base.music_index = 4
	add_child(_base)

func start(player_ids: Array) -> void:
	_base.start(player_ids)
	_start_game()

func _start_game() -> void:
	_current_round = 0
	_auction_results.clear()

	for pid in _base.player_ids:
		_player_budget[pid] = STARTING_BUDGET
		_player_bid[pid] = 0.0
		_player_bid_locked[pid] = false
		_player_won_blocks[pid] = []

	_build_environment()
	_start_round()

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F172A")
	env.ambient_light_color = Color("#F59E0B")
	env.ambient_light_energy = 0.3
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 0.7
	add_child(sun)

func _start_round() -> void:
	_current_round += 1
	if _current_round > TOTAL_ROUNDS:
		return

	_round_timer = ROUND_DURATION
	_round_active = true

	# Generate new block
	_block_quality = randi_range(1, 5)
	_block_freq = _freq_labels[(_current_round - 1) % _freq_labels.size()]
	_block_color = _block_colors[(_current_round - 1) % _block_colors.size()]

	# Reset bids
	for pid in _base.player_ids:
		_player_bid[pid] = 0.0
		_player_bid_locked[pid] = false

func _resolve_round() -> void:
	_round_active = false
	var winner: int = 0
	var winning_bid: float = -1.0

	# Auto-lock any unlocked bids
	for pid in _base.player_ids:
		_player_bid_locked[pid] = true

	# Find highest bidder
	for pid in _base.player_ids:
		var bid: float = _player_bid[pid]
		if bid > winning_bid and bid <= _player_budget[pid] and bid > 0:
			winning_bid = bid
			winner = pid
		elif bid == winning_bid and bid > 0:
			# Tie — both lose
			winner = 0

	if winner > 0:
		_player_budget[winner] -= winning_bid
		var points: float = _block_quality * 50.0
		_base.add_score(winner, points)
		_player_won_blocks[winner].append({
			"quality": _block_quality,
			"freq": _block_freq,
			"color": _block_color,
		})
		_auction_results.append({
			"round": _current_round,
			"quality": _block_quality,
			"winner": winner,
			"bid": winning_bid,
		})
	else:
		_auction_results.append({
			"round": _current_round,
			"quality": _block_quality,
			"winner": 0,
			"bid": 0.0,
		})

func _process(delta: float) -> void:
	if not _base.is_running:
		return

	if _current_round > TOTAL_ROUNDS:
		return

	if _round_active:
		_round_timer -= delta
		_process_inputs(delta)

		# Check if all bids locked or time up
		var all_locked: bool = true
		for pid in _base.player_ids:
			if not _player_bid_locked.get(pid, false):
				all_locked = false
				break

		if _round_timer <= 0.0 or all_locked:
			_resolve_round()
			# Short delay then next round
			await get_tree().create_timer(1.0).timeout
			if not is_instance_valid(self):
				return
			if _base.is_running:
				_start_round()

func _process_inputs(delta: float) -> void:
	# P1 (WASD + J to confirm)
	if 1 in _base.player_ids and not _player_bid_locked.get(1, false):
		var p1_v: float = Input.get_axis("move_back", "move_forward")
		_player_bid[1] += p1_v * BID_ADJUST_SPEED * delta
		_player_bid[1] = clampf(_player_bid[1], 0.0, _player_budget.get(1, 0.0))
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump"):
			_player_bid_locked[1] = true
			if AudioManager:
				AudioManager.play_sfx("signal_lock")

	# P2 (Arrows + L to confirm)
	if 2 in _base.player_ids and not _player_bid_locked.get(2, false):
		var p2_v: float = 0.0
		if Input.is_key_pressed(KEY_UP):
			p2_v += 1.0
		if Input.is_key_pressed(KEY_DOWN):
			p2_v -= 1.0
		_player_bid[2] += p2_v * BID_ADJUST_SPEED * delta
		_player_bid[2] = clampf(_player_bid[2], 0.0, _player_budget.get(2, 0.0))
		if _p2_just_pressed(KEY_SHIFT) or _p2_just_pressed(KEY_L):
			_player_bid_locked[2] = true
			if AudioManager:
				AudioManager.play_sfx("signal_lock")

# ═══════════ DRAWING via CanvasLayer ═══════════

var _draw_layer: CanvasLayer
var _draw_control: Control

func _enter_tree() -> void:
	_draw_layer = CanvasLayer.new()
	_draw_layer.layer = 12
	add_child.call_deferred(_draw_layer)
	await get_tree().process_frame
	_draw_control = _AuctionDraw.new()
	_draw_control.game = self
	_draw_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.add_child(_draw_control)


class _AuctionDraw extends Control:
	var game: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not game._base.is_running:
			return
		var area := UI.play_area(self, true)
		if game._current_round > game.TOTAL_ROUNDS:
			UI.title(self, Vector2(200, area.get_center().y), LocaleManager.t("MG_AUCTION_OVER"), 100, UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 400)
			return

		# What is for sale
		var lot := Rect2(460, area.position.y + 24, 1000, 230)
		UI.card(self, lot, game._block_color)
		UI.text(self, lot.position + Vector2(36, 50), LocaleManager.t("MG_LOT_N") % [game._current_round, game.TOTAL_ROUNDS], 30, UI.SOFT)
		UI.title(self, lot.position + Vector2(36, 136), game._block_freq, 80, UI.TEXT)
		UI.title(self, lot.position + Vector2(36, 90), LocaleManager.t("MG_WORTH"), 32, UI.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 920)
		UI.title(self, lot.position + Vector2(36, 160), str(game._block_quality * 50), 76, UI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, 920)
		if game._round_active:
			UI.bar(self, Rect2(lot.position + Vector2(24, 184), Vector2(940, 26)), game._round_timer / game.ROUND_DURATION, UI.SUN)
		elif game._auction_results.size() > 0:
			var last: Dictionary = game._auction_results[-1]
			var is_sold: bool = last["winner"] > 0
			UI.title(self, lot.position + Vector2(36, 212), LocaleManager.t("MG_SOLD") % [last["winner"], last["bid"]] if is_sold else LocaleManager.t("MG_UNSOLD"),
				36, UI.player_color(last["winner"]) if is_sold else UI.BAD, HORIZONTAL_ALIGNMENT_LEFT, 920)

		for pid in game._base.player_ids:
			var color: Color = UI.player_color(pid)
			var card := Rect2(30 if pid == 1 else area.size.x / 2.0 + 15, lot.end.y + 30, area.size.x / 2.0 - 45, 580)
			var x: float = card.position.x + 40
			var width: float = card.size.x - 80
			UI.card(self, card, color)
			var budget: float = game._player_budget[pid]
			var bid: float = game._player_bid[pid]
			var is_locked: bool = game._player_bid_locked[pid]
			UI.title(self, Vector2(x, card.position.y + 60), "P%d" % pid, 44, color)
			UI.text(self, Vector2(x, card.position.y + 60), LocaleManager.t("MG_BUDGET") % budget, 36, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, width)
			UI.title(self, Vector2(x, card.position.y + 190), "$%d" % bid, 110, UI.GOOD if is_locked else UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, width)
			UI.bar(self, Rect2(x - 10, card.position.y + 220, width, 46), bid / maxf(budget, 1.0), UI.GOOD if is_locked else UI.CYAN)
			UI.title(self, Vector2(x, card.position.y + 326), LocaleManager.t("MG_BID_LOCKED" if is_locked else "MG_BID_NOW"), 36, UI.GOOD if is_locked else UI.SUN, HORIZONTAL_ALIGNMENT_CENTER, width)

			UI.text(self, Vector2(x, card.position.y + 400), LocaleManager.t("MG_YOUR_LOTS"), 30, UI.SOFT)
			var won: Array = game._player_won_blocks[pid]
			for i in range(won.size()):
				var chip := Rect2(x + i * 105, card.position.y + 424, 96, 90)
				draw_rect(chip, won[i]["color"])
				UI.title(self, chip.position + Vector2(0, 58), str(won[i]["quality"] * 50), 36, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 90)
