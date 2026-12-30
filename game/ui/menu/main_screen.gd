extends "res://ui/menu/screen.gd"
## Title and first choices over the hangar.
var items: Array[Control] = []
var _shade := TextureRect.new()
var _mark := 0.0                  # eased height of the pointer on the scale

func build() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(S.INK, 0.82)); g.set_color(1, Color(S.INK, 0.0))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_shade.texture = GradientTexture2D.new()
	_shade.texture.gradient = g
	_shade.texture.width = 256; _shade.texture.height = 4
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.show_behind_parent = true
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	for d: Array in [["Flight School", "school"], ["Free Roam", "roam"], ["Challenges", "challenges"], ["Combat", "combat"], ["Aircraft", "aircraft"], ["Logbook", "logbook"], ["Settings", "settings"], ["Controls", "controls"]]:
		items.append(Item.make(d[0], menu.go.bind(d[1]), "ladder", 42))
	items.append(Item.make("Quit", func(): menu.leave(get_tree().quit, "back"), "ladder", 42))
	for i in items:
		add_child(i)
	first = items[0] if not SchoolSave.started() else items[1]

func open() -> void:
	if menu.stage:
		menu.stage.show_hangar()
		menu.stage.shift = 0.36
	for i in items:
		if not i.focus_entered.is_connected(_remember):
			i.focus_entered.connect(_remember.bind(i))
	_mark = first.position.y + first.size.y * 0.5

func _remember(i: Control) -> void:
	first = i

func on_back() -> void:
	if items[-1].has_focus():
		return
	items[-1].grab_focus()

func layout(sz: Vector2) -> void:
	put(_shade, 0, 0, 900, sz.y)
	var y := sz.y - 96.0 - items.size() * 66.0
	for i in items:
		put(i, S.MARGIN + 34, y, 360, 66)
		y += 66

func _process(dt: float) -> void:
	if not visible or not first:
		return
	var to := first.position.y + first.size.y * 0.5
	if absf(to - _mark) > 0.05:
		_mark = lerpf(_mark, to, 1.0 - exp(-dt * 20.0))
		queue_redraw()

func _draw() -> void:
	S.text(self, S.display(), Vector2(S.MARGIN - 5, 182), "JETFLY", S.T_TITLE + 24)
	if not SchoolSave.started(): S.text(self, S.body(), items[0].position + Vector2(250, 42), "New here? Start with this.", S.T_BODY, S.ACCENT)
	# Height scale beside the choices, with the pointer at the current one.
	var x := float(S.MARGIN)
	var y0 := items[0].position.y + 10.0
	var y1 := items[-1].position.y + items[-1].size.y - 10.0
	S.vline(self, x, y0, y1, S.LINE_STRONG)
	for i in 31:
		var y := lerpf(y0, y1, i / 30.0)
		var near := 1.0 - smoothstep(0.0, 60.0, absf(y - _mark))
		S.hline(self, x, x + (12.0 if i % 5 == 0 else 6.0) + near * 4.0, y, S.LINE_STRONG.lerp(S.TEXT, near))
	S.arrow(self, Vector2(x - 11, _mark), 8.0, 0.0)
