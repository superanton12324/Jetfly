extends "res://ui/menu/widget.gd"
## One setting on a line: a slider, or a few words to choose between (all visible).
signal changed(value: Variant)

var title := ""
var note := ""                      # longer explanation, shown by the screen
var value: Variant = 0.0
var options := PackedStringArray()  # empty = slider
var values := []                    # what each option stands for; default is its index
var lo := 0.0
var hi := 1.0
var step := 0.05
var format := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)
var control_w := 430.0
var _drag := false

static func slider(t: String, v: float, a: float, b: float, st: float, fmt := Callable()) -> Control:
	var r: Control = load("res://ui/menu/row.gd").new()
	r.title = t; r.value = v; r.lo = a; r.hi = b; r.step = st
	if fmt.is_valid():
		r.format = fmt
	return r

static func choice(t: String, v: Variant, opts: PackedStringArray, vals := []) -> Control:
	var r: Control = load("res://ui/menu/row.gd").new()
	r.title = t; r.value = v; r.options = opts
	r.values = vals if not vals.is_empty() else range(opts.size())
	return r

func _init() -> void:
	super()
	custom_minimum_size = Vector2(300, 54)

func set_silent(v: Variant) -> void:
	value = v
	queue_redraw()

func _put(v: Variant) -> void:
	if v == value:
		return
	value = v
	sound("click")
	queue_redraw()
	changed.emit(v)

func _shift(dir: int) -> void:
	if options.is_empty():
		_put(clampf(snappedf(value + dir * step, step), lo, hi))
	else:
		_put(values[clampi(values.find(value) + dir, 0, values.size() - 1)])

func press() -> void:
	if not options.is_empty():
		_put(values[(values.find(value) + 1) % values.size()])

func _track() -> Vector2:
	return Vector2(size.x - control_w, size.x - 110.0)

## Left and right edge of each word, laid out from the right.
func _words() -> Array:
	var out := []
	var x := size.x - 18.0
	for i in range(options.size() - 1, -1, -1):
		var w := S.body().get_string_size(options[i], HORIZONTAL_ALIGNMENT_LEFT, -1, S.T_BODY).x
		out.push_front(Vector2(x - w, x))
		x -= w + 28.0
	return out

func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true):
		accept_event(); _shift(-1)
	elif e.is_action_pressed("ui_right", true):
		accept_event(); _shift(1)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_drag = e.pressed and options.is_empty() and e.position.x > _track().x - 12.0
		if e.pressed:
			grab_focus()
			_mouse(e.position.x)
	elif e is InputEventMouseMotion and _drag:
		_mouse(e.position.x)
	elif e.is_action_pressed("ui_accept"):
		accept_event(); press()

func _mouse(x: float) -> void:
	if options.is_empty():
		var t := _track()
		if _drag:
			_put(clampf(snappedf(remap(x, t.x, t.y, lo, hi), step), lo, hi))
	else:
		var ws := _words()
		for i in ws.size():
			if x > ws[i].x - 14.0 and x < ws[i].y + 14.0:
				_put(values[i])

func _draw() -> void:
	var y := size.y * 0.5 + 7.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(S.TEXT, 0.07 * heat))
	draw_rect(Rect2(0, 0, 3, size.y), Color(S.ACCENT, heat))
	S.hline(self, 0, size.x, size.y - 1.0)
	S.text(self, S.body(), Vector2(18, y), title, S.T_BODY + 1, S.MUTED.lerp(S.TEXT, heat))
	if options.is_empty():
		var t := _track()
		var x := lerpf(t.x, t.y, clampf(inverse_lerp(lo, hi, value), 0.0, 1.0))
		var m := size.y * 0.5
		S.scale_marks(self, t.x, t.y, m + 5.0, 10, 6.0, S.LINE_STRONG if heat > 0.5 else S.LINE)
		S.hline(self, t.x, t.y, m - 1.0, S.LINE_STRONG, 2.0)
		S.hline(self, t.x, x, m - 1.0, S.ACCENT, 2.0)
		draw_rect(Rect2(x - 3.0, m - 9.0, 6.0, 18.0), S.TEXT.lerp(S.ACCENT, heat))
		S.text(self, S.digits(), Vector2(size.x - 18, y), format.call(value), S.T_BODY, S.TEXT, 1)
	else:
		var ws := _words()
		for i in ws.size():
			var on: bool = values[i] == value
			S.text(self, S.bold() if on else S.body(), Vector2((ws[i].x + ws[i].y) * 0.5, y), options[i], S.T_BODY, S.TEXT if on else S.MUTED, 0)
			if on:
				S.hline(self, ws[i].x, ws[i].y, y + 9.0, S.ACCENT, 2.0)
