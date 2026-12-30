extends "res://ui/menu/widget.gd"
## A start point on the map: mark, name, and an arrow for the heading.
var id: StringName
var text := ""
var heading := 0.0
var on := false:
	set(v):
		on = v
		queue_redraw()
var left_name := false
var left := false                 # name on the left side

func _init() -> void:
	super()
	hover_focus = false

func fit() -> void:
	custom_minimum_size = Vector2(S.bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 46, 34)

## Places the mark itself at p.
func at(p: Vector2, right_edge: float) -> void:
	left = left_name or p.x + custom_minimum_size.x > right_edge
	size = custom_minimum_size
	position = (p - Vector2(size.x - 17 if left else 17, 17)).round()

func _draw() -> void:
	var c := Vector2(size.x - 17 if left else 17, 17)
	var col := S.ACCENT if on else S.TEXT
	if on or heat > 0.01:
		var r := Rect2(Vector2(0, 3), size - Vector2(0, 6))
		draw_rect(r, Color(S.INK, 0.86 if on else 0.6 * heat))
		if heat > 0.01:
			S.frame(self, r, Color(S.ACCENT, heat), 2.0)
	draw_circle(c, 8.5, Color(S.INK, 0.75), true, -1.0, true)
	S.arrow(self, c, 6.5, deg_to_rad(heading - 90.0), col)
	var x := size.x - 34 if left else 34.0
	draw_string_outline(S.bold(), Vector2(x - (S.bold().get_string_size(text, 0, -1, 19).x if left else 0.0), 24), text, 0, -1, 19, 5, Color(S.INK, 0.75))
	S.text(self, S.bold(), Vector2(x, 24), text, 19, col if on else S.TEXT, 1 if left else -1)
