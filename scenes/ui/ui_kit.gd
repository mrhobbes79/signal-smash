extends RefCounted
## Shared look of the menus and the fight HUD: 2000s party fighter.
## Static helpers called from the _draw() of each screen with itself as `ci`.

const INK := Color("#14002B")    ## Panels and outlines
const PINK := Color("#FF00AA")
const CYAN := Color("#00FFFF")
const SUN := Color("#FFD23F")
const TEXT := Color.WHITE
const SOFT := Color("#DCCFF7")   ## Secondary text
const GOOD := Color("#3DF58C")
const BAD := Color("#FF8A8A")
const P1 := Color("#35E0FF")
const P2 := Color("#FF86CF")

const LOGO := preload("res://assets/ui/logo.webp")
const PORTRAITS := {
	"RICO": preload("res://assets/ui/crew_rico.webp"),
	"ING. VERO": preload("res://assets/ui/crew_vero.webp"),
	"DON AURELIO": preload("res://assets/ui/crew_aurelio.webp"),
	"MORXEL": preload("res://assets/ui/crew_morxel.webp"),
}

## Action poses and arena thumbnails: made by tools/render_ui_art.tscn
const POSES := {
	"RICO": {"attack": preload("res://assets/ui/pose_rico_attack.webp"), "win": preload("res://assets/ui/pose_rico_win.webp")},
	"ING. VERO": {"attack": preload("res://assets/ui/pose_vero_attack.webp"), "win": preload("res://assets/ui/pose_vero_win.webp")},
	"DON AURELIO": {"attack": preload("res://assets/ui/pose_aurelio_attack.webp"), "win": preload("res://assets/ui/pose_aurelio_win.webp")},
	"MORXEL": {"attack": preload("res://assets/ui/pose_morxel_attack.webp"), "win": preload("res://assets/ui/pose_morxel_win.webp")},
}
const ARENAS: Array[Texture2D] = [
	preload("res://assets/ui/arenas/arena_0.webp"),
	preload("res://assets/ui/arenas/arena_1.webp"),
	preload("res://assets/ui/arenas/arena_2.webp"),
	preload("res://assets/ui/arenas/arena_3.webp"),
	preload("res://assets/ui/arenas/arena_4.webp"),
	preload("res://assets/ui/arenas/arena_5.webp"),
	preload("res://assets/ui/arenas/arena_6.webp"),
	preload("res://assets/ui/arenas/arena_7.webp"),
	preload("res://assets/ui/arenas/arena_8.webp"),
	preload("res://assets/ui/arenas/arena_9.webp"),
]
## Circle around the head of each portrait: center and radius in its pixels. tools/render_ui_art.gd prints them
const HEADS := {
	"RICO": Vector3(226, 158, 118),
	"ING. VERO": Vector3(226, 158, 118),
	"DON AURELIO": Vector3(226, 158, 118),
	"MORXEL": Vector3(226, 158, 118),
}

const SKEW: float = 0.22  ## Horizontal lean of panels and titles

static var _display: FontVariation

## Heavy italic made from the engine font
static func display_font() -> Font:
	if _display == null:
		_display = FontVariation.new()
		_display.base_font = ThemeDB.fallback_font
		_display.variation_embolden = 0.9
		_display.variation_transform = Transform2D(Vector2(1.0, SKEW), Vector2(0.0, 1.0), Vector2.ZERO)
	return _display

## Text with an outline. `pos` is the baseline; with `width` it is aligned and shrunk to fit.
static func text(ci: CanvasItem, pos: Vector2, string: String, size: int, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, font: Font = null) -> void:
	if font == null:
		font = ThemeDB.fallback_font
	size = fit(string, size, width, font)
	ci.draw_string_outline(font, pos, string, align, width, size, maxi(size / 5, 6), Color(INK, color.a))
	ci.draw_string(font, pos, string, align, width, size, color)

static func title(ci: CanvasItem, pos: Vector2, string: String, size: int, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	text(ci, pos, string, size, color, align, width, display_font())

## Largest size, up to `size`, at which the string fits in `width`
static func fit(string: String, size: int, width: float, font: Font) -> int:
	while width > 0.0 and size > 16 and font.get_string_size(string, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size

static func slanted(rect: Rect2) -> PackedVector2Array:
	var lean: float = minf(rect.size.y * SKEW, 26.0)
	return PackedVector2Array([rect.position + Vector2(lean, 0), rect.position + Vector2(rect.size.x + lean, 0),
		rect.end, rect.position + Vector2(0, rect.size.y)])

## Leaning panel with a hard shadow and a coloured edge
static func panel(ci: CanvasItem, rect: Rect2, edge: Color, fill: Color = Color(INK, 0.92), border: float = 4.0) -> void:
	ci.draw_colored_polygon(slanted(Rect2(rect.position + Vector2(8, 8), rect.size)), Color(0, 0, 0, 0.45))
	var points := slanted(rect)
	ci.draw_colored_polygon(points, fill)
	points.append(points[0])
	ci.draw_polyline(points, edge, border, true)

## Straight panel, for screens with a lot of data
static func card(ci: CanvasItem, rect: Rect2, edge: Color) -> void:
	ci.draw_rect(Rect2(rect.position + Vector2(8, 8), rect.size), Color(0, 0, 0, 0.4))
	ci.draw_rect(rect, Color(INK, 0.93))
	ci.draw_rect(rect, edge, false, 5.0)

## The arenas of the associations keep their name
static func arena_name(arena: Dictionary) -> String:
	return LocaleManager.t(arena.get("name_key", arena["name"]))

static func player_color(pid: int) -> Color:
	return P1 if pid == 1 else P2

## Mini-games: the space between the score bar and the controls strip, that minigame_test draws
const MINI_TOP: float = 116.0
const MINI_BOTTOM: float = 50.0

static func play_area(ci: CanvasItem, with_background: bool = false) -> Rect2:
	var s := ci.get_viewport_rect().size
	if with_background:
		background(ci, Time.get_ticks_msec() / 1000.0, Color("#2A0A6E"), Color("#8A1470"))
	return Rect2(0, MINI_TOP, s.x, s.y - MINI_TOP - MINI_BOTTOM)

static func bar(ci: CanvasItem, rect: Rect2, ratio: float, color: Color) -> void:
	ci.draw_colored_polygon(slanted(rect), Color("#3A2A5C"))
	if ratio > 0.0:
		ci.draw_colored_polygon(slanted(Rect2(rect.position, Vector2(rect.size.x * minf(ratio, 1.0), rect.size.y))), color)

## Animated background: gradient, sun rays, signal rings and halftone
static func background(ci: CanvasItem, t: float, top: Color = Color("#3B0A8C"), bottom: Color = Color("#E0148C")) -> void:
	var s := ci.get_viewport_rect().size
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	var center := Vector2(s.x / 2.0, s.y * 0.62)
	for i in range(18):
		var a: float = i * TAU / 18.0 + t * 0.04
		ci.draw_colored_polygon(PackedVector2Array([center, center + Vector2.from_angle(a) * 1400.0,
			center + Vector2.from_angle(a + TAU / 36.0) * 1400.0]), Color(1, 1, 1, 0.055))
	for i in range(3):
		ci.draw_arc(center, 330.0 + i * 170.0 + sin(t * 1.2 + i) * 10.0, 0, TAU, 96,
			Color([CYAN, Color.WHITE, SUN][i], 0.16), 8.0, true)
	for y in range(9):
		for x in range(49):
			ci.draw_circle(Vector2(x * 40.0 + (y % 2) * 20.0, s.y - y * 26.0), 9.0 - y, Color(INK, 0.35))

## Title strip at the top of a screen
static func header(ci: CanvasItem, string: String) -> void:
	var s := ci.get_viewport_rect().size
	ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, 78), Vector2(0, 104)]), INK)
	ci.draw_line(Vector2(0, 106), Vector2(s.x, 80), PINK, 6.0, true)
	title(ci, Vector2(48, 74), string, 56, SUN, HORIZONTAL_ALIGNMENT_LEFT, s.x - 96)

## Controls strip at the bottom of a screen; one line per entry of `lines`: [text, color]
static func footer(ci: CanvasItem, lines: Array) -> void:
	var s := ci.get_viewport_rect().size
	var h: float = 24.0 + lines.size() * 34.0
	ci.draw_rect(Rect2(0, s.y - h, s.x, h), INK)
	ci.draw_rect(Rect2(0, s.y - h, s.x, 4), CYAN)
	for i in range(lines.size()):
		text(ci, Vector2(48, s.y - h + 38 + i * 34), lines[i][0], 24, lines[i][1], HORIZONTAL_ALIGNMENT_LEFT, s.x - 96)

## Big button; the selected one is yellow and breathes
static func button(ci: CanvasItem, rect: Rect2, label: String, is_selected: bool, t: float, size: int = 40) -> void:
	if is_selected:
		rect = rect.grow_individual(6.0 + sin(t * 5.0) * 4.0, 0, 6.0 + sin(t * 5.0) * 4.0, 0)
	panel(ci, rect, INK if is_selected else PINK, SUN if is_selected else Color(INK, 0.9), 5.0 if is_selected else 3.0)
	var pos := rect.position + Vector2(30, rect.size.y / 2.0 + fit(label, size, rect.size.x - 60, display_font()) * 0.36)
	if is_selected:
		ink_title(ci, pos, label, size, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 40)
	else:
		title(ci, pos, label, size, TEXT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 40)

## Dark title without outline, for bright panels
static func ink_title(ci: CanvasItem, pos: Vector2, string: String, size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	ci.draw_string(display_font(), pos, string, align, width, fit(string, size, width, display_font()), INK)

## Selection screens: who is missing and what they have to press
static func join_prompt(ci: CanvasItem, t: float, p1_ready: bool, p2_ready: bool, p2_key: String = "SELECT_JOIN_P2") -> void:
	if p1_ready and p2_ready:
		return
	var string: String = LocaleManager.t(p2_key) % ("SHIFT" if InputManager.get_device(1) < 0 else "A")
	if p2_ready:
		string = LocaleManager.t("SELECT_JOIN_P1") % (LocaleManager.t("KEY_SPACE_NAME") if InputManager.get_device(0) < 0 else "A")
		if InputManager.has_lone_pad():
			string = LocaleManager.t("SELECT_LONE_PAD")
	var s := ci.get_viewport_rect().size
	var color: Color = P1 if p2_ready else P2
	panel(ci, Rect2(s.x / 2.0 - 560, 890, 1090, 70), INK, color.lerp(Color.WHITE, (sin(t * 5.0) + 1.0) * 0.25), 5.0)
	ci.draw_string(display_font(), Vector2(s.x / 2.0 - 530, 939), string, HORIZONTAL_ALIGNMENT_CENTER, 1050, fit(string, 40, 1050, display_font()), INK)

## Character art with its feet at `feet`; `mirror` makes it look the other way
static func portrait(ci: CanvasItem, character: String, feet: Vector2, height: float, mirror: bool = false, tint: Color = Color.WHITE) -> void:
	var texture: Texture2D = PORTRAITS[character]
	var width: float = height * texture.get_width() / texture.get_height()
	ci.draw_set_transform(feet, 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
	ci.draw_texture_rect(texture, Rect2(-width / 2.0, -height, width, height), false, tint)
	ci.draw_set_transform(Vector2.ZERO)

## Character in action, centered on `center`: "attack" or "win". They look to the right
static func pose(ci: CanvasItem, character: String, action: String, center: Vector2, height: float, mirror: bool = false) -> void:
	var texture: Texture2D = POSES[character][action]
	var size := Vector2(height * texture.get_width() / texture.get_height(), height)
	ci.draw_set_transform(center, 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
	ci.draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
	ci.draw_set_transform(Vector2.ZERO)

## Art, name, role, stats and quote of a character
static func character_card(ci: CanvasItem, character: Dictionary, card: Rect2, edge: Color, bob: float = 0.0, tint: Color = Color.WHITE) -> void:
	panel(ci, card, edge, INK)
	ci.draw_colored_polygon(slanted(Rect2(card.position + Vector2(10, 10), Vector2(card.size.x - 20, card.size.y - 358))), Color(character["color"]).darkened(0.35))
	portrait(ci, character["name"], card.position + Vector2(card.size.x / 2.0 + 8, card.size.y - 344 + bob), card.size.y - 354, false, tint)
	var left: float = card.position.x + 32
	var inner: float = card.size.x - 62
	var y: float = card.end.y - 298
	title(ci, Vector2(left, y), character["name"], 44, TEXT, HORIZONTAL_ALIGNMENT_LEFT, inner)
	text(ci, Vector2(left, y + 36), LocaleManager.t(character["role"]), 26, SUN, HORIZONTAL_ALIGNMENT_LEFT, inner)
	for stat in character["stats"]:
		text(ci, Vector2(left - 6, y + 80), LocaleManager.t("STAT_" + stat), 24, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 146)
		bar(ci, Rect2(left + 144, y + 60, inner - 160, 22), character["stats"][stat] / 10.0, CYAN)
		y += 40
	text(ci, Vector2(left - 10, card.end.y - 18), "\"%s\"" % LocaleManager.t(character["catchphrase"]), 24, TEXT, HORIZONTAL_ALIGNMENT_LEFT, inner)

## Round badge with the head of a character
static func head(ci: CanvasItem, character: String, center: Vector2, radius: float, color: Color, mirror: bool = false) -> void:
	var texture: Texture2D = PORTRAITS[character]
	var crop: Vector3 = HEADS[character]
	var points: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	for i in range(40):
		var direction := Vector2.from_angle(i * TAU / 40.0)
		points.append(center + direction * radius)
		uvs.append((Vector2(crop.x, crop.y) + direction * Vector2(-crop.z if mirror else crop.z, crop.z)) / texture.get_size())
	ci.draw_circle(center, radius + 4.0, INK)
	ci.draw_circle(center, radius, color.darkened(0.45))
	ci.draw_colored_polygon(points, Color.WHITE, uvs, texture)
	ci.draw_arc(center, radius, 0, TAU, 64, color, 5.0, true)

## Style of the Label nodes the fight and the pause menu use
static func style_label(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_override("font", display_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", size / 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
