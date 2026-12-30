extends RefCounted
## Krogh's emblem: a turnip in flying goggles with a scarf. Drawn with plain shapes; talk 0..1 opens the smile, blink closes the goggles.
const PURPLE := Color(0.60, 0.24, 0.50)
const CREAM := Color(0.93, 0.89, 0.79)
const LEAF := Color(0.42, 0.62, 0.25)
const BRASS := Color(0.82, 0.62, 0.28)
const DARK := Color(0.05, 0.07, 0.08)

static func draw(ci: CanvasItem, c: Vector2, r: float, talk := 0.0, t := 0.0, a := 1.0) -> void:
	var tilt := sin(t * 1.7) * 0.03 + talk * sin(t * 13.0) * 0.035
	ci.draw_set_transform(c, tilt, Vector2.ONE * r)
	# scarf, blowing to the right
	var w := sin(t * 5.0) * 0.06
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.45, 0.62), Vector2(0.5, 0.60), Vector2(1.18, 0.52 + w), Vector2(1.10, 0.76 + w), Vector2(0.48, 0.80), Vector2(-0.38, 0.80)]), Color(BRASS, a))
	# leaves
	for k: Array in [[-0.42, 0.62], [0.0, 0.78], [0.42, 0.62]]:
		var d := Vector2(sin(k[0]), -cos(k[0])); var n := d.orthogonal() * 0.13; var o := d * 0.55
		ci.draw_colored_polygon(PackedVector2Array([o, o + d * 0.28 + n, o + d * k[1], o + d * 0.28 - n]), Color(LEAF, a))
	# body: a wide top that ends in a root
	var up := PackedVector2Array(); var low := PackedVector2Array()
	for i in 17:
		var g := PI + PI * i / 16.0
		up.append(Vector2(cos(g) * 0.78, sin(g) * 0.66))
	for i in 17:
		var g := PI * i / 16.0; var y := sin(g)
		low.append(Vector2(cos(g) * 0.78 * (1.0 - 0.10 * y), y * 0.66 + pow(y, 14.0) * 0.30))
	ci.draw_colored_polygon(up, Color(PURPLE, a))
	ci.draw_colored_polygon(low, Color(CREAM, a))
	# goggles
	ci.draw_line(Vector2(-0.80, -0.10), Vector2(0.80, -0.10), Color(DARK, a), 0.15)
	for x: float in [-0.30, 0.30]:
		ci.draw_circle(Vector2(x, -0.08), 0.29, Color(BRASS, a), true, -1.0, true)
		ci.draw_circle(Vector2(x, -0.08), 0.21, Color(DARK, a), true, -1.0, true)
		ci.draw_line(Vector2(x - 0.11, -0.03), Vector2(x + 0.03, -0.19), Color(0.75, 0.88, 0.92, 0.85 * a), 0.05)
	# smile
	if talk > 0.05: ci.draw_circle(Vector2(0, 0.38), 0.07 + 0.09 * talk * absf(sin(t * 11.0)), Color(DARK, a), true, -1.0, true)
	else: ci.draw_arc(Vector2(0, 0.26), 0.20, 0.5, PI - 0.5, 10, Color(DARK, a), 0.055, true)
	ci.draw_set_transform(Vector2.ZERO)
