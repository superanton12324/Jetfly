extends Node2D
## Fast line and text drawing for the HUD. All lines go into one MultiMesh, drawn twice: dark edge, then line.
## Subclasses override _paint(). Call line(), ring(), dash(), label() from there.
const S := preload("res://ui/shared/style.gd")
const MAX := 640
const EDGE := Color(0.02, 0.03, 0.035)

var xf := Transform2D.IDENTITY      # applied to everything until changed
var ink := S.TEXT
var _plain := true
var _buf := PackedFloat32Array()
var _n := 0
var _mm := MultiMesh.new()
var _mats: Array[ShaderMaterial] = []
var _text_mat := ShaderMaterial.new()
static var _digits: Font

## The shared figures face as a distance field: stays sharp and glides smoothly while it moves.
static func digits() -> Font:
	if _digits == null:
		var f := preload("res://ui/shared/style.gd").face("digits", ["DIN Alternate", "Avenir Next", "Helvetica Neue", "Arial"], 700)
		var raw: Font = f.base_font if f is FontVariation else f
		raw.multichannel_signed_distance_field = true
		raw.msdf_pixel_range = 14
		raw.msdf_size = 48
		var v: FontVariation = f if f is FontVariation else FontVariation.new()
		if v != f: v.base_font = f
		v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		_digits = v
	return _digits

func _init() -> void:
	_buf.resize(MAX * 16)
	for i in MAX:
		_buf[i * 16] = 1.0
		_buf[i * 16 + 5] = 1.0
	var quad := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = MAX
	RenderingServer.multimesh_set_physics_interpolated(_mm.get_rid(), false)      # 2D, filled every frame
	_text_mat.shader = preload("res://ui/hud/text.gdshader")
	material = _text_mat
	for pass_ in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/hud/line.gdshader")
		m.set_shader_parameter("halo", 1.0 - pass_)
		_mats.append(m)
		var n := MultiMeshInstance2D.new()
		n.multimesh = _mm
		n.material = m
		n.show_behind_parent = true
		add_child(n)
		RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, Rect2(-20000, -20000, 40000, 40000))

func _draw() -> void:
	_n = 0
	set_xf(Transform2D.IDENTITY)
	_paint()
	_mm.visible_instance_count = _n
	if _n > 0:
		_mm.buffer = _buf

func _paint() -> void:
	pass

func set_xf(t: Transform2D) -> void:
	xf = t
	_plain = t == Transform2D.IDENTITY
	draw_set_transform_matrix(t)

func set_clip(c: Vector4) -> void:
	_text_mat.set_shader_parameter("clip", c)
	var scale_ := get_viewport().get_screen_transform().get_scale().x
	for m in _mats:
		m.set_shader_parameter("clip", c)
		m.set_shader_parameter("px", scale_)

func line(a: Vector2, b: Vector2, c: Color, w := 1.6, kind := 0.0) -> void:
	if _n >= MAX or c.a < 0.01:
		return
	if not _plain:
		a = xf * a
		b = xf * b
	var i := _n * 16 + 8
	_buf[i] = c.r; _buf[i + 1] = c.g; _buf[i + 2] = c.b
	_buf[i + 3] = kind * 1000.0 + floorf(w * 10.0) + minf(c.a, 1.0) * 0.99
	_buf[i + 4] = a.x; _buf[i + 5] = a.y; _buf[i + 6] = b.x; _buf[i + 7] = b.y
	_n += 1

func dash(a: Vector2, b: Vector2, c: Color, w := 1.6) -> void:
	line(a, b, c, w, 2.0)

func ring(o: Vector2, r: float, c: Color, w := 1.6) -> void:
	if not _plain:
		o = xf * o
		r *= xf.x.length()
	var keep := _plain
	_plain = true
	line(o, Vector2(r, 0), c, w, 1.0)
	_plain = keep

func poly(p: PackedVector2Array, c: Color, w := 1.6, closed := false) -> void:
	for i in p.size() - 1:
		line(p[i], p[i + 1], c, w)
	if closed:
		line(p[p.size() - 1], p[0], c, w)

## Baseline text with a dark edge; text.gdshader sets how strong it is. align: -1 left, 0 centred, 1 right.
func label(p: Vector2, s: String, size: int, c: Color, align := -1, font: Font = null) -> void:
	if c.a < 0.02:
		return
	if font == null:
		font = digits()
	if align > -1:
		p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * (align + 1) * 0.5
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(EDGE, c.a))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
