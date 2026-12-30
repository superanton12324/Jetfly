extends "res://ui/menu/screen.gd"
## Flight School: the lessons with their grades, Krogh's emblem, and his three settings.
const LRow := preload("res://school/ui/lesson_row.gd")
const Lessons := preload("res://school/lessons.gd")
const Emblem := preload("res://school/ui/emblem.gd")
const Save := preload("res://school/save.gd")
const LIST_W := 540.0
const SIDE_W := 500.0
var glass: ColorRect
var side: ColorRect
var scroll := ScrollContainer.new()
var rows := {}
var kind: Control                 # which of the two schools the list shows
var combat := false
var about: Label
var start: Control
var subs: Control
var voice: Control
var pace: Control
var pick: StringName
var c := {}
var _t := 0.0
var _talk := 0.0

func school() -> Node: return get_tree().get_first_node_in_group("school")

func build() -> void:
	title = "Flight School"
	glass = add_glass(); side = add_glass()
	glass.show_behind_parent = true; side.show_behind_parent = true
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(box)
	add_child(scroll)
	kind = Row.choice("School", 0, PackedStringArray(["Flight", "Combat"]))
	kind.control_w = 260.0
	kind.changed.connect(func(v: Variant) -> void: show_school(int(v) == 1))
	add_child(kind)
	about = add_text(S.T_BODY + 1, S.TEXT)
	subs = Row.choice("Subtitles", 1 if Save.option("subtitles") else 0, PackedStringArray(["Off", "On"]))
	subs.control_w = 200.0
	subs.changed.connect(func(v: Variant) -> void: Save.set_option("subtitles", int(v) == 1))
	voice = Row.slider("Instructor's voice", Save.option("voice"), 0.0, 1.0, 0.1)
	voice.control_w = 250.0
	voice.changed.connect(func(v: Variant) -> void:
		Save.set_option("voice", v)
		if school(): school().radio.volume())
	pace = Row.slider("Talking speed", Save.option("pace"), 0.7, 1.5, 0.05)
	pace.control_w = 250.0
	pace.changed.connect(func(v: Variant) -> void:
		Save.set_option("pace", v)
		if school():
			school().radio.pace()
			if not school().radio.busy(): school().radio.say("menu"))
	start = Item.make("Start", _start, "primary", 36)
	start.press_sound = "none"
	for n: Control in [subs, voice, pace, start]: add_child(n)
	for l in Lessons.all():
		var i := Lessons.index(l.id)
		var r := LRow.new()
		r.c = l; r.number = i + 1
		r.focus_entered.connect(select.bind(l.id))
		r.pressed.connect(func() -> void: if not Widget.mouse_live: start.grab_focus())
		rows[l.id] = r
		box.add_child(r)
	for r: Control in rows.values(): r.focus_neighbor_right = r.get_path_to(start)

func show_school(v: bool) -> void:
	combat = v; title = "Combat School" if v else "Flight School"; kind.value = 1 if v else 0; kind.queue_redraw()
	for id: StringName in rows: rows[id].visible = Lessons.is_combat(id) == v
	scroll.scroll_vertical = 0
	if Lessons.is_combat(pick) != v: select(_next_up(v))
	first = rows[pick]

## The first lesson of a school that has not been passed yet.
func _next_up(v: bool) -> StringName:
	for l in Lessons.list(v):
		if not Save.passed(l.id): return l.id
	return Lessons.list(v)[0].id

func open() -> void:
	# The first lesson that has not been passed yet
	pick = _next_up(false)
	if Save.passed(pick) and not Save.passed(_next_up(true)): pick = _next_up(true)      # flight school is done
	if Shot.args.has("pick") and rows.has(StringName(Shot.args.pick)): pick = StringName(Shot.args.pick)
	for id: StringName in rows:
		var d := Save.lesson(id)
		rows[id].rank = int(d.get("rank", 0)); rows[id].tried = not d.is_empty()
		rows[id].queue_redraw()
	select(pick, true)
	show_school(Lessons.is_combat(pick))
	if school():
		school().radio.pause(false); school().radio.hush()
		school().radio.say("menu")
	if menu.stage:
		menu.stage.shift = (LIST_W + S.MARGIN + 24 - SIDE_W) / size.x
		var d := Vector3(0.45, 0, -0.89).normalized()                                   # the stage stands 34 m behind and 9 m to the right of this point
		var p := Vector3(62.0, World.height_at(62.0, -1290.0) - 1.6, -1290.0) + d * 14.0 - d.cross(Vector3.UP) * 10.5
		menu.stage.show_place(Transform3D(Basis.looking_at(d), p), 0.5)

func close() -> void:
	if school() and Game.mode == Game.Mode.MENU: school().radio.hush()

func select(id: StringName, force := false) -> void:
	if id == pick and not force: return
	pick = id; c = Lessons.find(id)
	for k: StringName in rows: rows[k].on = k == id
	about.text = c.about
	for n: Control in [start, subs, voice, pace]: n.focus_neighbor_left = n.get_path_to(rows[id])
	start.focus_neighbor_top = start.get_path_to(pace)
	queue_redraw()

func on_step(dir: int) -> void:
	if kind.has_focus(): kind._shift(dir)
	elif voice.has_focus(): voice._shift(dir)
	elif pace.has_focus(): pace._shift(dir)
	elif subs.has_focus(): subs._shift(dir)

func _start() -> void: menu.leave(func() -> void: Game.start_challenge(pick))

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, LIST_W + S.MARGIN + 24, sz.y)
	put(kind, S.MARGIN, 118, LIST_W, 54)
	put(scroll, S.MARGIN, 180, LIST_W, sz.y - 180 - 86)
	var x := sz.x - SIDE_W
	put(side, x, 0, SIDE_W, sz.y)
	put(about, x + 36, 370, SIDE_W - 72, 90)
	put(subs, x + 36, sz.y - 288, SIDE_W - 72, 54)
	put(voice, x + 36, sz.y - 234, SIDE_W - 72, 54)
	put(pace, x + 36, sz.y - 180, SIDE_W - 72, 54)
	put(start, x + 36, sz.y - 112, SIDE_W - 72, 72)

func _process(dt: float) -> void:
	if not visible: return
	_t += dt
	var now: Dictionary = school().radio.now if school() else {}
	_talk = move_toward(_talk, 0.0 if now.is_empty() else 1.0, dt * 8.0)
	queue_redraw()

func _draw() -> void:
	heading()
	S.vline(self, LIST_W + S.MARGIN + 24, 0, size.y, S.LINE_STRONG)
	var x := size.x - SIDE_W
	S.vline(self, x, 0, size.y, S.LINE_STRONG)
	keys_line(self, S.MARGIN, size.y - 40, [["Esc", "B", "Back"]])
	if c.is_empty(): return
	x += 36
	var r := size.x - 36
	Emblem.draw(self, Vector2(x + 70, 132), 62.0, _talk, _t)
	S.text(self, S.display(), Vector2(x + 168, 104), "GASKET KROGH", 34)
	S.text(self, S.body(), Vector2(x + 168, 132), "Your instructor. Crop duster, retired.", S.T_SMALL, S.MUTED)
	var now: Dictionary = school().radio.now if school() else {}
	if not now.is_empty() and Save.option("subtitles"):
		var y := 162.0
		for l in preload("res://school/hud.gd").fold(now.text, S.body(), S.T_SMALL + 1, r - x - 168): S.text(self, S.body(), Vector2(x + 168, y), l, S.T_SMALL + 1, S.ACCENT); y += 23.0
	S.hline(self, x, r, 236, S.LINE)
	var wide := S.display().get_string_size(c.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
	S.text(self, S.display(), Vector2(x - 1, 306), c.title, int(50.0 * minf(1.0, (r - x) / wide)))
	S.text(self, S.body(), Vector2(x, 338), "%s %d, %s" % ["Combat lesson" if Lessons.is_combat(c.id) else "Lesson", Lessons.index(c.id) + 1, String(c.what).to_lower()], S.T_BODY, S.MUTED)
	var y := size.y - 354.0
	S.hline(self, x, r, y - 32, S.LINE)
	var d := Save.lesson(c.id)
	S.text(self, S.body(), Vector2(x, y), "Your best", S.T_BODY, S.MUTED)
	if d.is_empty(): S.text(self, S.body(), Vector2(r, y), "Not flown yet", S.T_BODY, S.MUTED, 1)
	else: S.text(self, S.digits(), Vector2(r, y + 1), "%d of 100" % int(d.score), 24, S.ACCENT, 1)
	S.hline(self, x, r, y + 22, S.LINE)
