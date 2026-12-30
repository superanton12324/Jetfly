extends Node
## Before/after pictures and timings of the post effects in the whole game, in one run:
##   tools/gd perf res://fx/tour.tscn -- --views="cam>look@hour,weather[,fly m/s]/jet:air@17,0/..." --cfg="all;-blur;-blur-bloom;ssr+;raytracing=0" --sheet=shots/fx_x.png
## A view is a camera (x,+height,z) or jet:<spawn>[:<camera mode>[:x|height|z|heading|speed]], which flies the real jet. A cfg is a list of words:
##   -name leaves a part out (all, blur, bloom, rays, lens, light, full, mirror, heat), name+ turns on Godot's own effect (ssr, ssao, ssil), key=value is a setting.
## --crop=x,y,w,h (0..1)  --wait=frames  --cols  --scale=0.5  --time=0 (no timings)  --state=mach:1.2,g_load:9 (written into the jet each frame)
var cam := Camera3D.new()
var a: Dictionary = Shot.args
var fly := 0.0
var forced := {}
var own := false                  # our camera, not the jet's
var low := []                     # start of a low pass, repeated for each cfg

func _ready() -> void:
	Shot.active = true
	process_priority = 990
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_tree().create_timer(140.0).timeout.connect(func(): print("TOUR timeout"); get_tree().quit())
	add_child(load("res://main/main.tscn").instantiate())
	add_child(cam)
	cam.near = 0.3; cam.far = 60000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for kv in str(a.get("state", "")).split(",", false): forced[kv.get_slice(":", 0)] = str_to_var(kv.get_slice(":", 1))
	_run.call_deferred()

func _process(dt: float) -> void:
	if own and not cam.current: cam.make_current()
	if own: cam.global_position -= cam.global_basis.z * fly * dt
	if not forced.is_empty() and is_instance_valid(Game.jet):
		for k: String in forced: Game.jet.state.set(k, forced[k])

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		_draw_hidden()

## macOS draws nothing for a window that is covered by others, so ask for the frame.
func _draw_hidden() -> bool:
	if DisplayServer.window_can_draw(): return false
	RenderingServer.force_draw(false)
	return true

func _apply(cfg: String, env: Environment, fx: Node) -> void:
	if fx: fx.post.skip.clear()
	if fx: fx.post.show_ = 0.0
	for k in ["ssao", "ssil"]: env.set(k + "_enabled", false)
	Settings.set_value("raytracing", 2, false); Settings.set_value("quality", 2, false); Settings.set_value("motion_blur", 0.6, false)
	if fx: fx._on_setting("", null)
	for w in cfg.split(" ", false):
		if w.begins_with("-") and fx: fx.post.skip[w.substr(1)] = true
		elif w.begins_with("show"): fx.post.show_ = float(w.substr(4))
		elif w.ends_with("+"): env.set(w.trim_suffix("+") + "_enabled", true)
		elif w.contains("="): Settings.set_value(w.get_slice("=", 0), str_to_var(w.get_slice("=", 1)), false)
	if fx: fx._glass.visible = not (fx.post.skip.has("lens") or fx.post.skip.has("all"))

func _run() -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(3)
	var env: Environment = (get_tree().get_first_node_in_group("world_env") as WorldEnvironment).environment
	var sky := get_tree().get_first_node_in_group("sky")
	var fx := get_tree().root.find_child("PostFX", true, false)
	var imgs: Array[Image] = []
	var cfgs: PackedStringArray = str(a.get("cfg", "all")).split(";")
	for v: String in str(a.views).split("/"):
		var at := v.get_slice("@", 1).split(","); var pos := v.get_slice("@", 0)
		Settings.set_value("time_of_day", float(at[0]), false); Settings.set_value("weather", int(at[1]), false)
		if sky: sky.snap()
		fly = 0.0; low = []; own = not pos.begins_with("jet:")
		if pos.begins_with("jet:"):
			cam.clear_current(false)
			Game.start_free_roam(StringName(pos.get_slice(":", 1)))
			await _wait(5)
			Game.jet.camera_rig.camera.make_current()
			Game.jet.camera_rig.set_mode(StringName(pos.get_slice(":", 2)) if pos.get_slice_count(":") > 2 else &"chase")
			if pos.get_slice_count(":") > 3:
				# x|height above ground|z|heading|speed
				var q := pos.get_slice(":", 3).split("|")
				var p := Vector3(float(q[0]), World.surface_at(float(q[0]), float(q[2])) + float(q[1]), float(q[2]))
				low = [Transform3D(Basis(Vector3.UP, -deg_to_rad(float(q[3]))), p), float(q[4])]
				Game.jet.reset(low[0], low[1])
		else:
			cam.global_position = Shot.vec(pos.get_slice(">", 0)); cam.look_at(Shot.vec(pos.get_slice(">", 1)))
			cam.make_current()
			fly = float(at[2]) if at.size() > 2 else 0.0
		for c in cfgs:
			_apply(c, env, fx)
			if not low.is_empty(): Game.jet.reset(low[0], low[1])
			await _wait(int(a.get("wait", "50")))
			if a.get("time", "1") != "0":
				var s := []
				for i in 40:
					await _wait(1)
					s.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				s.sort()
				print("COST %-28s %-22s %.2f ms" % [v.left(28), c, s[20]])
			if not _draw_hidden(): await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			if a.has("crop"):
				var r: PackedStringArray = str(a.crop).split(",")
				im = im.get_region(Rect2i(int(float(r[0]) * im.get_width()), int(float(r[1]) * im.get_height()), int(float(r[2]) * im.get_width()), int(float(r[3]) * im.get_height())))
			var sc := float(a.get("scale", "0.5"))
			im.resize(int(im.get_width() * sc), int(im.get_height() * sc), Image.INTERPOLATE_LANCZOS)
			imgs.append(im)
	if a.has("sheet"):
		var cols := int(a.get("cols", str(cfgs.size()))); var s := imgs[0].get_size()
		var out := Image.create(s.x * cols, s.y * ceili(imgs.size() / float(cols)), false, imgs[0].get_format())
		for i in imgs.size(): out.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
		out.save_png(a.sheet)
	print("TOUR done")
	get_tree().quit()
