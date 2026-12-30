extends Control
## Map picture for a part of the world, with a course drawn on it.
const S := preload("res://ui/shared/style.gd")
const Bake := preload("res://ui/menu/map_bake.gd")
var area := Rect2(-16384, -16384, 32768, 32768)
var points := PackedVector3Array()
var closed_marks := true          # ring marks at the points
var _pic := ColorRect.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_pic.material = ShaderMaterial.new()
	_pic.material.shader = preload("res://ui/menu/map.gdshader")
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.show_behind_parent = true
	add_child(_pic)

func to_px(x: float, z: float) -> Vector2:
	return (Vector2(x, z) - area.position) / area.size * size

## Whole world: one saved picture instead of the shader.
func whole() -> void:
	var t: Texture2D = await Bake.get_map(self)
	if not is_instance_valid(_pic):
		return
	_pic.queue_free()
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.show_behind_parent = true
	add_child(r)
	move_child(r, 0)

func show_course(p: PackedVector3Array) -> void:
	points = p
	if p.is_empty():
		return
	var r := Rect2(p[0].x, p[0].z, 0, 0)
	for q in p:
		r = r.expand(Vector2(q.x, q.z))
	var aspect := size.x / maxf(size.y, 1.0)
	var h := maxf(maxf(r.size.y, r.size.x / aspect) * 1.3, 3200.0)
	var s := Vector2(h * aspect, h)
	var o := (r.get_center() - s * 0.5).clamp(Vector2.ONE * -16384.0, Vector2.ONE * 16384.0 - s)
	area = Rect2(o, s)
	(_pic.material as ShaderMaterial).set_shader_parameter("area", Vector4(o.x, o.y, s.x, s.y))
	queue_redraw()

func _draw() -> void:
	if not points.is_empty():
		var line := PackedVector2Array()
		for q in points:
			line.append(to_px(q.x, q.z))
		if line.size() > 1:
			draw_polyline(_smooth(line), Color(S.INK, 0.7), 5.0, true)
			draw_polyline(_smooth(line), S.ACCENT, 2.0, true)
		for i in range(1, line.size()):
			draw_circle(line[i], 4.5, S.INK, true, -1.0, true)
			draw_arc(line[i], 4.5, 0, TAU, 24, S.TEXT, 1.6, true)
		if line.size() > 1:
			draw_circle(line[0], 11.0, S.INK, true, -1.0, true)
			S.arrow(self, line[0], 8.0, (line[1] - line[0]).angle())
	S.corners(self, Rect2(Vector2.ZERO, size), 16.0, S.TEXT, 2.0)

## Rounds the corners like a real flight path.
func _smooth(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		for k in 8:
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], k / 8.0))
	out.append(p[p.size() - 1])
	return out
