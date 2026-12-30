extends "res://ui/menu/screen.gd"
## Free flight: pick a place on the map, the time and the weather. The place itself is seen live behind.
const Pin := preload("res://ui/menu/pin.gd")
const MapView := preload("res://ui/menu/map_view.gd")
var glass: ColorRect
var shade: ColorRect
var map := MapView.new()
var pins := {}
var time_row: Control
var weather_row: Control
var fly: Control
var about: Label
var pick: StringName = &"runway"
var _w := 660.0

func build() -> void:
	title = "Free Roam"
	glass = add_glass()
	shade = add_glass(S.GLASS_SOFT)
	glass.show_behind_parent = true
	shade.show_behind_parent = true
	add_child(map)
	map.whole()
	for id: StringName in Game.SPAWNS:
		var p := Pin.new()
		p.id = id
		p.text = Game.SPAWNS[id].name
		p.heading = Game.SPAWNS[id].heading
		p.fit()
		p.left_name = id in [&"runway", &"lagoon", &"volcano"]
		p.focus_entered.connect(func(): select(id))
		p.pressed.connect(func(): if not Widget.mouse_live: fly.grab_focus())
		pins[id] = p
		map.add_child(p)
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	time_row = Row.slider("Time of day", Settings.get_value("time_of_day"), 0.0, 23.75, 0.25,
		func(v: float) -> String: return "%02d:%02d" % [int(v), roundi(fmod(v, 1.0) * 60.0)])
	time_row.changed.connect(func(v): Settings.set_value("time_of_day", v, not Shot.active))
	weather_row = Row.choice("Weather", Settings.get_value("weather"), PackedStringArray(Places.WEATHER))
	weather_row.changed.connect(func(v): Settings.set_value("weather", v, not Shot.active))
	add_child(time_row)
	add_child(weather_row)
	about = add_text(S.T_BODY + 2, S.TEXT)
	fly = Item.make("Fly", func(): menu.leave(func(): Game.start_free_roam(pick)), "primary", 40)
	fly.press_sound = "none"
	add_child(fly)
	pick = StringName(menu.recall("spawn", "runway"))
	if Shot.args.has("pick"):
		pick = StringName(Shot.args.pick)
	if not pins.has(pick):
		pick = &"runway"

func open() -> void:
	time_row.set_silent(Settings.get_value("time_of_day"))
	weather_row.set_silent(Settings.get_value("weather"))
	first = pins[pick]
	select(pick, true)

func select(id: StringName, force := false) -> void:
	if id == pick and not force:
		return
	pick = id
	menu.remember("spawn", String(id))
	for k in pins:
		pins[k].on = k == id
	about.text = Places.TEXT[id]
	if menu.stage:
		menu.stage.shift = _w / size.x
		menu.stage.show_place(Game.spawn_transform(id), Game.SPAWNS[id].speed)
	queue_redraw()

func layout(sz: Vector2) -> void:
	var m := clampf(sz.y - 340.0, 500.0, 760.0)
	_w = m + S.MARGIN * 2 - 24
	put(glass, 0, 0, _w, sz.y)
	put(map, S.MARGIN, 124, m, m)
	for id in pins:
		var s: Vector3 = Game.SPAWNS[id].pos
		pins[id].at(map.to_px(s.x, s.z), m)
	put(time_row, S.MARGIN, 124 + m + 14, m)
	put(weather_row, S.MARGIN, 124 + m + 68, m)
	put(shade, _w + 1, sz.y - 250, sz.x - _w - 1, 250)
	put(fly, sz.x - S.MARGIN - 210, sz.y - 164, 210, 80)
	put(about, _w + 48, sz.y - 132, minf(620.0, sz.x - _w - 48 - 210 - S.MARGIN - 40), 90)

func _draw() -> void:
	heading()
	S.vline(self, _w, 0, size.y, S.LINE_STRONG)
	S.hline(self, _w + 1, size.x, size.y - 250, S.LINE)
	S.text(self, S.display(), Vector2(_w + 46, size.y - 156), Game.SPAWNS[pick].name, 76)
	keys_line(self, S.MARGIN, size.y - 40, [["Esc", "B", "Back"]])
