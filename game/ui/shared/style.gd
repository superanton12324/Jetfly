extends RefCounted
## Shared look of the menu and the HUD. Use: const S := preload("res://ui/shared/style.gd")
## Sizes are in canvas units: the canvas is 1600x900 or larger (stretch mode canvas_items, expand).

# Ink and paper, one warm accent. Red is for danger only.
const INK := Color(0.027, 0.039, 0.047)
const GLASS := Color(0.035, 0.050, 0.060, 0.80)
const GLASS_SOFT := Color(0.035, 0.050, 0.060, 0.55)
const TEXT := Color(0.945, 0.925, 0.885)
const MUTED := Color(0.945, 0.925, 0.885, 0.68)
const FAINT := Color(0.945, 0.925, 0.885, 0.38)
const LINE := Color(0.945, 0.925, 0.885, 0.16)
const LINE_STRONG := Color(0.945, 0.925, 0.885, 0.42)
const ACCENT := Color(0.965, 0.635, 0.235)
const ACCENT_SOFT := Color(0.965, 0.635, 0.235, 0.16)
const DANGER := Color(0.93, 0.33, 0.22)
const GOLD := Color(0.93, 0.76, 0.36)
const SILVER := Color(0.80, 0.83, 0.85)
const BRONZE := Color(0.76, 0.50, 0.32)

# Type sizes.
const T_SMALL := 17
const T_BODY := 20
const T_ITEM := 25
const T_HEAD := 44
const T_TITLE := 132

# Spacing steps and motion (seconds).
const GAP := 8
const MARGIN := 72
const FAST := 0.15
const SLOW := 0.25

static var _fonts := {}

## Tall narrow face for titles and big words.
static func display() -> Font:
	return _font("display", ["DIN Condensed", "Avenir Next Condensed", "Oswald", "Helvetica Neue", "Arial Narrow"], 700, 1)

## Reading text and labels.
static func body() -> Font:
	return _font("body", ["Avenir Next Condensed", "Avenir Next", "Helvetica Neue", "Arial"], 500, 0)

static func bold() -> Font:
	return _font("bold", ["Avenir Next Condensed", "Avenir Next", "Helvetica Neue", "Arial"], 700, 0)

## Figures: times, speed, height. All digits have the same width.
static func digits() -> Font:
	return _font("digits", ["DIN Alternate", "Avenir Next", "Helvetica Neue", "Arial"], 700, 0)

## The Mac brings the faces above. Elsewhere Noto Sans comes with the game, in about the same width. --noto shows it on a Mac.
const WIDE := {"display": 62.5, "body": 75.0, "bold": 75.0, "digits": 87.5}
static func face(key: String, names: Array, weight: int) -> Font:
	if OS.get_name() == "macOS" and not Shot.args.has("noto"):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(names)
		f.font_weight = weight
		return f
	var v := FontVariation.new()
	v.base_font = load("res://ui/shared/fonts/NotoSans.ttf").duplicate()
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("wdth"): WIDE[key]}
	return v

static func _font(key: String, names: Array, weight: int, spacing: int) -> Font:
	if not _fonts.has(key):
		var f := face(key, names, weight)
		var raw: Font = f.base_font if f is FontVariation else f
		raw.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		raw.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		var v: FontVariation = f if f is FontVariation else FontVariation.new()
		if v != f: v.base_font = f
		v.spacing_glyph = spacing
		if key == "digits":
			v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		_fonts[key] = v
	return _fonts[key]

## Draws text with its baseline at pos. align: -1 left, 0 centred, 1 right of pos.
static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, color := TEXT, align := -1) -> float:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pos.x -= w * (align + 1) * 0.5
	ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w

## One screen pixel in canvas units, so hairlines never vanish in small windows.
static func hair(ci: CanvasItem) -> float:
	return 1.0 / maxf(ci.get_viewport().get_final_transform().x.x, 0.01)

## Outline of a rectangle, inside its edge.
static func frame(ci: CanvasItem, r: Rect2, color := LINE_STRONG, w := 1.0) -> void:
	w = maxf(w, hair(ci))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), color)
	ci.draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), color)
	ci.draw_rect(Rect2(r.position.x, r.position.y + w, w, r.size.y - 2.0 * w), color)
	ci.draw_rect(Rect2(r.end.x - w, r.position.y + w, w, r.size.y - 2.0 * w), color)

## Crisp horizontal or vertical hairline.
static func hline(ci: CanvasItem, x0: float, x1: float, y: float, color := LINE, w := 1.0) -> void:
	ci.draw_rect(Rect2(x0, y, x1 - x0, maxf(w, hair(ci))), color)

static func vline(ci: CanvasItem, x: float, y0: float, y1: float, color := LINE, w := 1.0) -> void:
	ci.draw_rect(Rect2(x, y0, maxf(w, hair(ci)), y1 - y0), color)

## Four corner marks, like the frame of a sight.
static func corners(ci: CanvasItem, r: Rect2, arm := 12.0, color := LINE_STRONG, w := 1.5) -> void:
	var a := r.position; var b := r.end
	hline(ci, a.x, a.x + arm, a.y, color, w); vline(ci, a.x, a.y, a.y + arm, color, w)
	hline(ci, b.x - arm, b.x, a.y, color, w); vline(ci, b.x - w, a.y, a.y + arm, color, w)
	hline(ci, a.x, a.x + arm, b.y - w, color, w); vline(ci, a.x, b.y - arm, b.y, color, w)
	hline(ci, b.x - arm, b.x, b.y - w, color, w); vline(ci, b.x - w, b.y - arm, b.y, color, w)

## A row of scale marks along x. Every fifth is longer.
static func scale_marks(ci: CanvasItem, x0: float, x1: float, y: float, n: int, h := 6.0, color := LINE_STRONG) -> void:
	for i in n + 1:
		vline(ci, lerpf(x0, x1, float(i) / n), y, y + (h if i % 5 == 0 else h * 0.5), color)

## Small arrowhead. angle 0 points right.
static func arrow(ci: CanvasItem, c: Vector2, size: float, angle: float, color := ACCENT) -> void:
	var p := PackedVector2Array([Vector2(size, 0), Vector2(-size * 0.7, -size * 0.75), Vector2(-size * 0.7, size * 0.75)])
	ci.draw_colored_polygon(Transform2D(angle, c) * p, color)

static func medal_color(medal: int) -> Color:
	return [LINE_STRONG, BRONZE, SILVER, GOLD][clampi(medal, 0, 3)]

## Medal with delta-wing mark. medal: 0 none (empty ring), 1 bronze, 2 silver, 3 gold.
static func medal(ci: CanvasItem, c: Vector2, r: float, kind: int, alpha := 1.0) -> void:
	var col := medal_color(kind)
	col.a *= alpha
	if kind <= 0:
		ci.draw_arc(c, r, 0, TAU, 48, col, 1.5, true)
		return
	ci.draw_circle(c, r, col, true, -1.0, true)
	ci.draw_arc(c, r * 0.84, 0, TAU, 64, Color(INK, 0.45 * alpha), maxf(1.0, r * 0.045), true)
	var wing := PackedVector2Array([Vector2(0, -0.58), Vector2(0.52, 0.40), Vector2(0.13, 0.26), Vector2(0, 0.46), Vector2(-0.13, 0.26), Vector2(-0.52, 0.40)])
	ci.draw_colored_polygon(Transform2D(0, Vector2(r, r), 0, c) * wing, Color(INK, 0.88 * alpha))

## 83.417 -> "1:23.42"
static func time_text(sec: float) -> String:
	if sec <= 0.0 or not is_finite(sec):
		return "–"
	var cs := roundi(sec * 100.0)
	return "%d:%02d.%02d" % [cs / 6000, cs / 100 % 60, cs % 100]

## Dark glass that softens the picture behind it a little.
static func glass_material() -> ShaderMaterial:
	if not _fonts.has("glass"):
		var m := ShaderMaterial.new()
		m.shader = load("res://ui/shared/glass.gdshader")
		_fonts["glass"] = m
	return _fonts["glass"]

static func box(color: Color, pad := 0.0, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_content_margin_all(pad)
	b.border_color = border
	b.set_border_width_all(bw)
	b.anti_aliasing = false
	return b

static func label(s: String, size := T_BODY, color := TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font if font else body())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func theme() -> Theme:
	if _fonts.has("theme"):
		return _fonts["theme"]
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = T_BODY
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("line_spacing", "Label", 2)
	t.set_stylebox("panel", "PanelContainer", box(GLASS, 28))
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	var track := box(LINE); track.content_margin_left = 2; track.content_margin_right = 2
	t.set_stylebox("scroll", "VScrollBar", track)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", box(LINE_STRONG if s == "grabber" else ACCENT))
	for n in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
		t.set_icon(n, "VScrollBar", ImageTexture.new())
	_fonts["theme"] = t
	return t
