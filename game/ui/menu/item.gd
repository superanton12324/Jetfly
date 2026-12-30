extends "res://ui/menu/widget.gd"
## A line of text to press. style: "menu" (large list), "primary" (filled), "plain" (outlined).
var text := "":
	set(v):
		text = v
		update_minimum_size()
		queue_redraw()
var style := "menu"
var font_size := 36
var disabled := false

static func make(t: String, on_press: Callable, st := "menu", fs := 36) -> Control:
	var b: Control = load("res://ui/menu/item.gd").new()
	b.text = t
	b.style = st
	b.font_size = fs
	b.pressed.connect(on_press)
	return b

func _get_minimum_size() -> Vector2:
	var w := S.display().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return Vector2(w + 40, font_size * 1.5) if style in ["menu", "ladder"] else Vector2(w + 64, font_size * 1.9)

func _draw() -> void:
	var f := S.display()
	# DIN Condensed sits high in its line, so centre by the height of the capitals.
	var base := size.y * 0.5 + font_size * 0.355
	if style == "ladder":
		S.text(self, f, Vector2(4 + 10 * heat, base), text, font_size, S.TEXT if heat > 0.5 else Color(S.TEXT, 0.78))
	elif style == "menu":
		draw_rect(Rect2(0, size.y * 0.5 - font_size * 0.38, 4.0, font_size * 0.76 * heat), S.ACCENT)
		S.text(self, f, Vector2(lerpf(0, 22, heat), base), text, font_size, S.TEXT if not disabled else S.FAINT)
	elif style == "primary":
		draw_rect(Rect2(Vector2.ZERO, size), S.ACCENT.lerp(Color(1.0, 0.76, 0.42), heat))
		if heat > 0.01:
			S.frame(self, Rect2(Vector2(-4, -4), size + Vector2(8, 8)), Color(S.TEXT, heat), 2.0)
		S.text(self, f, Vector2(size.x * 0.5, base), text, font_size, S.INK, 0)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.05 + 0.07 * heat))
		S.frame(self, Rect2(Vector2.ZERO, size), S.LINE_STRONG.lerp(S.ACCENT, heat), 1.0 + heat)
		S.text(self, f, Vector2(size.x * 0.5, base), text, font_size, S.TEXT, 0)
