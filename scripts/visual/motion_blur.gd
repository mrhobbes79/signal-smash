class_name FighterMotionBlur
extends CompositorEffect
## Per-object motion blur for fighters only (Forward+). Godot has no built-in 3D motion blur; this is a compute pass on the
## engine's own motion vectors. It trails BEHIND the fighter: the current pose stays sharp and the camera never blurs.
## While nobody is fast it is disabled, so it costs nothing and motion vectors are not even produced.

var _rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _samp: RID
var _rects: Array[Rect2i] = []
var _vel: Array[Vector2] = []
var _body: Array[Vector3] = []
var _mx := Mutex.new()

## Null where it does not exist: it needs Forward+
static func create() -> FighterMotionBlur:
	if RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_rendering_device():
		return FighterMotionBlur.new()
	return null

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	access_resolved_color = true
	enabled = false
	_rd = RenderingServer.get_rendering_device()
	if _rd:
		RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	var f: RDShaderFile = load("res://scripts/visual/shaders/motion_blur.glsl")
	var sp := f.get_spirv()
	if sp == null or sp.compile_error_compute != "":
		push_warning("Motion blur off: shader did not compile")
		return
	_shader = _rd.shader_create_from_spirv(sp)
	_pipe = _rd.compute_pipeline_create(_shader)
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_samp = _rd.sampler_create(s)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and _rd:
		if _shader.is_valid():
			_rd.free_rid(_shader)
		if _samp.is_valid():
			_rd.free_rid(_samp)

## all in 3D pixels. rects: area to process. vel: travel per frame. body: centre x, centre y, radius of the fighter
func push(rects: Array[Rect2i], vel: Array[Vector2], body: Array[Vector3]) -> void:
	_mx.lock()
	_rects = rects
	_vel = vel
	_body = body
	_mx.unlock()
	enabled = not rects.is_empty() and _rd != null

func _render_callback(_t: int, data: RenderData) -> void:
	if not _pipe.is_valid():
		return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if b == null:
		return
	var size := b.get_internal_size()
	_mx.lock()
	var rects := _rects.duplicate()
	var vel := _vel.duplicate()
	var body := _body.duplicate()
	_mx.unlock()
	var use := RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var tmp := b.create_texture(&"ss_blur", &"tmp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, use,
		RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var color := b.get_color_layer(0)
	var velocity := b.get_velocity_layer(0)
	if not velocity.is_valid():
		return
	for i in rects.size():
		var r: Rect2i = rects[i].intersection(Rect2i(Vector2i.ZERO, size))
		if r.size.x < 8 or r.size.y < 8:
			continue
		for pass_id in 2:  # 0: gather into tmp, 1: copy back
			var set0 := UniformSetCacheRD.get_cache(_shader, 0,
				[_img(0, tmp if pass_id == 0 else color), _tex(1, color if pass_id == 0 else tmp), _tex(2, velocity)])
			var pc := PackedInt32Array([r.position.x, r.position.y, r.size.x, r.size.y]).to_byte_array()
			pc.append_array(PackedFloat32Array([vel[i].x, vel[i].y, size.x, size.y]).to_byte_array())
			pc.append_array(PackedFloat32Array([pass_id, body[i].x, body[i].y, body[i].z]).to_byte_array())
			var l := _rd.compute_list_begin()
			_rd.compute_list_bind_compute_pipeline(l, _pipe)
			_rd.compute_list_bind_uniform_set(l, set0, 0)
			_rd.compute_list_set_push_constant(l, pc, pc.size())
			_rd.compute_list_dispatch(l, (r.size.x + 7) / 8, (r.size.y + 7) / 8, 1)
			_rd.compute_list_end()

func _img(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = b
	u.add_id(t)
	return u

func _tex(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = b
	u.add_id(_samp)
	u.add_id(t)
	return u
