extends "res://ui/menu/screen.gd"
## List of challenges, with the course on a map, the goals and the best result.
const CRow := preload("res://ui/menu/challenge_row.gd")
const MapView := preload("res://ui/menu/map_view.gd")
const DIFFICULTY := ["", "Easy", "Medium", "Hard"]
const LIST_W := 540.0
const SIDE_W := 500.0
var glass: ColorRect
var side: ColorRect
var scroll := ScrollContainer.new()
var rows := {}
var map := MapView.new()
var about: Label
var start: Control
var pick: StringName
var c := {}

func build() -> void:
	title = "Challenges"
	glass = add_glass(); side = add_glass()
	glass.show_behind_parent = true; side.show_behind_parent = true
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(box)
	add_child(scroll)
	add_child(map)
	about = add_text(S.T_BODY + 1, S.TEXT)
	start = Item.make("Start", _start, "primary", 36)
	start.press_sound = "none"
	add_child(start)
	for e in Catalog.all():
		if e.id == &"combat":        # has its own page
			continue
		var r := CRow.new()
		r.c = e
		r.focus_entered.connect(select.bind(e.id))
		r.pressed.connect(func(): if not Widget.mouse_live and start.visible: start.grab_focus())
		rows[e.id] = r
		box.add_child(r)
	# From any row the way right leads to Start, and back to the chosen row.
	for r: Control in rows.values():
		r.focus_neighbor_right = r.get_path_to(start)
	pick = StringName(Shot.args.get("pick", menu.recall("challenge", rows.keys()[0])))
	if not rows.has(pick):
		pick = rows.keys()[0]

func open() -> void:
	for id in rows:
		rows[id].medal = Catalog.MEDAL_RANK[Progress.medal(id)]
		rows[id].open = Progress.is_unlocked(id)
		rows[id].queue_redraw()
	first = rows[pick]
	select(pick, true)

func select(id: StringName, force := false) -> void:
	if id == pick and not force:
		return
	pick = id
	c = Catalog.find(id)
	menu.remember("challenge", String(id))
	for k in rows:
		rows[k].on = k == id
	about.text = c.desc
	start.visible = Progress.is_unlocked(id)
	start.focus_neighbor_left = start.get_path_to(rows[id])
	start.focus_neighbor_top = start.focus_neighbor_left
	var p := Catalog.gate_positions(id)
	if p.is_empty():
		p = _rough(c)
	map.show_course(p)
	if menu.stage:
		menu.stage.shift = (LIST_W + S.MARGIN + 24 - SIDE_W) / size.x
		menu.stage.show_place(_view(p), 200.0)
	queue_redraw()

## Landing and speed courses have no list of points, only a line.
func _rough(e: Dictionary) -> PackedVector3Array:
	var k: Dictionary = e.course
	if k.has("distance"):
		return PackedVector3Array([Vector3(0, 0, 1500.0 + k.distance), Vector3(0, 0, 1500.0 - k.get("aim", 0.0))])
	if k.has("gate_z"):
		return PackedVector3Array([Vector3(k.x, 0, k.gate_z + k.run_in), Vector3(k.x, 0, k.gate_z), Vector3(k.x, 0, k.gate_z - k.trap)])
	if k.has("spiral"):
		var s: Dictionary = k.spiral
		var out := PackedVector3Array()
		for i in 10:
			var t := i / 9.0
			var a: float = deg_to_rad(s.start_deg) + TAU * float(s.turns) * t
			var r := lerpf(s.from, s.to, t)
			out.append(Vector3(s.center[0] + cos(a) * r, 0, s.center[1] + sin(a) * r))
		return out
	var o: Vector3 = e.start.origin
	return PackedVector3Array([o, o - e.start.basis.z * 4000.0])

## Camera well above the first part of the course, looking along it.
func _view(p: PackedVector3Array) -> Transform3D:
	var a := p[0]
	var b := p[mini(2, p.size() - 1)]
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if d.is_zero_approx():
		d = Vector3.FORWARD
	a -= d * 500.0
	a.y = maxf(World.surface_at(a.x, a.z) + 230.0, a.y)
	return Transform3D(Basis.looking_at(d), a)

func _start() -> void:
	menu.leave(func(): Game.start_challenge(pick))

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, LIST_W + S.MARGIN + 24, sz.y)
	put(scroll, S.MARGIN, 124, LIST_W, sz.y - 124 - 86)
	var x := sz.x - SIDE_W
	put(side, x, 0, SIDE_W, sz.y)
	var mh := clampf(sz.y - 530.0, 330.0, 460.0)
	put(map, x + 36, 36, SIDE_W - 72, mh)
	put(about, x + 36, 36 + mh + 104, SIDE_W - 72, 90)
	put(start, x + 36, sz.y - 112, SIDE_W - 72, 72)
	if not c.is_empty():
		map.show_course(map.points)

func _draw() -> void:
	heading()
	S.vline(self, LIST_W + S.MARGIN + 24, 0, size.y, S.LINE_STRONG)
	var x := size.x - SIDE_W
	S.vline(self, x, 0, size.y, S.LINE_STRONG)
	keys_line(self, S.MARGIN, size.y - 40, [["Esc", "B", "Back"]])
	S.text(self, S.body(), Vector2(S.MARGIN + 130, size.y - 40), "All flown in the %s, so times can be compared." % Fleet.get_plane(Fleet.DEFAULT).name, S.T_SMALL, S.MUTED)
	if c.is_empty():
		return
	x += 36
	var r := size.x - 36
	var y := map.position.y + map.size.y
	S.text(self, S.display(), Vector2(x - 1, y + 56), c.title, 50)
	S.text(self, S.body(), Vector2(x, y + 86), "%s, %s, %s" % [c.type_name, c.region_name, DIFFICULTY[int(c.difficulty)].to_lower()], S.T_BODY, S.MUTED)
	# Goals in three columns, own best below.
	y = size.y - 226
	var col := (r - x) / 3.0
	S.hline(self, x, r, y - 22, S.LINE)
	for i in 3:
		var m: String = ["gold", "silver", "bronze"][i]
		S.medal(self, Vector2(x + col * i + 13, y + 12), 12.0, 3 - i)
		S.text(self, S.digits(), Vector2(x + col * i + 36, y + 20), Catalog.format_result(c, c.medals[m]), S.T_BODY + 1)
	S.hline(self, x, r, y + 44, S.LINE)
	var best := Progress.best(c.id)
	S.text(self, S.body(), Vector2(x, y + 78), "Your best", S.T_BODY, S.MUTED)
	if not best.is_empty() and best.has("value"):
		S.text(self, S.digits(), Vector2(r, y + 79), Catalog.format_result(c, best.value), 24, S.ACCENT, 1)
	else:
		S.text(self, S.body(), Vector2(r, y + 78), "Not flown yet", S.T_BODY, S.MUTED, 1)
	if not start.visible:
		S.frame(self, Rect2(start.position, start.size), S.LINE_STRONG, 1.0)
		S.text(self, S.body(), start.position + Vector2(start.size.x * 0.5, 43), Progress.unlock_text(c.id), S.T_BODY, S.MUTED, 0)
