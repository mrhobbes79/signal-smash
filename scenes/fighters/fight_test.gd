extends Node3D
## Fight test scene — two procedural fighters on a simple platform.
## Tests: movement, jumping, double jump, basic attack with knockback, KO, ring-out.

const FighterBaseScript = preload("res://scripts/fighters/fighter_base.gd")
const StateMachineScript = preload("res://scripts/fighters/state_machine.gd")
const FighterStateScript = preload("res://scripts/fighters/fighter_state.gd")
const IdleStateScript = preload("res://scripts/fighters/states/idle_state.gd")
const RunStateScript = preload("res://scripts/fighters/states/run_state.gd")
const JumpStateScript = preload("res://scripts/fighters/states/jump_state.gd")
const FallStateScript = preload("res://scripts/fighters/states/fall_state.gd")
const AttackStateScript = preload("res://scripts/fighters/states/attack_state.gd")
const HitStateScript = preload("res://scripts/fighters/states/hit_state.gd")
const KOStateScript = preload("res://scripts/fighters/states/ko_state.gd")

const SpectatorHUDScript = preload("res://scenes/ui/spectator_hud.gd")
const UI = preload("res://scenes/ui/ui_kit.gd")
const PauseMenuScript = preload("res://scenes/ui/pause_menu.gd")

const ATTACK_DAMAGE: float = 8.0
const ATTACK_KNOCKBACK: float = 4.0
const HEAVY_HIT: float = 9.0          ## Damage that makes the camera push in...
const HEAVY_HIT_SIGNAL: float = 30.0  ## ...as any hit on a fighter with this signal or less

var _fighter1: CharacterBody3D
var _fighter2: CharacterBody3D
var _camera: Camera3D
var _occluders: Array[Array] = []  # [mesh, its box in the world]
var _spectator_hud: CanvasLayer
var _pause_menu: CanvasLayer
var _fight_over: bool = false
var _fight_over_timer: float = 0.0

# Round system (best of 3)
var _round: int = 1
var _max_rounds: int = 3
var _p1_round_wins: int = 0
var _p2_round_wins: int = 0
var _round_over: bool = false
var _round_over_timer: float = 0.0
var _match_over: bool = false
var _stats: Array[Dictionary] = [{"hits": 0, "combos": 0}, {"hits": 0, "combos": 0}]  # Whole match, for the medals of the winner
var _round_winner: CharacterBody3D = null  # The camera moves in on it; null while fighting and on a double KO
var _p1_signal_lost: float = 0.0  # Whole match, counting ring-outs and damage healed later
var _p1_last_signal: float = 100.0

# Weather system
var _weather: int = 0  # 0=normal, 1=night, 2=storm
var _storm_rain: GPUParticles3D = null
var _storm_flash_timer: float = 0.0
var _storm_flash_active: bool = false
var _storm_flash_duration: float = 0.0
var _storm_wind_dir: float = 1.0
var _world_env: WorldEnvironment = null
var _look: ArenaLook = null  # Light, sky, haze and clouds
var _visual: VisualDirector = null  # Bodies of the fighters, effects and motion blur

func _enter_tree() -> void:
	InputManager.menu_input_enabled = false  # Fighters read gamepads directly

func _exit_tree() -> void:
	InputManager.menu_input_enabled = true
	Engine.time_scale = 1.0  # Leaving mid hit-stop would slow every other screen

func _ready() -> void:
	_build_arena()
	_find_occluders()
	_build_fighters()
	_build_camera()
	_build_lighting()
	_visual = VisualDirector.attach(self)
	_build_spectator_hud()
	_build_countdown_label()
	_pause_menu = CanvasLayer.new()
	_pause_menu.set_script(PauseMenuScript)
	add_child(_pause_menu)
	# Start fight music based on arena
	if AudioManager:
		var arena_music: String = GameMgr.get_arena().get("music", "monterrey")
		AudioManager.play_music_fight(arena_music)
	_start_countdown()

# ─── Countdown 3-2-1-FIGHT ──────────────────────────────────────────────
var _countdown_active: bool = false
var _countdown_step: int = 0  # 3, 2, 1, FIGHT
var _countdown_timer: float = 0.0
var _countdown_label_node: Label = null
const _COUNTDOWN_STEPS: Array[String] = ["3", "2", "1", "COUNTDOWN_FIGHT"]

## Label for the countdown, the combo and the KO announcements
func _build_countdown_label() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 16  # Over the HUD
	add_child(canvas)
	_countdown_label_node = Label.new()
	UI.style_label(_countdown_label_node, 260, UI.SUN)
	canvas.add_child(_countdown_label_node)

## Shows a text that pops in, centered at `center_y`. An empty text hides it.
func _announce(text: String, size: int, color: Color, center_y: float) -> void:
	var label := _countdown_label_node
	var screen: Vector2 = get_viewport().get_visible_rect().size
	size = UI.fit(text.get_slice("\n", 0), size, screen.x - 200.0, UI.display_font())
	UI.style_label(label, size, color)
	label.text = text
	# The italic leans the letters to the right of their box
	label.position = Vector2(-0.45 * UI.SKEW * size, center_y - screen.y / 2.0)
	label.size = screen
	label.pivot_offset = screen / 2.0
	label.scale = Vector2.ONE * 1.5
	create_tween().tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _start_countdown() -> void:
	_countdown_active = true
	_countdown_step = 0
	_countdown_timer = 0.0
	# Make fighters invincible during countdown so swings during 3-2-1 don't connect
	if _fighter1:
		_fighter1.is_invincible = true
	if _fighter2:
		_fighter2.is_invincible = true
	_set_controls_locked(true)
	_show_countdown_step()

func _show_countdown_step() -> void:
	if _countdown_step >= _COUNTDOWN_STEPS.size():
		_end_countdown()
		return
	_announce(LocaleManager.t(_COUNTDOWN_STEPS[_countdown_step]), 260, UI.TEXT if _countdown_step < 3 else UI.SUN,
		get_viewport().get_visible_rect().size.y / 2.0)
	if AudioManager:
		if _countdown_step < 3:
			AudioManager.play_sfx("countdown")
		else:
			AudioManager.play_sfx("fight_start")

func _end_countdown() -> void:
	_countdown_active = false
	_countdown_label_node.text = ""
	if _fighter1:
		_fighter1.is_invincible = false
	if _fighter2:
		_fighter2.is_invincible = false
	_set_controls_locked(false)

var _hazard_antenna: Node3D
var _hazard_area: Area3D
const HAZARD_SPEED: float = 40.0  # Degrees per second
const HAZARD_KNOCKBACK: float = 5.0
const HAZARD_DAMAGE: float = 12.0

func _build_arena() -> void:
	var arena_id: int = GameMgr.selected_arena
	Surfaces.palette = {}
	match arena_id:
		0: _build_arena_monterrey()
		1: _build_arena_cdmx()
		2: _build_arena_rio()
		3: _build_arena_dallas()
		4: _build_arena_bogota()
		5: _build_arena_buenos_aires()
		6: _build_arena_miami()
		7: _build_arena_wispa()
		8: _build_arena_wispa_2026()
		9: _build_arena_wispmx()
		_: _build_arena_monterrey()

	# Ground visual (all arenas)
	var ground := ProceduralMesh.create_platform(60.0, 60.0, 0.1, Color("#1a1a1a"))
	ground.visible = arena_id != 0  # That arena has its own city below
	ground.position.y = -12.0
	add_child(ground)

func _build_arena_monterrey() -> void:
	Surfaces.palette = {"a04834": MeshKit.ROOF}
	# Main rooftop platform
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(16.0, 0.5, 8.0), Color("#A04834"))
	# Secondary rooftop platforms
	_add_one_way_platform(Vector3(-5.0, 2.0, 0.0), Vector3(3.5, 0.3, 3.0), Color("#78350F"))
	_add_one_way_platform(Vector3(5.0, 2.0, 0.0), Vector3(3.5, 0.3, 3.0), Color("#78350F"))
	add_child(MonterreySet.new().setup(GameMgr.selected_weather))
	_build_hazard()

func _build_arena_cdmx() -> void:
	## Torre CDMX — Vertical tower with stacked platforms, swinging cable hazard
	# Base platform (narrow)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(12.0, 0.5, 7.0), Color("#64748B"))
	# Stacked vertical platforms (tower structure)
	_add_one_way_platform(Vector3(-3.0, 2.0, 0), Vector3(4.0, 0.3, 3.0), Color("#475569"))
	_add_one_way_platform(Vector3(3.0, 3.5, 0), Vector3(4.0, 0.3, 3.0), Color("#475569"))
	_add_one_way_platform(Vector3(-1.0, 5.0, 0), Vector3(3.5, 0.3, 3.0), Color("#475569"))
	_add_one_way_platform(Vector3(4.0, 6.5, 0), Vector3(3.0, 0.3, 2.5), Color("#475569"))
	# Main tower structure with cross-beams
	_build_tower(Vector3(0.0, 0.0, -4.0), 10.0, Color("#334155"), Color("#3B82F6"))
	_build_tower(Vector3(-5.0, 0.0, -3.0), 7.0, Color("#334155"), Color("#3B82F6"))
	# Tower cross-beams (diagonal bracing)
	for cb_i in range(4):
		var cb := ProceduralMesh.create_cylinder(0.03, 3.5, 4, Color("#475569"))
		cb.position = Vector3(0.0, 2.0 + cb_i * 2.0, -4.0)
		cb.rotation_degrees.z = 45.0 if cb_i % 2 == 0 else -45.0
		add_child(cb)
	# Guy-wires from tower top to ground
	for gw_angle in [-35.0, 35.0]:
		var gw := ProceduralMesh.create_cylinder(0.015, 8.0, 4, Color("#9CA3AF"))
		gw.position = Vector3(gw_angle * 0.08, 5.0, -4.0)
		gw.rotation_degrees.z = gw_angle
		add_child(gw)
	# Equipment shelves on tower
	for es_i in range(3):
		var shelf := ProceduralMesh.create_box(Vector3(1.2, 0.15, 0.6), Color("#6B7280"))
		shelf.position = Vector3(0.0, 3.0 + es_i * 2.5, -3.7)
		add_child(shelf)
		# Equipment box on shelf
		var eq_box := ProceduralMesh.create_box(Vector3(0.5, 0.4, 0.4), Color("#1E293B"))
		eq_box.position = Vector3(0.0, 3.3 + es_i * 2.5, -3.7)
		add_child(eq_box)
		# Status LED on equipment
		var eq_led := ProceduralMesh.create_sphere(0.03, 4, Color("#22C55E"))
		eq_led.position = Vector3(0.28, 3.3 + es_i * 2.5, -3.48)
		add_child(eq_led)
	# Smog layers (background only, behind play area)
	for i in range(3):
		var opacity: float = 0.04 + i * 0.03
		var fog := ProceduralMesh.create_platform(20.0, 15.0, 0.02, Color(0.55, 0.55, 0.6, opacity))
		fog.position = Vector3(0, 1.0 + i * 4.0, -12.0 - i * 5.0)
		add_child(fog)
	# Bellas Artes dome (more detailed)
	var dome := ProceduralMesh.create_sphere(2.5, 8, Color("#D4A574"))
	dome.position = Vector3(8.0, 4.5, -20.0)
	add_child(dome)
	# Dome ornament on top
	var dome_orn := ProceduralMesh.create_sphere(0.4, 6, Color("#FCD34D"))
	dome_orn.position = Vector3(8.0, 7.0, -20.0)
	add_child(dome_orn)
	# Bellas Artes building base
	var dome_base := ProceduralMesh.create_box(Vector3(6.0, 4.0, 5.0), Color("#E5E7EB"))
	dome_base.position = Vector3(8.0, 1.5, -20.0)
	add_child(dome_base)
	# Columns on facade
	for col_i in range(5):
		var column := ProceduralMesh.create_cylinder(0.15, 3.5, 6, Color("#D1D5DB"))
		column.position = Vector3(5.8 + col_i * 1.1, 2.0, -17.5)
		add_child(column)
	# Front stairs
	var stairs := ProceduralMesh.create_box(Vector3(6.5, 0.5, 1.5), Color("#D1D5DB"))
	stairs.position = Vector3(8.0, -0.25, -16.5)
	add_child(stairs)
	var stairs2 := ProceduralMesh.create_box(Vector3(5.5, 0.3, 1.0), Color("#E5E7EB"))
	stairs2.position = Vector3(8.0, 0.1, -15.8)
	add_child(stairs2)
	# Urban backdrop buildings at different heights
	var cdmx_bldgs := [
		[Vector3(-12.0, 4.0, -25.0), Vector3(3.0, 8.0, 3.0), Color("#374151")],
		[Vector3(-8.0, 6.0, -28.0), Vector3(2.5, 12.0, 2.5), Color("#4B5563")],
		[Vector3(-4.0, 3.0, -22.0), Vector3(2.0, 6.0, 2.0), Color("#6B7280")],
		[Vector3(14.0, 5.0, -26.0), Vector3(3.0, 10.0, 3.0), Color("#374151")],
		[Vector3(18.0, 3.5, -23.0), Vector3(2.5, 7.0, 2.5), Color("#4B5563")],
		[Vector3(-15.0, 2.5, -20.0), Vector3(2.0, 5.0, 2.0), Color("#6B7280")],
		[Vector3(10.0, 7.0, -30.0), Vector3(2.0, 14.0, 2.0), Color("#334155")],
	]
	for bd in cdmx_bldgs:
		var bldg := ProceduralMesh.create_box(bd[1], bd[2])
		bldg.position = bd[0]
		add_child(bldg)
	# Satellite dishes on rooftops
	for sd_pos in [Vector3(-12.0, 8.3, -25.0), Vector3(14.0, 10.3, -26.0), Vector3(-4.0, 6.3, -22.0)]:
		var dish := ProceduralMesh.create_sphere(0.5, 6, Color("#D1D5DB"))
		dish.position = sd_pos
		add_child(dish)
		var dish_arm := ProceduralMesh.create_cylinder(0.03, 0.6, 4, Color("#6B7280"))
		dish_arm.position = sd_pos + Vector3(0, -0.3, 0)
		add_child(dish_arm)
	_build_hazard()  # Rotating antenna

func _build_arena_rio() -> void:
	## Favela Rio — Tight close-quarters, colorful buildings, Cristo backdrop
	# Main platform (narrower — tight quarters)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(14.0, 0.5, 6.0), Color("#16A34A"))
	# Favela rooftop platforms (irregular heights)
	_add_one_way_platform(Vector3(-4.5, 1.5, 0), Vector3(3.0, 0.3, 3.0), Color("#DC2626"))
	_add_one_way_platform(Vector3(4.5, 1.0, 0), Vector3(2.5, 0.3, 2.5), Color("#2563EB"))
	_add_one_way_platform(Vector3(-1.5, 2.8, 0), Vector3(2.5, 0.3, 2.5), Color("#FCD34D"))
	_add_one_way_platform(Vector3(2.0, 3.5, 0), Vector3(2.0, 0.3, 2.0), Color("#A855F7"))
	# Colorful favela buildings (12 buildings at different heights and depths)
	var colors_favela := [Color("#DC2626"), Color("#2563EB"), Color("#FCD34D"), Color("#16A34A"), Color("#A855F7"),
		Color("#F97316"), Color("#EC4899"), Color("#06B6D4"), Color("#84CC16"), Color("#EF4444"), Color("#8B5CF6"), Color("#14B8A6")]
	var favela_data := [
		[Vector3(-6.0, 0.5, -3.0), Vector3(2.5, 3.0, 1.0)],
		[Vector3(-3.5, 0.8, -3.5), Vector3(2.2, 3.5, 1.0)],
		[Vector3(-1.0, 0.3, -3.0), Vector3(2.0, 2.5, 1.0)],
		[Vector3(1.5, 0.6, -3.3), Vector3(2.3, 3.2, 1.0)],
		[Vector3(4.0, 0.4, -3.0), Vector3(2.0, 2.8, 1.0)],
		[Vector3(6.5, 0.7, -3.5), Vector3(2.2, 3.4, 1.0)],
		[Vector3(-5.0, 1.5, -5.0), Vector3(2.5, 4.0, 1.0)],
		[Vector3(-2.0, 1.8, -5.5), Vector3(2.0, 4.5, 1.0)],
		[Vector3(1.0, 1.2, -5.0), Vector3(2.2, 3.5, 1.0)],
		[Vector3(3.5, 1.6, -5.3), Vector3(2.0, 4.2, 1.0)],
		[Vector3(6.0, 1.0, -5.0), Vector3(2.5, 3.0, 1.0)],
		[Vector3(-7.5, 0.3, -4.0), Vector3(1.8, 2.5, 1.0)],
	]
	for fi in range(favela_data.size()):
		var fd = favela_data[fi]
		var wall := ProceduralMesh.create_box(fd[1], colors_favela[fi])
		wall.position = fd[0]
		add_child(wall)
		# Windows on favela buildings
		for wr in range(int(fd[1].y) - 1):
			var fw := ProceduralMesh.create_box(Vector3(0.3, 0.25, 0.05), Color("#1F2937"))
			fw.position = fd[0] + Vector3(0.4, -fd[1].y / 2.0 + 0.8 + wr * 0.9, fd[1].z / 2.0 + 0.03)
			add_child(fw)
	# Clotheslines between buildings
	for cl_i in range(4):
		var cl := ProceduralMesh.create_cylinder(0.01, 5.0, 4, Color("#D1D5DB"))
		cl.position = Vector3(-4.0 + cl_i * 3.0, 2.5 + cl_i * 0.3, -3.5)
		cl.rotation_degrees.z = 90.0
		add_child(cl)
		# Hanging laundry
		for lj in range(3):
			var laundry_color: Color = colors_favela[(cl_i * 3 + lj) % colors_favela.size()]
			var laundry := ProceduralMesh.create_box(Vector3(0.25, 0.35, 0.04), laundry_color)
			laundry.position = Vector3(-5.0 + cl_i * 3.0 + lj * 1.5, 2.2 + cl_i * 0.3, -3.5)
			add_child(laundry)
	# Cable tangles (messy wires between buildings)
	for ct_i in range(6):
		var tangle := ProceduralMesh.create_cylinder(0.015, 4.0 + ct_i * 0.5, 4, Color.BLACK)
		tangle.position = Vector3(-5.0 + ct_i * 2.2, 2.0 + ct_i * 0.2, -4.0)
		tangle.rotation_degrees.z = 75.0 + ct_i * 8.0
		add_child(tangle)
	# Cristo Redentor backdrop (more detailed)
	var cristo_body := ProceduralMesh.create_box(Vector3(0.8, 4.0, 0.6), Color("#E5E7EB"))
	cristo_body.position = Vector3(0.0, 6.0, -25.0)
	add_child(cristo_body)
	var cristo_arms := ProceduralMesh.create_box(Vector3(5.0, 0.6, 0.4), Color("#E5E7EB"))
	cristo_arms.position = Vector3(0.0, 7.5, -25.0)
	add_child(cristo_arms)
	var cristo_head := ProceduralMesh.create_sphere(0.6, 6, Color("#E5E7EB"))
	cristo_head.position = Vector3(0.0, 8.5, -25.0)
	add_child(cristo_head)
	# Cristo face features
	var cristo_eyes_l := ProceduralMesh.create_sphere(0.08, 4, Color("#9CA3AF"))
	cristo_eyes_l.position = Vector3(-0.15, 8.55, -24.6)
	add_child(cristo_eyes_l)
	var cristo_eyes_r := ProceduralMesh.create_sphere(0.08, 4, Color("#9CA3AF"))
	cristo_eyes_r.position = Vector3(0.15, 8.55, -24.6)
	add_child(cristo_eyes_r)
	# Cristo hands (small boxes at arm ends)
	var cristo_hand_l := ProceduralMesh.create_box(Vector3(0.3, 0.4, 0.3), Color("#E5E7EB"))
	cristo_hand_l.position = Vector3(-2.7, 7.5, -25.0)
	add_child(cristo_hand_l)
	var cristo_hand_r := ProceduralMesh.create_box(Vector3(0.3, 0.4, 0.3), Color("#E5E7EB"))
	cristo_hand_r.position = Vector3(2.7, 7.5, -25.0)
	add_child(cristo_hand_r)
	# Cristo pedestal
	var pedestal := ProceduralMesh.create_box(Vector3(2.0, 1.5, 2.0), Color("#D1D5DB"))
	pedestal.position = Vector3(0.0, 3.5, -25.0)
	add_child(pedestal)
	var pedestal_base := ProceduralMesh.create_box(Vector3(3.0, 0.5, 3.0), Color("#9CA3AF"))
	pedestal_base.position = Vector3(0.0, 2.5, -25.0)
	add_child(pedestal_base)
	# Hill under Cristo
	var hill := ProceduralMesh.create_cone(8.0, 6.0, 6, Color("#166534"))
	hill.position = Vector3(0.0, 0.0, -25.0)
	add_child(hill)
	# Palm trees on hillside
	for pt_pos in [Vector3(-3.0, 2.5, -22.0), Vector3(4.0, 2.0, -23.0), Vector3(-5.0, 1.5, -21.0), Vector3(6.0, 1.0, -22.0)]:
		var pt_trunk := ProceduralMesh.create_cylinder(0.1, 3.0, 6, Color("#92400E"))
		pt_trunk.position = pt_pos
		pt_trunk.rotation_degrees.z = 8.0
		add_child(pt_trunk)
		var pt_fronds := ProceduralMesh.create_sphere(1.0, 6, Color("#22C55E"))
		pt_fronds.position = pt_pos + Vector3(0.2, 2.0, 0)
		add_child(pt_fronds)
	# Bird silhouettes (small dark triangles in sky)
	for bird_i in range(5):
		var bird_l := ProceduralMesh.create_cylinder(0.02, 0.4, 4, Color("#1F2937"))
		bird_l.position = Vector3(-3.0 + bird_i * 1.8, 10.0 + bird_i * 0.5, -18.0)
		bird_l.rotation_degrees.z = 30.0
		add_child(bird_l)
		var bird_r := ProceduralMesh.create_cylinder(0.02, 0.4, 4, Color("#1F2937"))
		bird_r.position = Vector3(-2.7 + bird_i * 1.8, 10.0 + bird_i * 0.5, -18.0)
		bird_r.rotation_degrees.z = -30.0
		add_child(bird_r)
	# Ocean visible in distance
	var ocean := ProceduralMesh.create_platform(50.0, 30.0, 0.1, Color("#0EA5E9"))
	ocean.position = Vector3(0, -1.0, -40.0)
	add_child(ocean)
	# Ocean horizon foam line
	var foam := ProceduralMesh.create_platform(50.0, 0.5, 0.05, Color("#BAE6FD"))
	foam.position = Vector3(0, -0.9, -25.0)
	add_child(foam)
	_build_hazard()

func _build_arena_dallas() -> void:
	## Data Center Dallas — Server room corridors, neon cyan LEDs
	# Main platform (dark industrial floor)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(16.0, 0.5, 8.0), Color("#1E293B"))
	# Server rack platforms
	_add_one_way_platform(Vector3(-5.0, 1.5, 0), Vector3(2.5, 0.3, 3.0), Color("#0F172A"))
	_add_one_way_platform(Vector3(5.0, 1.5, 0), Vector3(2.5, 0.3, 3.0), Color("#0F172A"))
	_add_one_way_platform(Vector3(0.0, 3.0, 0), Vector3(3.0, 0.3, 2.5), Color("#0F172A"))
	# Server racks — 16 racks in two rows (left and right)
	for side in [-1, 1]:
		for i in range(8):
			var rack := ProceduralMesh.create_box(Vector3(0.9, 3.0, 0.7), Color("#0F172A"))
			rack.position = Vector3(side * (2.0 + i * 1.1), 1.5, -2.8)
			add_child(rack)
			# Rack face panel
			var face := ProceduralMesh.create_box(Vector3(0.85, 2.8, 0.05), Color("#1E293B"))
			face.position = Vector3(side * (2.0 + i * 1.1), 1.5, -2.43)
			add_child(face)
			# Blinking LED lights (multiple rows)
			for j in range(5):
				var led_color: Color = Color("#06B6D4") if (i + j) % 3 != 0 else Color("#22C55E")
				if (i + j) % 7 == 0:
					led_color = Color("#F59E0B")
				var led := ProceduralMesh.create_sphere(0.03, 4, led_color)
				led.position = Vector3(side * (2.0 + i * 1.1) + 0.3, 0.5 + j * 0.55, -2.42)
				add_child(led)
				var led2 := ProceduralMesh.create_sphere(0.03, 4, Color("#06B6D4") if (i + j) % 2 == 0 else Color("#EF4444"))
				led2.position = Vector3(side * (2.0 + i * 1.1) + 0.15, 0.5 + j * 0.55, -2.42)
				add_child(led2)
	# Cable trays overhead
	for ct_i in range(4):
		var tray := ProceduralMesh.create_box(Vector3(16.0, 0.08, 0.4), Color("#6B7280"))
		tray.position = Vector3(0, 5.5, -2.0 + ct_i * 1.5)
		add_child(tray)
		for cb_i in range(3):
			var cable_color: Color = [Color("#2563EB"), Color("#F97316"), Color("#22C55E")][cb_i]
			var cable := ProceduralMesh.create_cylinder(0.025, 15.5, 4, cable_color)
			cable.position = Vector3(0, 5.55, -2.15 + ct_i * 1.5 + cb_i * 0.12)
			cable.rotation_degrees.z = 90.0
			add_child(cable)
	# Ceiling structure
	var ceiling := ProceduralMesh.create_platform(18.0, 10.0, 0.1, Color("#1E293B"))
	ceiling.position.y = 6.0
	add_child(ceiling)
	# Ceiling fluorescent lights
	for fl_i in range(6):
		var fl := ProceduralMesh.create_box(Vector3(0.15, 0.05, 2.0), Color("#F8FAFC"))
		fl.position = Vector3(-6.0 + fl_i * 2.5, 5.9, -1.0)
		add_child(fl)
	# Raised floor tiles
	for ft_x in range(8):
		for ft_z in range(4):
			var tile := ProceduralMesh.create_box(Vector3(1.8, 0.04, 1.8), Color("#334155"))
			tile.position = Vector3(-7.0 + ft_x * 2.0, 0.02, -3.0 + ft_z * 2.0)
			add_child(tile)
	# Fire suppression pipes (red, overhead)
	for fp_i in range(2):
		var pipe := ProceduralMesh.create_cylinder(0.05, 17.0, 6, Color("#DC2626"))
		pipe.position = Vector3(0, 5.2, -1.0 + fp_i * 3.0)
		pipe.rotation_degrees.z = 90.0
		add_child(pipe)
		for sp_i in range(6):
			var sprinkler := ProceduralMesh.create_sphere(0.06, 4, Color("#DC2626"))
			sprinkler.position = Vector3(-6.0 + sp_i * 2.5, 5.12, -1.0 + fp_i * 3.0)
			add_child(sprinkler)
	# Cooling vents with grates
	for cv_i in range(3):
		var vent := ProceduralMesh.create_box(Vector3(1.5, 0.8, 0.1), Color("#4B5563"))
		vent.position = Vector3(-5.0 + cv_i * 5.0, 1.0, -3.3)
		add_child(vent)
		for gl_i in range(4):
			var grate := ProceduralMesh.create_box(Vector3(1.3, 0.03, 0.05), Color("#1E293B"))
			grate.position = Vector3(-5.0 + cv_i * 5.0, 0.7 + gl_i * 0.2, -3.24)
			add_child(grate)
	# UPS battery cabinets
	for ups_i in range(3):
		var ups := ProceduralMesh.create_box(Vector3(1.5, 2.0, 1.0), Color("#1F2937"))
		ups.position = Vector3(-4.0 + ups_i * 4.0, 1.0, 3.0)
		add_child(ups)
		var ups_panel := ProceduralMesh.create_box(Vector3(0.6, 0.4, 0.05), Color("#0F172A"))
		ups_panel.position = Vector3(-4.0 + ups_i * 4.0, 1.5, 2.47)
		add_child(ups_panel)
		var ups_led := ProceduralMesh.create_sphere(0.04, 4, Color("#22C55E"))
		ups_led.position = Vector3(-4.0 + ups_i * 4.0 + 0.2, 1.6, 2.46)
		add_child(ups_led)
	# Monitoring screens on walls
	for ms_i in range(4):
		var screen := ProceduralMesh.create_box(Vector3(1.2, 0.8, 0.05), Color("#0F172A"))
		screen.position = Vector3(-5.0 + ms_i * 3.5, 3.5, -3.3)
		add_child(screen)
		var screen_glow := ProceduralMesh.create_box(Vector3(1.0, 0.6, 0.02), Color("#06B6D4").darkened(0.5))
		screen_glow.position = Vector3(-5.0 + ms_i * 3.5, 3.5, -3.26)
		add_child(screen_glow)
		for sg_i in range(3):
			var graph := ProceduralMesh.create_box(Vector3(0.8, 0.02, 0.01), Color("#06B6D4"))
			graph.position = Vector3(-5.0 + ms_i * 3.5, 3.25 + sg_i * 0.2, -3.24)
			add_child(graph)
	# Neon floor strips
	for i in range(5):
		var strip := ProceduralMesh.create_box(Vector3(16.0, 0.02, 0.08), Color("#06B6D4"))
		strip.position = Vector3(0, 0.01, -3.0 + i * 1.5)
		add_child(strip)
	_build_hazard()

func _build_arena_bogota() -> void:
	## Selva Bogota — Jungle canopy with relay towers, foliage
	# Main platform (mossy stone)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(15.0, 0.5, 7.0), Color("#166534"))
	# Tree platforms
	_add_one_way_platform(Vector3(-5.0, 2.5, 0), Vector3(3.0, 0.3, 2.5), Color("#15803D"))
	_add_one_way_platform(Vector3(5.0, 3.0, 0), Vector3(3.0, 0.3, 2.5), Color("#15803D"))
	_add_one_way_platform(Vector3(0.0, 4.5, 0), Vector3(2.5, 0.3, 2.0), Color("#15803D"))
	# Trees (8+ with varying sizes)
	var tree_data := [
		[Vector3(-7.0, 4.5, -3.0), 0.35, 9.0, 3.0],
		[Vector3(-4.0, 3.5, -4.0), 0.25, 7.0, 2.0],
		[Vector3(-2.0, 4.0, -3.0), 0.3, 8.0, 2.5],
		[Vector3(0.5, 3.0, -5.0), 0.2, 6.0, 1.8],
		[Vector3(3.0, 4.5, -3.0), 0.3, 9.0, 2.8],
		[Vector3(5.5, 3.5, -4.5), 0.25, 7.0, 2.2],
		[Vector3(7.5, 4.0, -3.5), 0.3, 8.0, 2.5],
		[Vector3(-5.5, 3.0, -5.5), 0.2, 6.0, 1.8],
		[Vector3(1.5, 5.0, -6.0), 0.35, 10.0, 3.0],
	]
	for td in tree_data:
		var trunk := ProceduralMesh.create_cylinder(td[1], td[2], 6, Color("#78350F"))
		trunk.position = td[0]
		add_child(trunk)
		var canopy := ProceduralMesh.create_sphere(td[3], 6, Color("#166534"))
		canopy.position = td[0] + Vector3(0, td[2] / 2.0 + td[3] * 0.6, 0)
		add_child(canopy)
		# Secondary canopy layer (lighter green)
		var canopy2 := ProceduralMesh.create_sphere(td[3] * 0.7, 6, Color("#22C55E"))
		canopy2.position = td[0] + Vector3(td[3] * 0.3, td[2] / 2.0 + td[3] * 0.8, 0)
		add_child(canopy2)
	# Hanging vines (10+)
	for vi in range(12):
		var vine_len: float = 2.0 + fmod(vi * 1.7, 3.0)
		var vine := ProceduralMesh.create_cylinder(0.02, vine_len, 4, Color("#22C55E"))
		vine.position = Vector3(-6.0 + vi * 1.2, 6.5 + fmod(vi * 0.7, 1.5), -2.5 - fmod(vi * 0.5, 2.0))
		add_child(vine)
		# Vine curl at bottom
		var curl := ProceduralMesh.create_sphere(0.06, 4, Color("#16A34A"))
		curl.position = vine.position + Vector3(0, -vine_len / 2.0, 0)
		add_child(curl)
	# Orchid flowers (small colored spheres on trees)
	var orchid_colors := [Color("#EC4899"), Color("#A855F7"), Color("#F97316"), Color("#FCD34D"), Color("#DC2626"),
		Color("#F472B6"), Color("#C084FC")]
	for oi in range(7):
		var orchid := ProceduralMesh.create_sphere(0.12, 4, orchid_colors[oi])
		orchid.position = tree_data[oi][0] + Vector3(0.3, tree_data[oi][2] * 0.3, 0.2)
		add_child(orchid)
		# Second orchid cluster
		var orchid2 := ProceduralMesh.create_sphere(0.08, 4, orchid_colors[(oi + 3) % orchid_colors.size()])
		orchid2.position = tree_data[oi][0] + Vector3(-0.2, tree_data[oi][2] * 0.5, 0.15)
		add_child(orchid2)
	# Fallen logs as obstacles
	var log1 := ProceduralMesh.create_cylinder(0.2, 3.0, 6, Color("#78350F").darkened(0.2))
	log1.position = Vector3(-3.0, 0.2, 1.5)
	log1.rotation_degrees.z = 90.0
	add_child(log1)
	var log2 := ProceduralMesh.create_cylinder(0.25, 2.5, 6, Color("#78350F").darkened(0.15))
	log2.position = Vector3(4.0, 0.2, 2.0)
	log2.rotation_degrees.z = 85.0
	add_child(log2)
	# Moss on logs
	var moss1 := ProceduralMesh.create_sphere(0.3, 4, Color("#166534"))
	moss1.position = Vector3(-3.0, 0.4, 1.5)
	add_child(moss1)
	# River/stream below (blue plane)
	var river := ProceduralMesh.create_platform(20.0, 2.0, 0.05, Color("#0EA5E9").darkened(0.3))
	river.position = Vector3(0, -3.0, 0)
	add_child(river)
	# River banks
	var bank_l := ProceduralMesh.create_platform(20.0, 0.5, 0.08, Color("#78350F"))
	bank_l.position = Vector3(0, -2.95, -1.1)
	add_child(bank_l)
	var bank_r := ProceduralMesh.create_platform(20.0, 0.5, 0.08, Color("#78350F"))
	bank_r.position = Vector3(0, -2.95, 1.1)
	add_child(bank_r)
	# Mist layers (more layers)
	for i in range(4):
		var opacity: float = 0.06 + i * 0.03
		var mist := ProceduralMesh.create_platform(22.0, 14.0, 0.02, Color(0.8, 0.9, 0.8, opacity))
		mist.position = Vector3(0, 0.3 + i * 1.5, -4.0 - i * 1.0)
		add_child(mist)
	# Relay tower with equipment boxes
	_build_tower(Vector3(0.0, 0.0, -8.0), 12.0, Color("#6B7280"), Color("#A3E635"))
	# Equipment boxes at tower base
	for eq_i in range(3):
		var eq_box := ProceduralMesh.create_box(Vector3(0.6, 0.5, 0.4), Color("#374151"))
		eq_box.position = Vector3(-0.8 + eq_i * 0.8, 0.25, -8.0)
		add_child(eq_box)
		var eq_led := ProceduralMesh.create_sphere(0.03, 4, Color("#A3E635"))
		eq_led.position = Vector3(-0.8 + eq_i * 0.8, 0.4, -7.78)
		add_child(eq_led)
	# Monkeys (small brown spheres on branches)
	var monkey_positions := [
		Vector3(-6.5, 7.0, -3.0), Vector3(3.5, 7.5, -3.0), Vector3(7.0, 6.5, -3.5),
		Vector3(-1.5, 8.0, -3.0), Vector3(5.0, 6.0, -4.5),
	]
	for mp in monkey_positions:
		# Monkey body
		var m_body := ProceduralMesh.create_sphere(0.2, 4, Color("#92400E"))
		m_body.position = mp
		add_child(m_body)
		# Monkey head
		var m_head := ProceduralMesh.create_sphere(0.12, 4, Color("#A16207"))
		m_head.position = mp + Vector3(0.1, 0.2, 0)
		add_child(m_head)
		# Monkey tail (small cylinder)
		var m_tail := ProceduralMesh.create_cylinder(0.02, 0.4, 4, Color("#92400E"))
		m_tail.position = mp + Vector3(-0.15, 0.0, 0)
		m_tail.rotation_degrees.z = 45.0
		add_child(m_tail)
	_build_hazard()

func _build_arena_buenos_aires() -> void:
	## Pampa Buenos Aires — Wide open field, long-range towers, Obelisco
	# Wide main platform (open pampa)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(20.0, 0.5, 10.0), Color("#78716C"))
	# Distant elevated platforms (far apart for long-range combat)
	_add_one_way_platform(Vector3(-7.0, 1.5, 0), Vector3(3.0, 0.3, 3.0), Color("#57534E"))
	_add_one_way_platform(Vector3(7.0, 1.5, 0), Vector3(3.0, 0.3, 3.0), Color("#57534E"))
	# Multiple long-range towers with cables between them
	_build_tower(Vector3(-8.0, 0.0, -4.0), 8.0, Color("#9CA3AF"), Color("#F59E0B"))
	_build_tower(Vector3(8.0, 0.0, -4.0), 8.0, Color("#9CA3AF"), Color("#F59E0B"))
	_build_tower(Vector3(0.0, 0.0, -6.0), 10.0, Color("#9CA3AF"), Color("#F59E0B"))
	_build_tower(Vector3(-14.0, 0.0, -8.0), 6.0, Color("#9CA3AF"), Color("#F59E0B"))
	_build_tower(Vector3(14.0, 0.0, -8.0), 6.0, Color("#9CA3AF"), Color("#F59E0B"))
	# Cables between all towers
	var cable_pairs := [
		[Vector3(-8.0, 7.5, -4.0), Vector3(0.0, 9.5, -6.0)],
		[Vector3(0.0, 9.5, -6.0), Vector3(8.0, 7.5, -4.0)],
		[Vector3(-14.0, 5.5, -8.0), Vector3(-8.0, 7.5, -4.0)],
		[Vector3(8.0, 7.5, -4.0), Vector3(14.0, 5.5, -8.0)],
	]
	for cp in cable_pairs:
		var dist: float = cp[0].distance_to(cp[1])
		var mid: Vector3 = (cp[0] + cp[1]) / 2.0
		var cb := ProceduralMesh.create_cylinder(0.02, dist, 4, Color.BLACK)
		cb.position = mid
		var dir: Vector3 = (cp[1] - cp[0]).normalized()
		cb.rotation_degrees.z = rad_to_deg(atan2(dir.y, dir.x)) + 90.0
		add_child(cb)
	# Golden grass (more patches)
	for i in range(14):
		var grass := ProceduralMesh.create_platform(3.0, 2.0, 0.05, Color("#FDE68A"))
		grass.position = Vector3(-9.0 + i * 1.5, 0.03, 2.5 + fmod(i * 1.3, 3.0))
		add_child(grass)
	# Darker grass patches for variation
	for i in range(8):
		var dg := ProceduralMesh.create_platform(2.5, 1.5, 0.04, Color("#D4A017"))
		dg.position = Vector3(-8.0 + i * 2.5, 0.04, 4.0 + fmod(i * 0.9, 2.0))
		add_child(dg)
	# Fence posts with wire
	for fp_i in range(10):
		var post := ProceduralMesh.create_cylinder(0.04, 1.2, 4, Color("#78350F"))
		post.position = Vector3(-9.0 + fp_i * 2.0, 0.6, 4.5)
		add_child(post)
	# Fence wire
	for fw_i in range(2):
		var wire := ProceduralMesh.create_cylinder(0.01, 18.0, 4, Color("#6B7280"))
		wire.position = Vector3(0, 0.5 + fw_i * 0.4, 4.5)
		wire.rotation_degrees.z = 90.0
		add_child(wire)
	# Windmill/molino in background
	var molino_pole := ProceduralMesh.create_cylinder(0.1, 6.0, 6, Color("#6B7280"))
	molino_pole.position = Vector3(-12.0, 3.0, -12.0)
	add_child(molino_pole)
	var molino_hub := ProceduralMesh.create_sphere(0.3, 6, Color("#9CA3AF"))
	molino_hub.position = Vector3(-12.0, 6.2, -12.0)
	add_child(molino_hub)
	# Windmill blades (4 flat rectangles)
	for bl_i in range(4):
		var blade := ProceduralMesh.create_box(Vector3(0.2, 2.0, 0.05), Color("#D1D5DB"))
		blade.position = Vector3(-12.0, 6.2, -12.0)
		blade.rotation_degrees.z = bl_i * 45.0
		add_child(blade)
	# Windmill water tank
	var wm_tank := ProceduralMesh.create_cylinder(0.8, 0.6, 8, Color("#374151"))
	wm_tank.position = Vector3(-11.0, 0.3, -11.5)
	add_child(wm_tank)
	# Gaucho hut
	var hut_walls := ProceduralMesh.create_box(Vector3(2.5, 1.8, 2.0), Color("#92400E"))
	hut_walls.position = Vector3(12.0, 0.9, -10.0)
	add_child(hut_walls)
	var hut_roof := ProceduralMesh.create_cone(2.0, 1.2, 4, Color("#78350F"))
	hut_roof.position = Vector3(12.0, 2.4, -10.0)
	add_child(hut_roof)
	var hut_door := ProceduralMesh.create_box(Vector3(0.6, 1.2, 0.05), Color("#78350F").darkened(0.3))
	hut_door.position = Vector3(12.0, 0.6, -8.98)
	add_child(hut_door)
	# Hut window
	var hut_win := ProceduralMesh.create_box(Vector3(0.4, 0.4, 0.05), Color("#FDE68A"))
	hut_win.position = Vector3(12.8, 1.2, -8.98)
	add_child(hut_win)
	# Distant city skyline (Buenos Aires)
	var skyline_data := [
		[Vector3(-6.0, 3.0, -28.0), Vector3(2.0, 6.0, 1.5)],
		[Vector3(-3.0, 4.0, -30.0), Vector3(1.5, 8.0, 1.5)],
		[Vector3(-1.0, 2.5, -27.0), Vector3(2.0, 5.0, 1.5)],
		[Vector3(2.0, 3.5, -29.0), Vector3(1.8, 7.0, 1.5)],
		[Vector3(5.0, 2.0, -26.0), Vector3(2.5, 4.0, 1.5)],
		[Vector3(7.0, 3.0, -28.0), Vector3(1.5, 6.0, 1.5)],
	]
	for sd in skyline_data:
		var bldg := ProceduralMesh.create_box(sd[1], Color("#6B7280").darkened(0.3))
		bldg.position = sd[0]
		add_child(bldg)
	# Obelisco (more detailed with base plaza)
	var obelisco := ProceduralMesh.create_box(Vector3(0.8, 12.0, 0.8), Color("#E5E7EB"))
	obelisco.position = Vector3(0.0, 6.0, -22.0)
	add_child(obelisco)
	var obelisco_tip := ProceduralMesh.create_cone(0.5, 1.5, 4, Color("#E5E7EB"))
	obelisco_tip.position = Vector3(0.0, 12.5, -22.0)
	add_child(obelisco_tip)
	# Obelisco base plaza
	var plaza := ProceduralMesh.create_platform(6.0, 6.0, 0.15, Color("#D1D5DB"))
	plaza.position = Vector3(0.0, -0.1, -22.0)
	add_child(plaza)
	# Plaza inner ring
	var plaza_inner := ProceduralMesh.create_platform(3.0, 3.0, 0.1, Color("#9CA3AF"))
	plaza_inner.position = Vector3(0.0, 0.0, -22.0)
	add_child(plaza_inner)
	# Obelisco window slits
	for ow_i in range(5):
		var slit := ProceduralMesh.create_box(Vector3(0.1, 0.5, 0.05), Color("#9CA3AF"))
		slit.position = Vector3(0.0, 2.0 + ow_i * 2.0, -21.58)
		add_child(slit)
	# Argentine flag color accents (celeste y blanco stripes on platform edge)
	var flag_celeste := ProceduralMesh.create_box(Vector3(20.0, 0.08, 0.15), Color("#75AADB"))
	flag_celeste.position = Vector3(0, 0.02, -5.0)
	add_child(flag_celeste)
	var flag_white := ProceduralMesh.create_box(Vector3(20.0, 0.08, 0.15), Color.WHITE)
	flag_white.position = Vector3(0, 0.02, -4.8)
	add_child(flag_white)
	var flag_celeste2 := ProceduralMesh.create_box(Vector3(20.0, 0.08, 0.15), Color("#75AADB"))
	flag_celeste2.position = Vector3(0, 0.02, -4.6)
	add_child(flag_celeste2)
	_build_hazard()

func _build_arena_miami() -> void:
	## Beach Miami — Beachfront + hotel rooftop, neon sunset
	# Beach platform (sand colored)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(16.0, 0.5, 8.0), Color("#FDE68A"))
	# Hotel rooftop platform (elevated right)
	_add_one_way_platform(Vector3(5.0, 2.5, 0), Vector3(4.0, 0.3, 3.5), Color("#F472B6"))
	# Pool deck platform (left)
	_add_one_way_platform(Vector3(-5.0, 1.5, 0), Vector3(3.5, 0.3, 3.0), Color("#38BDF8"))
	# Hotel building backdrop (main)
	var hotel := ProceduralMesh.create_box(Vector3(5.0, 8.0, 3.0), Color("#F9A8D4"))
	hotel.position = Vector3(5.0, 4.0, -4.0)
	add_child(hotel)
	# Hotel windows (more rows)
	for row in range(5):
		for col in range(4):
			var win := ProceduralMesh.create_box(Vector3(0.5, 0.4, 0.1), Color("#38BDF8"))
			win.position = Vector3(3.2 + col * 1.1, 1.5 + row * 1.4, -2.45)
			add_child(win)
	# Pool with blue water (on pool deck)
	var pool := ProceduralMesh.create_box(Vector3(2.5, 0.15, 1.8), Color("#0EA5E9"))
	pool.position = Vector3(-5.0, 1.7, 0.0)
	add_child(pool)
	# Pool edge
	var pool_edge := ProceduralMesh.create_box(Vector3(2.8, 0.08, 2.1), Color("#E5E7EB"))
	pool_edge.position = Vector3(-5.0, 1.62, 0.0)
	add_child(pool_edge)
	# Lounge chairs by pool
	for lc_i in range(3):
		var chair_base := ProceduralMesh.create_box(Vector3(0.4, 0.08, 0.8), Color("#F8FAFC"))
		chair_base.position = Vector3(-6.5, 1.68, -0.8 + lc_i * 0.9)
		add_child(chair_base)
		var chair_back := ProceduralMesh.create_box(Vector3(0.4, 0.4, 0.08), Color("#F8FAFC"))
		chair_back.position = Vector3(-6.5, 1.88, -0.4 + lc_i * 0.9)
		chair_back.rotation_degrees.x = -30.0
		add_child(chair_back)
	# Bar counter
	var bar := ProceduralMesh.create_box(Vector3(1.8, 0.8, 0.5), Color("#78350F"))
	bar.position = Vector3(-3.5, 2.0, 1.2)
	add_child(bar)
	# Bar stools
	for bs_i in range(3):
		var stool := ProceduralMesh.create_cylinder(0.12, 0.5, 6, Color("#6B7280"))
		stool.position = Vector3(-4.1 + bs_i * 0.6, 1.85, 1.6)
		add_child(stool)
		var seat := ProceduralMesh.create_cylinder(0.15, 0.05, 6, Color("#DC2626"))
		seat.position = Vector3(-4.1 + bs_i * 0.6, 2.12, 1.6)
		add_child(seat)
	# Lifeguard tower
	var lg_legs_l := ProceduralMesh.create_cylinder(0.06, 3.0, 4, Color("#FDE68A").darkened(0.2))
	lg_legs_l.position = Vector3(8.0, 1.5, 1.0)
	add_child(lg_legs_l)
	var lg_legs_r := ProceduralMesh.create_cylinder(0.06, 3.0, 4, Color("#FDE68A").darkened(0.2))
	lg_legs_r.position = Vector3(8.8, 1.5, 1.0)
	add_child(lg_legs_r)
	var lg_seat := ProceduralMesh.create_box(Vector3(1.2, 0.6, 0.8), Color("#F97316"))
	lg_seat.position = Vector3(8.4, 3.2, 1.0)
	add_child(lg_seat)
	var lg_roof := ProceduralMesh.create_box(Vector3(1.5, 0.08, 1.0), Color("#F97316"))
	lg_roof.position = Vector3(8.4, 3.8, 1.0)
	add_child(lg_roof)
	# Surfboards leaning on wall
	for sb_i in range(3):
		var sb_color: Color = [Color("#06B6D4"), Color("#F97316"), Color("#EC4899")][sb_i]
		var surfboard := ProceduralMesh.create_box(Vector3(0.3, 2.0, 0.06), sb_color)
		surfboard.position = Vector3(7.0 + sb_i * 0.5, 1.2, -2.4)
		surfboard.rotation_degrees.z = -10.0 + sb_i * 5.0
		add_child(surfboard)
	# Neon signs (colored glowing boxes on hotel)
	var neon_colors := [Color("#F472B6"), Color("#06B6D4"), Color("#A855F7"), Color("#22C55E")]
	for ns_i in range(4):
		var neon := ProceduralMesh.create_box(Vector3(0.8, 0.3, 0.08), neon_colors[ns_i])
		neon.position = Vector3(3.5 + ns_i * 1.0, 7.5, -2.45)
		add_child(neon)
	# "MIAMI" neon sign
	var miami_sign := ProceduralMesh.create_box(Vector3(3.0, 0.5, 0.08), Color("#F472B6"))
	miami_sign.position = Vector3(5.0, 8.5, -2.45)
	add_child(miami_sign)
	# Palm trees (6+)
	var palm_positions := [-8.0, -5.0, -2.0, 2.0, 7.5, 9.5]
	for px in palm_positions:
		var trunk := ProceduralMesh.create_cylinder(0.15, 4.0, 6, Color("#92400E"))
		trunk.position = Vector3(px, 2.0, -1.5)
		trunk.rotation_degrees.z = 5.0 + fmod(px * 3.0, 8.0) - 4.0
		add_child(trunk)
		var fronds := ProceduralMesh.create_sphere(1.2, 6, Color("#22C55E"))
		fronds.position = Vector3(px + 0.2, 4.5, -1.5)
		add_child(fronds)
		# Coconuts
		var coconut := ProceduralMesh.create_sphere(0.1, 4, Color("#92400E"))
		coconut.position = Vector3(px + 0.3, 3.8, -1.3)
		add_child(coconut)
	# Ocean backdrop
	var ocean := ProceduralMesh.create_platform(50.0, 35.0, 0.1, Color("#0EA5E9"))
	ocean.position = Vector3(0, -0.5, -18.0)
	add_child(ocean)
	# Ocean wave lines
	for wv_i in range(3):
		var wave := ProceduralMesh.create_platform(50.0, 0.3, 0.05, Color("#BAE6FD"))
		wave.position = Vector3(0, -0.4, -5.0 - wv_i * 4.0)
		add_child(wave)
	# Cruise ship in distance
	var ship_hull := ProceduralMesh.create_box(Vector3(5.0, 1.2, 1.5), Color("#F8FAFC"))
	ship_hull.position = Vector3(-15.0, 0.5, -30.0)
	add_child(ship_hull)
	var ship_upper := ProceduralMesh.create_box(Vector3(3.5, 0.8, 1.2), Color("#E5E7EB"))
	ship_upper.position = Vector3(-15.0, 1.5, -30.0)
	add_child(ship_upper)
	var ship_funnel := ProceduralMesh.create_cylinder(0.2, 0.8, 6, Color("#DC2626"))
	ship_funnel.position = Vector3(-14.0, 2.3, -30.0)
	add_child(ship_funnel)
	# Ship windows
	for sw_i in range(6):
		var sw := ProceduralMesh.create_sphere(0.06, 4, Color("#38BDF8"))
		sw.position = Vector3(-16.5 + sw_i * 0.7, 0.5, -29.24)
		add_child(sw)
	# Jet ski on water
	var jetski := ProceduralMesh.create_box(Vector3(0.6, 0.3, 0.3), Color("#F97316"))
	jetski.position = Vector3(10.0, -0.2, -8.0)
	add_child(jetski)
	var jetski_seat := ProceduralMesh.create_box(Vector3(0.3, 0.2, 0.2), Color("#1F2937"))
	jetski_seat.position = Vector3(10.1, 0.0, -8.0)
	add_child(jetski_seat)
	_build_hazard()

func _build_arena_wispa() -> void:
	## WISPA Convention Center — Vendor booths as platforms, stage, event lighting
	# Main convention floor
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(18.0, 0.5, 9.0), Color("#1D4ED8"))
	# Vendor booth platforms
	_add_one_way_platform(Vector3(-5.5, 1.5, 0), Vector3(3.5, 0.3, 3.0), Color("#1E40AF"))
	_add_one_way_platform(Vector3(5.5, 1.5, 0), Vector3(3.5, 0.3, 3.0), Color("#1E40AF"))
	# Stage platform (center elevated)
	_add_one_way_platform(Vector3(0, 3.0, 0), Vector3(5.0, 0.4, 3.5), Color("#3B82F6"))
	# 8 vendor booth walls with different brand colors
	var booth_colors := [Color("#1E40AF"), Color("#3B82F6"), Color("#7C3AED"), Color("#059669"),
		Color("#DC2626"), Color("#F59E0B"), Color("#06B6D4"), Color("#EC4899")]
	var booth_names_colors := [Color("#F8FAFC"), Color("#FDE68A"), Color("#A5F3FC"), Color("#BBF7D0"),
		Color("#FECDD3"), Color("#FDE68A"), Color("#E0F2FE"), Color("#FCE7F3")]
	for i in range(8):
		var bx: float = -7.0 + i * 2.2
		var booth := ProceduralMesh.create_box(Vector3(1.8, 2.5, 0.5), booth_colors[i])
		booth.position = Vector3(bx, 1.25, -3.5)
		add_child(booth)
		# Banner on top
		var banner := ProceduralMesh.create_box(Vector3(2.0, 0.5, 0.08), booth_names_colors[i])
		banner.position = Vector3(bx, 2.75, -3.5)
		add_child(banner)
		# Table in front of booth
		var table := ProceduralMesh.create_box(Vector3(1.5, 0.6, 0.6), Color("#E5E7EB"))
		table.position = Vector3(bx, 0.3, -2.8)
		add_child(table)
		# Brochures/items on table (small colored boxes)
		for bri in range(2):
			var brochure := ProceduralMesh.create_box(Vector3(0.2, 0.08, 0.15), booth_colors[i].lightened(0.3))
			brochure.position = Vector3(bx - 0.3 + bri * 0.5, 0.65, -2.8)
			add_child(brochure)
	# Registration desk (near entrance area)
	var reg_desk := ProceduralMesh.create_box(Vector3(3.0, 1.0, 0.8), Color("#1E293B"))
	reg_desk.position = Vector3(-7.0, 0.5, 3.5)
	add_child(reg_desk)
	# Registration sign
	var reg_sign := ProceduralMesh.create_box(Vector3(2.5, 0.5, 0.05), Color("#3B82F6"))
	reg_sign.position = Vector3(-7.0, 1.3, 3.1)
	add_child(reg_sign)
	# Badge printer (small box on desk)
	var badge_printer := ProceduralMesh.create_box(Vector3(0.4, 0.25, 0.3), Color("#374151"))
	badge_printer.position = Vector3(-7.5, 1.15, 3.5)
	add_child(badge_printer)
	# Printer status LED
	var printer_led := ProceduralMesh.create_sphere(0.03, 4, Color("#22C55E"))
	printer_led.position = Vector3(-7.5, 1.3, 3.34)
	add_child(printer_led)
	# Badge stack
	var badges := ProceduralMesh.create_box(Vector3(0.3, 0.15, 0.2), Color("#F8FAFC"))
	badges.position = Vector3(-6.5, 1.08, 3.5)
	add_child(badges)
	# Big projection screen backdrop
	var screen := ProceduralMesh.create_box(Vector3(10.0, 5.0, 0.2), Color("#0F172A"))
	screen.position = Vector3(0, 5.0, -5.0)
	add_child(screen)
	# Animated glow border on screen
	var glow_top := ProceduralMesh.create_box(Vector3(10.2, 0.12, 0.1), Color("#06B6D4"))
	glow_top.position = Vector3(0, 7.55, -4.88)
	add_child(glow_top)
	var glow_bot := ProceduralMesh.create_box(Vector3(10.2, 0.12, 0.1), Color("#06B6D4"))
	glow_bot.position = Vector3(0, 2.45, -4.88)
	add_child(glow_bot)
	var glow_l := ProceduralMesh.create_box(Vector3(0.12, 5.2, 0.1), Color("#06B6D4"))
	glow_l.position = Vector3(-5.05, 5.0, -4.88)
	add_child(glow_l)
	var glow_r := ProceduralMesh.create_box(Vector3(0.12, 5.2, 0.1), Color("#06B6D4"))
	glow_r.position = Vector3(5.05, 5.0, -4.88)
	add_child(glow_r)
	# SIGNAL SMASH on screen (colored accent bars)
	var bar1 := ProceduralMesh.create_box(Vector3(4.0, 0.3, 0.1), Color("#06B6D4"))
	bar1.position = Vector3(-1.5, 6.5, -4.85)
	add_child(bar1)
	var bar2 := ProceduralMesh.create_box(Vector3(3.5, 0.3, 0.1), Color("#F59E0B"))
	bar2.position = Vector3(1.5, 6.0, -4.85)
	add_child(bar2)
	# Screen content lines
	for scl_i in range(4):
		var scl := ProceduralMesh.create_box(Vector3(3.0 + scl_i * 0.5, 0.15, 0.05), Color("#3B82F6"))
		scl.position = Vector3(0, 4.0 + scl_i * 0.5, -4.88)
		add_child(scl)
	# Balloon decorations (colored spheres floating)
	var balloon_colors := [Color("#DC2626"), Color("#3B82F6"), Color("#22C55E"), Color("#F59E0B"),
		Color("#A855F7"), Color("#EC4899")]
	for bi in range(6):
		var balloon := ProceduralMesh.create_sphere(0.3, 6, balloon_colors[bi])
		balloon.position = Vector3(-6.0 + bi * 2.8, 7.0 + fmod(bi * 0.7, 1.5), -1.0 + fmod(bi * 0.5, 2.0))
		add_child(balloon)
		# Balloon string
		var bstr := ProceduralMesh.create_cylinder(0.01, 1.5, 4, Color("#D1D5DB"))
		bstr.position = balloon.position + Vector3(0, -1.0, 0)
		add_child(bstr)
	# Floor markings (aisle lines)
	for fm_i in range(3):
		var fl_mark := ProceduralMesh.create_box(Vector3(0.1, 0.02, 9.0), Color("#F59E0B"))
		fl_mark.position = Vector3(-4.0 + fm_i * 4.0, 0.02, 0)
		add_child(fl_mark)
	# Cross aisle marks
	for fm_i in range(2):
		var fl_cross := ProceduralMesh.create_box(Vector3(18.0, 0.02, 0.1), Color("#F59E0B"))
		fl_cross.position = Vector3(0, 0.02, -2.0 + fm_i * 4.0)
		add_child(fl_cross)
	# Swag table (right side)
	var swag_table := ProceduralMesh.create_box(Vector3(2.5, 0.7, 0.8), Color("#E5E7EB"))
	swag_table.position = Vector3(7.5, 0.35, 3.0)
	add_child(swag_table)
	# Swag items (t-shirts, stickers — small colored boxes)
	var swag_colors := [Color("#3B82F6"), Color("#DC2626"), Color("#22C55E"), Color("#F59E0B")]
	for sw_i in range(4):
		var swag := ProceduralMesh.create_box(Vector3(0.35, 0.15, 0.25), swag_colors[sw_i])
		swag.position = Vector3(6.8 + sw_i * 0.5, 0.78, 3.0)
		add_child(swag)
	# Coffee station
	var coffee_table := ProceduralMesh.create_box(Vector3(1.8, 0.7, 0.6), Color("#78350F"))
	coffee_table.position = Vector3(7.5, 0.35, 1.0)
	add_child(coffee_table)
	# Coffee machine
	var coffee_machine := ProceduralMesh.create_box(Vector3(0.4, 0.5, 0.3), Color("#1F2937"))
	coffee_machine.position = Vector3(7.2, 0.95, 1.0)
	add_child(coffee_machine)
	# Coffee cups
	for cc_i in range(3):
		var cup := ProceduralMesh.create_cylinder(0.06, 0.12, 6, Color("#F8FAFC"))
		cup.position = Vector3(7.6 + cc_i * 0.25, 0.78, 1.0)
		add_child(cup)
	# Networking lounge area (back right)
	for ch_i in range(4):
		var chair := ProceduralMesh.create_box(Vector3(0.5, 0.5, 0.5), Color("#6B7280"))
		chair.position = Vector3(5.5 + (ch_i % 2) * 1.5, 0.25, 3.5 + int(ch_i / 2) * 1.2)
		add_child(chair)
		var cushion := ProceduralMesh.create_box(Vector3(0.45, 0.08, 0.45), Color("#3B82F6"))
		cushion.position = Vector3(5.5 + (ch_i % 2) * 1.5, 0.54, 3.5 + int(ch_i / 2) * 1.2)
		add_child(cushion)
	# Small coffee table in lounge
	var lounge_table := ProceduralMesh.create_cylinder(0.4, 0.4, 6, Color("#374151"))
	lounge_table.position = Vector3(6.25, 0.2, 4.1)
	add_child(lounge_table)
	# Spotlights (colored spheres above)
	for i in range(7):
		var spot_color: Color = [Color("#FBBF24"), Color("#F472B6"), Color("#06B6D4"), Color("#FBBF24"),
			Color("#A855F7"), Color("#22C55E"), Color("#FBBF24")][i]
		var spot := ProceduralMesh.create_sphere(0.2, 6, spot_color)
		spot.position = Vector3(-6.0 + i * 2.0, 8.0, -2.0)
		add_child(spot)
	# Convention ceiling
	var conv_ceiling := ProceduralMesh.create_platform(20.0, 12.0, 0.1, Color("#1E293B"))
	conv_ceiling.position.y = 9.0
	add_child(conv_ceiling)
	# Ceiling trusses
	for tr_i in range(4):
		var truss := ProceduralMesh.create_box(Vector3(20.0, 0.15, 0.15), Color("#6B7280"))
		truss.position = Vector3(0, 8.5, -3.0 + tr_i * 2.5)
		add_child(truss)
	_build_hazard()

func _build_tower(pos: Vector3, height: float, color: Color, accent: Color) -> void:
	# Main pole
	var pole := ProceduralMesh.create_cylinder(0.08, height, 6, color)
	pole.position = pos + Vector3(0, height / 2.0, 0)
	add_child(pole)

	# Cross bars
	for i in range(3):
		var bar := ProceduralMesh.create_cylinder(0.03, 1.0, 4, color)
		bar.position = pos + Vector3(0, height * 0.3 * (i + 1), 0)
		bar.rotation_degrees.z = 90.0
		add_child(bar)

	# Antenna on top
	var ant := ProceduralMesh.create_cone(0.2, 0.5, 6, accent)
	ant.position = pos + Vector3(0, height + 0.25, 0)
	add_child(ant)

	# Blinking light on top (red sphere)
	var light := ProceduralMesh.create_sphere(0.06, 6, Color("#EF4444"))
	light.position = pos + Vector3(0, height + 0.55, 0)
	add_child(light)

func _build_hazard() -> void:
	# Rotating sector antenna — mounted on a pole in the center-back area
	# When it sweeps past a fighter, it deals damage and knockback

	# Hazard pivot (rotates)
	_hazard_antenna = Node3D.new()
	_hazard_antenna.position = Vector3(0.0, 0.0, -2.0)
	add_child(_hazard_antenna)

	# Base pole
	var pole := ProceduralMesh.create_cylinder(0.12, 2.0, 6, Color("#6B7280"))
	pole.position.y = 1.0
	_hazard_antenna.add_child(pole)

	# Rotating arm (extends outward)
	var arm := ProceduralMesh.create_cylinder(0.04, 3.0, 4, Color("#9CA3AF"))
	arm.position = Vector3(1.5, 2.1, 0.0)
	arm.rotation_degrees.z = 90.0
	_hazard_antenna.add_child(arm)

	# Sector antenna head (the dangerous part — cone shape)
	var sector := ProceduralMesh.create_cone(0.35, 0.8, 6, Color("#FCD34D"))
	sector.position = Vector3(3.0, 2.1, 0.0)
	sector.rotation_degrees.z = 90.0
	_hazard_antenna.add_child(sector)

	# Warning stripes on arm
	var warning := ProceduralMesh.create_box(Vector3(0.5, 0.08, 0.08), Color("#EF4444"))
	warning.position = Vector3(1.5, 2.1, 0.0)
	_hazard_antenna.add_child(warning)

	# Hazard collision area (Area3D on the sector head)
	_hazard_area = Area3D.new()
	_hazard_area.collision_layer = 1 << 7  # Layer 8 = Hazards
	_hazard_area.collision_mask = (1 << 1) | (1 << 2) | (1 << 3) | (1 << 4)  # Scan player bodies
	_hazard_area.monitoring = true

	var hazard_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 0.8, 0.8)
	hazard_shape.shape = shape
	hazard_shape.position = Vector3(2.5, 2.1, 0.0)
	_hazard_area.add_child(hazard_shape)

	_hazard_antenna.add_child(_hazard_area)

	# Connect hazard to damage
	_hazard_area.body_entered.connect(_on_hazard_hit)

## Creates a platform with both visual mesh and physics collision
func _add_solid_platform(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1  # Layer 1 = World
	body.collision_mask = 0

	# Visual mesh
	var mesh := ProceduralMesh.create_platform(size.x, size.z, size.y, color)
	body.add_child(mesh)

	# Collision shape
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	add_child(body)

## Creates a one-way platform — can jump through from below, press DOWN to drop through
func _add_one_way_platform(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = "OneWayPlatform"
	body.position = pos
	body.collision_layer = 1 << 8  # Layer 9 = One-way platforms (separate from Layer 1 ground)
	body.collision_mask = 0
	body.add_to_group("one_way_platforms")

	# Visual mesh
	var mesh := ProceduralMesh.create_platform(size.x, size.z, size.y, color)
	body.add_child(mesh)

	# Collision shape — thin, only at the TOP surface
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, 0.1, size.z)  # Very thin
	col.shape = shape
	col.position.y = size.y / 2.0  # At the top
	body.set_meta("top_y", pos.y + col.position.y + shape.size.y / 2.0)
	body.add_child(col)

	add_child(body)

func _build_fighters() -> void:
	var p1 := GameMgr.get_p1()
	_fighter1 = _create_fighter(1, Vector3(-3.0, 1.0, 0.0), p1["accent"], p1["name"])
	add_child(_fighter1)
	_fighter1.stats = p1["stats"]
	_apply_equipment(_fighter1, GameMgr.p1_equipment)
	_fighter1.add_to_group("fighters")

	var p2 := GameMgr.get_p2()
	_fighter2 = _create_fighter(2, Vector3(3.0, 1.0, 0.0), p2["accent"], p2["name"])
	add_child(_fighter2)
	_fighter2.stats = p2["stats"]
	_apply_equipment(_fighter2, GameMgr.p2_equipment)
	_fighter2.add_to_group("fighters")
	_fighter1.rival = _fighter2
	_fighter2.rival = _fighter1
	_fighter1.face_rival()
	_fighter2.face_rival()

	# P2 shares the keyboard: arrows to move, its own keys for the rest
	_fighter2.uses_arrow_keys = true
	_fighter2.state_machine.process_input = false
	_assign_controllers()
	InputManager.controller_connected.connect(_assign_controllers.unbind(2))
	InputManager.controller_disconnected.connect(_assign_controllers.unbind(2))

## Apply equipment modifiers to a fighter
func _apply_equipment(fighter: CharacterBody3D, equipment: Dictionary) -> void:
	var mods := GameMgr.get_equipment_modifiers(equipment)
	# Speed: +10 stat ≈ +1.0 move speed
	fighter.equip_speed_mod = mods["speed"] / 10.0
	# Power: +10 stat ≈ +20% damage
	fighter.equip_power_mod = mods["power"] / 50.0
	# Defense: +10 stat ≈ 10% damage reduction (max 50%)
	fighter.equip_defense_mod = clampf(mods["stability"] / 100.0, 0.0, 0.5)
	# Range: +10 stat ≈ +10% hitbox scale
	fighter.equip_range_mod = mods["range"] / 100.0
	# Special passives
	fighter.equip_specials = GameMgr.get_equipment_specials(equipment)

	if fighter.equip_specials.size() > 0:
		print("[FIGHT] P%d equipment specials: %s" % [fighter.player_id, ", ".join(fighter.equip_specials)])

## Runs at the start and whenever a gamepad connects or disconnects
func _assign_controllers() -> void:
	_fighter1.device_id = InputManager.get_device(0)
	_fighter2.device_id = InputManager.get_device(1)
	print("[FIGHT] P1: %s | P2: %s" % [
		InputManager.get_controller_name(_fighter1.device_id),
		InputManager.get_controller_name(_fighter2.device_id)])

func _create_fighter(id: int, pos: Vector3, accent: Color, fighter_name: String) -> CharacterBody3D:
	var fighter: CharacterBody3D = CharacterBody3D.new()
	fighter.set_script(FighterBaseScript)
	fighter.player_id = id
	fighter.position = pos

	# Collision shape
	var col_shape := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.2
	col_shape.shape = shape
	col_shape.position.y = 0.6
	fighter.add_child(col_shape)

	# Model: VisualDirector puts the body of the character in it
	var model_node := Node3D.new()
	model_node.name = "Model"
	var body := Node3D.new()  # What turns and leans; the hitbox and the name do not
	body.name = "Body"
	model_node.add_child(body)

	var slash := _create_slash(accent)
	slash.name = "Slash"
	slash.position.y = 0.8  # The height of the hitbox
	slash.visible = false
	body.add_child(slash)

	# Name label
	var label := Label3D.new()
	label.text = "P%d %s" % [id, fighter_name]
	label.font = UI.display_font()
	label.font_size = 52
	label.position.y = 2.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = UI.P1 if id == 1 else UI.P2
	label.outline_size = 18
	label.outline_modulate = UI.INK
	label.no_depth_test = true  # The scenery does not cover the name
	label.name = "Label"
	model_node.add_child(label)

	fighter.add_child(model_node)

	# Hurtbox (Area3D — layer 7)
	var hurtbox := Area3D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 1 << 6   # Layer 7
	hurtbox.collision_mask = 1 << 5    # Scan layer 6 (hitboxes)
	var hurtbox_shape := CollisionShape3D.new()
	var hshape := CapsuleShape3D.new()
	hshape.radius = 0.4
	hshape.height = 1.4
	hurtbox_shape.shape = hshape
	hurtbox_shape.position.y = 0.7
	hurtbox.add_child(hurtbox_shape)
	fighter.add_child(hurtbox)

	# Hitbox (Area3D — layer 6, initially disabled)
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 1 << 5    # Layer 6
	hitbox.collision_mask = 1 << 6     # Scan layer 7 (hurtboxes)
	hitbox.monitoring = false

	var hitbox_shape := CollisionShape3D.new()
	var hit_s := BoxShape3D.new()
	hit_s.size = Vector3(1.4, 0.8, 1.4)
	hitbox_shape.shape = hit_s
	hitbox_shape.position = Vector3(0.0, 0.8, 0.0)
	hitbox.add_child(hitbox_shape)

	# Track which targets have been hit per attack swing (reset in attack_state.enter)
	var hit_targets: Array = []
	hitbox.set_meta("hit_targets", hit_targets)

	# Connect hitbox to damage (uses attacker's power modifier)
	hitbox.area_entered.connect(func(area: Area3D) -> void:
		if area.name == "Hurtbox" and area.get_parent() != fighter:
			var target = area.get_parent()
			# Per-target hit tracking: same attack can't hit same target twice
			var targets_hit: Array = hitbox.get_meta("hit_targets", [])
			if target in targets_hit:
				return
			if target and target.has_method("take_damage") and not target.is_invulnerable():
				targets_hit.append(target)
				hitbox.set_meta("hit_targets", targets_hit)
				var dmg: float = ATTACK_DAMAGE * fighter.get_damage_multiplier()
				var kb: float = ATTACK_KNOCKBACK * fighter.get_damage_multiplier()
				target.take_damage(dmg, fighter.global_position, kb)
				# Visual attack effect
				var hit_pos: Vector3 = fighter.global_position.lerp(target.global_position, 0.8)
				hit_pos.y += 0.8
				_spawn_attack_effect(hit_pos, fighter)
				_stats[fighter.player_id - 1]["hits"] += 1
				if dmg >= HEAVY_HIT or target.signal_percent <= HEAVY_HIT_SIGNAL:
					_trigger_push()
				# Charge attacker's combo meter
				fighter.combo_meter = minf(fighter.combo_meter + fighter.COMBO_HIT_CHARGE, fighter.COMBO_MAX)
				# Hit SFX
				if AudioManager:
					AudioManager.play_sfx("hit_light")
					if target.signal_percent <= 0.0:
						AudioManager.play_sfx("link_down", 3.0)
				print("[FIGHT] P%d hit P%d for %.1f dmg! Target signal: %.0f%%" % [
					fighter.player_id, target.player_id, dmg, target.signal_percent])
	)
	model_node.add_child(hitbox)

	# State machine
	var sm := Node.new()
	sm.set_script(StateMachineScript)
	sm.name = "StateMachine"

	var idle := Node.new()
	idle.set_script(IdleStateScript)
	idle.name = "Idle"
	sm.add_child(idle)
	sm.initial_state = idle

	var run := Node.new()
	run.set_script(RunStateScript)
	run.name = "Run"
	sm.add_child(run)

	var jump_s := Node.new()
	jump_s.set_script(JumpStateScript)
	jump_s.name = "Jump"
	sm.add_child(jump_s)

	var fall := Node.new()
	fall.set_script(FallStateScript)
	fall.name = "Fall"
	sm.add_child(fall)

	var attack := Node.new()
	attack.set_script(AttackStateScript)
	attack.name = "Attack"
	sm.add_child(attack)

	var hit := Node.new()
	hit.set_script(HitStateScript)
	hit.name = "Hit"
	sm.add_child(hit)

	var ko := Node.new()
	ko.set_script(KOStateScript)
	ko.name = "KO"
	sm.add_child(ko)

	fighter.add_child(sm)

	# Set collision layer per player
	fighter.collision_layer = 1 << id  # Layer 2 or 3
	fighter.collision_mask = 1 | (1 << 8)  # Scan layer 1 (ground) + layer 9 (one-way platforms)

	return fighter

## The scenery that can come between the camera and a fighter: everything but the floor and what is far behind
func _find_occluders() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		if box.end.z > -1.5 and box.end.y > 0.3 and box.size.x < 9.0 and not _hazard_antenna.is_ancestor_of(mesh):
			_occluders.append([mesh, box.grow(0.1)])

## Turns translucent whatever covers a fighter, and keeps the names apart
func _update_visibility(delta: float) -> void:
	var points: Array[Vector3] = []
	for fighter in [_fighter1, _fighter2]:
		for height in [0.3, 0.9, 1.5]:
			points.append(fighter.global_position + Vector3(0, height, 0))
	# Side by side, the name of P2 goes over the name of P1
	var is_close: bool = absf(_fighter1.global_position.x - _fighter2.global_position.x) < 2.2 and absf(_fighter1.global_position.y - _fighter2.global_position.y) < 0.6
	var label: Label3D = _fighter2.get_node("Model/Label")
	label.position.y = move_toward(label.position.y, 2.32 if is_close else 2.0, delta * 3.0)
	for occluder in _occluders:
		var is_covering: bool = points.any(func(point: Vector3) -> bool:
			return point.z < occluder[1].end.z and occluder[1].intersects_segment(_camera.position, point))
		occluder[0].transparency = move_toward(occluder[0].transparency, 0.65 if is_covering else 0.0, delta * 4.0)

## Crescent in front of the body (+Z), widest in the middle and fading at the tail
func _create_slash(color: Color) -> MeshInstance3D:
	const STEPS: int = 14
	const RADIUS: float = 1.0
	var vertices: PackedVector3Array = []
	var colors: PackedColorArray = []
	for i in range(STEPS):
		var quad: PackedVector3Array = []
		for j in [i, i + 1]:
			var angle: float = lerpf(1.35, -0.75, float(j) / STEPS)
			var inner: float = RADIUS * (1.0 - 0.42 * sin(PI * j / STEPS))
			for r in [RADIUS, inner]:
				quad.append(Vector3(0.0, sin(angle) * r, cos(angle) * r))
		for k in [0, 1, 2, 2, 1, 3]:
			vertices.append(quad[k])
			var progress: float = float(i + int(k > 1)) / STEPS
			colors.append(Color(color.lerp(Color.WHITE, progress), progress))
	return ProceduralMesh.create_effect(vertices, colors)

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 4.5, 13)
	_camera.rotation_degrees.x = -12.5
	_camera.fov = 55.0
	_camera.current = true
	add_child(_camera)

func _build_lighting() -> void:
	_weather = GameMgr.selected_weather

	_look = ArenaLook.new().setup(GameMgr.selected_arena, _weather)
	add_child(_look)
	_world_env = WorldEnvironment.new()
	_world_env.environment = _look.env
	add_child(_world_env)

	# Storm: rain particle overlay + initialize timers
	if _weather == 2:
		_build_storm_rain()
		_storm_flash_timer = randf_range(3.0, 7.0)

func _build_storm_rain() -> void:
	## Simple rain using GPUParticles3D with a basic ParticleProcessMaterial
	_storm_rain = GPUParticles3D.new()
	_storm_rain.amount = 300
	_storm_rain.lifetime = 1.2
	_storm_rain.position = Vector3(0, 15, 0)
	_storm_rain.visibility_aabb = AABB(Vector3(-20, -20, -10), Vector3(40, 40, 20))

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.2, -1, 0)  # Slight wind angle
	mat.spread = 5.0
	mat.initial_velocity_min = 18.0
	mat.initial_velocity_max = 25.0
	mat.gravity = Vector3(0, -15, 0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(15, 0.5, 8)
	mat.scale_min = 0.02
	mat.scale_max = 0.04
	_storm_rain.process_material = mat

	# Simple white mesh for rain drops (tiny stretched box)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.5, 0.02)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = Color(0.7, 0.8, 1.0, 0.6)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mesh_mat
	_storm_rain.draw_pass_1 = mesh
	add_child(_storm_rain)

func _update_weather(delta: float) -> void:
	if _weather != 2:
		return

	# Lightning flash system
	_storm_flash_timer -= delta
	if _storm_flash_timer <= 0.0 and not _storm_flash_active:
		_storm_flash_active = true
		_storm_flash_duration = randf_range(0.1, 0.25)
		# Brighten the scene temporarily
		_look.lightning(FxPool.claim_flash() == 0)

	if _storm_flash_active:
		_storm_flash_duration -= delta
		if _storm_flash_duration <= 0.0:
			_storm_flash_active = false
			_storm_flash_timer = randf_range(4.0, 10.0)
			# Restore dark storm lighting
			_look.lightning(false)

	# Wind push on fighters — subtle lateral force
	_storm_wind_dir = sign(sin(Time.get_ticks_msec() / 1000.0 * 0.3))
	var wind_force: float = 0.8 * _storm_wind_dir
	if _fighter1 and not _fighter1.is_on_floor():
		_fighter1.velocity.x += wind_force * delta
	if _fighter2 and not _fighter2.is_on_floor():
		_fighter2.velocity.x += wind_force * delta

func _build_spectator_hud() -> void:
	_spectator_hud = CanvasLayer.new()
	_spectator_hud.set_script(SpectatorHUDScript)
	_spectator_hud.fighter1 = _fighter1
	_spectator_hud.fighter2 = _fighter2
	_spectator_hud.max_rounds = _max_rounds
	add_child(_spectator_hud)

## ═══════════ COMBO CINEMATIC STATE ═══════════
var _combo_attacker: CharacterBody3D = null
var _combo_target: CharacterBody3D = null
var _combo_phase: int = 0  # 0=zoom, 1=attack, 2=flash, 3=damage, 4=done
var _combo_phase_timer: float = 0.0
var _combo_flash_alpha: float = 0.0
var _combo_flash_rect: ColorRect = null
const COMBO_TEXT_Y: float = 925.0  ## Low strip: above it the special would be covered
const COMBO_CAMERA_DISTANCE: float = 7.5
const COMBO_GAP: float = 2.6  ## Metres between both fighters at the hit

# Hit-stop + screen-shake persistente (sumado DESPUÉS del lerp del camera_update)
var _hit_stop_end_ms: int = 0  # Wall-clock time, not affected by Engine.time_scale (0 = inactive)
var _camera_shake_strength: float = 0.0
var _camera_shake_decay: float = 8.0  # cuán rápido decae por segundo

func _trigger_hit_stop(duration: float = 0.05, time_scale: float = 0.05) -> void:
	Engine.time_scale = time_scale
	_hit_stop_end_ms = Time.get_ticks_msec() + int(duration * 1000.0)

## Short move towards the fighters
func _trigger_push() -> void:
	if not VisualQuality.reduced_motion:
		_camera_push = 1.0

func _trigger_shake(strength: float) -> void:
	if not VisualQuality.reduced_motion:
		_camera_shake_strength = max(_camera_shake_strength, strength)

func _process(delta: float) -> void:
	# Hit-stop: restore normal time scale once the freeze window expires.
	if _hit_stop_end_ms > 0 and Time.get_ticks_msec() >= _hit_stop_end_ms:
		_hit_stop_end_ms = 0
		Engine.time_scale = 1.0

	_update_visibility(delta)

	# Countdown gate — bloquea movement + ataques durante 3-2-1-FIGHT
	if _countdown_active:
		_countdown_timer += delta
		if _countdown_timer >= 1.0:
			_countdown_timer = 0.0
			_countdown_step += 1
			_show_countdown_step()
		_update_camera(delta)
		_apply_camera_shake(delta)
		return

	# If combo cinematic is active, run that instead of normal game
	if _combo_attacker != null:
		_update_combo_cinematic(delta)
		return

	_update_hazard(delta)
	_update_camera(delta)
	_apply_camera_shake(delta)
	_check_fight_end(delta)
	_update_combo_meters(delta)
	_update_weather(delta)

func _apply_camera_shake(delta: float) -> void:
	if _camera_shake_strength <= 0.001 or _camera == null:
		return
	# Offset random aplicado DESPUÉS del lerp de _update_camera para que se vea.
	_camera.position.x += randf_range(-_camera_shake_strength, _camera_shake_strength)
	_camera.position.y += randf_range(-_camera_shake_strength * 0.6, _camera_shake_strength * 0.6)
	_camera_shake_strength = max(0.0, _camera_shake_strength - _camera_shake_decay * delta * _camera_shake_strength)
	if _camera_shake_strength < 0.01:
		_camera_shake_strength = 0.0

func _update_combo_meters(delta: float) -> void:
	# Check combo timer decay for active combos in fighter_base
	for f in [_fighter1, _fighter2]:
		if f and f.combo_active:
			f.combo_timer -= delta
			if f.combo_timer <= 0:
				f.combo_active = false
				f.is_invincible = false

func _spawn_attack_effect(pos: Vector3, attacker: CharacterBody3D) -> void:
	_visual.hit(pos, attacker)
	# Hit-stop (freeze frames) + screen shake persistente — pilar del género party-fighter.
	_trigger_hit_stop(0.05, 0.05)
	_trigger_shake(0.22)

func _trigger_combo(attacker: CharacterBody3D, target: CharacterBody3D) -> void:
	_combo_attacker = attacker
	_combo_target = target
	_combo_phase = 0
	_combo_phase_timer = 0.0

	attacker.activate_combo()
	attacker.velocity = Vector3.ZERO
	target.velocity = Vector3.ZERO
	_set_controls_locked(true)

	# Create flash overlay
	if _combo_flash_rect == null:
		var canvas := CanvasLayer.new()
		canvas.layer = 20
		add_child(canvas)
		_combo_flash_rect = ColorRect.new()
		_combo_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_combo_flash_rect.color = Color(1, 1, 1, 0)
		_combo_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(_combo_flash_rect)

	if AudioManager:
		AudioManager.play_sfx("fight_start")

func _update_combo_cinematic(delta: float) -> void:
	_combo_phase_timer += delta

	match _combo_phase:
		0:  # Move in — 0.8s
			_frame_combo(delta)
			if _combo_phase_timer >= 0.8:
				_combo_phase = 1
				_combo_phase_timer = 0.0
				var character: Dictionary = GameMgr.get_p1() if _combo_attacker == _fighter1 else GameMgr.get_p2()
				_announce(LocaleManager.t(character["combo"]), 104, UI.P1 if _combo_attacker == _fighter1 else UI.P2, COMBO_TEXT_Y)
				if AudioManager:
					AudioManager.play_sfx("hit_heavy")

		1:  # Character attack name display — 1.0s
			_frame_combo(delta)
			# Shake camera
			if not VisualQuality.reduced_motion:
				_camera.position.x += randf_range(-0.05, 0.05)
				_camera.position.y += randf_range(-0.03, 0.03)
			# The attacker rushes to the near side of the target and stays in front of it
			var side: float = 1.0 if _combo_attacker.global_position.x > _combo_target.global_position.x else -1.0
			var spot: Vector3 = _combo_target.global_position + Vector3(side * COMBO_GAP, 0, 0)
			_combo_attacker.global_position = _combo_attacker.global_position.move_toward(spot, delta * 14.0)
			_combo_attacker.set_facing(side < 0.0)
			if _combo_phase_timer >= 1.0:
				_combo_phase = 2
				_combo_phase_timer = 0.0
				_announce(LocaleManager.t("FULL_SIGNAL"), 120, UI.SUN, COMBO_TEXT_Y)
				_combo_flash_alpha = 0.35 if not VisualQuality.reduced_motion and FxPool.claim_flash() == 0 else 0.0
				if AudioManager:
					AudioManager.play_sfx("victory")
					AudioManager.play_sfx("hit_critical")
				# Massive damage on the phase change, so it lands exactly once at any frame rate
				var combo_damage: float = 35.0
				var combo_kb: float = 12.0
				_combo_target.take_damage(combo_damage, _combo_attacker.global_position, combo_kb)
				_stats[_combo_attacker.player_id - 1]["combos"] += 1
				print("[FIGHT] FULL SIGNAL COMBO! %.0f damage to P%d!" % [combo_damage, _combo_target.player_id])

		2:  # Flash + FULL SIGNAL text — 1.0s
			_combo_flash_alpha = maxf(_combo_flash_alpha - delta * 0.55, 0.0)
			_combo_flash_rect.color = Color(1, 1, 1, _combo_flash_alpha)
			_frame_combo(delta)
			if _combo_phase_timer >= 1.0:
				_combo_phase = 3
				_combo_phase_timer = 0.0

		3:  # Return to normal — 0.5s
			_combo_flash_rect.color = Color(1, 1, 1, 0)
			_countdown_label_node.text = ""
			_update_camera(delta)
			if _combo_phase_timer >= 0.5:
				_combo_attacker.combo_active = false
				_combo_attacker.is_invincible = false
				_combo_attacker = null
				_combo_target = null
				_set_controls_locked(false)

func _update_hazard(delta: float) -> void:
	if _hazard_antenna:
		_hazard_antenna.rotation_degrees.y += HAZARD_SPEED * delta

var _hazard_cooldown: Dictionary = {}  # { fighter_id: float } — prevent rapid re-hits

func _on_hazard_hit(body: Node3D) -> void:
	# Check if it's a fighter
	if not body.has_method("take_damage"):
		return

	var pid: int = body.get("player_id") if "player_id" in body else -1
	if pid < 0:
		return

	# Cooldown to prevent hitting same fighter every frame
	var now: float = Time.get_ticks_msec() / 1000.0
	if pid in _hazard_cooldown and now - _hazard_cooldown[pid] < 1.0:
		return
	_hazard_cooldown[pid] = now

	# Apply damage and knockback from hazard position
	body.take_damage(HAZARD_DAMAGE, _hazard_antenna.global_position, HAZARD_KNOCKBACK)

	if AudioManager:
		AudioManager.play_sfx("hit_heavy")

	print("[FIGHT] HAZARD hit P%d! Sector antenna sweep!" % pid)

## Rise per metre of the lines of sight that pass just below the HUD bars and just above
## the bottom of the screen (12.5° tilt, 55° fov)
const CAMERA_TOP_SLOPE: float = 0.124
const CAMERA_BOTTOM_SLOPE: float = -0.75
const CAMERA_TILT_SLOPE: float = 0.222
const CAMERA_WIDTH_SLOPE: float = 0.926  ## Half of the visible width per metre of distance
const CAMERA_NEAR: float = 7.5
const CAMERA_FAR: float = 16.0
const CAMERA_MAX: float = 20.0  ## Only for fighters that need it to fit
const CAMERA_REACH: float = 12.0  ## Metres from the center of the arena: past it, a fighter is not chased
const CAMERA_PUSH: float = 0.16  ## Part of the distance that a heavy hit takes away for a moment

var _camera_push: float = 0.0

func _update_camera(delta: float) -> void:
	_camera_push = move_toward(_camera_push, 0.0, delta * 3.0)
	if _round_over:
		# A double KO leaves the camera where it is, and so does reduced motion
		if _round_winner and not VisualQuality.reduced_motion:
			_move_camera(_round_winner.global_position + Vector3(0, 2.7, 5.5), delta, 5.0)
		return
	var distance: float = _fighter1.global_position.distance_to(_fighter2.global_position)
	_frame_fighters(distance * 0.95 + 6.0, delta)

## Close view of the FULL SIGNAL; with reduced motion the camera stays at the distance of the fight
func _frame_combo(delta: float) -> void:
	if VisualQuality.reduced_motion:
		_update_camera(delta)
	else:
		_frame_fighters(COMBO_CAMERA_DISTANCE, delta)

## Moves the camera to keep both fighters on screen, at `distance` or as far as they need
func _frame_fighters(distance: float, delta: float) -> void:
	# A fighter that falls out of the arena does not drag the camera down
	var spots: Array = [_fighter1, _fighter2].map(func(fighter: Node3D) -> Vector3:
		return fighter.global_position.clamp(Vector3(-CAMERA_REACH, -2.0, -CAMERA_REACH), Vector3(CAMERA_REACH, INF, CAMERA_REACH)))
	# Nor does one that was launched very high; to the sides, CAMERA_REACH does the same
	for i in range(2):
		spots[i].y = minf(spots[i].y, spots[1 - i].y + 8.0)
	if _combo_attacker:  # The launched target leaves the arena very fast: do not chase it
		for i in range(2):
			spots[i] = _combo_attacker.global_position + (spots[i] - _combo_attacker.global_position).limit_length(5.0)
	var center: Vector3 = (spots[0] + spots[1]) / 2.0
	distance = clampf(distance * (1.0 - CAMERA_PUSH * _camera_push), CAMERA_NEAR, CAMERA_FAR)
	var spread: Vector3 = (spots[0] - spots[1]).abs()
	distance = maxf(distance, (spread.x / 2.0 + 0.9) / CAMERA_WIDTH_SLOPE + spread.z / 2.0)
	distance = maxf(distance, (spread.y + 2.6) / (CAMERA_TOP_SLOPE - CAMERA_BOTTOM_SLOPE) + spread.z / 2.0)
	distance = minf(distance, CAMERA_MAX)

	var target := Vector3(center.x, center.y + 1.3 + distance * CAMERA_TILT_SLOPE, center.z + distance)
	for spot in spots:
		target.y = minf(target.y, spot.y - 0.2 - (target.z - spot.z) * CAMERA_BOTTOM_SLOPE)
	for spot in spots:
		target.y = maxf(target.y, spot.y + 2.4 - (target.z - spot.z) * CAMERA_TOP_SLOPE)
	_move_camera(target, delta, 9.0)

func _move_camera(target: Vector3, delta: float, speed: float) -> void:
	_camera.position = _camera.position.lerp(target, 1.0 - exp(-speed * delta))

func _check_fight_end(delta: float) -> void:
	_p1_signal_lost += maxf(_p1_last_signal - _fighter1.signal_percent, 0.0)
	_p1_last_signal = _fighter1.signal_percent

	# Match over — waiting to go to victory screen
	if _match_over:
		_fight_over_timer -= delta
		if _fight_over_timer <= 0.0:
			get_tree().change_scene_to_file("res://scenes/main/victory_screen.tscn")
		return

	# Round over — waiting to start next round
	if _round_over:
		_round_over_timer -= delta
		if _round_over_timer <= 0.0:
			_start_next_round()
		return

	if _fighter1 == null or _fighter2 == null:
		return

	# Check if either fighter is KO'd
	var p1_ko: bool = _fighter1.signal_percent <= 0.0
	var p2_ko: bool = _fighter2.signal_percent <= 0.0

	if not p1_ko and not p2_ko:
		return

	# Someone got KO'd — determine round winner
	_round_over = true
	_set_controls_locked(true)
	_trigger_push()
	# KOState would revive the loser after 3 s, in the middle of the announcement after a combo
	for fighter in [_fighter1, _fighter2]:
		if fighter.signal_percent <= 0.0:
			fighter.state_machine.set_physics_process(false)
		else:
			fighter.is_invincible = true
			_round_winner = fighter

	if p2_ko and not p1_ko:
		_p1_round_wins += 1
		print("[FIGHT] Round %d: P1 WINS! (Score: P1 %d - P2 %d)" % [_round, _p1_round_wins, _p2_round_wins])
	elif p1_ko and not p2_ko:
		_p2_round_wins += 1
		print("[FIGHT] Round %d: P2 WINS! (Score: P1 %d - P2 %d)" % [_round, _p1_round_wins, _p2_round_wins])
	else:
		# Double KO — no one gets a point
		print("[FIGHT] Round %d: DOUBLE KO!" % _round)

	_spectator_hud.round_wins = [_p1_round_wins, _p2_round_wins] as Array[int]

	if AudioManager:
		AudioManager.play_sfx("round_end")

	# Check if match is decided (best of 3 = first to 2 wins)
	var wins_needed: int = (_max_rounds / 2) + 1
	if _p1_round_wins >= wins_needed or _p2_round_wins >= wins_needed or _round >= _max_rounds:
		_end_match()
		_announce_result("KO_WINS_MATCH", _p1_round_wins, _p2_round_wins, "KO_DRAW_MATCH")
	else:
		_round_over_timer = 2.5  # Pause before next round
		_announce_result("KO_WINS_ROUND", int(p2_ko), int(p1_ko), "KO_DOUBLE")

## Says which player won, or `draw_key` if both have the same score
func _announce_result(win_key: String, p1_score: int, p2_score: int, draw_key: String) -> void:
	var text: String = LocaleManager.t(draw_key)
	var color: Color = UI.SUN
	if p1_score != p2_score:
		var winner: Dictionary = GameMgr.get_p1() if p1_score > p2_score else GameMgr.get_p2()
		text = LocaleManager.t(win_key) % winner["name"]
		color = UI.P1 if p1_score > p2_score else UI.P2
	_announce(text, 120, color, get_viewport().get_visible_rect().size.y * 0.27)

func _start_next_round() -> void:
	_round += 1
	_spectator_hud.round_number = _round
	_round_over = false
	_round_over_timer = 0.0
	_round_winner = null
	for fighter in [_fighter1, _fighter2]:
		fighter.state_machine.set_physics_process(true)

	# Reset both fighters
	_fighter1.position = Vector3(-3.0, 1.0, 0.0)
	_fighter1.reset_fighter()
	_fighter2.position = Vector3(3.0, 1.0, 0.0)
	_fighter2.reset_fighter()
	_fighter1.face_rival()
	_fighter2.face_rival()

	print("[FIGHT] === ROUND %d ===" % _round)
	# Cada nueva ronda arranca con countdown (igual que la primera)
	_start_countdown()

func _end_match() -> void:
	_match_over = true
	_fight_over_timer = 2.5  # Pause before victory screen

	# Record result in progression
	var phase_before: int = Progression.current_phase

	if _p1_round_wins > _p2_round_wins:
		var result := Progression.record_fight_win(_p1_signal_lost)
		result["phase_before"] = phase_before
		result["p1_rounds"] = _p1_round_wins
		result["p2_rounds"] = _p2_round_wins
		Progression.last_fight_result = result
		print("[FIGHT] MATCH OVER: P1 WINS %d-%d! +%d SP" % [_p1_round_wins, _p2_round_wins, result["sp_earned"]])
	elif _p2_round_wins > _p1_round_wins:
		var result := Progression.record_fight_loss(_fighter1.damage_accumulated)
		result["phase_before"] = phase_before
		result["p1_rounds"] = _p1_round_wins
		result["p2_rounds"] = _p2_round_wins
		Progression.last_fight_result = result
		print("[FIGHT] MATCH OVER: P2 WINS %d-%d! P1 gets +%d SP" % [_p2_round_wins, _p1_round_wins, result["sp_earned"]])
	else:
		# Draw — tied round wins (e.g. double KO every round). No win/loss recorded.
		Progression.total_fights += 1
		Progression.signal_points += Progression.SP_FIGHT_LOSS
		var result := {
			"won": false,
			"perfect": false,
			"draw": true,
			"sp_earned": Progression.SP_FIGHT_LOSS,
			"kt_earned": 0,
			"phase_before": phase_before,
			"p1_rounds": _p1_round_wins,
			"p2_rounds": _p2_round_wins,
		}
		Progression.last_fight_result = result
		Progression.save_game()
		print("[FIGHT] MATCH OVER: DRAW %d-%d! P1 gets +%d SP" % [_p1_round_wins, _p2_round_wins, result["sp_earned"]])

	Progression.last_fight_result["stats"] = _stats

	if AudioManager:
		AudioManager.stop_music()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		# NOC panel
		if event.keycode == KEY_TAB:
			_spectator_hud.noc_visible = not _spectator_hud.noc_visible

		# P1 Special (Q key)
		if event.keycode == KEY_Q:
			_fighter1.activate_special()

		# P1 drop through (S key)
		if event.keycode == KEY_S:
			_drop_through(_fighter1)

		# P1 FULL SIGNAL COMBO (E key)
		if event.keycode == KEY_E:
			_try_combo(_fighter1, _fighter2)

		if event.keycode == KEY_ESCAPE and not event.echo:
			_pause_menu.open()

	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		_pause_menu.open()

	# Gamepad FULL SIGNAL COMBO (B); the states read the other buttons
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		if event.device == _fighter1.device_id:
			_try_combo(_fighter1, _fighter2)
		elif event.device == _fighter2.device_id:
			_try_combo(_fighter2, _fighter1)

	# Player 2 controls (arrow keys + shift/ctrl)
	if event is InputEventKey:
		_handle_p2_input(event)

func _handle_p2_input(event: InputEventKey) -> void:
	if _fighter2 == null or not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_DOWN:
			_drop_through(_fighter2)
		KEY_SHIFT:
			_send_p2_action("jump")
		KEY_CTRL, KEY_L:
			_send_p2_action("attack")
		KEY_K:
			_fighter2.activate_special()
		KEY_O:
			_try_combo(_fighter2, _fighter1)

## P2 keys go through the same states as P1, so both follow the same rules
func _send_p2_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_fighter2.state_machine.send_input(event)

func _drop_through(fighter: CharacterBody3D) -> void:
	if fighter.can_act() and fighter.is_on_floor():
		fighter.drop_through_timer = 0.3

func _try_combo(attacker: CharacterBody3D, target: CharacterBody3D) -> void:
	if _combo_attacker == null and attacker.can_activate_combo():
		_trigger_combo(attacker, target)

func _set_controls_locked(locked: bool) -> void:
	_fighter1.controls_locked = locked
	_fighter2.controls_locked = locked

func _build_arena_wispa_2026() -> void:
	## WISPA 2026 — Purple/Gold themed convention, larger stage, trophy display, year banner
	# Main convention floor (larger than standard WISPA)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(22.0, 0.5, 11.0), Color("#7C3AED"))
	# Vendor booth platforms (more booths)
	_add_one_way_platform(Vector3(-7.0, 1.5, 0), Vector3(4.0, 0.3, 3.0), Color("#5B21B6"))
	_add_one_way_platform(Vector3(7.0, 1.5, 0), Vector3(4.0, 0.3, 3.0), Color("#5B21B6"))
	_add_one_way_platform(Vector3(-3.0, 1.5, 0), Vector3(3.0, 0.3, 3.0), Color("#6D28D9"))
	_add_one_way_platform(Vector3(3.0, 1.5, 0), Vector3(3.0, 0.3, 3.0), Color("#6D28D9"))
	# Grand stage platform (center elevated, larger)
	_add_one_way_platform(Vector3(0, 3.5, 0), Vector3(7.0, 0.5, 4.0), Color("#FBBF24"))
	# Vendor booth walls with brand colors
	var booth_colors := [Color("#5B21B6"), Color("#7C3AED"), Color("#FBBF24"), Color("#059669"), Color("#1E40AF"), Color("#EC4899")]
	for i in range(6):
		var booth := ProceduralMesh.create_box(Vector3(2.0, 2.5, 0.5), booth_colors[i])
		booth.position = Vector3(-7.5 + i * 3.0, 1.25, -4.0)
		add_child(booth)
		var banner := ProceduralMesh.create_box(Vector3(2.2, 0.6, 0.1), Color("#FBBF24"))
		banner.position = Vector3(-7.5 + i * 3.0, 2.8, -4.0)
		add_child(banner)
	# Big screen backdrop
	var screen := ProceduralMesh.create_box(Vector3(12.0, 6.0, 0.2), Color("#0F172A"))
	screen.position = Vector3(0, 5.5, -6.0)
	add_child(screen)
	# Year banner "2026" — gold bars
	var year_bar := ProceduralMesh.create_box(Vector3(6.0, 1.2, 0.1), Color("#FBBF24"))
	year_bar.position = Vector3(0, 8.0, -5.85)
	add_child(year_bar)
	var year_bg := ProceduralMesh.create_box(Vector3(5.5, 0.8, 0.1), Color("#4C1D95"))
	year_bg.position = Vector3(0, 8.0, -5.8)
	add_child(year_bg)
	# SIGNAL SMASH accent bars on screen
	var bar1 := ProceduralMesh.create_box(Vector3(5.0, 0.3, 0.1), Color("#06B6D4"))
	bar1.position = Vector3(-1.5, 7.0, -5.85)
	add_child(bar1)
	var bar2 := ProceduralMesh.create_box(Vector3(4.5, 0.3, 0.1), Color("#FBBF24"))
	bar2.position = Vector3(1.5, 6.5, -5.85)
	add_child(bar2)
	# Trophy display (center-left)
	var trophy_base := ProceduralMesh.create_box(Vector3(1.0, 0.8, 1.0), Color("#292524"))
	trophy_base.position = Vector3(-9.0, 0.4, 2.0)
	add_child(trophy_base)
	var trophy_cup := ProceduralMesh.create_cone(0.3, 0.8, 6, Color("#FBBF24"))
	trophy_cup.position = Vector3(-9.0, 1.2, 2.0)
	add_child(trophy_cup)
	var trophy_star := ProceduralMesh.create_sphere(0.15, 6, Color("#FBBF24"))
	trophy_star.position = Vector3(-9.0, 1.8, 2.0)
	add_child(trophy_star)
	# Spotlights (purple/gold alternating)
	for i in range(7):
		var spot_color: Color = Color("#FBBF24") if i % 2 == 0 else Color("#7C3AED")
		var spot := ProceduralMesh.create_sphere(0.25, 6, spot_color)
		spot.position = Vector3(-6.0 + i * 2.0, 9.5, -2.0)
		add_child(spot)
	_build_hazard()

func _build_arena_wispmx() -> void:
	## WISPMX Monterrey — Mexican flag colors, papel picado, Cerro de la Silla, mariachi stage
	# Main floor (red base)
	_add_solid_platform(Vector3(0, -0.25, 0), Vector3(20.0, 0.5, 10.0), Color("#DC2626"))
	# Side platforms (green)
	_add_one_way_platform(Vector3(-6.0, 1.5, 0), Vector3(4.0, 0.3, 3.0), Color("#16A34A"))
	_add_one_way_platform(Vector3(6.0, 1.5, 0), Vector3(4.0, 0.3, 3.0), Color("#16A34A"))
	# Center white platform
	_add_one_way_platform(Vector3(0, 2.2, 0), Vector3(5.0, 0.3, 3.0), Color("#F5F5F4"))
	# Mariachi stage (elevated, right side)
	_add_one_way_platform(Vector3(7.0, 3.0, -2.0), Vector3(4.0, 0.4, 3.0), Color("#7F1D1D"))
	# Mariachi stage backdrop
	var mariachi_bg := ProceduralMesh.create_box(Vector3(4.5, 3.0, 0.2), Color("#450A0A"))
	mariachi_bg.position = Vector3(7.0, 4.5, -3.5)
	add_child(mariachi_bg)
	# Papel picado decorations (colored triangles hanging on strings)
	var picado_colors := [Color("#DC2626"), Color("#16A34A"), Color("#FBBF24"), Color("#EC4899"), Color("#7C3AED"), Color("#06B6D4"), Color("#F97316"), Color("#F5F5F4")]
	for row in range(3):
		var row_y: float = 6.0 + row * 1.5
		var row_z: float = -1.0 - row * 2.0
		# String line
		var string_line := ProceduralMesh.create_cylinder(0.02, 18.0, 4, Color("#92400E"))
		string_line.position = Vector3(0, row_y, row_z)
		string_line.rotation_degrees.z = 90.0
		add_child(string_line)
		# Hanging triangle flags
		for i in range(10):
			var flag_color: Color = picado_colors[(i + row) % picado_colors.size()]
			var flag := ProceduralMesh.create_cone(0.3, 0.5, 3, flag_color)
			flag.position = Vector3(-8.0 + i * 1.8, row_y - 0.4, row_z)
			flag.rotation_degrees.x = 180.0  # Point downward
			add_child(flag)
	# Cerro de la Silla (larger version)
	var mountain_color := Color("#78350F").lightened(0.15)
	var peak1 := ProceduralMesh.create_cone(7.0, 12.0, 4, mountain_color)
	peak1.position = Vector3(-12.0, 0.0, -35.0)
	add_child(peak1)
	var peak2 := ProceduralMesh.create_cone(6.0, 14.0, 4, mountain_color.darkened(0.1))
	peak2.position = Vector3(-4.0, 0.0, -38.0)
	add_child(peak2)
	var ridge := ProceduralMesh.create_cone(4.0, 8.0, 4, mountain_color.darkened(0.05))
	ridge.position = Vector3(-8.0, 0.0, -32.0)
	add_child(ridge)
	# Monterrey cityscape (background buildings)
	var city_colors := [Color("#374151"), Color("#4B5563"), Color("#1F2937"), Color("#6B7280")]
	for i in range(8):
		var bldg_h: float = randf_range(4.0, 10.0)
		var bldg := ProceduralMesh.create_box(Vector3(2.0, bldg_h, 1.5), city_colors[i % city_colors.size()])
		bldg.position = Vector3(-14.0 + i * 4.0, bldg_h / 2.0 - 0.5, -20.0)
		add_child(bldg)
	# Mexican flag colors accent bars
	var flag_g := ProceduralMesh.create_box(Vector3(3.0, 0.4, 0.1), Color("#16A34A"))
	flag_g.position = Vector3(-3.5, 5.0, -5.0)
	add_child(flag_g)
	var flag_w := ProceduralMesh.create_box(Vector3(3.0, 0.4, 0.1), Color("#F5F5F4"))
	flag_w.position = Vector3(0.0, 5.0, -5.0)
	add_child(flag_w)
	var flag_r := ProceduralMesh.create_box(Vector3(3.0, 0.4, 0.1), Color("#DC2626"))
	flag_r.position = Vector3(3.5, 5.0, -5.0)
	add_child(flag_r)
	# Spotlights
	for i in range(5):
		var spot := ProceduralMesh.create_sphere(0.2, 6, Color("#FBBF24"))
		spot.position = Vector3(-4.0 + i * 2.0, 9.0, -2.0)
		add_child(spot)
	_build_hazard()
