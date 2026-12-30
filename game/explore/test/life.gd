extends "res://ui/menu/test/tour.gd"
## The whole game with explore/ in it: last letter, wing flight, smoke, toys, crash and restart, challenge, menu.
##   tools/gd run res://explore/test/life.tscn -- --shot=x --wait=100000 --quit=170 --mode=menu --explore=fill --set=time_of_day:21.5
var bad := 0
var ex: Node
var cam := Camera3D.new()
var _off := Vector3.ZERO

func check(what: String, ok: bool) -> void:
	print("CHECK ", "ok   " if ok else "FAIL ", what)
	if not ok: bad += 1

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("shots/explore_life_%s.png" % n)

func _process(_dt: float) -> void:
	if _off == Vector3.ZERO or not is_instance_valid(Game.jet): return
	var x: Transform3D = Game.jet.get_global_transform_interpolated()
	cam.look_at_from_position(x.origin + x.basis * _off, x.origin + x.basis * Vector3(0, 0, 6))
	if not cam.current: cam.make_current()

func own_camera(off: Vector3) -> void:
	if not cam.is_inside_tree(): add_child(cam); cam.far = 50000.0; cam.fov = 60.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_off = off
	if off == Vector3.ZERO: Game.jet.camera_rig.cam.make_current() if "cam" in Game.jet.camera_rig else cam.clear_current()

func fly(from: Vector3, to: Vector3, speed := 170.0) -> void:
	Game.jet.reset(Transform3D(Basis.looking_at(to - from), from), speed)

func _ready() -> void:
	ExploreSave.use("user://test_explore.cfg")
	await super()

func pages() -> void: pass

func play() -> void:
	ex = get_tree().get_first_node_in_group("explore")
	# 1. The last stop at night, with twelve letters
	Game.start_free_roam(&"air")
	await wait(1.5)
	var o := ExploreCatalog.site(&"last_stop")
	var way := Vector3.FORWARD; var free := -1e9
	for k in 24:
		var d := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24.0); var low := 1e9
		for i in range(-15, 30): low = minf(low, o.y + 340.0 - World.surface_at(o.x + d.x * i * 100.0, o.z + d.z * i * 100.0))
		if low > free: free = low; way = d
	print("way in ", way, " free ", free)
	fly(o + Vector3.UP * 340.0 - way * 1400.0, o + Vector3.UP * 340.0)
	await wait(8.5)
	await snap("last_stop")
	check("the last stop is found in flight", ExploreSave.found(&"last_stop"))
	check("the Dandelion takes off", not ex._wing.is_empty())
	fly(o + Vector3(0, 900, 0), o + Vector3(0, 1200, 0) + way * 1500.0, 190.0)
	own_camera(Vector3(-26, 7, 20))
	await wait(9.0)
	check("and flies beside the jet (%d m)" % ex._wing.p.distance_to(Game.jet.state.position), ex._wing.p.distance_to(Game.jet.state.position) < 60.0)
	await snap("wing")
	Game.jet.reset(Transform3D(Basis.looking_at(way), o + Vector3(0, 2600, 0)), 480.0)
	await wait(9.0)
	check("also beside a jet that left at 480 m/s (%d m, now %d m/s)" % [ex._wing.p.distance_to(Game.jet.state.position), Game.jet.state.airspeed], ex._wing.p.distance_to(Game.jet.state.position) < 60.0)
	# 2. Smoke, rings, geese, by day
	Settings.set_value("time_of_day", 15.0, false)      # false: never save to the player's file
	ExploreSave.choose("smoke", &"smoke_red"); ExploreSave.give(&"smoke_rings"); ExploreSave.set_toy(&"geese_wing", true); ExploreSave.choose("livery", &"livery_airmail")
	ex._end_wing()
	fly(Vector3(0, 900, 4000), Vector3(0, 900, 0), 180.0)
	await wait(0.5)
	await key(KEY_3)
	check("the flare key starts the smoke", ex.rewards.smoking)
	await key(KEY_2)
	own_camera(Vector3(-34, 12, 46))
	await wait(6.5)
	await snap("smoke")
	check("rings ahead of the jet", ex.rewards._rings.any(func(r: Dictionary) -> bool: return r.g.visible))
	check("geese at the wings", ex.events._escort.size() == 4 and ex.events._escort[0].g.visible)
	own_camera(Vector3(3, 6, 24)); await wait(1.0)
	for i in 3: await wait(0.4); await snap("rings%d" % i)
	ex._on_stunt(&"knife", {"points": 610, "tier": 2, "note": "UPSIDE DOWN", "chain": 5})
	await wait(0.7)
	await snap("confetti")
	own_camera(Vector3(4, 5, 24)); await wait(0.3)
	await snap("behind")
	var miss: Array = ex.SOUNDS.filter(func(k: String) -> bool: return ex._audio == null or ex._audio._wav.get(k) == null)
	check("all sounds are in the audio module, missing %s" % [miss], miss.is_empty())
	var busy := 0
	ex.sound("x_find")
	await get_tree().process_frame
	for n in ex._audio.find_children("*", "AudioStreamPlayer", true, false):
		if n.playing and n.stream == ex._audio._wav["x_find"]: busy += 1
	check("and one really plays", busy > 0)
	# 3. Pause, crash, restart
	Game.set_paused(true); await wait(0.3); Game.set_paused(false)
	fly(Vector3(0, 300, 6000), Vector3(0, -500, 5000), 200.0)
	await wait(5.0)
	check("crashed on purpose", Game.jet.state.crashed)
	Game.restart()
	await wait(1.0)
	check("restart: smoke off, no event, wing gone", not ex.rewards.smoking and ex.events.id == &"" and ex._wing.is_empty())
	check("restart: letters kept", ExploreSave.found_count() == 13)
	own_camera(Vector3.ZERO)
	fly(Vector3(-240, 330, -900), Vector3(-240, 180, -2110), 170.0); ex.events.begin(&"liner", Game.jet.state)
	await key(KEY_C, 2); await wait(1.6)
	await snap("cockpit")
	Game.restart(); await wait(0.5)
	# 4. A challenge: nothing of ours is there
	Game.start_challenge(&"ring_lagoon")
	await wait(2.0)
	check("challenge: places hidden", not ex.secrets.visible)
	check("challenge: our HUD is empty", ex.event_line() == "" and not ex._on)
	await key(KEY_3)
	check("challenge: no smoke", not ex.rewards.smoking)
	await snap("challenge")
	Game.to_menu()
	await wait(2.0)
	check("menu: back", menu.stack.back() == "main")
	Game.start_free_roam(&"runway")
	await wait(1.5)
	check("free roam again: places there", ex.secrets.visible and ex._on)
	print("LIFE %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad))
