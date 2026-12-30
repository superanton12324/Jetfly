extends "res://ui/menu/screen.gd"
## Logbook: letters found and hints, stunts, sightings, and what has been earned. Opens from the main menu and from pause.
const Book := preload("res://explore/catalog.gd")
const Save := preload("res://explore/save.gd")
const LogRow := preload("res://explore/ui/log_row.gd")
const FoundMap := preload("res://explore/ui/found_map.gd")
const TIERS := ["Clean", "Daring", "Absurd"]
const REGIONS := {"base": "The Air Base", "grass": "The Green Country", "alpine": "The Alps", "fjord": "The Fjord", "desert": "The Desert", "canyon": "The Red Canyon", "coast": "The Lagoon Coast", "volcanic": "The Volcano", "autumn": "The Autumn Hills", "city": "Brasswick"}
const LIST_W := 540.0
const SIDE_W := 500.0
const LOW_H := 270.0                 # the text panel on pages without a map: leaves the view to the jet
static var _at := {}                 # last row on each tab
static var _tab := 0
var glass: ColorRect
var side: ColorRect
var tabs: Control
var scroll := ScrollContainer.new()
var box := VBoxContainer.new()
var map := FoundMap.new()
var about: Label
var rows: Array[Control] = []
var cur: Control
var line := ""                       # summary under the list

func build() -> void:
	title = "Logbook"
	glass = add_glass(); side = add_glass()
	glass.show_behind_parent = true; side.show_behind_parent = true
	tabs = Tabs.new()
	tabs.names = PackedStringArray(["Letters", "Stunts", "Sightings", "Hangar"])
	tabs.changed.connect(_fill)
	add_child(tabs)
	box.add_theme_constant_override("separation", 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(box)
	add_child(scroll); add_child(map)
	map.whole()
	about = add_text(S.T_BODY + 1, S.TEXT)
	if Shot.args.has("tab"): _tab = int(Shot.args.tab)

func open() -> void:
	tabs.index = _tab
	_fill(_tab)
	first = cur if cur else tabs

func on_step(dir: int) -> void: tabs.go(tabs.index + dir)

func _add(id: StringName, mark: String, state: int, name_: String, sub: String, value := "", tier := 0) -> void:
	var r := LogRow.new()
	r.id = id; r.mark = mark; r.state = state; r.title = name_; r.sub = sub; r.value = value; r.tier = tier
	r.focus_entered.connect(_select.bind(r))
	r.pressed.connect(_press.bind(r))
	rows.append(r); box.add_child(r)

func _fill(tab: int) -> void:
	_tab = tab
	var had := cur != null and is_instance_valid(cur) and cur.has_focus()
	for r in rows: box.remove_child(r); r.queue_free()
	rows.clear(); cur = null
	match tab:
		0:
			for s in Book.SECRETS:
				var f := Save.found(s.id)
				_add(s.id, "letter", int(f), s.name if f else "Not found yet", REGIONS[s.region])
			line = "%d of %d letters" % [Save.found_count(), Book.SECRETS.size()]
		1:
			for s in Book.STUNTS:
				var b := Save.stunt(s.id)
				_add(s.id, "stunt", int(not b.is_empty()), s.name, REGIONS[s.region], str(int(b.points)) if not b.is_empty() else "", int(b.get("tier", 0)))
			var c := Save.best_chain()
			line = "%d of %d stunts" % [Save.stunt_count(), Book.STUNTS.size()]
			if not c.is_empty(): line += "     Best chain %d, %d in a row" % [int(c.total), int(c.count)]
		2:
			var n := 0
			for s in Book.EVENTS:
				var b := Save.event(s.id)
				if not b.is_empty(): n += 1
				_add(s.id, "choice", int(not b.is_empty()), s.name if not b.is_empty() else "Not met yet", ("%d times" % int(b.times) if int(b.times) > 1 else "Once") if not b.is_empty() else "Somewhere in the air", String(b.get("label", "")))
			line = "%d of %d sightings" % [n, Book.EVENTS.size()]
		3:
			var n := 0
			for s in Book.REWARDS:
				var own := Save.owns(s.id)
				if own: n += 1
				_add(s.id, "switch" if s.kind == "toy" else "choice", 0, "", "")
				_reward_row(rows[-1])
			line = "%d of %d earned" % [n, Book.REWARDS.size()]
	var i := clampi(int(_at.get(tab, 0)), 0, rows.size() - 1)
	for r in rows: r.focus_neighbor_right = r.get_path_to(r); r.focus_neighbor_left = r.focus_neighbor_right
	rows[-1].focus_neighbor_bottom = rows[-1].get_path_to(rows[-1])
	layout(size)
	_select(rows[i])
	if had or (is_visible_in_tree() and not tabs.has_focus()):
		Widget.quiet = true
		rows[i].grab_focus.call_deferred()
		(func(): Widget.quiet = false).call_deferred()

func _reward_row(r: Control) -> void:
	var s := Book.reward(r.id); var own := Save.owns(r.id)
	var kind: String = {"livery": "Paint", "smoke": "Smoke", "toy": "Toy"}[s.kind]
	var used: bool = own and (Save.toy(r.id) if s.kind == "toy" else Save.choice(s.kind) == r.id)
	r.title = s.name if own else "Locked"
	r.sub = kind
	r.state = 0 if not own else (2 if used else 1)
	r.value = "" if not own or s.kind != "toy" else ("On" if used else "Off")
	r.queue_redraw()

func _press(r: Control) -> void:
	if _tab != 3 or r.state == 0: return
	var s := Book.reward(r.id)
	if s.kind == "toy": Save.set_toy(r.id, not Save.toy(r.id))
	else: Save.choose(s.kind, r.id)
	for k in rows: _reward_row(k)
	_select(r)
	get_tree().call_group("explore", "_paint_jet")

func _select(r: Control) -> void:
	cur = r; first = r
	_at[_tab] = rows.find(r)
	for k in rows: k.on = k == r
	var found: bool = r.state > 0
	map.visible = _tab == 0
	map.pick = r.id if found else &""
	map.queue_redraw()
	match _tab:
		0: var s := Book.secret(r.id); about.text = s.letter if found else s.hint
		1: about.text = Book.stunt(r.id).how
		2: about.text = Book.event(r.id).how
		3:
			var s := Book.reward(r.id)
			if found: about.text = {"livery": "Press to paint your jet." if r.state < 2 else "Your jet wears this now.", "smoke": "Press to load this smoke. Switch it on in free roam: 3 on the keyboard, D-pad up on a gamepad." if r.state < 2 else "Loaded. Switch it on in free roam: 3 on the keyboard, D-pad up on a gamepad.", "toy": TOYS.get(r.id, "")}[s.kind]
			else: about.text = _where(s)
	if menu.stage:
		menu.stage.shift = (LIST_W + S.MARGIN + 24 - (SIDE_W if _tab == 0 else 0.0)) / size.x
		if _tab == 0 and found: menu.stage.show_place(_view(Book.site(r.id)), 200.0)
		else: menu.stage.show_hangar()
	queue_redraw()

const TOYS := {
	&"horn": "In free roam: 2 on the keyboard, left stick press on a gamepad. Geese have opinions about it.",
	&"smoke_rings": "While the smoke is on, rings form ahead of you. Fly through them.",
	&"geese_wing": "Four geese fly at your wings in free roam. They pay their own fuel.",
	&"party_canopy": "Every stunt throws confetti.",
}

## Where a locked reward hides, without giving the place away.
func _where(s: Dictionary) -> String:
	for q in Book.SECRETS:
		if q.gives == s.id: return "In a letter somewhere in %s." % String(REGIONS[q.region]).replace("The ", "the ")
	return s.from

## Live view: comes in towards the place from the side of the base.
func _view(p: Vector3) -> Transform3D:
	var d := Vector3(p.x, 0, p.z).normalized()
	if p.length() < 3500.0: d = Vector3.FORWARD
	var from := p - d * 850.0
	from.y = maxf(p.y + 190.0, World.surface_at(from.x, from.z) + 100.0)
	return Transform3D(Basis.looking_at(d), from)

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, LIST_W + S.MARGIN + 24, sz.y)
	put(tabs, S.MARGIN, 112, LIST_W, 48)
	put(scroll, S.MARGIN, 166, LIST_W, sz.y - 166 - 112)
	var x := sz.x - SIDE_W
	var top := 0.0 if _tab == 0 else sz.y - LOW_H
	put(side, x, top, SIDE_W, sz.y - top)
	var mh := clampf(sz.y - 470.0, 300.0, 428.0)
	put(map, x + 36, 36, mh, mh)
	put(about, x + 36, _text_y() + 106.0, SIDE_W - 72, 230)

func _text_y() -> float: return map.position.y + map.size.y if _tab == 0 else size.y - LOW_H

func _draw() -> void:
	heading()
	S.vline(self, LIST_W + S.MARGIN + 24, 0, size.y, S.LINE_STRONG)
	var x := size.x - SIDE_W
	S.vline(self, x, side.position.y, size.y, S.LINE_STRONG)
	if _tab != 0: S.hline(self, x, size.x, side.position.y, S.LINE_STRONG)
	S.text(self, S.body(), Vector2(S.MARGIN, size.y - 80), line, S.T_BODY, S.MUTED)
	var keys := [["Esc", "B", "Back"], ["Q  E", "LB  RB", "Page"]]
	if _tab == 3: keys.append(["Enter", "A", "Use"])
	keys_line(self, S.MARGIN, size.y - 40, keys)
	if cur == null or not is_instance_valid(cur): return
	x += 36
	about.position.y = _text_y() + 106.0
	var y := _text_y()
	var name_: String = cur.title
	if _tab == 0 and cur.state == 0: name_ = "A letter is waiting"
	S.text(self, S.display(), Vector2(x - 1, y + 56), name_, 40)
	S.text(self, S.body(), Vector2(x, y + 86), cur.sub, S.T_BODY, S.MUTED)
	if _tab == 0 and cur.state > 0:
		var g: StringName = Book.secret(cur.id).gives
		if g != &"": S.text(self, S.bold(), Vector2(x, size.y - 44), "Came with: %s" % Book.reward(g).name, S.T_BODY, S.ACCENT)
	elif _tab == 1:
		var b := Save.stunt(cur.id)
		var t := size.y - 44.0
		S.hline(self, x, size.x - 36, t - 34, S.LINE)
		if b.is_empty(): S.text(self, S.body(), Vector2(x, t), "Not flown yet", S.T_BODY, S.MUTED)
		else:
			S.text(self, S.body(), Vector2(x, t), "Your best", S.T_BODY, S.MUTED)
			S.text(self, S.digits(), Vector2(size.x - 36, t), "%d, %s" % [int(b.points), TIERS[clampi(int(b.tier), 0, 2)].to_lower()], 24, S.ACCENT, 1)
