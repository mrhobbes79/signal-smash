class_name VisualQuality
extends RefCounted
## Quality level and reduced motion. Static: every visual script reads it, the options panel changes it. Saved between sessions.

enum { LOW, MEDIUM, HIGH }

const SETTINGS_PATH := "user://visual.cfg"
## [LOW, MEDIUM, HIGH]
const TABLE := {
	"render_scale": [0.75, 1.0, 1.0],  # 3D resolution; the HUD stays at native size
	"msaa": [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X],
	"fxaa": [true, false, false],
	"shadow_size": [1024, 2048, 4096],
	"shadow_filter": [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM],
	"cloud_size": [Vector2i(1024, 224), Vector2i(1280, 280), Vector2i(1536, 336)],
	"cloud_slices": [0, 16, 8],  # The strip refreshes one slice per frame: flat cost, no spikes. 0 = drawn once at load
	"cloud_steps": [140, 72, 96],
	"glow": [false, true, true],
	"ssao": [false, false, true],
	"motion_blur": [false, false, true],
	"particles": [0.4, 0.8, 1.0],  # Multiplies the ambient amounts, never the feedback of a hit
	"cloth": [false, true, true],
}

static var level: int = MEDIUM
static var is_auto: bool = true  ## The game lowers the level by itself until the player chooses one
static var reduced_motion: bool = false  ## No blur, shake or camera moves to the fighters, and dim impacts
static var frame_counter: bool = false

static func _static_init() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		var saved: Variant = settings.get_value("visual", "level", MEDIUM)
		level = clampi(int(saved), LOW, HIGH) if saved is int or saved is float else MEDIUM
		is_auto = _read_flag(settings, "is_auto", true)
		reduced_motion = _read_flag(settings, "reduced_motion", false)
		frame_counter = _read_flag(settings, "frame_counter", false)

## Anything but a yes or a no counts as missing
static func _read_flag(settings: ConfigFile, key: String, missing: bool) -> bool:
	var saved: Variant = settings.get_value("visual", key, missing)
	return saved if saved is bool else missing

## 0 is automatic: starts again from medium, and the game lowers it when it is slow
static func choose(option: int) -> void:
	is_auto = option == 0
	level = MEDIUM if is_auto else option - 1

## Saves the settings and applies them to the fight on screen, if there is one
static func commit(tree: SceneTree) -> void:
	var settings := ConfigFile.new()
	settings.set_value("visual", "level", level)
	settings.set_value("visual", "is_auto", is_auto)
	settings.set_value("visual", "reduced_motion", reduced_motion)
	settings.set_value("visual", "frame_counter", frame_counter)
	settings.save(SETTINGS_PATH)
	tree.call_group("visual_quality", "apply_quality")

static func value(key: String) -> Variant:
	return TABLE[key][level]

static func on(key: String) -> bool:
	return bool(value(key)) and not (key == "motion_blur" and reduced_motion)

static func apply(viewport: Viewport) -> void:
	viewport.scaling_3d_scale = value("render_scale")
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.msaa_3d = value("msaa")
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if value("fxaa") else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_debanding = true
	RenderingServer.directional_shadow_atlas_set_size(value("shadow_size"), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(value("shadow_filter"))
