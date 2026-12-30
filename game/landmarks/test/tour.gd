extends Node
## Pictures of landmarks on one sheet, with the whole world on.
##   RES=960x540 tools/gd run res://landmarks/test/tour.tscn -- --only=sky,terrain,water,vegetation,landmarks --sheet=shots/landmarks_a.png --cols=3 --views="arch_gorge:120,250,40/temple:200,900,250,10@22,0"
## View: id:bearing,distance,height[,aim height][@hour,weather[,fov]]. Bearing is the compass direction from the place to the camera.
## The id may also be x_y_z, or node:<name> for something that moves. --cost prints GPU ms with and without landmarks.
var cam := Camera3D.new()

func _ready() -> void:
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_tree().create_timer(140.0).timeout.connect(get_tree().quit)
	Settings.set_value("fullscreen", false, false)
	add_child(load("res://main/main.tscn").instantiate())
	add_child(cam)
	cam.near = 0.3; cam.far = 60000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.start_free_roam.call_deferred()
	_run.call_deferred()

func _find(id: String, sites: Dictionary, lm: Node) -> Vector3:
	if id.begins_with("node:"):
		var n := lm.find_child(id.substr(5), true, false) as Node3D
		return n.global_position if n else Vector3.ZERO
	if sites.has(id):
		var p: Array = sites[id].pos
		return Vector3(p[0], p[1], p[2])
	var q := id.split("_")
	return Vector3(float(q[0]), float(q[1]), float(q[2]))

func _run() -> void:
	var a: Dictionary = Shot.args
	var imgs: Array[Image] = []
	var sites: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/placement.json")).sites
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 3: await get_tree().process_frame
	var sky := get_tree().get_first_node_in_group("sky")
	var lm: Node3D = null
	for n in find_children("*", "Node3D", true, false):
		if n.scene_file_path == "res://landmarks/landmarks.tscn": lm = n
	for v: String in a.views.split("/"):
		var at := (v.get_slice("@", 1) if v.contains("@") else "16.5,0").split(",")
		Settings.set_value("time_of_day", float(at[0]), false)
		Settings.set_value("weather", int(at[1]), false)
		if sky and sky.has_method("snap"): sky.snap()
		cam.fov = float(at[2]) if at.size() > 2 else 60.0
		var spec := v.get_slice("@", 0)
		var cut := spec.rfind(":")
		var id := spec.substr(0, cut)
		var w := spec.substr(cut + 1).split(",")
		var b := deg_to_rad(float(w[0]))
		_place(_find(id, sites, lm), b, float(w[1]), float(w[2]), float(w[3]) if w.size() > 3 else 15.0)
		var cost := [0.0, 0.0]; var draws := [0, 0]
		for pass_i in (2 if a.has("cost") else 1):
			lm.visible = pass_i == 0
			var n := 0
			for i in int(a.get("wait", "70")):
				cam.make_current()
				if id.begins_with("node:"): _place(_find(id, sites, lm), b, float(w[1]), float(w[2]), float(w[3]) if w.size() > 3 else 5.0)
				await get_tree().process_frame
				_draw_hidden()
				if i > 35: cost[pass_i] += RenderingServer.viewport_get_measured_render_time_gpu(rid); n += 1
			cost[pass_i] /= maxi(n, 1)
			draws[pass_i] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			if pass_i == 0:
				if not _draw_hidden(): await RenderingServer.frame_post_draw
				if a.has("sheet"): imgs.append(get_viewport().get_texture().get_image())
		lm.visible = true
		if a.has("cost"): print("COST %-45s all %.2f  landmarks %.2f ms  draws %d" % [v, cost[0], cost[0] - cost[1], draws[0] - draws[1]])
	if a.has("sheet"):
		var cols := int(a.get("cols", "3")); var s := Vector2i(int(a.get("w", "640")), int(a.get("w", "640")) * 9 / 16)
		var out := Image.create(s.x * cols, s.y * ceili(imgs.size() / float(cols)), false, Image.FORMAT_RGB8)
		for i in imgs.size():
			imgs[i].convert(Image.FORMAT_RGB8); imgs[i].resize(s.x, s.y, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
		out.save_png(a.sheet)
	print("TOUR done ", imgs.size())
	get_tree().quit()

func _place(c: Vector3, b: float, dist: float, up: float, aim: float) -> void:
	var p := c + Vector3(sin(b) * dist, up, -cos(b) * dist)
	p.y = maxf(p.y, World.surface_at(p.x, p.z) + 3.0)
	cam.global_position = p
	cam.look_at(c + Vector3(0, aim, 0))

## macOS draws nothing for a window that is covered by others, so ask for the frame.
func _draw_hidden() -> bool:
	if DisplayServer.window_can_draw(): return false
	RenderingServer.force_draw(false)
	return true
