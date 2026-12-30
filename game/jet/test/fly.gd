extends Node3D
## The real game with test switches after "--", on top of those in core/shot.gd and main/main.gd:
##   --scaler=0..5   Viewport.scaling_3d_mode   --scale=1.0   --taa=1
##   --interp=0      no physics interpolation    --hold=1      jet frozen in the air
##   --camera=close|cockpit|wing|tower
##   --stick=x,y --rudder=v --brake=1 --gear=1 --ab=1 --canopy=1 --throttle=v   held input
##   --hide=a,b      hide modules after the start    --debug=motion   show motion vectors
##   --keys=roll_left,pitch_up   real input actions, held from --from=60 (frames)   --paint=1  jet in flat magenta
var a: Dictionary = Shot.args
var main: Node

func _ready() -> void:
	process_priority = 1000
	process_physics_priority = -100
	if a.has("interp"):
		get_tree().physics_interpolation = a.interp != "0"
	main = load("res://main/main.tscn").instantiate()
	add_child(main)
	var vp := get_viewport()
	if a.has("scaler"): vp.scaling_3d_mode = int(a.scaler) as Viewport.Scaling3DMode
	if a.has("scale"): vp.scaling_3d_scale = float(a.scale)
	if a.has("taa"): vp.use_taa = true
	if a.get("debug", "") == "motion": vp.debug_draw = Viewport.DEBUG_DRAW_MOTION_VECTORS
	if a.has("camera"): Game.jet.camera_rig.set_mode(StringName(a.camera))
	if a.has("hide"):
		for n: String in a.hide.split(","):
			main.nodes[n].visible = false
	if a.has("paint"):
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.albedo_color = Color(1, 0, 1)
		for x: MeshInstance3D in Game.jet.visual.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			x.material_override = flat
	if a.has("keys"): _press.call_deferred()
	if a.has("trace"): _trace.call_deferred()
	if a.has("ab") and float(a.ab) > 0.0 and not a.has("shot"): _ab.call_deferred()

func _physics_process(_d: float) -> void:
	var j: Node = Game.jet
	if j == null: return
	if a.has("hold"): j.hold = true
	var m: RefCounted = j.model
	if a.has("gear"): m.gear_down = a.gear == "1"

func _process(_d: float) -> void:
	# macOS draws nothing for a covered window, so ask for the frame.
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
	var j: Node = Game.jet
	if j == null: return
	var s: JetState = j.state
	if a.has("stick"):
		var p: PackedStringArray = a.stick.split(",")
		s.stick = Vector2(float(p[0]), float(p[1]))
	if a.has("rudder"): s.rudder = float(a.rudder)
	if a.has("brake"): s.airbrake = float(a.brake)
	if a.has("canopy"): s.canopy = float(a.canopy)
	if a.has("flaps"): s.flaps = float(a.flaps)
	if a.has("burn"): s.afterburner = float(a.burn)

func _press() -> void:
	for i in int(a.get("from", "60")): await get_tree().process_frame
	for k: String in a.keys.split(","): Input.action_press(k)

## --trace=8 : seconds to measure. Prints every frame above 25 ms with what the engine did in it.
func _trace() -> void:
	var rs := RenderingServer
	var vp := get_viewport().get_viewport_rid()
	rs.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if a.has("vsync") else DisplayServer.VSYNC_DISABLED)
	for i in int(a.get("wait", "90")): await get_tree().process_frame
	var kinds := [rs.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, rs.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, rs.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, rs.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, rs.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]
	var old := kinds.map(func(k): return rs.get_rendering_info(k))
	var t0 := Time.get_ticks_usec(); var last := t0; var n := 0; var slow := 0; var gpu := 0.0; var hist: Array[float] = []
	while Time.get_ticks_usec() - t0 < float(a.trace) * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); var ms := (now - last) / 1000.0; last = now
		var cur := kinds.map(func(k): return rs.get_rendering_info(k))
		gpu += rs.viewport_get_measured_render_time_gpu(vp); n += 1; hist.append(ms)
		if ms > 25.0:
			slow += 1
			if slow <= 14:
				print("SLOW t=%.2f ms=%.0f script=%.1f physics=%.1f cpu=%.1f gpu=%.1f shaders=%s can_draw=%s vram=%d" % [(now - t0) / 1e6, ms,
					Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
					rs.viewport_get_measured_render_time_cpu(vp), rs.viewport_get_measured_render_time_gpu(vp), range(5).map(func(i): return cur[i] - old[i]),
					DisplayServer.window_can_draw(), rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
		old = cur
	hist.sort()
	print("TRACE frames=%d mean=%.2f median=%.2f p99=%.2f worst=%.0f slow=%d gpu=%.2f prims=%d" % [n, float(a.trace) * 1000.0 / n, hist[n / 2], hist[int(n * 0.99)], hist[-1], slow, gpu / n,
		rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()

## --ab=2 : seconds per step. Switches one part off at a time and prints what it costs.
func _ab() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in int(a.get("wait", "90")): await get_tree().process_frame
	var steps := {"all on": func(_on): pass}
	for k: String in main.nodes:
		if main.nodes[k] is Node3D or main.nodes[k] is CanvasItem or main.nodes[k] is CanvasLayer:
			steps[k] = func(on): main.nodes[k].visible = on
	if Game.jet.get("vfx"): steps["vfx"] = func(on): Game.jet.vfx.visible = on
	if Game.jet.get("visual"): steps["jet mesh"] = func(on): Game.jet.visual.visible = on
	var we := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	if we and we.compositor:
		for e: CompositorEffect in we.compositor.compositor_effects:
			steps["effect %s %s" % [e.get_script().resource_path.get_file(), e.get_class()]] = func(on): e.enabled = on
	steps["scaler"] = func(on): get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if on else Viewport.SCALING_3D_MODE_BILINEAR
	steps["all on again"] = func(_on): pass
	for k: String in steps:
		steps[k].call(false)
		for i in 15: await get_tree().process_frame
		var t0 := Time.get_ticks_usec(); var last := t0; var n := 0; var gpu := 0.0; var worst := 0.0; var cpu := 0.0
		while Time.get_ticks_usec() - t0 < float(a.ab) * 1e6:
			await get_tree().process_frame
			var now := Time.get_ticks_usec(); worst = maxf(worst, (now - last) / 1000.0); last = now; n += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		print("AB without %-34s gpu=%.2f cpu=%.2f frame=%.2f worst=%.0f vram=%d" % [k, gpu / n, cpu / n, (Time.get_ticks_usec() - t0) / 1000.0 / n, worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
		steps[k].call(true)
	get_tree().quit()
