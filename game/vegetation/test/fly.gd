extends Node3D
## Flies at 300 m/s over the woods, saves pictures 0.1 s apart, prints list lengths and tries restart, menu, pause and quality changes.
## tools/gd run res://vegetation/test/fly.tscn -- --sheet=shots/veg_fly.jpg
func _ready() -> void:
	Shot.active = true
	Shot.args.only = "sky,terrain,water,vegetation,airbase"
	get_tree().create_timer(130.0, true, false, true).timeout.connect(func(): print("FLY timeout"); get_tree().quit(3))
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _run() -> void:
	var cam := Camera3D.new()
	cam.far = 60000.0; cam.near = 0.3; cam.fov = 65.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	Settings.set_value("time_of_day", 14.0, false)
	Settings.set_value("weather", 0, false)
	get_tree().get_first_node_in_group("sky").snap()
	var from := Shot.vec("1856,+70,-3600"); var dir := Vector3(0, -0.02, -1).normalized()
	var veg := get_tree().root.find_child("Vegetation", true, false)
	var tiles: Array[Image] = []
	for i in 80:
		cam.global_position = from + dir * 5.0 * i; cam.look_at(cam.global_position + dir); cam.make_current()
		await get_tree().process_frame
		if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
		if i == 40: veg.want_counts = true
		if i >= 50 and i % 6 == 0 and tiles.size() < 4:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
			tiles.append(img.get_region(Rect2i(160, 200, 640, 340)))
	var out := Image.create(1280, 680, false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, 640, 340), Vector2i(i % 2 * 640, i / 2 * 340))
	out.save_jpg(Shot.args.get("sheet", "shots/veg_fly.jpg"), 0.9)
	for k in 3:
		Game.restart(); await _few(cam)
		Game.to_menu(); await _few(cam)
		Game.start_free_roam(&"air"); await _few(cam)
		Game.set_paused(true); await _few(cam); Game.set_paused(false)
	for q in [0, 1, 3, 2]:
		Settings.set_value("quality", q, false)
		await _few(cam); veg.want_counts = true; await _few(cam)
	print("FLY nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " vram ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576), " veg script us ", veg.cpu_us)
	get_tree().quit()

func _few(cam: Camera3D) -> void:
	for i in 12:
		cam.make_current()
		await get_tree().process_frame
