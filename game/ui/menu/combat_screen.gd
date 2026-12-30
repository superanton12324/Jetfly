extends "res://ui/menu/screen.gd"
## Combat: what it is, the weapons and their keys, goals and best score. The jet in the hangar carries the load.
const Source := preload("res://flight/controls.gd")
const ID := &"combat"
const W := 640.0
var glass: ColorRect
var about: Label
var craft: Label                  # which aircraft goes, and why
var time_row: Control
var weather_row: Control
var start: Control
var c := {}
var _keys := []                   # rows of flight/controls.gd that belong to the weapons

func build() -> void:
	title = "Combat"
	glass = add_glass()
	glass.show_behind_parent = true
	about = add_text(S.T_BODY + 1, S.TEXT)
	about.text = "Enemy jets come in waves, and every wave is harder. Hold a target in front of the nose until the ring closes, then fire. Drop flares when a missile is after you."
	craft = add_text(S.T_BODY, S.ACCENT)
	time_row = Row.slider("Time of day", Settings.get_value("time_of_day"), 0.0, 23.75, 0.25,
		func(v: float) -> String: return "%02d:%02d" % [int(v), roundi(fmod(v, 1.0) * 60.0)])
	time_row.changed.connect(func(v): Settings.set_value("time_of_day", v, not Shot.active))
	weather_row = Row.choice("Weather", Settings.get_value("weather"), PackedStringArray(Places.WEATHER))
	weather_row.changed.connect(func(v): Settings.set_value("weather", v, not Shot.active))
	start = Item.make("Start", func(): menu.leave(func(): Game.start_challenge(ID)), "primary", 36)
	start.press_sound = "none"
	for n in [time_row, weather_row, start]:
		add_child(n)
	for a in Source.LIST:
		if a.name != "" and is_weapon(a):
			_keys.append(a)

static func is_weapon(a: Dictionary) -> bool:
	for w in ["fire", "weapon", "missile", "bomb", "flare", "target", "gun"]:
		if String(a.action).contains(w):
			return true
	return false

func open() -> void:
	c = Catalog.find(ID)
	var mine := Fleet.get_plane(Fleet.chosen())
	var goes := mine if Fleet.allowed(ID, mine.id) else Fleet.get_plane(Fleet.DEFAULT)
	craft.text = "You fly the %s, %d missiles, %d bombs." % [goes.name, goes.missiles, goes.bombs] if goes == mine else "The %s has no weapons, so you fly the %s." % [mine.name.get_slice(" ", 1), goes.name]
	time_row.set_silent(Settings.get_value("time_of_day"))
	weather_row.set_silent(Settings.get_value("weather"))
	start.visible = not c.is_empty()
	first = start if start.visible else time_row
	if menu.stage:
		menu.stage.show_hangar()
		menu.stage.show_plane(goes.id)
		menu.stage.shift = W / size.x
	queue_redraw()

func close() -> void:
	if menu.stage: menu.stage.show_plane(Fleet.chosen())

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W, sz.y)
	var w := W - S.MARGIN * 2
	put(about, S.MARGIN, 118, w, 92)
	put(craft, S.MARGIN, 214, w, 30)
	put(time_row, S.MARGIN, sz.y - 288, w)
	put(weather_row, S.MARGIN, sz.y - 234, w)
	put(start, S.MARGIN, sz.y - 158, w, 72)
	time_row.control_w = 330.0

func _draw() -> void:
	heading()
	S.vline(self, W, 0, size.y, S.LINE_STRONG)
	var x := float(S.MARGIN)
	var e := W - S.MARGIN
	var y := 256.0
	S.text(self, S.display(), Vector2(x, y + 24), "Weapons", 23, S.ACCENT)
	y += 32.0
	for a: Dictionary in _keys:
		if y + 30.0 > size.y - 384.0:
			break
		var k: String = a.pad if Widget.pad_live else " or ".join(Controls.keys(a) + PackedStringArray([a.mouse] if a.mouse != "" else []))
		S.text(self, S.body(), Vector2(x, y + 21), a.name, 19, S.MUTED)
		S.text(self, S.bold(), Vector2(e, y + 21), k, 19, S.TEXT, 1)
		S.hline(self, x, e, y + 29)
		y += 30.0
	y = size.y - 340.0
	if c.is_empty():
		S.text(self, S.body(), Vector2(x, y), "Not available yet", S.T_BODY, S.MUTED)
		return
	for i in 3:
		var m: String = ["gold", "silver", "bronze"][i]
		S.medal(self, Vector2(x + 165.0 * i + 13, y - 32), 12.0, 3 - i)
		S.text(self, S.digits(), Vector2(x + 165.0 * i + 34, y - 24), Catalog.format_result(c, c.medals[m]), S.T_BODY)
	var best := Progress.best(ID)
	S.text(self, S.body(), Vector2(x, y + 20), "Your best", S.T_BODY, S.MUTED)
	if best.has("value"):
		S.text(self, S.digits(), Vector2(e, y + 21), Catalog.format_result(c, best.value), 24, S.ACCENT, 1)
	else:
		S.text(self, S.body(), Vector2(e, y + 20), "Not flown yet", S.T_BODY, S.MUTED, 1)
	keys_line(self, x, size.y - 40, [["Esc", "B", "Back"]])
