extends Node
## Several views in one run, put on one sheet. Views: "camx,y,z>lookx,y,z@hour,weather[,fov]" split by "/".
##   tools/gd run res://sky/test/tour.tscn -- --only=sky,terrain --cols=2 --sheet=shots/sky_a.png --views="..."
## --fly=<m/s> moves the camera along its view while waiting (ghosting check). --cost prints GPU ms for each view.
var cam := Camera3D.new()

func _ready() -> void:
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_tree().create_timer(130.0).timeout.connect(get_tree().quit)
	Settings.set_value("fullscreen", false, false)
	add_child(load("res://main/main.tscn").instantiate())
	add_child(cam)
	cam.near = 0.3; cam.far = 60000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.start_free_roam.call_deferred()
	_run.call_deferred()

func _run() -> void:
	var a: Dictionary = Shot.args
	var imgs: Array[Image] = []
	var fly := float(a.get("fly", "0"))
	var rid := get_viewport().get_viewport_rid()
	if a.has("cost"):
		RenderingServer.viewport_set_measure_render_time(rid, true)

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	var sky := get_tree().get_first_node_in_group("sky")
	for v: String in a.views.split("/"):
		var at := v.get_slice("@", 1).split(",")
		Settings.set_value("time_of_day", float(at[0]), false)
		Settings.set_value("weather", int(at[1]), false)
		if sky and sky.has_method("snap"): sky.snap()
		cam.fov = float(at[2]) if at.size() > 2 else 70.0
		var pos := v.get_slice("@", 0)
		cam.global_position = Shot.vec(pos.get_slice(">", 0))
		cam.look_at(Shot.vec(pos.get_slice(">", 1)))
		var gpu := 0.0; var n := 0; var cpu := 0.0
		for i in int(a.get("wait", "45")):
			cam.make_current()
			await get_tree().process_frame
			_draw_hidden()
			cam.global_position -= cam.global_basis.z * fly / 60.0
			if i > 20:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid); n += 1
				if sky and "cpu_ms" in sky: cpu += sky.cpu_ms
		if a.has("cost"): print("COST %s gpu=%.2f sky_cpu=%.3f" % [v, gpu / maxi(n, 1), cpu / maxi(n, 1)])
		if not _draw_hidden(): await RenderingServer.frame_post_draw
		print("view at ", Time.get_ticks_msec())
		imgs.append(get_viewport().get_texture().get_image())
	if a.has("sheet"):
		var cols := int(a.get("cols", "2")); var s := imgs[0].get_size()
		var out := Image.create(s.x * cols, s.y * ceili(imgs.size() / float(cols)), false, imgs[0].get_format())
		for i in imgs.size(): out.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
		out.save_png(a.sheet)
	get_tree().quit()

## macOS draws nothing for a window that is covered by others, so ask for the frame.
func _draw_hidden() -> bool:
	if DisplayServer.window_can_draw(): return false
	RenderingServer.force_draw(false)
	return true
