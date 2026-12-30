extends "res://ui/menu/widget.gd"
## Name of an action and its keys.
var title := ""
var keys := PackedStringArray()

func _init() -> void:
	super()
	custom_minimum_size = Vector2(300, 28)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.08 * heat))
	draw_rect(Rect2(0, 0, 3, size.y), Color(S.ACCENT, heat))
	S.hline(self, 0, size.x, size.y - 1.0)
	var y := size.y * 0.5 + 6.5
	S.text(self, S.body(), Vector2(14, y), title, 19, S.MUTED.lerp(S.TEXT, heat))
	S.text(self, S.bold(), Vector2(size.x - 12, y), " or ".join(keys), 19, S.TEXT.lerp(S.ACCENT, heat), 1)
