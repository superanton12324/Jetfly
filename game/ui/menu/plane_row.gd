extends "res://ui/menu/widget.gd"
## One aircraft in the list: name, kind, and a mark for the one the player flies.
var p: PlaneSpec
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()
var on := false:
	set(v):
		on = v
		queue_redraw()

func _init() -> void:
	super()
	hover_focus = false
	custom_minimum_size = Vector2(300, 60)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.08 if on else 0.05 * heat))
	if on: draw_rect(Rect2(0, 0, 4, size.y), S.ACCENT)
	if heat > 0.01: S.frame(self, Rect2(1, 1, size.x - 2, size.y - 2), Color(S.ACCENT, heat), 2.0)
	S.hline(self, 0, size.x, size.y - 1.0)
	S.text(self, S.display(), Vector2(24, size.y * 0.5 - 1), p.name, 27, S.TEXT)
	S.text(self, S.body(), Vector2(24, size.y * 0.5 + 21), p.kind, S.T_SMALL, S.MUTED)
	if chosen:
		var w := S.text(self, S.bold(), Vector2(size.x - 20, size.y * 0.5 + 6), "Yours", S.T_SMALL, S.ACCENT, 1)
		var c := Vector2(size.x - 20 - w - 16, size.y * 0.5)
		draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(6, -5)]), S.ACCENT, 2.2, true)
