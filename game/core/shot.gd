extends Node
## Test helper. Active only with user arguments after "--":
##   --shot=path.png     save a picture and quit
##   --cam=x,y,z --look=x,y,z   own camera (y is height above ground when written as "+300")
##   --fov=70  --wait=90 (frames)  --set=key:value (Settings, may repeat)
##   --perf=5            measure for N seconds, print a PERF line and quit
##   --quit=60           hard limit in seconds (default 90)
var args := {}
var sets := []
var active := false
var _cam: Camera3D

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv[0] == "set":
			sets.append(kv[1])
		else:
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	active = args.has("shot") or args.has("perf")
	for s in sets:
		var p: PackedStringArray = s.split(":")
		var v: Variant = str_to_var(p[1])
		Settings.set_value(p[0], v, false)

func _ready() -> void:
	if not active:
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_tree().create_timer(float(args.get("quit", "90")), true, false, true).timeout.connect(func(): print("SHOT timeout"); get_tree().quit(3))
	_run.call_deferred()

func vec(s: String) -> Vector3:
	var p := s.split(",")
	var x := float(p[0]); var z := float(p[2])
	var y := float(p[1])
	if p[1].begins_with("+"):
		y += World.surface_at(x, z)
	return Vector3(x, y, z)

func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if args.has("cam"):
		_cam = Camera3D.new()
		_cam.name = "ShotCamera"
		_cam.near = 0.3
		_cam.far = 60000.0
		_cam.fov = float(args.get("fov", "70"))
		add_child(_cam)
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_cam.global_position = vec(args.cam)
		if args.has("look"):
			_cam.look_at(vec(args.look))
		_cam.make_current()
	for i in int(args.get("wait", "90")):
		await get_tree().process_frame
		if _cam and not _cam.current:
			_cam.make_current()
	if args.has("perf"):
		await _perf(float(args.perf))
	if args.has("shot"):
		await RenderingServer.frame_post_draw
		var path: String = args.shot
		var e := get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path, " ", error_string(e))
	get_tree().quit()

func _perf(sec: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 20:
		await get_tree().process_frame
	var n := 0; var gpu := 0.0; var worst := 0.0
	var t0 := Time.get_ticks_usec(); var last := t0
	while Time.get_ticks_usec() - t0 < sec * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		n += 1
	print("PERF frame_ms=%.2f worst_ms=%.2f gpu_ms=%.2f draws=%d prims=%d vram_mb=%d" % [
		(Time.get_ticks_usec() - t0) / 1000.0 / n, worst, gpu / n,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
