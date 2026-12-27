extends Node
## Renders the images of the menus from the real arenas and fighters. Run it again whenever they change:
##   godot --path . res://tools/render_ui_art.tscn
##   godot --path . --import
## Add "-- arenas" or "-- poses" to render only one kind, or "-- arenas 0 3" for some arenas. It needs a window: headless draws nothing.

const FIGHT := "res://scenes/fighters/fight_test.tscn"
const ARENA_SIZE := Vector2i(708, 726)
const POSE_SIZE := Vector2i(900, 1000)
const OUTLINE: float = 11.0  # Sticker edge, in pixels

## Degrees per limb: x swings it forward or back, z opens it
const POSES := {
	"attack": {"body": Vector3(14, 52, -6), "head": Vector3(-6, -30, 0), "arm_l": Vector3(42, 0, -30), "arm_r": Vector3(-96, -20, 10),
		"leg_l": Vector3(-34, 0, -10), "leg_r": Vector3(40, 0, 10)},
	"win": {"body": Vector3(-6, 24, 5), "head": Vector3(-8, -10, 0), "arm_l": Vector3(-14, 0, -52), "arm_r": Vector3(-14, 0, 158),
		"leg_l": Vector3(12, 0, -16), "leg_r": Vector3(-14, 0, 16)},
}
func _ready() -> void:
	var what: PackedStringArray = OS.get_cmdline_user_args()
	if what.is_empty() or "arenas" in what:
		await _render_arenas()
	if what.is_empty() or "poses" in what:
		await _render_poses()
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
		var image := await _capture(viewport)
		image.save_webp("res://assets/ui/arenas/arena_%d.webp" % i, true, 0.86)
		print("[ART] arena %d" % i)
		viewport.queue_free()

func _render_poses() -> void:
	for i in range(GameMgr.CHARACTER_DATA.size()):
		GameMgr.p1_char_index = i
		for pose in POSES:
			var viewport := _add_viewport(POSE_SIZE)
			viewport.transparent_bg = true
			var fight: Node3D = load(FIGHT).instantiate()
			add_child(fight)
			await get_tree().process_frame
			var body: Node3D = fight._visual.rigs[0].duplicate()
			fight.queue_free()
			viewport.add_child(_build_stage(body, POSES[pose]))
			var image := await _capture(await _add_sticker_edge(viewport))
			image = image.get_region(image.get_used_rect())
			var file: String = "res://assets/ui/pose_%s_%s.webp" % [GameMgr.CHARACTER_DATA[i]["name"].get_slice(" ", GameMgr.CHARACTER_DATA[i]["name"].count(" ")).to_lower(), pose]
			image.save_webp(file, true, 0.9)
			print("[ART] ", file)
			for child in get_children():
				child.queue_free()

func _build_stage(body: Node3D, pose: Dictionary) -> Node3D:
	var stage := Node3D.new()
	body.transform = Transform3D(Basis.from_euler(pose["body"] * PI / 180.0), Vector3.ZERO)
	for joint in FighterRig.PIVOTS:
		var limb: Node3D = body.get_node(joint)
		limb.transform = Transform3D(Basis.from_euler(pose.get(joint, Vector3.ZERO) * PI / 180.0), FighterRig.PIVOTS[joint])
		var part: MeshInstance3D = limb.get_child(0)
		part.material_override = part.material_override.duplicate()
		part.material_override.set_shader_parameter("detail", 0.25)
		part.material_override.next_pass = null  # The edge goes around the whole figure instead
	stage.add_child(body)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 26.0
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
	var viewport := _add_viewport(POSE_SIZE)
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
