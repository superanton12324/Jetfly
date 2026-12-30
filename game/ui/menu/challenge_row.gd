extends "res://ui/menu/widget.gd"
## One challenge in the list: medal, name, kind and place, difficulty.
var c := {}
var medal := 0
var open := true
var on := false:
	set(v):
		on = v
		queue_redraw()

func _init() -> void:
	super()
	hover_focus = false
	custom_minimum_size = Vector2(300, 66)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.08 if on else 0.05 * heat))
	if on:
		draw_rect(Rect2(0, 0, 4, size.y), S.ACCENT)
	if heat > 0.01:
		S.frame(self, Rect2(1, 1, size.x - 2, size.y - 2), Color(S.ACCENT, heat), 2.0)
	S.hline(self, 0, size.x, size.y - 1.0)
	S.medal(self, Vector2(38, 33), 14.0, medal, 1.0 if open else 0.5)
	S.text(self, S.display(), Vector2(72, 32), c.title, 27, S.TEXT if open else S.FAINT)
	S.text(self, S.body(), Vector2(72, 54), "%s, %s" % [c.type_name, c.region_name], S.T_SMALL, S.MUTED if open else S.FAINT)
	for i in 3:
		var p := Vector2(size.x - 62 + i * 18, 33)
		var tri := PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 6), p + Vector2(-6, 6)])
		if i < int(c.difficulty):
			draw_colored_polygon(tri, S.TEXT if open else S.FAINT)
		else:
			tri.append(tri[0])
			draw_polyline(tri, S.LINE_STRONG, 1.0, true)
