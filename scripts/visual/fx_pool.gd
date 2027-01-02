class_name FxPool
extends Node3D
## Every combat effect, created once and reused: no nodes are created during a fight. GPUParticles3D with opaque low-poly chunks
## (no overdraw) for dust and debris, stretched HDR shards for sparks, one additive card per impact.

const BURST := preload("res://scripts/visual/shaders/fx_burst.gdshader")
const BEHIND := -0.7  ## Particles start behind the bodies
const CHUNK := preload("res://scripts/visual/shaders/fx_chunk.gdshader")
var _cards: Array = []
var _hits: Array = []
var _dust: Array = []
var _debris: Array = []
var _card_mat: ShaderMaterial
var _ci := 0
var _hi := 0
var _di := 0
var _bi := 0
var _rng := RandomNumberGenerator.new()
static var _last_flash_ms := -10000

func _init() -> void:
	name = "FxPool"
	_card_mat = ShaderMaterial.new()
	_card_mat.shader = BURST
	_card_mat.render_priority = 10
	for i in 6:
		var c := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		c.mesh = q
		c.material_override = _card_mat
		c.visible = false
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		_cards.append({"n": c, "t": 9.0, "d": 0.3, "s": 1.0, "sp": 9.0, "seed": 0.0, "b": 1.0, "c": Color.WHITE})
	for i in 4:
		_hits.append(_sparks(26, 0.34, 9.0, 17.0))
		_dust.append(_ring_dust())
	for i in 2:
		_debris.append(_chunks(34, 1.1, Color("#FFB347"), 5.0, 13.0, 0.05, 0.16, Vector3(0, -16, 0), 62.0))
		(_debris[i].process_material as ParticleProcessMaterial).direction = Vector3(0, 0.75, -0.65)

func _p(n: int, life: float) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = n
	g.lifetime = life
	g.one_shot = true
	g.explosiveness = 0.96
	g.emitting = false
	g.fixed_fps = 60
	g.interpolate = true
	g.visibility_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	return g

func _curve(a: float, b: float, c: float) -> CurveTexture:
	var k := Curve.new()
	k.add_point(Vector2(0, a))
	k.add_point(Vector2(0.25, b))
	k.add_point(Vector2(1, c))
	var t := CurveTexture.new()
	t.curve = k
	return t

func _sparks(n: int, life: float, v0: float, v1: float) -> GPUParticles3D:
	var g := _p(n, life)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_align_y = true
	m.direction = Vector3.RIGHT
	m.spread = 48.0
	m.initial_velocity_min = v0
	m.initial_velocity_max = v1
	m.gravity = Vector3(0, -14, 0)
	m.damping_min = 12.0
	m.damping_max = 24.0
	m.scale_min = 0.6
	m.scale_max = 1.5
	m.scale_curve = _curve(1, 0.8, 0)
	g.process_material = m
	var b := MeshKit.new().box(Vector3(0.045, 0.52, 0.045), Transform3D(), 0.0, 0.15).mesh()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.disable_fog = true
	mt.albedo_color = Color.WHITE
	g.draw_pass_1 = b
	g.material_override = mt
	return g

func _chunks(n: int, life: float, c: Color, v0: float, v1: float, s0: float, s1: float, grav: Vector3,
	spread: float) -> GPUParticles3D:
	var g := _p(n, life)
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = spread
	m.flatness = 0.0
	m.initial_velocity_min = v0
	m.initial_velocity_max = v1
	m.gravity = grav
	m.damping_min = 4.0
	m.damping_max = 8.0
	m.scale_min = s0
	m.scale_max = s1
	m.scale_curve = _curve(0.35, 1, 0)
	m.angle_min = -180
	m.angle_max = 180
	m.color = c
	m.hue_variation_min = -0.02
	m.hue_variation_max = 0.02
	g.process_material = m
	var b := MeshKit.new().ball(1.0, Vector3.ZERO, 6).mesh()
	var mt := ShaderMaterial.new()
	mt.shader = CHUNK
	g.draw_pass_1 = b
	g.material_override = mt
	return g

func _ring_dust() -> GPUParticles3D:  # leaves sideways from the feet, so the boots stay visible
	var g := _chunks(20, 0.6, Color.WHITE, 0.3, 1.1, 0.07, 0.20, Vector3(0, 0.5, 0), 20.0)
	var m: ParticleProcessMaterial = g.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_height = 0.05
	m.emission_ring_radius = 0.62
	m.emission_ring_inner_radius = 0.42
	m.radial_velocity_min = 2.4
	m.radial_velocity_max = 4.6
	m.velocity_pivot = Vector3.ZERO
	return g

## Milliseconds until the next flash may start, or -1 when `can_wait` is false and it would have to wait.
## Impacts, KOs, body flashes, lightning and the white screen share this limit: at most three flashes in any second.
## What starts within 50 ms is one flash, as when both fighters hit each other at once.
const FLASH_GAP_MS := 340
static func claim_flash(can_wait := false) -> int:
	var now := Time.get_ticks_msec()
	var since := now - _last_flash_ms
	if since >= 0 and since < 50:
		return 0
	if since >= FLASH_GAP_MS:
		_last_flash_ms = now
		return 0
	if not can_wait:
		return -1
	if since >= 0:
		_last_flash_ms += FLASH_GAP_MS
	return _last_flash_ms - now

func _card(at: Vector3, c: Color, size: float, dur: float, spikes := 9.0, bright := 1.0, wait_ms := 0) -> void:
	var k: Dictionary = _cards[_ci]
	_ci = (_ci + 1) % _cards.size()
	k.n.position = at
	k.n.visible = false
	k.t = -wait_ms / 1000.0 / dur
	k.d = dur
	k.s = size
	k.sp = spikes
	k.seed = _rng.randf() * TAU
	k.b = bright * (0.4 if VisualQuality.reduced_motion else 1.0)
	k.c = c

## strength 0..1: a jab is 0.3, a finisher is 1
func hit(at: Vector3, dir: Vector3, c: Color, strength: float) -> void:
	if claim_flash() == 0:
		_card(at, c, lerpf(1.7, 3.6, strength), lerpf(0.24, 0.36, strength), lerpf(7.0, 11.0, strength))
	_spark(at, dir, c, strength)

func _spark(at: Vector3, dir: Vector3, c: Color, strength: float) -> void:
	var g: GPUParticles3D = _hits[_hi]
	_hi = (_hi + 1) % _hits.size()
	g.position = at + Vector3(0, 0, BEHIND)
	(g.process_material as ParticleProcessMaterial).direction = (dir + Vector3(0, 0.35, 0)).normalized()
	(g.material_override as StandardMaterial3D).albedo_color = Color(c.r * 0.5 + 0.9, c.g * 0.5 + 0.8, c.b * 0.5 + 0.55) * 1.3
	g.amount_ratio = lerpf(0.5, 1.0, strength)
	g.restart()

func dust(at: Vector3, c: Color, strength: float) -> void:
	var g: GPUParticles3D = _dust[_di]
	_di = (_di + 1) % _dust.size()
	g.position = at + Vector3(0, 0.08, 0)
	(g.process_material as ParticleProcessMaterial).color = c
	g.amount_ratio = lerpf(0.3, 1.0, strength)
	g.speed_scale = 1.0
	g.restart()

func ko(at: Vector3, c: Color) -> void:
	var wait := claim_flash(true)
	_card(at, Color("#FF2D4A"), 7.0, 0.55, 13.0, 0.9, wait)
	_card(at, c, 4.2, 0.38, 7.0, 0.7, wait)
	debris(at, Color("#FF4A3A"))

## Each FULL SIGNAL ends in its own way. The cubes of MorXel and the tower of Aurelio are in SpecialFx
func finish(kind: String, at: Vector3, dir: Vector3) -> void:
	match kind:
		"RICO":  # The cable discharges
			_card(at, Color("#FFE066"), 5.4, 0.45, 11.0, 1.0, claim_flash(true))
			for i in 3:
				# Past the body and away from the camera: the rival stays clear
				_spark(at + dir * 0.9 + Vector3(0, 0, -0.5), dir.rotated(Vector3.BACK, (i - 1) * 0.9) + Vector3(0, 0, -1.3), Color("#7FE3FF") if i == 1 else Color("#FFE066"), 1.0)
		"ING. VERO":  # The waves close on the rival
			rings(at, Color("#35F0FF"), Color("#8E5BFF"), 7.6)
		"DON AURELIO":  # Everything shakes
			rings(at, Color("#FFC04A"), Color("#D9692A"), 6.2)
			debris(at, Color("#C98A3A"))
		"MORXEL":
			rings(at, Color("#3CFFA6"), Color("#0FA86A"), 5.2)

## Only rings, without the star
func rings(at: Vector3, inner: Color, outer: Color, size: float) -> void:
	var wait := claim_flash(true)
	_card(at, outer, size, 0.6, 0.0, 1.0, wait)
	_card(at, inner, size * 0.62, 0.45, 0.0, 1.0, wait)

## Flies up and back from behind the bodies, so it never covers them
func debris(at: Vector3, color: Color) -> void:
	for i in 2:
		var g: GPUParticles3D = _debris[_bi]
		_bi = (_bi + 1) % 2
		g.position = at + Vector3(0, 0, BEHIND)
		(g.process_material as ParticleProcessMaterial).color = Color("#FFB347") if i else color
		g.restart()

## feet of the fighters, so no card ever covers them
func bodies(a: Vector3, b: Vector3) -> void:
	_card_mat.set_shader_parameter("body_a", a)
	_card_mat.set_shader_parameter("body_b", b)

func _process(delta: float) -> void:
	for k: Dictionary in _cards:
		if k.t > 1.0:
			continue
		k.t += delta / k.d
		k.n.visible = k.t >= 0.0 and k.t <= 1.0
		if k.n.visible:
			k.n.scale = Vector3.ONE * k.s
			k.n.set_instance_shader_parameter("col", k.c)
			k.n.set_instance_shader_parameter("shape", Vector4(k.t, k.sp, k.seed, k.b))

static func ambient(kind: String, c: Color) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var big := kind in ["confetti", "petals"]
	g.amount = 110 if big else 90
	g.lifetime = 9.0
	g.preprocess = 9.0
	g.visibility_aabb = AABB(Vector3(-16, -4, -12), Vector3(32, 16, 24))
	g.position = Vector3(0, 4.0, -3.0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 4.5, 4.0)
	m.direction = Vector3(1, -0.1, 0)
	m.spread = 25
	m.initial_velocity_min = 0.25
	m.initial_velocity_max = 0.8
	m.gravity = Vector3(0, -0.28 if big else 0.02, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 3.0
	m.scale_min = 0.5
	m.scale_max = 1.3
	m.scale_curve = _amb_curve()
	m.color = c
	if big:
		m.angular_velocity_min = -220
		m.angular_velocity_max = 220
		m.hue_variation_min = -0.5 if kind == "confetti" else -0.05
		m.hue_variation_max = 0.5 if kind == "confetti" else 0.05
	g.process_material = m
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_color = Color(1.25, 1.2, 1.1)
	if big:
		var q := QuadMesh.new()
		q.size = Vector2(0.085, 0.055)
		g.draw_pass_1 = q
	else:
		g.draw_pass_1 = MeshKit.new().ball(0.016, Vector3.ZERO, 5).mesh()
	g.material_override = mt
	return g

static func _amb_curve() -> CurveTexture:
	var k := Curve.new()
	k.add_point(Vector2(0, 0))
	k.add_point(Vector2(0.15, 1))
	k.add_point(Vector2(0.85, 1))
	k.add_point(Vector2(1, 0))
	var t := CurveTexture.new()
	t.curve = k
	return t
