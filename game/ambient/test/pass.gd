extends Node3D
## Low passes with a made-up jet state over sand, autumn wood and water, birds in the way: tools/gd run res://ambient/test/pass.tscn
const RUNS := [[Vector3(9300, 14, 1500), Vector3(1, 0, -0.45), "eagle"], [Vector3(8700, 30, -7900), Vector3(1, 0, -0.5), "crow"], [Vector3(-8300, 14, 4500), Vector3(0.05, 0, -1), "gull"], [Vector3(2050, 14, 9500), Vector3(1, 0, 0.1), "deer"]]
func _ready() -> void:
	Shot.active = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Shot.args.only = "sky,terrain,water,vegetation,ambient,fx"
	get_tree().create_timer(120.0, true, false, true).timeout.connect(get_tree().quit)
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()
func _run() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.fov = 65.0; cam.far = 60000.0; cam.near = 0.3
	for k in [["time_of_day", 15.0], ["weather", 0], ["quality", 2]]: Settings.set_value(k[0], k[1], false)
	var am = get_tree().root.find_child("Ambient", true, false)
	var vfx = load("res://vfx/jet_vfx.tscn").instantiate()
	var s := JetState.new(); var body := Node3D.new(); add_child(body); body.add_child(vfx); vfx.bind(s)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tiles: Array[Image] = []; var worst := 0.0
	for r in RUNS:
		if Shot.args.has("pick") and r[2] != Shot.args.pick: continue
		var d: Vector3 = (r[1] as Vector3).normalized(); var p: Vector3 = r[0]
		am._reset(); am.set_process(false); s.gear = 0.0; s.on_ground = false
		var target := p + d * 620.0
		var g: Dictionary = am.flocks.groups[8 if r[2] == "deer" else 0]
		am.flocks.place(g, r[2], Vector2(target.x, target.z), Vector2(d.z, -d.x)); g.high = minf(g.high, 24.0)
		worst = 0.0
		for i in 170:
			p += d * 190.0 / 60.0
			var lift: float = r[0].y
			s.position = Vector3(p.x, World.surface_at(p.x, p.z) + lift, p.z); s.agl = lift; s.velocity = d * 190.0; s.airspeed = 190.0; s.altitude = s.position.y
			body.global_position = s.position; body.look_at(s.position + d)
			cam.global_position = s.position - d * 70.0 + Vector3.UP * 14.0; cam.look_at(s.position + d * 60.0)
			cam.make_current()
			var t := Time.get_ticks_usec()
			am.wash.tick(1.0 / 60.0, s)
			worst = maxf(worst, (Time.get_ticks_usec() - t) * 0.001)
			am.flocks._live(g, 1.0 / 60.0, s.position, s.velocity)
			await get_tree().process_frame
			if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
			if i == 150:
				var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); tiles.append(im)
		print("wash worst ms ", worst)
		# From the side, looking back at what still hangs in the air.
		cam.global_position = s.position + Vector3(-d.z, 0, d.x) * 130.0 - d * 60.0 + Vector3.UP * 12.0
		var aim := s.position - d * 190.0
		if r[2] == "crow":
			aim = s.position - d * 60.0 - Vector3.UP * 8.0; cam.global_position = aim + Vector3(-d.z, 0, d.x) * 30.0 + Vector3.UP * 14.0
		elif r[2] != "eagle":
			aim = g.pos + Vector3(g.away.x, 0.3, g.away.y) * float(g.run); cam.global_position = aim - Vector3(g.away.x, -0.12, g.away.y) * 75.0
		cam.global_position.y = maxf(World.surface_at(cam.global_position.x, cam.global_position.z) + 5.0, cam.global_position.y)
		print(r[2], " scare ", g.scare, " run ", snappedf(g.run, 0.1), " seen ", g.node.is_visible_in_tree(), " at ", g.node.position, " aim ", aim, " cam ", cam.global_position, " leaves ", am.wash._leaves._next, " dust ", am.wash._dust._next)
		if r[2] == "crow": cam.global_position = s.position - d * 88.0; cam.global_position.y = World.surface_at(cam.global_position.x, cam.global_position.z) + 36.0; aim = s.position - d * 45.0; aim.y = World.surface_at(aim.x, aim.z) + 24.0
		cam.look_at(aim)
		for i in (8 if r[2] == "crow" else 25):
			am.wash.tick(1.0 / 60.0, null); am.flocks._live(g, 1.0 / 60.0, s.position, s.velocity); await get_tree().process_frame
			if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		if r[2] != "eagle": im = im.get_region(Rect2i(im.get_width() / 4, im.get_height() / 4, im.get_width() / 2, im.get_height() / 2))
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS); tiles.append(im)
	var out := Image.create(1280, 360 * RUNS.size(), false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	out.save_jpg("shots/ambient_pass.jpg", 0.9)
	print("PASS done, worst wash ms ", worst); get_tree().quit()
