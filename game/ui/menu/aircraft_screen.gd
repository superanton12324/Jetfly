extends "res://ui/menu/screen.gd"
## Choose the aircraft. In the main menu it stands in the hangar behind the page; from the pause menu it changes in flight.
const PRow := preload("res://ui/menu/plane_row.gd")
const Loader := preload("res://fleet/loader.gd")
const W := 640.0
const BARS := [["Speed", "speed"], ["Turning", "turn"], ["Climb", "climb"], ["Firepower", "firepower"], ["Size", "size"]]
var glass: ColorRect
var rows := {}
var about: Label
var rule: Label
var take: Control
var pick: StringName = &"light"
var _shown := [0.0, 0.0, 0.0, 0.0, 0.0]      # bars, eased
var _load: RefCounted             # only in flight: the aircraft that is being read
var _going := false
var _step := 28.0

func build() -> void:
	title = "Aircraft"
	glass = add_glass()
	glass.show_behind_parent = true
	for id in Fleet.IDS:
		var r := PRow.new()
		r.p = Fleet.get_plane(id)
		r.focus_entered.connect(select.bind(id))
		r.pressed.connect(func(): if not Widget.mouse_live: choose())
		rows[id] = r
		add_child(r)
	about = add_text(S.T_BODY + 1, S.TEXT)
	rule = add_text(S.T_SMALL, S.MUTED)
	take = Item.make("Fly this one", choose, "primary", 36)
	take.press_sound = "start"
	add_child(take)
	for r: Control in rows.values(): r.focus_neighbor_right = r.get_path_to(take)

func open() -> void:
	_going = false
	pick = StringName(Shot.args.get("pick", Fleet.chosen()))
	if not rows.has(pick): pick = Fleet.DEFAULT
	first = rows[pick]
	rule.text = "Challenges and lessons are always flown in the %s, so that times can be compared. Free roam takes them all, combat every armed one." % Fleet.get_plane(Fleet.DEFAULT).name
	select(pick, true)

func close() -> void:
	_load = null
	if menu.stage: menu.stage.show_plane(Fleet.chosen())

func select(id: StringName, force := false) -> void:
	if id == pick and not force: return
	pick = id
	for k in rows:
		rows[k].on = k == id
		rows[k].chosen = k == Fleet.chosen()
	about.text = Fleet.get_plane(id).text
	take.text = "Fly this one" if id != Fleet.chosen() else "This is yours"
	take.focus_neighbor_left = take.get_path_to(rows[id])
	if menu.stage:
		menu.stage.show_hangar()
		menu.stage.shift = W / size.x
		menu.stage.show_plane(id)
	queue_redraw()

func choose() -> void:
	if _going: return
	var new := pick != Fleet.chosen()
	Shot.args.erase("aircraft")
	Settings.set_value("aircraft", String(pick), not Shot.active)
	Widget.sound("start" if new else "click")
	if menu.stage:
		select(pick, true)
		if not new: menu.back()
		return
	# In flight: read the files first, then change behind a dark screen
	if Game.jet.craft.id == pick:
		menu.back()
		return
	_going = true
	take.text = "Getting it ready"
	_load = Loader.new(pick)

func _process(dt: float) -> void:
	if not visible: return
	if _load and _going and _load.ready():
		_going = false
		var id := pick
		menu.leave(func():
			Game.jet.change_to(id)
			menu.resume()
			menu._veil_to(0.0, 0.5)
			_load = null)
	var p := Fleet.get_plane(pick)
	var moving := false
	for i in BARS.size():
		var to: float = p.bars[BARS[i][1]]
		moving = moving or absf(_shown[i] - to) > 0.001
		_shown[i] = lerpf(_shown[i], to, 1.0 - exp(-dt * 10.0))
	if moving: queue_redraw()

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W, sz.y)
	var w := W - S.MARGIN * 2
	var more := clampf((sz.y - 900.0) / 180.0, 0.0, 1.0)      # taller screens have more air
	var y := 114.0
	var h := lerpf(60.0, 68.0, more)
	for r: Control in rows.values():
		put(r, S.MARGIN, y, w, h)
		y += h
	put(about, S.MARGIN, y + lerpf(14.0, 24.0, more), w, 60)
	_step = lerpf(28.0, 34.0, more)
	put(take, S.MARGIN, sz.y - 158, w, 72)
	put(rule, S.MARGIN, sz.y - 218, w, 50)

func _facts(p: PlaneSpec) -> Array:
	var kmh := p.v_ab * 3.6
	var metric: bool = Settings.get_value("units") == 1
	return ["%d km/h" % (roundi(kmh / 10.0) * 10) if metric else "%d knots" % (roundi(kmh / 1.852 / 10.0) * 10), p.facts[0], p.facts[1],
		"%d missiles, %d bombs" % [p.missiles, p.bombs] if p.armed else "None at all", p.facts[2]]

func _draw() -> void:
	heading()
	S.vline(self, W, 0, size.y, S.LINE_STRONG)
	var x := float(S.MARGIN)
	var e := W - S.MARGIN
	var y := about.position.y + 60.0 + _step
	var f := _facts(Fleet.get_plane(pick))
	for i in BARS.size():
		S.text(self, S.body(), Vector2(x, y + 6), BARS[i][0], 19, S.MUTED)
		var x0 := x + 112.0
		var x1 := e - 178.0
		S.scale_marks(self, x0, x1, y + 6.0, 10, 5.0, S.LINE)
		S.hline(self, x0, x1, y - 1.0, S.LINE_STRONG, 2.0)
		if _shown[i] > 0.004: S.hline(self, x0, lerpf(x0, x1, _shown[i]), y - 1.0, S.ACCENT, 5.0)
		S.text(self, S.digits(), Vector2(e, y + 6), f[i], 18, S.TEXT, 1)
		y += _step
	keys_line(self, x, size.y - 40, [["Esc", "B", "Back"], ["Enter", "A", "Choose"]])
