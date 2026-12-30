extends Node
## The fleet in the real game, one run, with pictures shots/fg_<name>.png:
##   RES=960x540 tools/gd run res://fleet/test/game.tscn -- --shot=x --wait=100000 --quit=140 --mode=menu --do=menu [--planes=halberd,mastiff]
## --do: menu (page and hangar), fly (start, cameras, turns), swap (ten changes and memory), land, combat, modes
var main: Node
var planes: PackedStringArray
var bad := 0
var ended := 0      # a script error ends a part early without a word, so each part reports that it got to its end

class Hit extends RefCounted:
	var ours := false
	var pos := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://main/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE      # or it would inherit ours and never stand still
	add_child(main)
	planes = String(Shot.args.get("planes", "light,halberd,mastiff,hornbill,marmalade")).split(",")
	await wait(1.5)
	if Shot.args.has("loading"):      # as a player starts: wait for the warm-up behind the loading screen
		while main.nodes.size() < 16 or main.find_children("*", "", false, false).any(func(n): return n.get_script() and n.get_script().resource_path in ["res://main/warmup.gd", "res://main/loading.gd"]): await wait(0.25)
		await wait(1.0)
	for part in String(Shot.args.get("do", "menu")).split(","):
		ended = 0
		await call("do_" + part)
		check(ended == 1, part + " ran to its end")
	print("GAME failed=%d" % bad)
	get_tree().quit()

func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout

func pic(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("shots/fg_%s.png" % n)

func check(ok: bool, t: String) -> void:
	if not ok: bad += 1
	print("ok    " if ok else "FAIL  ", t)

func act(a: String, on: bool) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)

func vram() -> float: return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6

func do_menu() -> void:
	main.nodes.menu.go("aircraft")
	var page: Node = main.nodes.menu._screens.aircraft
	for p in planes:
		page.rows[StringName(p)].grab_focus()
		await wait(2.5)
		for cut in int(Shot.args.get("cuts", "1")):
			main.nodes.menu.stage._shot = cut; main.nodes.menu.stage._t = 1.0
			await wait(0.4)
			await pic("menu_%s%d" % [p, cut])
		check(main.nodes.menu.stage.plane == StringName(p), "%s stands in the hangar, %.0f MB" % [p, vram()])
	ended = 1

func _start(p: String, spawn := &"runway") -> void:
	Shot.args.erase("aircraft"); Settings.set_value("aircraft", p, false)
	Game.start_free_roam(spawn)
	await wait(1.0)

func do_fly() -> void:
	for p in planes:
		await _start(p)
		var jet: Node = Game.jet
		await pic("%s_1ground" % p)
		act("throttle_up", true)
		await wait(4.0)
		var t := 4.0
		while jet.model.agl < 25.0 and t < 25.0 and not jet.model.crashed: await wait(0.25); t += 0.25
		check(not jet.model.crashed and jet.model.agl >= 25.0, "%s is up after %.1f s, %.0f m/s" % [p, t, jet.model.speed])
		await pic("%s_2up" % p)
		await wait(4.0)
		act("turn_right", true); await wait(1.6)
		await pic("%s_3turn" % p)
		act("turn_right", false); act("throttle_up", false); await wait(1.5)
		for c: StringName in [&"close", &"cockpit", &"wing", &"tower"]:
			jet.camera_rig.set_mode(c); await wait(1.6 if c == &"tower" else 0.9)
			await pic("%s_%s" % [p, c])
		jet.camera_rig.set_mode(&"chase")
		check(not jet.model.crashed, "%s flies, %.0f MB" % [p, vram()])
	ended = 1

## Pictures close to the aircraft in the air and on the ground, light of the hour given with --set=time_of_day:
func do_close() -> void:
	for p in planes:
		await _start(p, StringName(Shot.args.get("spawn", "alps")))
		var jet: Node = Game.jet
		main.nodes.hud.visible = false
		await wait(2.0)
		var cam := Camera3D.new(); cam.fov = 34; cam.near = 0.1; cam.far = 60000; add_child(cam); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var f: float = jet.craft.chase.x / 17.5
		var i := 0
		for v: Vector3 in [Vector3(-13, 3.4, -17), Vector3(12, 2.0, -15), Vector3(-14, 4.5, 16), Vector3(3, 15, -12), Vector3(16, -3.5, 6)]:
			i += 1
			get_tree().paused = true
			await get_tree().process_frame
			await get_tree().process_frame
			cam.make_current()
			var x: Transform3D = jet.get_global_transform_interpolated()
			cam.global_transform = Transform3D(Basis.looking_at(x.basis * (Vector3(0, 0, 0.5) - v), Vector3.UP), x * (v * f))
			for k in 20: await get_tree().process_frame
			await pic("%s_close%d%s" % [p, i, Shot.args.get("tag", "")])
			get_tree().paused = false
		cam.queue_free()
	ended = 1

func do_swap() -> void:
	await _start("light", &"air")
	var jet: Node = Game.jet
	var first := 0.0; var worst := 0.0; var nodes := 0.0
	for i in 15:
		var p: String = ["halberd", "mastiff", "hornbill", "marmalade", "light"][i % 5]
		Settings.set_value("aircraft", p, false)
		jet.change_to(StringName(p))
		await wait(1.2)
		if i % 5 == 4:
			print("   round %d: %.0f MB video, %.0f MB static, %d nodes, %d objects" % [i / 5 + 1, vram(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
			if i == 4: first = vram(); nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
			else: worst = maxf(worst, vram() - first)
	check(worst < 15.0 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes < 30, "15 changes: %.0f MB more after the first round" % worst)
	for p in planes:
		await _start(p, &"air")
		jet.model.hit_something(); await wait(2.0)
		var hidden: bool = not jet.visual.visible
		Game.restart(); await wait(1.0)
		check(hidden and not jet.model.crashed and jet.visual.visible and jet.craft.id == StringName(p) and jet.camera_rig.mode == &"chase", "%s: crash and restart" % p)
	ended = 1

func do_modes() -> void:
	for p: String in ["marmalade", "mastiff"]:
		Settings.set_value("aircraft", p, false)
		for c: StringName in [&"ring_base", &"school_1", &"combat"]:
			Game.start_challenge(c)
			await wait(5.0)
			var want := p if c == &"combat" and p != "marmalade" else "light"
			check(String(Game.jet.craft.id) == want and not Game.jet.model.crashed, "%s chosen, %s is flown in %s" % [p, c, Game.jet.craft.id])
	Game.to_menu(); await wait(1.0)
	ended = 1

func do_combat() -> void:
	for p in planes:
		Settings.set_value("aircraft", p, false)
		Game.start_challenge(&"combat")
		await wait(6.0)
		var c: Node = main.nodes.challenges
		var r: RefCounted = c.rule
		act("fire", true); await wait(0.7)
		await pic("%s_gun" % p)
		await wait(0.6); act("fire", false)
		check(r.gun.shots > 20 and r.rounds < r.craft.rounds, "%s: %d rounds of %d fired, %d hits allowed" % [p, r.gun.shots, r.craft.rounds, r.craft.hits])
		var hit := Hit.new()
		hit.pos = Game.jet.state.position
		var n := 0
		r.hull = r.craft.hits
		while n < r.craft.hits - 1:
			r._missile_hit(hit); n += 1
		var alive: bool = not Game.jet.model.crashed
		r._missile_hit(hit); await wait(0.5)
		check(alive and Game.jet.model.crashed, "%s: goes down after %d hits" % [p, n + 1])
	ended = 1

var _last := 0
var worst_ms := 0.0
var _made := []
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last: worst_ms = maxf(worst_ms, (now - _last) / 1000.0)
	var made := []
	for m: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		made.append(int(Performance.get_monitor(m)))
	if _last and Engine.get_process_frames() > 30 and (now - _last > 60000 or (_made and made != _made)):
		var st: Node = main.nodes.menu.stage
		print("   slow or compiled: %d ms, programs %s -> %s, hangar %s, flying %s, mode %d" % [(now - _last) / 1000, _made, made, st.plane if st else &"", Game.jet.craft.id if Game.jet else &"", Game.mode])
	_made = made
	_last = now

func key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.physical_keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.15)

## The way of a player, with real keys: choose in the menu, start, change from the pause menu. No frame over 120 ms while he can see.
func do_player() -> void:
	var menu: Node = main.nodes.menu
	Settings.set_value("aircraft", "light", false)
	await wait(1.0)
	menu.go("aircraft"); await wait(1.0)
	var page: Node = menu._screens.aircraft
	worst_ms = 0.0
	for n in 4: await key(KEY_DOWN); await wait(1.6)
	check(page.pick == &"marmalade", "down four times: " + page.pick)
	check(worst_ms < 120.0, "looking through all aircraft: longest frame %.0f ms" % worst_ms)
	worst_ms = 0.0
	await key(KEY_ENTER); await wait(0.5)
	check(Fleet.chosen() == &"marmalade", "Enter chooses: " + Fleet.chosen())
	await key(KEY_ESCAPE); await wait(1.0)
	check(menu.stack.back() == "main", "Escape goes back")
	check(worst_ms < 120.0, "choosing: longest frame %.0f ms" % worst_ms)
	worst_ms = 0.0
	Game.start_free_roam(&"air"); await wait(0.6)
	print("   start after the change: longest frame %.0f ms" % worst_ms)
	check(Game.jet.craft.id == &"marmalade", "flies the " + Game.jet.craft.id)
	worst_ms = 0.0; await wait(3.0)
	check(worst_ms < 120.0, "first 3 s of flight: longest frame %.0f ms" % worst_ms)
	for to: StringName in [&"halberd", &"hornbill"]:
		var speed: float = Game.jet.model.speed
		var at: Vector3 = Game.jet.state.position
		await key(KEY_ESCAPE); await wait(0.5)
		var pause: Node = menu._screens.pause
		var item: Control = pause.items.filter(func(i): return i.text == "Aircraft")[0]
		check(item.visible and get_tree().paused, "pause menu has the page")
		item.grab_focus(); await key(KEY_ENTER); await wait(0.6)
		page.rows[to].grab_focus(); await wait(0.3)
		worst_ms = 0.0
		await key(KEY_ENTER)
		var t := 0.0
		while get_tree().paused and t < 8.0: await wait(0.1); t += 0.1
		await wait(1.5)
		print("   change in flight took %.1f s, longest frame %.0f ms" % [t, worst_ms])
		check(Game.jet.craft.id == to and not Game.jet.model.crashed and not get_tree().paused, "now flies the %s, %.0f -> %.0f m/s, moved %.0f m" % [Game.jet.craft.id, speed, Game.jet.model.speed, at.distance_to(Game.jet.state.position)])
		await pic("swap_%s" % to)
	Game.start_challenge(&"ring_base"); await wait(2.0)
	await key(KEY_ESCAPE); await wait(0.4)
	check(not menu._screens.pause.items.filter(func(i): return i.text == "Aircraft")[0].visible, "no change in a challenge")
	ended = 1

## Cockpit by day and night, all lamps, the pause menu page.
func do_cockpit() -> void:
	for p in planes:
		await _start(p, StringName(Shot.args.get("spawn", "alps")))
		Game.jet.camera_rig.set_mode(&"cockpit"); await wait(1.5)
		await pic("%s_cock%s" % [p, Shot.args.get("tag", "")])
		Game.jet.camera_rig.set_mode(&"chase"); await wait(1.2)
		await pic("%s_chase%s" % [p, Shot.args.get("tag", "")])
	await key(KEY_ESCAPE); await wait(0.5); await pic("pause")
	main.nodes.menu.go("aircraft"); await wait(0.8); await pic("pause_page")
	ended = 1

## A lazy landing in the whole game: aimed at the runway once from 2 km out, the slow-down key held, nothing else.
func do_land() -> void:
	for p in planes:
		await _start(p)
		var jet: Node = Game.jet
		var start: Transform3D = Game.spawn_transform(&"runway")
		var way := -start.basis.z; way.y = 0.0; way = way.normalized()
		var from := start.origin + way * 300.0 - way * 2000.0 + Vector3.UP * 125.0
		var to := start.origin + way * 300.0
		jet.reset(Transform3D(Basis.looking_at(to - from, Vector3.UP), from), 130.0)
		jet.pilot.aim_active = true      # as after a push on the mouse; without it nobody points at the runway
		jet.pilot.aim_dir = (to - from).normalized()
		var down := [-1.0]
		var on := func(v: float, _q: float): if down[0] < 0.0: down[0] = v
		jet.touched_down.connect(on)
		act("throttle_down", true)
		var t := 0.0
		while t < 75.0 and not jet.model.crashed and not (jet.model.on_ground and jet.model.speed < 1.0):
			await wait(0.1); t += 0.1
			if Shot.args.has("trace") and fmod(t, 4.0) < 0.1: print("   %4.1f s: %5.1f m/s, %5.1f m up, ground %s, throttle %.2f, brake %.2f, gear %.1f, sink %.1f, nose %.3f, aim %.3f, past %.0f" % [t, jet.model.speed, jet.model.agl, jet.model.on_ground, jet.model.throttle, jet.model.brake, jet.model.gear, jet.model.vel.y, -jet.model.basis.z.y, jet.model.aim.y, (jet.model.pos - to).dot(way)])
			if jet.model.on_ground and jet.model.speed > 30.0 and t > 1.0 and not has_meta(p): set_meta(p, true); await pic("land_" + p)
		act("throttle_down", false)
		jet.touched_down.disconnect(on)
		var past: Vector3 = jet.model.pos - to
		check(not jet.model.crashed and jet.model.on_ground and jet.model.speed < 1.0, "%s lands and stops after %.0f s, sank %.1f m/s, %.0f m past the aim, %.0f m off the middle %s" % [p, t, absf(down[0]), past.dot(way), absf(past.cross(way).y), jet.model.crash_reason])
	ended = 1

## A chosen paint must be back when the light fighter comes back. Writes the explore save: only with a HOME of its own.
func do_livery() -> void:
	if OS.get_user_data_dir().begins_with("/Users/"):
		check(false, "livery needs its own HOME, see fleet/NOTES.md")
		return
	var saved: GDScript = load("res://explore/save.gd")
	saved.give(&"livery_glacier"); saved.choose("livery", &"livery_glacier")
	await _start("light", &"air"); await wait(2.0)
	var jet: Node = Game.jet
	var ex: Node = main.nodes.explore
	check(ex._painted == jet.visual and ex._painted_id == &"livery_glacier", "painted at the start")
	jet.change_to(&"halberd"); await wait(2.0)
	jet.change_to(&"light"); await wait(2.0)
	check(ex._painted == jet.visual and ex._painted_id == &"livery_glacier", "painted again after a change")
	await pic("livery")
	ended = 1

func click(c: Control) -> void:
	var at: Vector2 = c.get_global_transform_with_canvas() * (c.size * 0.5)
	at = get_viewport().get_screen_transform() * at
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; m.relative = Vector2(3, 3); Input.parse_input_event(m)
	await wait(0.15)
	for down: bool in [true, false]:
		var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = at; b.global_position = at
		Input.parse_input_event(b); await get_tree().process_frame
	await wait(0.3)

func pad(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e); await get_tree().process_frame
	await wait(0.3)

## Choosing with the mouse and with a gamepad (events as from the system, no real gamepad).
func do_choose() -> void:
	var menu: Node = main.nodes.menu
	Settings.set_value("aircraft", "light", false)
	await wait(0.5)
	menu.go("aircraft"); await wait(1.0)
	var page: Node = menu._screens.aircraft
	await click(page.rows[&"mastiff"])
	check(page.pick == &"mastiff" and Fleet.chosen() == &"light", "a click shows the %s, still flying the %s" % [page.pick, Fleet.chosen()])
	await click(page.take)
	check(Fleet.chosen() == &"mastiff", "the button chooses: " + Fleet.chosen())
	await pad(JOY_BUTTON_DPAD_DOWN)
	page.rows[&"mastiff"].grab_focus(); await pad(JOY_BUTTON_DPAD_DOWN)
	check(page.pick == &"hornbill", "gamepad down: " + page.pick)
	await pad(JOY_BUTTON_A)
	check(Fleet.chosen() == &"hornbill", "gamepad A chooses: " + Fleet.chosen())
	await pad(JOY_BUTTON_B); await wait(0.5)
	check(menu.stack.back() == "main", "gamepad B goes back")
	ended = 1
