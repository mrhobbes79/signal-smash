class_name ArenaLook
extends Node3D
## Light, sky, haze and clouds of one arena. Replaces the body of fight_test._build_lighting().
## Every arena is one row of LOOKS: everything visual of an arena starts here, also its set and the color of its dust. Colours are what the player sees, the physics only shapes them.

const SKY := preload("res://scripts/visual/shaders/sky.gdshader")
const STRIP := preload("res://scripts/visual/shaders/cloud_strip.gdshader")
const NOISE := preload("res://assets/visual/cloud_noise.res")
const AZ := Vector2(-0.95, 0.95)  # what the camera can ever see, with room for ultrawide
const EL := Vector2(-0.02, 0.33)

## sun: azimuth (0 = straight behind the arena, + = right), elevation. z/m/h: zenith, middle, horizon.
## set: file in scripts/visual/sets. dust: under the feet.
## surf: surface of a platform color, when Surfaces.guess() would choose another.
## spec: shine that the sun leaves on wet or polished floors. rain: color of the rain in a storm.
## cl: coverage, base, top, scale. clit/csh: cloud light and shade. key: light on the fighters only.
const LOOKS := {
	# gold hour, the sun sets in the saddle of the hill
	0: {
		"set": "monterrey", "rain": "#F0C4D4", "dust": "#F7D3B0", "surf": {"a04834": MeshKit.ROOF},
		"sun": Vector2(-12, 5.2), "sc": "#FFB066", "se": 1.9, "z": "#3A1A86", "m": "#E8307C", "h": "#FF9440", "tur": 1.3,
		"scat": 0.55, "art": 0.95, "cl": [0.52, 0.6, 2.5, 0.15], "clit": "#FFB890", "csh": "#8A2F86", "ce": 1.35,
		"key": "#FFF4E6", "ke": 0.95, "fill": 0.22, "amb": 0.55, "fog": "#C2486E", "fd": 0.0050, "air": 0.62, "p": "dust",
		"pc": "#FFCB8A",
	},
	# late morning smog
	1: {
		"set": "cdmx", "rain": "#E4DCC8", "dust": "#D8CDBB", "surf": {"8c4a44": MeshKit.TILE, "d08a3c": MeshKit.WOOD},
		"sun": Vector2(38, 34), "sc": "#FFE9C7", "se": 2.0, "z": "#5E8FC4", "m": "#A9BFD0", "h": "#E3D2B4", "tur": 5.0,
		"scat": 0.20, "art": 0.75, "cl": [0.42, 1.2, 2.0, 0.15], "clit": "#FFF6E6", "csh": "#8FA0B4", "key": "#FFF6E8",
		"ke": 1.4, "fill": 0.6, "amb": 0.9, "fog": "#D9C7A6", "fd": 0.0040, "air": 0.35, "p": "dust", "pc": "#E8DCC4",
	},
	# clear noon by the sea
	2: {
		"set": "rio", "rain": "#C4ECF4", "dust": "#F6E3B0",
		"surf": {"3e9c6b": MeshKit.PAINT, "d8443a": MeshKit.PAINT, "2f74d6": MeshKit.PAINT, "f2b632": MeshKit.PAINT, "8a55cc": MeshKit.PAINT},
		"sun": Vector2(30, 48), "sc": "#FFF3D6", "se": 2.5, "z": "#1677D9", "m": "#46B4F2", "h": "#BFEBF5", "tur": 1.0,
		"scat": 0.25, "art": 0.75, "cl": [0.31, 1.0, 2.6, 0.19], "ce": 1.5, "clit": "#FFFFFF", "csh": "#A9CDEE", "key": "#FFF9EC",
		"ke": 1.3, "fill": 0.55, "amb": 0.95, "fog": "#BFE6F2", "fd": 0.003, "air": 0.6, "p": "petals", "pc": "#FFE14D",
	},
	# indoor, blue screens
	3: {
		"set": "dallas", "dust": "#6FA8C4", "surf": {"3a4a62": MeshKit.TILE, "b4c8e8": MeshKit.PAINT},
		"indoor": true, "sun": Vector2(-20, 20), "sc": "#38E1FF", "se": 1.1, "z": "#070B1C", "m": "#0E2242",
		"h": "#16506E", "tur": 1.0, "scat": 0.0, "art": 0.8, "cl": [0.0, 1.0, 2.0, 0.17], "clit": "#335577",
		"csh": "#0A1428", "key": "#E6F6FF", "ke": 1.9, "fill": 0.5, "amb": 1.1, "fog": "#0C2A44", "fd": 0.014, "air": 0.0,
		"p": "motes", "pc": "#5FE6FF",
	},
	# cold dawn over the cloud sea
	4: {
		"set": "bogota", "rain": "#D2F0E0", "dust": "#CFE3C8", "surf": {"5f8458": MeshKit.ROCK, "7d5e42": MeshKit.WOOD},
		"sun": Vector2(22, 9), "sc": "#FFD9A8", "se": 2.1, "z": "#4C7AA8", "m": "#9CC3C9", "h": "#F4E2CC", "tur": 2.0,
		"scat": 0.35, "art": 0.6, "cl": [0.40, 1.0, 2.2, 0.17], "clit": "#FFF0D8", "csh": "#7D97A8", "key": "#FFF4E2",
		"ke": 1.4, "fill": 0.6, "amb": 0.7, "fog": "#BFDDE6", "fd": 0.0042, "air": 0.4, "p": "motes", "pc": "#E9FFC8",
	},
	# storm light on the plain
	5: {
		"set": "buenos_aires", "rain": "#F0E4B8", "dust": "#EBD9A0", "surf": {"a2674a": MeshKit.ROCK, "8a5a38": MeshKit.WOOD},
		"sun": Vector2(-34, 12), "sc": "#FFD27A", "se": 2.4, "z": "#2F4A66", "m": "#7C8FA0", "h": "#FFD98A", "tur": 1.8,
		"scat": 0.35, "art": 0.6, "cl": [0.66, 0.9, 3.2, 0.13], "clit": "#FFE2A0", "csh": "#4A5A72", "key": "#FFF2D6",
		"ke": 1.45, "fill": 0.5, "amb": 0.8, "fog": "#AEB4B0", "fd": 0.006, "air": 0.5, "p": "seeds", "pc": "#FFF0B8",
	},
	# neon dusk
	6: {
		"set": "miami", "rain": "#F4C0F4", "dust": "#FFE3C0", "surf": {"cdb3b8": MeshKit.TILE, "f29ac0": MeshKit.PAINT, "3fb7d9": MeshKit.PAINT},
		"sun": Vector2(-19, 3.4), "sc": "#FF7FB0", "se": 1.45, "spec": 0.22, "z": "#1C1454", "m": "#B52C9A", "h": "#FF8A5C", "tur": 1.4,
		"scat": 0.30, "art": 0.75, "cl": [0.44, 1.1, 2.2, 0.18], "clit": "#FF9EC4", "csh": "#4A2A86", "key": "#FFEAF4",
		"ke": 1.6, "fill": 0.45, "amb": 0.8, "fog": "#7E3FA6", "fd": 0.005, "air": 0.6, "p": "motes", "pc": "#7DF3FF",
	},
	# indoor, day through the skylights
	7: {
		"set": "expo", "dust": "#DCE4F2", "surf": {"3566b8": MeshKit.FABRIC, "c8503c": MeshKit.PLASTIC, "1c8c84": MeshKit.PLASTIC, "5e6e88": MeshKit.METAL},
		"indoor": true, "sun": Vector2(-25, 44), "sc": "#FFF4E0", "se": 1.7, "z": "#9FC0E4", "m": "#C6DAEE", "h": "#E9EEF2",
		"tur": 1.0, "scat": 0.0, "art": 0.8, "cl": [0.0, 1.0, 2.0, 0.17], "clit": "#FFFFFF", "csh": "#B0C4DC",
		"key": "#FFFFFF", "ke": 1.5, "fill": 0.55, "amb": 0.8, "fog": "#9DB7D4", "fd": 0.0065, "air": 0.0, "p": "motes",
		"pc": "#FFFFFF",
	},
	# indoor, gala night
	8: {
		"set": "gala", "dust": "#D8B8F0",
		"surf": {"46287a": MeshKit.TILE, "a8346e": MeshKit.FABRIC, "c79a4c": MeshKit.PLASTIC, "c9a2d8": MeshKit.TILE},
		"indoor": true, "sun": Vector2(25, 40), "sc": "#FFC873", "se": 0.7, "spec": 0.1, "z": "#1A0A3A", "m": "#4A2080", "h": "#8A4A9A",
		"tur": 1.0, "scat": 0.0, "art": 0.8, "cl": [0.0, 1.0, 2.0, 0.17], "clit": "#7744AA", "csh": "#1A0C3C",
		"key": "#FFF3D6", "ke": 1.9, "fill": 0.6, "amb": 1.2, "fog": "#3A1A6A", "fd": 0.009, "air": 0.0, "p": "confetti",
		"pc": "#FFD24D",
	},
	# blue hour party
	9: {
		"set": "feria", "rain": "#F0B8CC", "dust": "#F0B8A0",
		"surf": {"b0664e": MeshKit.TILE, "1e8c66": MeshKit.WOOD, "c23a72": MeshKit.WOOD, "c08a4e": MeshKit.WOOD, "5a3a7e": MeshKit.PLASTIC},
		"sun": Vector2(-14, -3.0), "sc": "#B9A6F0", "se": 1.0, "spec": 0.15, "z": "#0C1F5C", "m": "#3A4BAE", "h": "#F28E6E", "tur": 1.4,
		"scat": 0.30, "art": 0.8, "cl": [0.36, 1.2, 2.2, 0.17], "clit": "#C68AC0", "csh": "#28347E", "key": "#FFF0DC",
		"ke": 1.8, "fill": 0.6, "amb": 1.0, "fog": "#3F4390", "fd": 0.0032, "air": 0.4, "p": "confetti", "pc": "#FF5C8A",
	},
}
## Weather rewrites part of the row, so 10 arenas x 3 weathers need no extra art.
const NIGHT := {
	"sun": Vector2(20, 26), "sc": "#A9C8FF", "se": 0.9, "z": "#050A20", "m": "#0E1B45", "h": "#24386E", "tur": 0.6,
	"scat": 0.0, "art": 0.75, "clit": "#6F8CC8", "csh": "#0C1430", "key": "#E4EEFF", "ke": 1.7, "fill": 0.3, "amb": 0.9,
	"fog": "#16244E", "air": 0.5, "stars": 1.0, "windows": 0.62,
}
const STORM := {
	"sun": Vector2(-20, 30), "sc": "#B8C4D6", "se": 0.8, "z": "#1C2430", "m": "#39434F", "h": "#6C7780", "tur": 3.0,
	"scat": 0.0, "art": 0.8, "clit": "#8A97A6", "csh": "#1E2630", "key": "#F2F6FF", "ke": 1.5, "fill": 0.4, "amb": 0.9,
	"fog": "#4B5763", "air": 0.4, "windows": 0.5,
}

var look: Dictionary
var env: Environment
var sun: DirectionalLight3D
var _strip: SubViewport
var _strip_mat: ShaderMaterial
var _slice: ColorRect
var _t := 0.0
var _frame := 0

static func row(arena: int, weather: int) -> Dictionary:
	var r: Dictionary = LOOKS[clampi(arena, 0, 9)].duplicate()
	if weather == 1 and not r.has("indoor"):
		r.merge(NIGHT, true)
	elif weather == 2 and not r.has("indoor"):
		r.merge(STORM, true)
		r.cl = [0.82, 0.8, 3.0, 0.14]
	return r

## The scenery of an arena
static func build_set(arena: int, new_weather: int) -> SetKit:
	return load("res://scripts/visual/sets/%s_set.gd" % LOOKS[arena]["set"]).new().setup(new_weather, dir_from(row(arena, new_weather).sun))

static func dir_from(a: Vector2) -> Vector3:
	var az := deg_to_rad(a.x)
	var el := deg_to_rad(a.y)
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))

func setup(arena: int, weather: int) -> ArenaLook:
	name = "ArenaLook"
	look = row(arena, weather)
	var sd := dir_from(look.sun)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var m := ShaderMaterial.new()
	m.shader = SKY
	var sun_energy: float = 7.0
	if look.has("indoor") or weather == 2:
		sun_energy = 0.0
	elif weather == 1:  # The moon
		sun_energy = 1.2
	for kv: Array in [["sun_dir", sd], ["sun_tint", Color(look.sc)], ["zenith", Color(look.z)], ["mid", Color(look.m)],
		["horizon", Color(look.h)], ["turbidity", look.tur], ["scatter", look.scat], ["art", look.art],
		["cloud_lit", Color(look.clit)], ["cloud_shade", Color(look.csh)], ["cloud_energy", look.get("ce", 1.1)],
		["stars", look.get("stars", 0.0)], ["az_range", AZ], ["el_range", EL], ["sun_energy", sun_energy],
		["sun_size", 0.022 if weather == 1 else 0.034]]:
		m.set_shader_parameter(kv[0], kv[1])
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = look.amb
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.06
	# distance haze: takes the sky color, brightens toward the sun
	env.fog_enabled = true
	env.fog_light_color = Color(look.fog)
	env.fog_density = look.fd
	env.fog_aerial_perspective = look.air
	env.fog_sun_scatter = 0.10
	env.fog_sky_affect = 0.0
	env.fog_height = -5.0
	env.fog_height_density = 0.10
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 2.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 0.7
	env.ssao_intensity = 2.2
	# the sun of the sky, behind the stage: rims, long shadows toward the camera
	sun = _light(-dir_from(Vector2(look.sun.x, maxf(look.sun.y, 16.0))), Color(look.sc), look.se, 0xFFFFF)
	sun.light_specular = look.get("spec", 1.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 38.0
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 0.9
	_light(Vector3(0.55, -0.75, -0.75), Color(look.key), look.fill, 1)  # stage fill: set only
	_light(Vector3(0.45, -0.55, -0.9), Color(look.key), look.ke, 2)  # fighter key: render layer 2 only
	if not look.has("indoor") and look.cl[0] > 0.0:
		_build_clouds(m, sd)
	apply_quality()
	return self

## Runs again when the player changes the quality in the middle of a fight
func apply_quality() -> void:
	env.glow_enabled = VisualQuality.on("glow")
	env.ssao_enabled = VisualQuality.on("ssao")
	if _strip:
		_strip.size = VisualQuality.value("cloud_size")
		_slice.position.x = 0.0
		_slice.size = _strip.size
		_strip_mat.set_shader_parameter("steps", VisualQuality.value("cloud_steps"))
		_strip.render_target_update_mode = SubViewport.UPDATE_ONCE
		_frame = 0  # Draws the whole strip again

func _light(d: Vector3, c: Color, e: float, mask: int) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
	l.light_color = c
	l.light_energy = e
	l.light_cull_mask = mask
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(l)
	return l

func _build_clouds(sky_mat: ShaderMaterial, sd: Vector3) -> void:
	_strip = SubViewport.new()
	_strip.disable_3d = true
	_strip.transparent_bg = true
	_strip.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	_slice = ColorRect.new()
	_strip_mat = ShaderMaterial.new()
	_strip_mat.shader = STRIP
	_slice.material = _strip_mat
	for kv: Array in [["noise", NOISE], ["sun_dir", sd], ["light_dir", Vector3(signf(sd.x + 0.001) * 0.65, 0.75, 0.25)],
		["coverage", look.cl[0]], ["base_h", look.cl[1]], ["top_h", look.cl[2]], ["scale", look.cl[3]],
		["az_range", AZ], ["el_range", EL]]:
		_strip_mat.set_shader_parameter(kv[0], kv[1])
	_strip.add_child(_slice)
	add_child(_strip)
	sky_mat.set_shader_parameter("clouds", _strip.get_texture())

func _process(delta: float) -> void:
	if _strip == null:
		return
	var n: int = VisualQuality.value("cloud_slices")
	_t += delta
	_frame += 1
	# the first frames draw the whole strip
	if n == 0 or _frame < 4:
		return
	var w := ceilf(_strip.size.x / float(n))
	_slice.position.x = w * (_frame % n)
	_slice.size.x = w
	_strip_mat.set_shader_parameter("drift", _t * 0.004)
	_strip.render_target_update_mode = SubViewport.UPDATE_ONCE

## 0 = normal, 1 = darkest. Fighters keep their own light, so the set goes dark and they stay lit (super flash).
func dim(k: float) -> void:
	env.background_energy_multiplier = lerpf(1.0, 0.16, k)
	env.fog_light_energy = lerpf(1.0, 0.22, k)
	env.ambient_light_energy = lerpf(look.amb, look.amb * 0.45, k)
	sun.light_energy = lerpf(look.se, look.se * 0.25, k)

func lightning(on: bool) -> void:
	env.background_energy_multiplier = 1.7 if on and not VisualQuality.reduced_motion else (1.15 if on else 1.0)
