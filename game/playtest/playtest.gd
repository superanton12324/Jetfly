extends Node
## Plays the whole game with simulated keyboard and mouse input and checks what happens. See NOTES.md.
## Parts are the functions named part_*. Buttons are found by node, never by text.
const Catcher := preload("res://playtest/log_catcher.gd")
const PX := 0.0019                # radians per pixel, see flight/pilot.gd

var main: Node
var menu: Node
var jet: Node3D
var info: Node                    # challenges
var log_ := Catcher.new()
var failed := 0
var passed := 0
var aim_at := Vector3.ZERO        # when set, the mouse steers the jet along this direction
var _held := {}
var _touch := {}
var _crash := {}
var _danish := {}
var _last_us := 0
var _part_us := 0
var _slowest := []                # longest frames of this part: [ms, seconds into the part]

func _enter_tree() -> void:
	OS.add_logger(log_)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	# Test mode of the game: no mouse capture, no pause when the window loses focus, nothing saved.
	Shot.active = true
	for f in [DisplayServer.WINDOW_FLAG_NO_FOCUS, DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH]:
		DisplayServer.window_set_flag(f, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Shot.args["mode"] = "menu"
	_run.call_deferred()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	main = load("res://main/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE      # not ours, which runs during pause
	add_child(main)
	menu = main.nodes.get("menu")
	jet = main.nodes.get("jet")
	info = main.nodes.get("challenges")
	jet.pilot.test_mouse = true
	jet.crashed.connect(func(p, v): _crash = {"pos": p, "speed": v, "why": jet.model.crash_reason})
	jet.touched_down.connect(func(v, q): _touch = {"sink": v, "quality": q, "pos": jet.state.position})
	print("LOADED in %d ms, modules %s" % [Time.get_ticks_msec() - t0, main.nodes.keys()])
	await wait(1.0)
	errors("loading")
	for p: String in String(Shot.args.get("part", "keys")).split(","):
		var t := Time.get_ticks_msec()
		print("--- ", p)
		_slowest = []; _part_us = Time.get_ticks_usec()
		await call("part_" + p)
		release_all()
		aim_at = Vector3.ZERO
		errors(p)
		print("    %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
		print("    frames over 60 ms: %s" % ", ".join(_slowest))
	print("PLAYTEST passed=%d failed=%d" % [passed, failed])
	get_tree().quit(1 if failed else 0)

# --- helpers ---

func check(what: String, ok: bool, detail := "") -> bool:
	if ok: passed += 1
	else: failed += 1
	print("%s %s  %s" % ["ok   " if ok else "FAIL ", what, detail])
	scan_text()
	return ok

func errors(where: String) -> void:
	var e := log_.take()
	for k: String in e:
		if k.begins_with("ERROR"): failed += 1
		print("LOG %s x%d %s" % [where, e[k], k])

## The game is in English: reports each visible text with a Danish letter once.
## Most pages draw their own text, so string properties of visible controls are read as well.
func scan_text() -> void:
	for c: Control in get_tree().root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree(): continue
		for p: Dictionary in c.get_property_list():
			if p.type in [TYPE_STRING, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_PACKED_STRING_ARRAY] and (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or p.name in ["text", "tooltip_text"]):
				_scan(str(c.get(p.name)), "%s.%s" % [c.get_script().resource_path if c.get_script() else c.name, p.name])
	if info: _scan("%s %s %s" % [info.title, info.objective, info.message], "challenge_info")
	_scan(jet.state.warning, "warning")

func _scan(s: String, where: String) -> void:
	for ch in ["æ", "ø", "å", "Æ", "Ø", "Å"]:
		var i := s.find(ch)
		if i >= 0 and not _danish.has(where):
			_danish[where] = true
			failed += 1
			print("DANISH %s: %s" % [where, s.substr(maxi(i - 25, 0), 60).replace("\n", " ")])

func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

## Waits until the test is true, at most sec seconds without slow motion.
func until(test: Callable, sec: float) -> bool:
	var t := 0.0
	while not test.call():
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(Engine.time_scale, 0.01)
		if t > sec: return false
	return true

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code; e.physical_keycode = code; e.pressed = down
	if down: _held[code] = true
	else: _held.erase(code)
	Input.parse_input_event(e)

func hold(code: Key, on: bool) -> void:
	if on != _held.has(code): key(code, on)

func tap(code: Key) -> void:
	key(code, true)
	await frames(3)
	key(code, false)
	await frames(3)

func release_all() -> void:
	for k: Key in _held.keys(): key(k, false)

func click(c: Control) -> void:
	var p: Vector2 = c.get_viewport().get_final_transform() * c.get_global_transform_with_canvas() * (c.size * 0.5)
	var m := InputEventMouseMotion.new()
	m.position = p; m.global_position = p; m.relative = Vector2(3, 0); m.screen_relative = m.relative
	Input.parse_input_event(m)
	await frames(3)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.position = p; b.global_position = p; b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(b)
		await frames(3)

func mouse(px: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = px; m.screen_relative = px; m.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(m)

func screen() -> String:
	return menu.stack.back() if not menu.stack.is_empty() else ""

func focus() -> Control:
	return get_viewport().gui_get_focus_owner()

func shot(tag: String) -> void:
	if not Shot.args.has("pics"): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/playtest_%s.png" % tag)

## Mouse steering: moves the aim point with real motion events, a limited amount per frame.
func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if now - _last_us > 60000 and _last_us > 0: _slowest.append("%d ms at %.1f s" % [(now - _last_us) / 1000, (now - _part_us) / 1e6])
	_last_us = now
	if aim_at == Vector3.ZERO or jet == null or get_tree().paused: return
	var a: Vector3 = jet.pilot.aim_dir
	var d := aim_at.normalized()
	var dy := wrapf(atan2(d.x, -d.z) - atan2(a.x, -a.z), -PI, PI)
	var dp := asin(clampf(d.y, -1, 1)) - asin(clampf(a.y, -1, 1))
	var k: float = 1.0 / (PX * jet.pilot.zoom * Settings.get_value("sensitivity"))
	mouse((Vector2(dy, -dp) * k).limit_length(120.0) if jet.pilot.aim_active else Vector2(9, 0))

func heading(deg: float, climb_deg: float) -> Vector3:
	var h := deg_to_rad(deg); var c := deg_to_rad(climb_deg)
	return Vector3(sin(h) * cos(c), sin(c), -cos(h) * cos(c))

func on_menu() -> void:
	if Game.mode != Game.Mode.MENU or screen() != "main":
		Game.to_menu()
		await wait(1.0)

func fly_from(spawn: StringName) -> void:
	Game.start_free_roam(spawn)
	await wait(0.4)

## Puts the jet somewhere, flying level or in a dive.
func put(from: Vector3, dir: Vector3, speed: float) -> void:
	_crash = {}
	jet.reset(Transform3D(Basis.looking_at(dir.normalized()), from), speed)

func text_state() -> String:
	var s: JetState = jet.state
	return "speed %.0f agl %.0f g %.1f pitch %.0f roll %.0f gear %.1f warn '%s'" % [s.airspeed, s.agl, s.g_load, s.pitch, s.roll, s.gear, s.warning]

# --- menu to the air ---

func item(page: String, text: String) -> Control:
	for i: Control in menu._screens[page].items:
		if i.text == text: return i
	return null

func part_keys() -> void:
	await on_menu()
	var items: Array = menu._screens.main.items
	items[0].grab_focus()
	await tap(KEY_DOWN)
	var down: bool = focus() == items[1]
	await tap(KEY_UP)
	check("arrows move the focus", down and focus() == items[0])
	item("main", "Settings").grab_focus(); await tap(KEY_ENTER); await wait(0.5)
	check("settings open", screen() == "settings")
	await tap(KEY_ESCAPE); await wait(0.5)
	check("Esc goes back", screen() == "main" and focus() == item("main", "Settings"))
	await tap(KEY_DOWN); await tap(KEY_ENTER); await wait(0.5)
	check("controls open", screen() == "controls")
	await tap(KEY_ESCAPE); await wait(0.5)
	await tap(KEY_DOWN); await tap(KEY_ENTER); await wait(0.5)
	var page: Control = menu._screens.get("credits")
	key(KEY_DOWN, true); await wait(1.0); key(KEY_DOWN, false)
	check("credits open and scroll", screen() == "credits" and page and page.scroll.scroll_vertical > 200)
	await tap(KEY_ESCAPE); await wait(0.5)
	item("main", "Free Roam").grab_focus()
	await tap(KEY_ENTER); await wait(0.8)
	check("free flight page opens", screen() == "roam")
	if screen() != "roam": return
	await tap(KEY_ENTER)
	check("Enter on a place goes to the start button", focus() == menu._screens.roam.fly)
	await tap(KEY_ENTER)
	check("free flight starts", await until(func(): return Game.mode == Game.Mode.FREE_ROAM, 4.0))
	await wait(1.0)
	# The page remembers the player's last place, which may be in the air
	check("parked on the runway", Game.spawn != &"runway" or jet.state.on_ground and jet.state.airspeed < 1.0 and screen() == "", text_state())
	await shot("runway")

func part_mouse() -> void:
	await on_menu()
	await click(item("main", "Free Roam")); await wait(0.8)
	check("click opens free flight", screen() == "roam")
	if screen() != "roam": return
	var r: Control = menu._screens.roam
	await click(r.pins[&"fjord"]); await wait(0.5)
	check("click picks a place", r.pick == &"fjord", r.pick)
	await click(r.fly)
	check("click starts", await until(func(): return Game.mode == Game.Mode.FREE_ROAM, 4.0) and Game.spawn == &"fjord")
	await wait(1.0)
	check("in the air at the fjord", not jet.state.on_ground and jet.state.airspeed > 150.0, text_state())

func part_pause() -> void:
	await fly_from(&"air")
	await tap(KEY_ESCAPE); await wait(0.4)
	var p: Vector3 = jet.state.position
	await wait(1.0)
	check("Esc pauses", get_tree().paused and screen() == "pause" and p.distance_to(jet.state.position) < 0.01, "%s %s %.3f" % [get_tree().paused, screen(), p.distance_to(jet.state.position)])
	await tap(KEY_ESCAPE); await wait(0.5)
	check("Esc resumes", not get_tree().paused and p.distance_to(jet.state.position) > 20.0 and screen() == "")
	await tap(KEY_ESCAPE); await wait(0.4); await tap(KEY_ENTER); await wait(0.5)
	check("first button resumes", not get_tree().paused and screen() == "")
	await tap(KEY_ESCAPE); await wait(0.4); item("pause", "Settings").grab_focus(); await tap(KEY_ENTER); await wait(0.4)
	check("settings from pause", screen() == "settings" and get_tree().paused)
	await tap(KEY_ESCAPE); await wait(0.4)
	check("back to pause", screen() == "pause" and get_tree().paused)
	await tap(KEY_R); await wait(1.2)
	check("R in pause restarts", not get_tree().paused and screen() == "" and jet.state.agl > 600.0, text_state())
	key(KEY_D, true); await wait(0.5); await tap(KEY_ESCAPE); await wait(0.3); key(KEY_D, false); await wait(0.2); await tap(KEY_ESCAPE); await wait(0.8)
	check("no stuck key after pause", absf(jet.model.stick.x) < 0.05, "stick %.2f" % jet.model.stick.x)
	await tap(KEY_ESCAPE); await wait(0.4)
	await click(menu._screens.pause.items[-1])
	check("main menu by mouse", await until(func(): return Game.mode == Game.Mode.MENU, 4.0) and not get_tree().paused)
	await wait(0.8)
	check("menu shown", screen() == "main" and not jet.visible)

# --- a whole flight ---

func part_flight() -> void:
	await fly_from(&"runway")
	var lift := [false]
	jet.took_off.connect(func(): lift[0] = true, CONNECT_ONE_SHOT)
	key(KEY_SHIFT, true)
	check("full throttle and afterburner", await until(func(): return jet.state.afterburner > 0.9, 8.0), "thr %.2f ab %.2f" % [jet.state.throttle, jet.state.afterburner])
	key(KEY_SHIFT, false)
	await until(func(): return jet.state.airspeed > 72.0, 20.0)
	await shot("roll")
	key(KEY_S, true)
	var off := await until(func(): return not jet.state.on_ground and jet.state.pitch > 9.0, 12.0)
	key(KEY_S, false)
	check("take-off", off, "%s z %.0f" % [text_state(), jet.state.position.z])
	await until(func(): return jet.state.agl > 12.0, 8.0)
	if jet.model.gear_down: await tap(KEY_G)
	check("gear up", await until(func(): return jet.state.gear < 0.01, 8.0) and lift[0], text_state())
	await shot("climb")
	await until(func(): return jet.state.agl > 250.0, 10.0)
	await tap(KEY_TAB)
	check("Tab ends the afterburner", await until(func(): return jet.state.afterburner < 0.05, 3.0))
	key(KEY_LEFT, true); await wait(0.45); key(KEY_LEFT, false)
	var h: float = jet.state.heading
	await wait(4.0)
	check("left turn by key", wrapf(jet.state.heading - h, -180, 180) < -10.0, "from %.0f to %.0f, roll %.0f" % [h, jet.state.heading, jet.state.roll])
	for m in [&"close", &"cockpit", &"wing", &"tower", &"chase"]:
		await tap(KEY_C); await wait(0.5)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var d := cam.global_position.distance_to(jet.global_position)
		check("camera " + m, jet.camera_rig.mode == m and cam == jet.camera_rig.camera and cam.global_transform.is_finite() and d < 1500.0, "%.0f m away" % d)
		await shot("cam_" + m)
	key(KEY_V, true); await wait(0.3)
	var back: float = get_viewport().get_camera_3d().global_basis.z.dot(jet.state.basis.z)
	key(KEY_V, false)
	check("look back", back < -0.7, "%.2f" % back)
	# Circuit by mouse: south on the west side, then final from the south
	var ok := await until(func():
		var p: Vector3 = jet.state.position
		aim_at = heading(180.0 + clampf((p.x + 2600.0) * 0.03, -35, 35), clampf((450.0 - p.y) * 0.05, -8, 8))
		_speed(160.0)
		return p.z > 6500.0 or jet.state.crashed, 150.0)
	check("mouse flight downwind", ok and not jet.state.crashed, text_state())
	await until(func():
		aim_at = heading(60.0, clampf((450.0 - jet.state.position.y) * 0.05, -8, 8)); _speed(110.0)
		return jet.state.position.x > -900.0, 60.0)
	await _land()

func _speed(want: float) -> void:
	var e: float = want - jet.state.airspeed
	hold(KEY_SHIFT, e > 3.0 and jet.state.throttle < 0.98)
	hold(KEY_CTRL, e < -3.0)
	hold(KEY_SPACE, e < -14.0)

func _land() -> void:
	_touch = {}
	var geared := [false]
	var ok := await until(func():
		var p: Vector3 = jet.state.position
		var left := maxf(p.z - 1050.0, 1.0)                # to the touch-down point
		var slope := rad_to_deg(atan2(p.y - 1.95 - World.height_at(0, 1050), left))
		_speed(76.0 if left < 4500.0 else 100.0)
		if not geared[0] and jet.state.airspeed < 125.0:
			geared[0] = true
			if not jet.model.gear_down: tap(KEY_G)
		var down := -slope if left < 6000.0 or slope > 3.0 else 0.0
		if jet.state.agl < 14.0: down = -0.8
		aim_at = heading(clampf(-p.x * 0.05 - jet.state.velocity.x * 0.25, -40, 40), clampf(down, -7, 3))
		return jet.state.on_ground or jet.state.crashed, 150.0)
	check("gear key lowered the wheels", jet.state.gear > 0.99)
	check("landing", ok and jet.state.on_ground and not jet.state.crashed, "%s %s" % [_touch, _crash])
	aim_at = Vector3.ZERO
	hold(KEY_SHIFT, false); hold(KEY_CTRL, true); hold(KEY_SPACE, true)
	await shot("rollout")
	var clock := [0]
	ok = await until(func():
		var q: Vector3 = jet.state.position
		aim_at = heading(clampf(-q.x * 0.15 - jet.state.velocity.x * 0.6, -12, 12), 0)
		clock[0] += 1
		if clock[0] % 90 == 0 and Shot.args.has("trace"): print("     roll-out %s brake %.1f airbrake %.1f thr %.2f strut %s at %s" % [text_state(), jet.state.wheel_brake, jet.state.airbrake, jet.state.throttle, jet.strut, q])
		return jet.state.airspeed < 0.05, 45.0)
	aim_at = Vector3.ZERO
	var p: Vector3 = jet.state.position
	check("full stop on the runway", ok and absf(p.x) < 24.0 and absf(p.z) < 1500.0, "at %s" % p)
	release_all()
	await wait(1.0)
	check("stands still", jet.state.airspeed < 0.3 and jet.state.throttle < 0.02 and absf(jet.state.roll) < 1.0, text_state())

func part_spawns() -> void:
	for id: StringName in Game.SPAWNS:
		await fly_from(id)
		var low := 1e9
		var warn := ""
		for i in 16:
			await wait(0.5)
			low = minf(low, jet.state.agl)
			if jet.state.warning != "": warn = jet.state.warning
		check("spawn %s, 8 s hands off" % id, not jet.state.crashed and jet.global_transform.is_finite() and (jet.state.on_ground if id == &"runway" else low > 40.0), "lowest %.0f m, %s %s" % [low, warn, _crash if jet.state.crashed else ""])

# --- crashes ---

func _expect_crash(what: String, why: Array, sec: float) -> void:
	var hit := await until(func(): return jet.state.crashed, sec)
	check("crash into " + what, hit and str(_crash.get("why")) in why, "%s | %s" % [_crash, text_state()])
	if not hit: return
	await wait(0.5)
	var boom: Node3D = jet.vfx.explosion
	check("  explosion, hidden jet, crash camera", boom._t >= 0.0 and not jet.visual.visible and jet.camera_rig.mode == &"crash", "t %.2f scale %.2f" % [boom._t, Engine.time_scale])
	await shot("crash_" + what.replace(" ", "_"))
	await wait(3.4)
	check("  slow motion ends", Engine.time_scale == 1.0, "%.2f" % Engine.time_scale)
	aim_at = Vector3.ZERO
	await tap(KEY_R); await wait(0.6)
	check("  R starts again", not jet.state.crashed and jet.visual.visible and boom._t < 0.0 and jet.camera_rig.mode == &"chase" and get_viewport().get_camera_3d() == jet.camera_rig.camera, text_state())

func part_crash() -> void:
	var had: bool = Settings.get_value("assist")
	Settings.set_value("assist", false, false)
	await fly_from(&"air")
	put(Vector3(-900, World.surface_at(-900, 3600) + 260, 3600), Vector3(0, -0.5, -1), 200.0)
	await _expect_crash("ground", ["ground", "hull"], 8.0)
	put(Vector3(-9000, 260, 2500), Vector3(-0.8, -0.5, 0.3), 200.0)
	await _expect_crash("water", ["water", "hull"], 8.0)
	Settings.set_value("assist", true, false)
	put(Vector3(-900, World.surface_at(-900, 3600) + 700, 3600), Vector3(0, -0.6, -1), 200.0)
	await wait(6.0)
	check("help saves a dive", not jet.state.crashed, text_state())
	Settings.set_value("assist", false, false)
	for w: String in ["airbase", "landmarks"]:
		var t := _solid_target(main.nodes[w])
		if not check("solid target in " + w, not t.is_empty()): continue
		put(t.from, t.dir, 170.0)
		aim_at = t.dir
		await _expect_crash("a building" if w == "airbase" else "a landmark", ["building"], 6.0)
		aim_at = Vector3.ZERO
	var tr := _tree_target()
	if check("found a tree with a free way in", not tr.is_empty(), str(tr)):
		put(tr.from, tr.dir, 150.0)
		aim_at = tr.dir
		await _expect_crash("a tree", ["tree"], 5.0)
	# With help on, low flight over woods stays above the trees
	Settings.set_value("assist", true, false)
	var w0 := Vector3(6500, 0, -8000); w0.y = World.surface_at(w0.x, w0.z) + 60.0
	put(w0, Vector3(1, -0.03, -0.2), 180.0)
	aim_at = Vector3(1, -0.05, -0.2)
	await wait(12.0)
	aim_at = Vector3.ZERO
	check("help keeps clear of trees", not jet.state.crashed, "%s %s" % [text_state(), _crash])
	Settings.set_value("assist", had, false)

## Something solid at least 25 m high with free air for 400 m in front of it.
func _solid_target(under: Node) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = jet.get_world_3d().direct_space_state
	var n := 0
	for s: CollisionShape3D in under.find_children("*", "CollisionShape3D", true, false):
		n += 1
		if s.shape == null: continue
		var box: AABB = s.global_transform * s.shape.get_debug_mesh().get_aabb()
		var mid := box.get_center()
		var ground := World.surface_at(mid.x, mid.z)
		if box.end.y < ground + 25.0 or box.size.length() > 900.0: continue
		var y := minf(box.end.y - 6.0, ground + 40.0)
		for i in 8:
			var d := Vector3(sin(i * PI / 4), 0, cos(i * PI / 4))
			var from := Vector3(mid.x, y, mid.z) - d * 600.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 620.0))
			if hit.is_empty() or from.distance_to(hit.position) < 400.0: continue
			var free_way := true
			for k in 12:
				var p := from.lerp(hit.position, k / 11.0)
				if World.surface_at(p.x, p.z) > y - 16.0: free_way = false
			if free_way:
				print("     target %s at %s, %d shapes seen" % [str(s.get_path()).right(60), hit.position, n])
				return {"from": from, "dir": d}
	print("     no target among %d shapes" % n)
	return {}

func _tree_target() -> Dictionary:
	var q := load("res://vegetation/tree_query.gd")
	for i in 6000:
		@warning_ignore("integer_division")
		var cx := 560 + (i * 37) % 900; var cz := -1700 + (i * 61) % 1000
		var t: Dictionary = q.tree_in_cell(cx, cz)
		if t.is_empty() or t.scale * q.HARD[t.kind][0] < 5.0: continue
		var y: float = t.pos.y + q.HARD[t.kind][0] * 1.3 * t.scale
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var ok := true
			for k in range(1, 8):
				var p: Vector3 = Vector3(t.pos.x, y, t.pos.z) - d * k * 25.0
				if World.surface_at(p.x, p.z) > y - 5.0: ok = false
			if ok: return {"from": Vector3(t.pos.x, y, t.pos.z) - d * 175.0, "dir": d}
	return {}

# --- many times ---

func part_cycle() -> void:
	var rows := []
	for i in 7:
		Game.start_free_roam([&"air", &"runway", &"lagoon"][i % 3])
		await wait(1.5)
		if i % 2:
			Game.start_challenge(&"ring_base"); await wait(1.5)
		Game.to_menu(); await wait(0.8)
		menu.go("roam"); await wait(0.6)
		menu.back(); await wait(0.6)
		var r := {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"mem_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), "vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)}
		rows.append(r)
		print("     round %d %s" % [i, r])
	var a: Dictionary = rows[3]; var b: Dictionary = rows[5]      # the same kind of round
	check("nodes do not grow", b.nodes - a.nodes <= 4 and b.orphans <= a.orphans, "%d, orphans %d" % [b.nodes - a.nodes, b.orphans])
	check("objects do not grow", b.objects - a.objects < 60, str(b.objects - a.objects))
	check("memory does not grow", b.mem_mb - a.mem_mb < 8.0 and b.vram_mb - a.vram_mb < 20.0, "%.1f MB, video %.1f MB" % [b.mem_mb - a.mem_mb, b.vram_mb - a.vram_mb])

# --- challenges ---

func part_challenge() -> void:
	await on_menu()
	menu._screens.main.items[0].grab_focus()
	await tap(KEY_DOWN); await tap(KEY_ENTER); await wait(0.8)
	if not check("list opens", screen() == "challenges"): return
	await tap(KEY_ENTER)
	check("Enter goes to the start button", focus() == menu._screens.challenges.start)
	await tap(KEY_ENTER)
	check("challenge starts", await until(func(): return Game.mode == Game.Mode.CHALLENGE and info.active, 4.0), "%s, countdown %d" % [Game.challenge_id, info.countdown])
	var go := await until(func(): return info.phase == info.RUN, 6.0)
	check("countdown ends, controls free", go and jet.controls_enabled and not jet.hold, info.title)
	var done := [{}]
	Game.challenge_finished.connect(func(_id, r): done[0] = r, CONNECT_ONE_SHOT)
	var ok := await until(func():
		if info.has_next: aim_at = info.next_point - jet.state.position
		_speed(190.0)
		return not done[0].is_empty(), 200.0)
	release_all(); aim_at = Vector3.ZERO
	check("flown to the end with the mouse", ok and done[0].get("success", false), "%d of %d, %s" % [info.progress, info.total, str(done[0]).left(160)])
	check("result page", await until(func(): return screen() == "result", 6.0) and get_tree().paused)
	await _guard_over()
	await shot("result")
	await tap(KEY_R)
	check("R runs it again", await until(func(): return screen() == "" and info.phase == info.COUNTDOWN, 5.0) and not get_tree().paused)
	await _fail_run()
	await _guard_over()
	await tap(KEY_ESCAPE)
	check("Esc goes to the menu", await until(func(): return Game.mode == Game.Mode.MENU and screen() == "main", 5.0) and not info.active)

## The result page ignores keys for a moment, measured by the wall clock.
func _guard_over() -> void:
	while Time.get_ticks_msec() < menu._guard + 100: await get_tree().process_frame

func _fail_run() -> void:
	await until(func(): return info.phase == info.RUN, 6.0)
	Settings.set_value("assist", false, false)
	aim_at = Vector3(0, -1, -0.6)
	var hit := await until(func(): return jet.state.crashed, 15.0)
	aim_at = Vector3.ZERO
	Settings.set_value("assist", true, false)
	check("crash in a challenge", hit, str(_crash))
	check("result page after a crash", await until(func(): return screen() == "result", 14.0) and not menu.result.r.success, str(menu.result.get("r", {}).get("reason")))
	await shot("fail")

## Starts every challenge and lets it run a moment.
func part_all() -> void:
	for c in load("res://challenges/catalog.gd").all():
		Game.start_challenge(c.id)
		var ok := await until(func(): return info.phase == info.RUN, 8.0)
		await wait(1.5)
		check("challenge " + c.id, ok and not jet.state.crashed and jet.controls_enabled, text_state())
	Game.to_menu()
	await wait(0.6)

## Turn keys A and D, alone and with the mouse aim; arrows roll; nose wheel on the ground.
func part_turn() -> void:
	await fly_from(&"air")
	for mouse_first in [false, true]:
		if mouse_first:
			mouse(Vector2(12, 0)); await wait(0.5)
			check("mouse aim is on", jet.pilot.aim_active)
		var h0: float = jet.state.heading; var y0: float = jet.state.altitude
		key(KEY_D, true); await wait(6.0)
		var bank: float = jet.state.roll
		if mouse_first: mouse(Vector2(-300, 0)); await wait(0.2)      # must not disturb the turn
		var kept: float = jet.state.roll
		key(KEY_D, false); await wait(0.3)
		var h1: float = jet.state.heading
		await wait(2.0)
		var h2: float = jet.state.heading
		await wait(2.0)
		check("D turns right, then level%s" % (" with mouse aim" if mouse_first else ""), bank > 50.0 and kept > 50.0 and wrapf(h1 - h0, -180, 180) > 25.0 and absf(jet.state.roll) < 4.0 and absf(jet.state.altitude - y0) < 60.0 and jet.pilot.aim_active == mouse_first,
			"%.0f degrees, bank %.0f, height %.0f m" % [wrapf(h1 - h0, -180, 180), bank, jet.state.altitude - y0])
		check("  heading stays", absf(wrapf(jet.state.heading - h2, -180, 180)) < 1.5 and wrapf(h2 - h1, -180, 180) > -1.0, "%.1f then %.1f" % [h2 - h1, jet.state.heading - h2])
	key(KEY_A, true); await wait(1.5); key(KEY_RIGHT, true); await wait(1.0)
	var r: float = jet.model.stick_out.x
	key(KEY_RIGHT, false); key(KEY_A, false)
	check("arrow overrides the turn", r > 0.5, "stick %.2f" % r)
	await fly_from(&"runway")
	key(KEY_SHIFT, true); await wait(1.2); key(KEY_SHIFT, false)
	await until(func(): return jet.state.airspeed > 8.0, 12.0)
	key(KEY_CTRL, true); await wait(1.5); key(KEY_CTRL, false)
	key(KEY_D, true); await wait(2.0); key(KEY_D, false)
	check("D steers the nose wheel", jet.state.on_ground and wrapf(jet.state.heading, -180, 180) > 8.0, "heading %.0f" % jet.state.heading)
