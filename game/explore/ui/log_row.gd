extends "res://ui/menu/widget.gd"
## One line in the logbook. state: 0 not found, 1 found, 2 chosen or switched on.
var id: StringName
var title := ""
var sub := ""
var value := ""
var state := 0
var mark := ""                   # letter | stunt | choice | switch
var tier := 0
var on := false:
	set(v): on = v; queue_redraw()

func _init() -> void:
	super()
	hover_focus = false
	custom_minimum_size = Vector2(300, 62)

func _draw() -> void:
	var dim := state == 0
	draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.08 if on else 0.05 * heat))
	if on: draw_rect(Rect2(0, 0, 4, size.y), S.ACCENT)
	if heat > 0.01: S.frame(self, Rect2(1, 1, size.x - 2, size.y - 2), Color(S.ACCENT, heat), 2.0)
	S.hline(self, 0, size.x, size.y - 1.0)
	var c := Vector2(36, size.y * 0.5)
	match mark:
		"letter":
			var r := Rect2(c - Vector2(14, 10), Vector2(28, 20))
			if not dim: draw_rect(r, S.TEXT)
			S.frame(self, r, S.FAINT if dim else S.TEXT, 1.4)
			draw_polyline(PackedVector2Array([r.position, c + Vector2(0, 2), r.position + Vector2(28, 0)]), S.FAINT if dim else S.INK, 1.6, true)
		"stunt":
			for i in 3:
				var p := c + Vector2(i * 13 - 13, 0)
				var d := PackedVector2Array([p + Vector2(0, -7), p + Vector2(5, 0), p + Vector2(0, 7), p + Vector2(-5, 0)])
				if not dim and i <= tier: draw_colored_polygon(d, S.ACCENT)
				else: draw_polyline(d + PackedVector2Array([d[0]]), S.LINE_STRONG, 1.0, true)
		_:
			draw_arc(c, 9.0, 0, TAU, 32, S.FAINT if dim else S.TEXT, 1.6, true)
			if state == 2: draw_circle(c, 5.0, S.ACCENT, true, -1.0, true)
	S.text(self, S.display(), Vector2(70, 30), title, 25, S.FAINT if dim else S.TEXT)
	S.text(self, S.body(), Vector2(70, 51), sub, S.T_SMALL, S.FAINT if dim else S.MUTED)
	if value != "": S.text(self, S.digits(), Vector2(size.x - 16, size.y * 0.5 + 8), value, 22, S.TEXT, 1)
