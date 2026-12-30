extends Control
## Drawing of keyboard, mouse or gamepad. Bound controls are light; the chosen one is filled.
const S := preload("res://ui/shared/style.gd")
# Rows of a keyboard: text and width in key units. Empty text = plain key.
const KEYS := [
	[["Esc", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 1.5]],
	[["Tab", 1.5], ["Q", 1.0], ["W", 1.0], ["E", 1.0], ["R", 1.0], ["T", 1.0], ["Y", 1.0], ["U", 1.0], ["I", 1.0], ["O", 1.0], ["P", 1.0], ["", 1.0], ["", 1.0], ["", 1.0]],
	[["", 1.75], ["A", 1.0], ["S", 1.0], ["D", 1.0], ["F", 1.0], ["G", 1.0], ["H", 1.0], ["J", 1.0], ["K", 1.0], ["L", 1.0], ["", 1.0], ["", 1.0], ["Enter", 1.75]],
	[["Shift", 1.25], ["", 1.0], ["Z", 1.0], ["X", 1.0], ["C", 1.0], ["V", 1.0], ["B", 1.0], ["N", 1.0], ["M", 1.0], ["", 1.0], ["", 1.0], ["", 1.0], ["", 2.25]],
	[["", 1.0], ["Ctrl", 1.1], ["Alt", 1.1], ["", 1.3], ["Space", 5.0], ["", 1.3], ["", 1.0], ["Left arrow", 0.9], ["Up arrow", 0.9], ["Right arrow", 0.9]],
]
const MAC_ROW := [["", 1.0], ["Control", 1.1], ["Option", 1.1], ["", 1.3], ["Space", 5.0], ["", 1.3], ["Option", 1.0], ["Left arrow", 0.9], ["Up arrow", 0.9], ["Right arrow", 0.9]]
const Controls := preload("res://flight/controls.gd")
var device := 0                   # 0 keyboard, 1 mouse, 2 gamepad
var used := {}                    # display text -> true
var lit := PackedStringArray():
	set(v):
		lit = v
		queue_redraw()

func _col(names: Array) -> int:
	var r := 0
	for n in names:
		if lit.has(n):
			return 2
		if used.has(n):
			r = 1
	return r

func _draw() -> void:
	match device:
		0: _keyboard()
		1: _mouse()
		2: _pad()

func _key(r: Rect2, name_: String) -> void:
	var s := _col([name_])
	draw_rect(r, S.ACCENT if s == 2 else Color(S.TEXT, 0.10 if s == 1 else 0.02))
	S.frame(self, r, S.ACCENT if s == 2 else (S.LINE_STRONG if s == 1 else S.LINE), 1.0)
	if s == 0:
		return
	var ink := S.INK if s == 2 else S.TEXT
	if name_.ends_with("arrow"):
		var a: float = {"Left arrow": PI, "Right arrow": 0.0, "Up arrow": -PI * 0.5, "Down arrow": PI * 0.5}[name_]
		S.arrow(self, r.get_center(), minf(r.size.y * 0.24, 7.0), a, ink)
		return
	var fs := 21 if name_.length() == 1 else 15
	S.text(self, S.bold(), r.get_center() + Vector2(0, fs * 0.36), name_, fs, ink, 0)

func _keyboard() -> void:
	var gap := 6.0
	var u := size.x / 14.5
	var y := maxf(0.0, (size.y - u * 5.0) * 0.5)
	for row: Array in KEYS:
		if row == KEYS[-1] and Controls.on_mac(): row = MAC_ROW
		var x := 0.0
		for k: Array in row:
			var w: float = k[1] * u
			var r := Rect2(x, y, w - gap, u - gap)
			if k[0] == "Up arrow":
				_key(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5 - 2)), "Up arrow")
				_key(Rect2(r.position + Vector2(0, r.size.y * 0.5 + 2), Vector2(r.size.x, r.size.y * 0.5 - 2)), "Down arrow")
			elif k[0].ends_with("arrow"):
				_key(Rect2(r.position + Vector2(0, r.size.y * 0.5 + 2), Vector2(r.size.x, r.size.y * 0.5 - 2)), k[0])
			else:
				_key(r, Controls.key_name(k[0]))
			x += w
		y += u

func _shape(p: PackedVector2Array, state: int) -> void:
	draw_colored_polygon(p, S.ACCENT if state == 2 else Color(S.TEXT, 0.10 if state == 1 else 0.03))
	var o := p.duplicate()
	o.append(p[0])
	draw_polyline(o, S.ACCENT if state == 2 else (S.LINE_STRONG if state == 1 else S.LINE), 1.5, true)

func _round(r: Rect2, rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 4:
		var c: Vector2 = [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)][i]
		for k in 13:
			out.append(c + Vector2.from_angle(PI + i * PI * 0.5 + k / 12.0 * PI * 0.5) * rad)
	return out

func _half(p: PackedVector2Array, cut: Rect2) -> PackedVector2Array:
	var c := PackedVector2Array([cut.position, Vector2(cut.end.x, cut.position.y), cut.end, Vector2(cut.position.x, cut.end.y)])
	var res := Geometry2D.intersect_polygons(p, c)
	return res[0] if not res.is_empty() else p

func _mouse() -> void:
	var c := size * 0.5
	var r := Rect2(c - Vector2(105, 175), Vector2(210, 350))
	var body := _round(r, 100.0)
	_shape(body, 0)
	_shape(_half(body, Rect2(r.position, Vector2(103, 140))), _col(["Left button"]))
	_shape(_half(body, Rect2(r.position + Vector2(107, 0), Vector2(103, 140))), _col(["Right button"]))
	_shape(_round(Rect2(c + Vector2(-14, -145), Vector2(28, 74)), 13.0), _col(["Scroll up", "Scroll down"]))
	for i in 4:
		var n: String = ["Aim right", "Aim down", "Aim left", "Aim up"][i]
		var d := Vector2.from_angle(i * PI * 0.5)
		S.arrow(self, c + d * (175.0 if i % 2 == 0 else 225.0), 13.0, d.angle(), S.ACCENT if _col([n]) == 2 else S.LINE_STRONG)

func _pad() -> void:
	var k := size.x / 800.0
	var o := Vector2(0, (size.y - 470.0 * k) * 0.5)
	draw_set_transform(o, 0.0, Vector2(k, k))
	# Body as a smooth outline through a few points, mirrored.
	var half := [Vector2(400, 92), Vector2(300, 88), Vector2(215, 72), Vector2(140, 120), Vector2(92, 260), Vector2(70, 400), Vector2(120, 446), Vector2(190, 400), Vector2(250, 330), Vector2(330, 318), Vector2(400, 318)]
	var pts := []
	pts.append_array(half)
	for i in range(half.size() - 2, 0, -1):
		pts.append(Vector2(800 - half[i].x, half[i].y))
	var body := PackedVector2Array()
	for i in pts.size():
		var n := pts.size()
		for j in 8:
			body.append((pts[i] as Vector2).cubic_interpolate(pts[(i + 1) % n], pts[(i + n - 1) % n], pts[(i + 2) % n], j / 8.0))
	_shape(_round(Rect2(165, 6, 110, 44), 14), _col(["LT"])); _shape(_round(Rect2(525, 6, 110, 44), 14), _col(["RT"]))
	_shape(_round(Rect2(155, 54, 130, 24), 10), _col(["LB"])); _shape(_round(Rect2(515, 54, 130, 24), 10), _col(["RB"]))
	_shape(body, 0)
	_tag(Vector2(220, 34), "LT"); _tag(Vector2(580, 34), "RT"); _tag(Vector2(220, 72), "LB"); _tag(Vector2(580, 72), "RB")
	_stick(Vector2(210, 165), "LS"); _stick(Vector2(500, 255), "RS")
	for b: Array in [["Y", 590, 122], ["X", 548, 164], ["B", 632, 164], ["A", 590, 206]]:
		_disc(Vector2(b[1], b[2]), 22.0, b[0], [b[0]])
	_disc(Vector2(352, 160), 14.0, "", ["Back"]); _disc(Vector2(448, 160), 14.0, "", ["Start"])
	S.text(self, S.body(), Vector2(352, 196), "Back", 16, S.MUTED, 0); S.text(self, S.body(), Vector2(448, 196), "Start", 16, S.MUTED, 0)
	for i in 4:
		var n: String = ["D-pad right", "D-pad down", "D-pad left", "D-pad up"][i]
		var d := Vector2.from_angle(i * PI * 0.5)
		_shape(_round(Rect2(Vector2(300, 255) + d * 27.0 - Vector2(13, 13), Vector2(26, 26)), 4), _col([n]))
	draw_set_transform(Vector2.ZERO)

func _tag(p: Vector2, n: String) -> void:
	S.text(self, S.bold(), p, n, 17, S.INK if _col([n]) == 2 else S.TEXT, 0)

func _disc(c: Vector2, r: float, t: String, names: Array) -> void:
	var s := _col(names)
	draw_circle(c, r, S.ACCENT if s == 2 else Color(S.TEXT, 0.10), true, -1.0, true)
	draw_arc(c, r, 0, TAU, 48, S.ACCENT if s == 2 else S.LINE_STRONG, 1.5, true)
	S.text(self, S.bold(), c + Vector2(0, 7), t, 20, S.INK if s == 2 else S.TEXT, 0)

func _stick(c: Vector2, n: String) -> void:
	var s := _col([n, n + " (press)"])
	draw_arc(c, 46, 0, TAU, 64, S.LINE_STRONG, 1.5, true)
	_disc(c, 31, n, [n, n + " (press)"])
	if s == 2:
		return
	for i in 4:
		if lit.has(n + [" right", " down", " left", " up"][i]):
			var d := Vector2.from_angle(i * PI * 0.5)
			S.arrow(self, c + d * 60.0, 11.0, d.angle())
