extends "res://ui/menu/screen.gd"
## Every control, read from flight/controls.gd, beside a drawing of the device.
const Source := preload("res://flight/controls.gd")
const Device := preload("res://ui/menu/device_view.gd")
const CRow := preload("res://ui/menu/control_row.gd")
const W := 560.0
var glass: ColorRect
var tabs := Tabs.new()
var scroll := ScrollContainer.new()
var box := VBoxContainer.new()
var view := Device.new()
var note: Label

func build() -> void:
	title = "Controls"
	glass = add_glass(Color(S.GLASS, 0.88))
	glass.show_behind_parent = true
	tabs.names = PackedStringArray(["Keyboard", "Mouse", "Gamepad"])
	tabs.changed.connect(_page)
	add_child(tabs)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	scroll.add_child(box)
	add_child(scroll)
	add_child(view)
	note = add_text(S.T_BODY, S.MUTED)
	tabs.index = clampi(int(Shot.args.get("tab", "0")), 0, 2)

func open() -> void:
	if Widget.pad_live:
		tabs.index = 2
	_page(tabs.index)

func on_step(dir: int) -> void:
	tabs.go(tabs.index + dir)

func _page(i: int) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()
	view.device = i
	view.used = {}
	view.lit = PackedStringArray()
	first = null
	var group := ""
	for a in Source.LIST:
		var k := PackedStringArray(a.keys)
		if i > 0:
			k = PackedStringArray([a.mouse if i == 1 else a.pad])
			if k[0] == "":
				continue
		if a.name == "":
			continue
		if a.group != group:
			group = a.group
			var l := S.label(group, 23, S.ACCENT, S.display())
			l.custom_minimum_size.y = 36 if first else 28
			l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			box.add_child(l)
		var r := CRow.new()
		r.title = a.name
		r.keys = k
		r.press_sound = "none"
		r.focus_entered.connect(func(): view.lit = k)
		for t in k:
			view.used[t] = true
		box.add_child(r)
		if first == null:
			first = r
	note.text = ["The letters sit in the same place on every keyboard. R restarts at once.",
		"The jet flies where you point. Hold the right button to look around without turning.",
		"The left stick flies the jet. The triggers give more and less throttle."][i]
	if menu.stack.back() == "controls" and not tabs.has_focus() and first:
		first.grab_focus()
	view.queue_redraw()

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, sz.x, sz.y)
	put(tabs, S.MARGIN, 118, W)
	put(scroll, S.MARGIN, 172, W, sz.y - 172 - 70)
	var x := S.MARGIN + W + 80.0
	var w := minf(sz.x - x - S.MARGIN, 1000.0)
	x += (sz.x - x - S.MARGIN - w) * 0.5
	put(view, x, sz.y * 0.5 - 270, w, 480)
	put(note, x, sz.y * 0.5 + 236, minf(w, 640.0), 60)

func _draw() -> void:
	heading()
	keys_line(self, S.MARGIN, size.y - 34, [["Esc", "B", "Back"], ["Q  E", "LB  RB", "Change device"]])
