extends "res://ui/menu/widget.gd"
## Row of headings. Left/right when focused; Q/E or the shoulder buttons from anywhere (see screen.gd).
signal changed(index: int)
var names := PackedStringArray()
var index := 0
const FS := 27

func _init() -> void:
	super()
	custom_minimum_size = Vector2(300, 48)

func go(i: int) -> void:
	i = clampi(i, 0, names.size() - 1)
	if i != index:
		index = i
		sound("click")
		queue_redraw()
		changed.emit(i)

func _spans() -> Array:
	var out := []; var x := 0.0
	for n in names:
		var w := S.display().get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		out.append(Vector2(x, x + w)); x += w + 36.0
	return out

func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left"):
		accept_event(); go(index - 1)
	elif e.is_action_pressed("ui_right"):
		accept_event(); go(index + 1)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		var s := _spans()
		for i in s.size():
			if e.position.x > s[i].x - 16 and e.position.x < s[i].y + 16:
				go(i)

func _draw() -> void:
	var s := _spans()
	S.hline(self, 0, size.x, size.y - 1.0, S.LINE)
	for i in s.size():
		var on := i == index
		S.text(self, S.display(), Vector2(s[i].x, 31), names[i], FS, S.TEXT if on else S.MUTED)
		if on:
			S.hline(self, s[i].x, s[i].y, size.y - 3.0, S.ACCENT, 3.0)
			if heat > 0.01:
				S.corners(self, Rect2(s[i].x - 10, 1, s[i].y - s[i].x + 20, size.y - 10), 8, Color(S.ACCENT, heat))
