class_name Surfaces
extends RefCounted
## The one shared prop material and the rules that turn today's flat colours into surfaces.

const MAPS := preload("res://assets/visual/surfaces.res")
const SHADER := preload("res://scripts/visual/shaders/surface.gdshader")
static var _mat: ShaderMaterial
static var _plain: ShaderMaterial
static var _see_through: ShaderMaterial
static var palette := {}  ## arena override: Color html -> surface layer

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("maps", MAPS)
	return _mat

## The same without texture, shine or shadows on it, for the far pieces of the low quality: from there it hardly shows
static func plain_material() -> ShaderMaterial:
	if _plain == null:
		_plain = ShaderMaterial.new()
		_plain.shader = Shader.new()
		_plain.shader.code = SHADER.code.replace("render_mode diffuse_burley, specular_schlick_ggx",
			"#define PLAIN\nrender_mode diffuse_lambert, specular_disabled, shadows_disabled")
	return _plain

## Fades a piece that covers a fighter. amount: 0 solid, 1 invisible. dull: also takes away its shine
static func fade(node: MeshInstance3D, amount: float, dull: float) -> void:
	node.transparency = amount
	node.set_instance_shader_parameter("faded", dull)
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	# The Compatibility renderer ignores `transparency`: there the piece changes to a material with its own opacity
	if _see_through == null:
		_see_through = ShaderMaterial.new()
		_see_through.shader = Shader.new()
		_see_through.shader.code = SHADER.code.replace("render_mode", "#define SEE_THROUGH\nrender_mode")
		_see_through.set_shader_parameter("maps", MAPS)
	if amount > 0.0 and node.material_override != _see_through:
		node.set_meta("solid", node.material_override)
		node.material_override = _see_through
	elif amount == 0.0 and node.has_meta("solid"):
		node.material_override = node.get_meta("solid")
	node.set_instance_shader_parameter("opacity", 1.0 - amount)

## Color for the copies of a MultiMesh. The Compatibility renderer converts it by itself, the others do not
static func copy_color(color: Color) -> Color:
	return color if RenderingServer.get_current_rendering_method() == "gl_compatibility" else color.srgb_to_linear()

static func dress(mi: GeometryInstance3D, color: Color, layer := 0, metallic := 0.0, tiles := 0.4, emission := 0.0,
	sway := 0.0) -> void:
	mi.material_override = material()
	mi.set_instance_shader_parameter("tint", color)
	mi.set_instance_shader_parameter("surf", Vector4(layer, metallic, tiles, emission))
	if sway > 0.0:
		mi.set_instance_shader_parameter("sway", sway)

## Surface for a mesh that only knows its colour. Greys become metal or concrete by size, browns wood, greens foliage.
static func guess(color: Color, size: Vector3) -> int:
	if palette.has(color.to_html(false)):
		return palette[color.to_html(false)]
	var big := maxf(size.x, maxf(size.y, size.z))
	if color.s < 0.28:
		return MeshKit.CONCRETE if big > 1.4 else MeshKit.METAL
	if color.h > 0.02 and color.h < 0.12 and color.v < 0.62:
		return MeshKit.WOOD
	if color.h > 0.20 and color.h < 0.42 and big < 6.0:
		return MeshKit.FOLIAGE
	return MeshKit.PAINT
