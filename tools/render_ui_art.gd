extends Node
## Renders the images of the menus from the real arenas and fighters. Run it again whenever they change:
##   godot --path . res://tools/render_ui_art.tscn
##   godot --path . --import
## Add "-- arenas", "-- poses" or "-- portraits" to render only one kind, or "-- arenas 0 3" for some arenas. It needs a window: headless draws nothing.

const FIGHT := "res://scenes/fighters/fight_test.tscn"
const ARENA_SIZE := Vector2i(708, 726)
const POSE_SIZE := Vector2i(900, 1000)
const PORTRAIT_SIZE := Vector2i(960, 1280)  # Saved at half
const OUTLINE: float = 11.0  # Sticker edge, in pixels

## Degrees per limb: x swings it forward or back, z opens it
const POSES := {
	"attack": {"body": Vector3(14, 52, -6), "head": Vector3(-6, -30, 0), "arm_l": Vector3(42, 0, -30), "arm_r": Vector3(-96, -20, 10),
		"leg_l": Vector3(-34, 0, -10), "leg_r": Vector3(40, 0, 10)},
	"win": {"body": Vector3(-6, 24, 5), "head": Vector3(-8, -10, 0), "arm_l": Vector3(-14, 0, -52), "arm_r": Vector3(-14, 0, 158),
		"leg_l": Vector3(12, 0, -16), "leg_r": Vector3(-14, 0, 16)},
}
## Standing, for the cards of the menus. The HUD cuts the head out of it
const PORTRAIT := {"fov": 21.2, "body": Vector3(0, 24, 0), "head": Vector3(-2, -6, 0), "arm_l": Vector3(-8, 0, -20), "arm_r": Vector3(-20, 0, 18),
	"leg_l": Vector3(4, 0, -7), "leg_r": Vector3(-6, 0, 7)}

func _ready() -> void:
	var what: PackedStringArray = OS.get_cmdline_user_args()
	if what.is_empty() or "arenas" in what:
		await _render_arenas()
	if what.is_empty() or "poses" in what:
		await _render_poses()
	if what.is_empty() or "portraits" in what:
		await _render_portraits()
	get_tree().quit()

func _render_arenas() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/arenas")
	GameMgr.selected_weather = 0
	var chosen: Array = Array(OS.get_cmdline_user_args()).filter(func(arg: String) -> bool: return arg.is_valid_int())
	for i in range(GameMgr.ARENA_DATA.size()):
		if not chosen.is_empty() and str(i) not in chosen:
			continue
		GameMgr.selected_arena = i
		var viewport := _add_viewport(ARENA_SIZE)
		var fight: Node3D = load(FIGHT).instantiate()
		viewport.add_child(fight)
		while fight.find_children("*", "FightLoading", false, false):  # It is built behind it
			await get_tree().process_frame
		for node in fight.find_children("*", "CanvasLayer", true, false):
			node.visible = false
		fight._fighter1.visible = false
		fight._fighter2.visible = false
		for shadow in fight._visual._shadows:
			shadow.visible = false
		fight.process_mode = Node.PROCESS_MODE_DISABLED
		var camera: Camera3D = fight._camera
		camera.position = Vector3(0, 4.0, 13.5)
		camera.rotation_degrees.x = -5.0
		if i == 7:  # Its ceiling is low and pale: less of it
			camera.position = Vector3(0, 4.2, 12.0)
			camera.rotation_degrees.x = -11.0
		var image := await _capture(viewport)
		image.save_webp("res://assets/ui/arenas/arena_%d.webp" % i, true, 0.86)
		print("[ART] arena %d" % i)
		viewport.queue_free()

func _render_poses() -> void:
	for i in range(GameMgr.CHARACTER_DATA.size()):
		for pose in POSES:
			var image := await _render_figure(i, POSES[pose], POSE_SIZE)
			image = image.get_region(image.get_used_rect())
			_save("res://assets/ui/pose_%s_%s.webp" % [_file_name(i), pose], image)

## All with the same camera and the feet at the bottom, so they keep their sizes side by side.
## Prints the circles of the heads: they go in HEADS of ui_kit.gd
func _render_portraits() -> void:
	for i in range(GameMgr.CHARACTER_DATA.size()):
		var image := await _render_figure(i, PORTRAIT, PORTRAIT_SIZE)
		var camera: Camera3D = get_child(0).find_children("*", "Camera3D", true, false)[0]
		var turn := Basis.from_euler(PORTRAIT["body"] * PI / 180.0)
		var head := camera.unproject_position(turn * Vector3(0, 1.45, 0.02))
		var chin := camera.unproject_position(turn * Vector3(0, 1.12, 0.02))
		var feet: int = image.get_used_rect().end.y
		var frame := Image.create_empty(PORTRAIT_SIZE.x, PORTRAIT_SIZE.y, false, image.get_format())
		frame.blit_rect(image, Rect2i(Vector2i.ZERO, PORTRAIT_SIZE), Vector2i(0, PORTRAIT_SIZE.y - feet))
		frame.resize(PORTRAIT_SIZE.x / 2, PORTRAIT_SIZE.y / 2, Image.INTERPOLATE_LANCZOS)
		_save("res://assets/ui/crew_%s.webp" % _file_name(i), frame)
		print("[ART] HEADS \"%s\": Vector3(%d, %d, %d)," % [GameMgr.CHARACTER_DATA[i]["name"], head.x / 2.0,
			(head.y + PORTRAIT_SIZE.y - feet) / 2.0, (chin.y - head.y) * 1.14 / 2.0])
		_clear()

func _render_figure(character: int, pose: Dictionary, size: Vector2i) -> Image:
	_clear()
	GameMgr.p1_char_index = character
	var viewport := _add_viewport(size)
	viewport.transparent_bg = true
	var fight: Node3D = load(FIGHT).instantiate()
	add_child(fight)
	while fight.find_children("*", "FightLoading", false, false):  # It is built behind it
		await get_tree().process_frame
	var body: Node3D = fight._visual.rigs[0].duplicate()
	fight.queue_free()
	viewport.add_child(_build_stage(body, pose))
	return await _capture(await _add_sticker_edge(viewport))

func _clear() -> void:
	for child in get_children():
		child.free()

func _file_name(character: int) -> String:
	var words: PackedStringArray = GameMgr.CHARACTER_DATA[character]["name"].split(" ")
	return words[words.size() - 1].to_lower()

func _save(file: String, image: Image) -> void:
	image.save_webp(file, true, 0.9)
	print("[ART] ", file)

func _build_stage(body: Node3D, pose: Dictionary) -> Node3D:
	var stage := Node3D.new()
	body.transform = Transform3D(Basis.from_euler(pose["body"] * PI / 180.0), Vector3.ZERO)
	for joint in FighterRig.PIVOTS:
		var limb: Node3D = body.get_node(joint)
		limb.transform = Transform3D(Basis.from_euler(pose.get(joint, Vector3.ZERO) * PI / 180.0), FighterRig.PIVOTS[joint])
		var part: MeshInstance3D = limb.get_child(0)
		part.material_override = part.material_override.duplicate()
		part.material_override.set_shader_parameter("detail", 0.25)
		part.material_override.set_shader_parameter("gloss", 0.15)  # Or the visors look gray
		part.material_override.next_pass = null  # The edge goes around the whole figure instead
	stage.add_child(body)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = pose.get("fov", 26.0)
	camera.position = Vector3(0.05, 0.75, 5.4)
	camera.rotation_degrees.x = 2.0
	stage.add_child(camera)
	for light in [[Vector3(-30, 35, 0), Color.WHITE, 0.85], [Vector3(-10, -140, 0), Color("#FF4FB8"), 0.8], [Vector3(10, 120, 0), Color("#35E0FF"), 0.45]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_color = light[1]
		sun.light_energy = light[2]
		stage.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#C9B8FF")
	world.environment.ambient_light_energy = 0.45
	stage.add_child(world)
	return stage

## Second pass over the figure: dark line and white edge, as in the key art
func _add_sticker_edge(source: SubViewport) -> SubViewport:
	var viewport := _add_viewport(source.size)
	viewport.transparent_bg = true
	var rect := TextureRect.new()
	rect.texture = source.get_texture()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """shader_type canvas_item;
uniform float width;
float reach(sampler2D image, vec2 uv, vec2 pixel, float radius) {
	float a = 0.0;
	for (int i = 0; i < 40; i++) {
		vec2 d = vec2(cos(float(i) * 0.15708), sin(float(i) * 0.15708)) * radius;
		a = max(a, max(texture(image, uv + d * pixel).a, texture(image, uv + d * 0.5 * pixel).a));
	}
	return a;
}
void fragment() {
	vec4 figure = texture(TEXTURE, UV);
	float dark = max(figure.a, reach(TEXTURE, UV, TEXTURE_PIXEL_SIZE, width * 0.3));
	float white = max(dark, reach(TEXTURE, UV, TEXTURE_PIXEL_SIZE, width));
	vec3 color = mix(vec3(1.0), vec3(0.078, 0.0, 0.169), dark);
	COLOR = vec4(mix(color, figure.rgb / max(figure.a, 0.001), figure.a), white);
}"""
	material.set_shader_parameter("width", OUTLINE)
	rect.material = material
	viewport.add_child(rect)
	return viewport

func _add_viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_8X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport

func _capture(viewport: SubViewport) -> Image:
	for i in range(8):  # Shadows and shaders need some frames
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
