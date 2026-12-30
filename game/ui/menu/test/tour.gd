extends Node
## Plays through the menu with real key events and saves pictures, all in one run:
##   tools/gd run res://ui/menu/test/tour.tscn -- --shot=x --wait=100000 --quit=140 --mode=menu --only=terrain,jet,menu --tour=pages,play --name=a
var menu: Node
var tag := ""

func _ready() -> void:
	tag = Shot.args.get("name", "a")
	var m: Node = load("res://main/main.tscn").instantiate()
	add_child(m)
	menu = m.nodes.menu
	if Shot.args.has("medals"):
		_fill_medals()
	await wait(1.2)
	for part in String(Shot.args.get("tour", "pages,play")).split(","):
		await call(part)
	print("TOUR done")
	get_tree().quit()

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func key(k: Key, n := 1) -> void:
	for i in n:
		for down in [true, false]:
			var e := InputEventKey.new()
			e.keycode = k; e.physical_keycode = k; e.pressed = down
			Input.parse_input_event(e)
			await get_tree().process_frame
	await wait(0.1)

func pic(n: String, after := 0.8) -> void:
	await wait(after)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("shots/menu_%s_%s.png" % [tag, n])
	print("TOUR ", n, " stack=", menu.stack, " focus=", get_viewport().gui_get_focus_owner(), " mode=", Game.mode, " paused=", get_tree().paused)

func pages() -> void:
	await pic("main")
	await key(KEY_ENTER)
	await pic("roam", 1.4)
	await key(KEY_UP)
	await pic("roam2", 1.6)
	await key(KEY_ESCAPE)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await pic("challenges", 1.6)
	await key(KEY_ESCAPE); await key(KEY_DOWN); await key(KEY_ENTER)
	await pic("settings", 1.2)
	await key(KEY_E)
	await key(KEY_DOWN); await key(KEY_LEFT)
	await pic("settings2")
	await key(KEY_ESCAPE); await key(KEY_DOWN); await key(KEY_ENTER)
	await key(KEY_DOWN, 2)
	await pic("keys")
	await key(KEY_E)
	await pic("mouse")
	await key(KEY_E)
	await key(KEY_DOWN)
	await pic("pad")
	await key(KEY_ESCAPE)

func play() -> void:
	Shot.args.screen = "hint"
	menu.go("roam")
	await wait(1.0)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await pic("hint", 1.6)
	Shot.args.erase("screen")
	await key(KEY_ESCAPE)
	await pic("pause")
	await key(KEY_DOWN, 3); await key(KEY_ENTER)
	await pic("pause_settings")
	await key(KEY_ESCAPE); await key(KEY_ESCAPE)
	await pic("resumed", 0.4)
	Game.start_challenge(&"ring_lagoon")
	await wait(1.0)
	Shot.args.screen = "result"
	menu._play_tests()
	await pic("result", 3.2)
	Shot.args.fail = "1"
	await key(KEY_ENTER)
	await pic("fail", 3.4)
	Shot.args.erase("screen")
	await key(KEY_ESCAPE)
	await pic("home", 1.5)

## The three camera moves around the jet.
func cuts() -> void:
	for i in 3:
		menu.stage._shot = i
		menu.stage._t = 0.0
		await pic("cut%d_a" % i, 1.0)
		menu.stage._t = 13.5
		await pic("cut%d_b" % i, 0.3)

## Does the jet in the hangar keep its light after a trip to another place?
func light() -> void:
	await pic("l0", 3.0)
	await key(KEY_ENTER)
	await key(KEY_UP)
	await pic("l1", 2.5)
	await key(KEY_ESCAPE)
	await pic("l2", 1.5)
	await key(KEY_DOWN, 2)
	await key(KEY_ENTER)
	await pic("l3", 2.0)

# --- mouse and gamepad ---

var _pad_axis := Vector2.ZERO

func at(c: Control, part := Vector2(0.5, 0.5)) -> Vector2:
	return get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * part))

func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p; e.global_position = p; e.relative = Vector2(3, 3)
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame

func click(p: Vector2, drag_to := Vector2.INF) -> void:
	await move(p)
	for down in [true, false]:
		if not down and drag_to != Vector2.INF:
			await move(drag_to)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		e.position = drag_to if not down and drag_to != Vector2.INF else p
		e.global_position = e.position
		Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.4)

func pad(b: JoyButton, n := 1) -> void:
	for i in n:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = b; e.pressed = down
			Input.parse_input_event(e)
			await get_tree().process_frame
	await wait(0.4)

func stick(axis: JoyAxis, v: float) -> void:
	for x in [v, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = axis; e.axis_value = x
		Input.parse_input_event(e)
		await wait(0.12)
	await wait(0.3)

func check(what: String, ok: bool) -> void:
	print("CHECK ", "ok   " if ok else "FAIL ", what)

func top() -> String:
	return menu.stack.back() if not menu.stack.is_empty() else ""

func page(id: String) -> Control:
	return menu._screens[id]

func mouse() -> void:
	var home := page("main")
	await move(at(home.items[2]))
	check("hover moves the highlight", home.items[2].has_focus())
	await click(at(home.items[0])); check("click opens Free Roam", top() == "roam")
	var roam := page("roam")
	await click(at(roam.pins[&"fjord"])); check("click on a pin picks the place", roam.pick == &"fjord")
	var t0: float = Settings.get_value("time_of_day")
	var tr: Vector2 = roam.time_row._track()
	await click(at(roam.time_row, Vector2(tr.x / roam.time_row.size.x, 0.5)), at(roam.time_row, Vector2(tr.y / roam.time_row.size.x, 0.5)))
	check("dragging the time slider to its end", Settings.get_value("time_of_day") > 23.0)
	Settings.set_value("time_of_day", t0, false)
	var ws: Array = roam.weather_row._words()
	await click(at(roam.weather_row, Vector2((ws[2].x + ws[2].y) * 0.5 / roam.weather_row.size.x, 0.5)))
	check("click on a weather word", Settings.get_value("weather") == 2)
	Settings.set_value("weather", 0, false)
	await key(KEY_ESCAPE)
	await click(at(home.items[3])); check("click opens Settings", top() == "settings")
	var set_ := page("settings")
	for i in 4:
		var sp: Vector2 = set_.tabs._spans()[i]
		await click(at(set_.tabs, Vector2((sp.x + sp.y) * 0.5 / set_.tabs.size.x, 0.5)))
		check("click on settings tab %d" % i, set_.tabs.index == i)
		await pic("set%d" % i, 0.4)
	await key(KEY_ESCAPE)
	await click(at(home.items[1])); check("click opens Challenges", top() == "challenges")
	var ch := page("challenges")
	var id: StringName = ch.rows.keys()[2]
	await click(at(ch.rows[id])); check("click on a challenge picks it", ch.pick == id)
	await pic("chal_mouse", 1.6)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.pressed = true; e.factor = 1.0
	e.position = at(ch.scroll); e.global_position = e.position
	for i in 12:
		var w: InputEventMouseButton = e.duplicate()
		w.pressed = i % 2 == 0
		Input.parse_input_event(w)
	await wait(0.4)
	check("the wheel scrolls the list", ch.scroll.scroll_vertical > 0)
	await click(at(ch.start)); await wait(1.5)
	check("click on Start flies it", Game.mode == Game.Mode.CHALLENGE)
	Game.to_menu(); await wait(1.0)

func gamepad() -> void:
	print("CHECK focus ", get_window().has_focus(), " ", InputMap.action_get_events("ui_down").map(func(x): return x.as_text()))
	await pad(JOY_BUTTON_DPAD_DOWN); check("d-pad down", page("main").items[1].has_focus())
	await stick(JOY_AXIS_LEFT_Y, 1.0); check("stick down", page("main").items[2].has_focus())
	await pad(JOY_BUTTON_A); check("A opens Combat", top() == "combat")
	await pic("combat_pad", 1.0)
	await pad(JOY_BUTTON_B); await pad(JOY_BUTTON_DPAD_DOWN, 2)
	await pad(JOY_BUTTON_A); check("A opens Settings", top() == "settings")
	await pad(JOY_BUTTON_RIGHT_SHOULDER); check("RB changes page", page("settings").tabs.index == 1)
	var b: float = Settings.get_value("motion_blur")
	await pad(JOY_BUTTON_DPAD_LEFT); check("d-pad left changes a slider", Settings.get_value("motion_blur") < b)
	await pic("pad_settings", 0.3)
	await pad(JOY_BUTTON_LEFT_SHOULDER); check("LB goes back a page", page("settings").tabs.index == 0)
	await pad(JOY_BUTTON_B); check("B goes back", top() == "main")
	await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_A); check("A opens Controls", top() == "controls")
	check("Controls opens on the gamepad", page("controls").tabs.index == 2)
	await pic("pad_controls", 0.6)
	await pad(JOY_BUTTON_B); await pad(JOY_BUTTON_DPAD_UP, 5); await pad(JOY_BUTTON_A)
	check("A opens Free Roam", top() == "roam")
	var roam := page("roam"); var was: StringName = roam.pick
	await pad(JOY_BUTTON_DPAD_UP); check("d-pad moves between places", roam.pick != was)
	var reach := {}
	for i in 14:
		await pad(JOY_BUTTON_DPAD_DOWN); reach[get_viewport().gui_get_focus_owner()] = true
	check("d-pad down reaches time and weather", reach.has(roam.time_row) and reach.has(roam.weather_row))
	roam.pins[&"runway"].grab_focus()
	await pad(JOY_BUTTON_A); check("A on a place goes to Fly", roam.fly.has_focus())
	await pad(JOY_BUTTON_A); await wait(1.5); check("A on Fly starts the flight", Game.mode == Game.Mode.FREE_ROAM)
	await pad(JOY_BUTTON_START); await wait(0.5); check("Start pauses", get_tree().paused and top() == "pause")
	await pad(JOY_BUTTON_START); await wait(0.5); check("Start resumes", not get_tree().paused)
	await pad(JOY_BUTTON_START); await pad(JOY_BUTTON_DPAD_UP); await pad(JOY_BUTTON_A); await wait(1.5)
	check("Main Menu from pause", Game.mode == Game.Mode.MENU)

## Every page once with real content, in the window size given.
func sizes() -> void:
	for id in ["roam", "challenges", "combat", "settings", "controls"]:
		menu.go(id)
		await pic(id, 1.8)
		menu.back()
	Game.start_challenge(&"ring_lagoon")
	await wait(1.0)
	Shot.args.screen = "result"
	menu._play_tests()
	await pic("result", 3.4)
	Shot.args.erase("screen")
	Game.start_free_roam(&"alps"); await wait(1.0)
	await key(KEY_ESCAPE)
	await pic("pause", 1.0)
	Game.to_menu()
	await pic("home", 2.5)

## A half-finished set of results, kept in memory and away from the player's own file.
func _fill_medals() -> void:
	var P := preload("res://challenges/progress.gd")
	P.path = "user://test_progress.cfg"
	P._cfg = ConfigFile.new()
	var i := 0
	for c in P.Catalog.all():
		var m: String = ["gold", "silver", "none", "bronze", ""][i % 5]
		i += 1
		if m != "" and i < 13:
			P._cfg.set_value("best", String(c.id), {"value": c.medals.get(m, c.medals.bronze) * (1.3 if m == "none" and c.metric == "time" else 1.0), "medal": m, "tries": 3, "splits": []})
