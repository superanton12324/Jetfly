extends Node3D
## Pictures and timings: tools/gd run res://vegetation/test/look.tscn -- --views=<file> --out=shots/veg_ [--with=sky,water] [--cost] [--fly=300]
## Lines: name  cam x,y,z  look x,y,z  ("+50" = above the surface). --cost prints GPU ms with and without plants. --fly moves and prints frame spikes.
func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var a: Dictionary = Shot.args
	var vp := get_viewport()
	vp.scaling_3d_scale = 0.67
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	RenderingServer.global_shader_parameter_set("g_rt_quality", 1.0)
	var mods: PackedStringArray = a.get("with", "sky").split(",")
	for m in Array(mods) + ["terrain"]:
		add_child(load("res://%s/%s.tscn" % [m, m]).instantiate())
	var veg: Node3D = load("res://vegetation/vegetation.tscn").instantiate()
	add_child(veg)
	var cam := Camera3D.new()
	cam.near = 0.3; cam.far = 70000.0; cam.fov = float(a.get("fov", "70"))
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	for i in 30: await get_tree().process_frame
	for line in FileAccess.get_file_as_string(a.views).split("\n", false):
		var p := line.split(" ", false)
		if p.size() < 3 or p[0].begins_with("#") or (a.has("pick") and not p[0] in a.pick.split(",")): continue
		cam.global_position = Shot.vec(p[1])
		cam.look_at(Shot.vec(p[2]))
		if a.has("query"):
			await _query(p[0], veg)
			continue
		if a.has("cost"):
			await _cost(p[0], veg)
			continue
		if a.has("fly"):
			await _fly(p[0], cam, veg, float(a.fly))
		else:
			for i in 45: await get_tree().process_frame
		veg.want_counts = true
		await RenderingServer.frame_post_draw
		print(p[0])
		vp.get_texture().get_image().save_png(a.get("out", "shots/veg_") + p[0] + ".png")
		await get_tree().process_frame
	get_tree().quit()

## --query: compares tree_query.gd with the far plants that the GPU placed.
func _query(view: String, veg: Node3D) -> void:
	for i in 10: await get_tree().process_frame
	var q := preload("res://vegetation/tree_query.gd")
	var mm: RID = veg._mm; var first: int = 38 * 3400
	RenderingServer.call_on_render_thread(func():
		var rd := RenderingServer.get_rendering_device()
		var f := rd.buffer_get_data(RenderingServer.multimesh_get_buffer_rd_rid(mm), first * 64, 1500 * 64).to_float32_array()
		var same := 0; var hard := 0; var us := 0
		for i in 1500:
			var kind := int(f[i * 16 + 15] + 0.5); var p := Vector3(f[i * 16 + 3], f[i * 16 + 7], f[i * 16 + 11])
			if p == Vector3.ZERO or not q.HARD.has(kind): continue
			hard += 1
			# Trees that were moved onto a hedge or a road side can stand in the next cell.
			for c in 9:
				var t := q.tree_in_cell(floori(p.x / 8.0) + c % 3 - 1, floori(p.z / 8.0) + c / 3 - 1)
				if not t.is_empty() and t.kind == kind and t.pos.distance_to(p) < 1.0:
					same += 1; break
			var t0 := Time.get_ticks_usec(); q.hit(p + Vector3(0, 6, 0), 6.0); us += Time.get_ticks_usec() - t0
		print("QUERY %s same %d of %d, %d us per hit()" % [view, same, hard, us / maxi(hard, 1)]))
	await get_tree().process_frame

func _gpu(frames: int) -> float:
	var s := 0.0
	for i in frames + 8:
		await get_tree().process_frame
		if i >= 8: s += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	return s / frames

func _cost(view: String, veg: Node3D) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var on := 0.0; var off := 0.0
	for k in 3:
		veg.off = false; on += await _gpu(40)
		veg.off = true; off += await _gpu(40)
	veg.off = false
	print("COST %s with %.2f without %.2f plants %.2f ms" % [view, on / 3, off / 3, (on - off) / 3])

func _fly(view: String, cam: Camera3D, veg: Node, speed: float) -> void:
	var t := []; var cpu := []
	var last := Time.get_ticks_usec()
	var y0 := cam.global_position.y - World.surface_at(cam.global_position.x, cam.global_position.z)
	var h := cam.global_position.y
	for i in 420:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); var dt := (now - last) / 1e6; last = now
		var v := -cam.global_basis.z; v.y = 0.0
		var q := cam.global_position + v.normalized() * speed * minf(dt, 0.05)
		h = lerpf(h, maxf(World.surface_at(q.x, q.z), World.surface_at(q.x + v.x * 200.0, q.z + v.z * 200.0)) + y0, 0.04)
		cam.global_position = Vector3(q.x, maxf(h, World.surface_at(q.x, q.z) + 12.0), q.z)
		if i > 30: t.append(dt * 1000.0); cpu.append(veg.cpu_us)
	t.sort(); cpu.sort()
	print("FLY %s median %.1f p99 %.1f worst %.1f ms, plants on the main thread median %d worst %d us" % [view, t[t.size() / 2], t[int(t.size() * 0.99)], t[-1], cpu[cpu.size() / 2], cpu[-1]])
