extends Control
## The medal of a result, with a short reveal.
const S := preload("res://ui/shared/style.gd")
var kind := 0
var t := 0.0:
	set(v):
		t = v
		queue_redraw()

func reveal(k: int) -> void:
	kind = k
	t = 0.0
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "t", 1.0, 0.9)
	if k > 0:
		tw.parallel().tween_callback(func(): get_tree().call_group("ui_sound", "play_ui", "medal")).set_delay(0.3)

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.36
	var ring := clampf(t / 0.45, 0.0, 1.0)
	draw_arc(c, r * 1.22, -PI * 0.5, -PI * 0.5 + TAU * ring, 96, S.LINE_STRONG, 1.5, true)
	for i in 60:
		if i / 60.0 <= ring:
			var d := Vector2.from_angle(i / 60.0 * TAU - PI * 0.5)
			draw_line(c + d * r * 1.27, c + d * r * (1.38 if i % 5 == 0 else 1.32), S.LINE_STRONG, 1.0, true)
	var k := clampf((t - 0.35) / 0.4, 0.0, 1.0)
	if k > 0.0:
		var e := 1.0 - pow(1.0 - k, 3.0)
		S.medal(self, c, r * lerpf(1.35, 1.0, e), kind, e)
	if kind > 0 and t > 0.6:
		var w := (t - 0.6) / 0.4
		draw_arc(c, r * lerpf(1.0, 1.75, w), 0, TAU, 96, Color(S.medal_color(kind), (1.0 - w) * 0.7), 3.0, true)
