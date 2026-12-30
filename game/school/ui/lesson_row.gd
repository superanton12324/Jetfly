extends "res://ui/menu/widget.gd"
## One lesson in the list: grade, name, what it teaches, minutes.
var c := {}
var number := 1
var rank := 0
var tried := false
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
	if on: draw_rect(Rect2(0, 0, 4, size.y), S.ACCENT)
	if heat > 0.01: S.frame(self, Rect2(1, 1, size.x - 2, size.y - 2), Color(S.ACCENT, heat), 2.0)
	S.hline(self, 0, size.x, size.y - 1.0)
	S.medal(self, Vector2(38, 33), 14.0, rank)
	S.text(self, S.display(), Vector2(72, 32), "%d  %s" % [number, c.title], 27)
	S.text(self, S.body(), Vector2(72, 54), c.what + (", attended" if tried and rank == 0 else ""), S.T_SMALL, S.MUTED)
	S.text(self, S.digits(), Vector2(size.x - 16, 40), "%d min" % c.minutes, S.T_SMALL + 1, S.MUTED, 1)
