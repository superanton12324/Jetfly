extends Node3D
## Many pictures in one run: tools/gd run res://terrain/src/tour.tscn -- --views=<file> --out=shots/terrain_
## Lines in the file: name  cam x,y,z  look x,y,z  [sun elevation, azimuth]   ("+50" = above the surface)
## --with=sky,water adds other modules. --dbg=1..4 shows light maps, 4 = motion vectors.
func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var a: Dictionary = Shot.args
	var vp := get_viewport()
	vp.scaling_3d_scale = 0.67
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	RenderingServer.global_shader_parameter_set("g_rt_quality", 1.0)
	var mods: PackedStringArray = a.with.split(",") if a.has("with") else PackedStringArray()
	for m in mods:
		if ResourceLoader.exists("res://%s/%s.tscn" % [m, m]): add_child(load("res://%s/%s.tscn" % [m, m]).instantiate())
	var sun: DirectionalLight3D = null
	if not mods.has("sky"):
		sun = DirectionalLight3D.new()
		sun.light_energy = 2.6
		sun.light_color = Color(1, 0.93, 0.82)
		add_child(sun)
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		var en := e.environment
		en.background_mode = Environment.BG_SKY
		en.sky = Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.16, 0.3, 0.55); sm.sky_horizon_color = Color(0.6, 0.68, 0.76); sm.ground_horizon_color = Color(0.6, 0.68, 0.76)
		en.sky.sky_material = sm
		en.tonemap_mode = Environment.TONE_MAPPER_AGX
		en.fog_enabled = true; en.fog_density = 0.000022; en.fog_light_color = Color(0.55, 0.65, 0.78); en.fog_sky_affect = 0.0
		add_child(e)
	var ter: Node = load("res://terrain/terrain.tscn").instantiate()
	add_child(ter)
	if a.has("dbg"):
		if int(a.dbg) == 4: vp.debug_draw = Viewport.DEBUG_DRAW_MOTION_VECTORS
		else: ter.set_param("debug_view", int(a.dbg))
	var cam := Camera3D.new()
	cam.near = 0.3; cam.far = 70000.0; cam.fov = 70.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	for i in 20: await _frame()
	for line in FileAccess.get_file_as_string(a.views).split("\n", false):
		var p := line.split(" ", false)
		if p.size() < 3 or p[0].begins_with("#"): continue
		if sun:
			var s: PackedStringArray = (p[3] if p.size() > 3 else "28,215").split(",")
			var el := deg_to_rad(float(s[0])); var az := deg_to_rad(float(s[1]))
			var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
			sun.look_at_from_position(dir, Vector3.ZERO)
			RenderingServer.global_shader_parameter_set("g_sun_dir", dir)
		cam.global_position = Shot.vec(p[1])
		cam.look_at(Shot.vec(p[2]))
		var stop := cam.global_position; var v := -cam.global_basis.z * float(a.get("fly", "0")) / 60.0
		for i in 40:
			await _frame()
			cam.global_position = stop - v * (39 - i)      # --fly=500 arrives at speed
		if a.has("ab"):
			await _ab(p[0], ter, a.ab)
			continue
		if a.has("cost"):
			await _cost(p[0], ter)
			continue
		if DisplayServer.window_can_draw(): await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(a.get("out", "shots/terrain_") + p[0] + ".png")
	get_tree().quit()

## --cost: GPU milliseconds with and without the ground, for every view and quality level.
func _cost(view: String, ter: Node) -> void:
	var vp := get_viewport()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var out := []
	for q in [-1, 0, 1, 2, 3]:
		for l in ter._inst:
			for r in l: RenderingServer.instance_set_layer_mask(r, 0 if q < 0 else 1)
		if q >= 0: Settings.set_value("quality", q, false)
		for i in 30: await _frame()
		var g := 0.0
		for i in 60:
			await _frame()
			g += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()) / 60.0
		out.append(g)
	print("COST %s  empty %.2f  ground q0 %.2f  q1 %.2f  q2 %.2f  q3 %.2f" % [view, out[0], out[1] - out[0], out[2] - out[0], out[3] - out[0], out[4] - out[0]])

## --ab=<file>: compares shader variants in one run. Lines: name|find|replace[|find|replace...] or name|@path
func _ab(view: String, ter: Node, file: String) -> void:
	var vp := get_viewport().get_viewport_rid()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var src: String = load("res://terrain/terrain.gdshader").code
	var mats := []
	var names := []
	for line in ("as is\n" + FileAccess.get_file_as_string(file) + "\nagain").split("\n", false):
		var f := line.replace("||", "\u0001").split("|")
		var c := src
		if f.size() > 1 and f[1].begins_with("@"): c = FileAccess.get_file_as_string(f[1].substr(1))     # name|@path = a whole other shader
		for i in range(2 if f.size() > 1 and f[1].begins_with("@") else 1, f.size() - 1, 2):
			f[i] = f[i].replace("\u0001", "||")
			if not c.contains(f[i]): print("not found: ", f[i])
			c = c.replace(f[i], f[i + 1].replace(" #", "\n#").replace("\u0001", "||"))
		var set_: Array[ShaderMaterial] = ter.make_mats(c)
		for m in set_:
			for u in ter._mat.shader.get_shader_uniform_list(): m.set_shader_parameter(u.name, ter._mat.get_shader_parameter(u.name))
		mats.append(set_)
		names.append(f[0])
	var sum := PackedFloat32Array(); sum.resize(mats.size())
	for round_ in 4:      # the first round only warms up: new shaders start in a slow version
		for k in mats.size():
			ter._mats = mats[k]      # each variant in all its regional copies
			for l in ter._inst.size():
				ter._kind[l].fill(-1)
				if ter._snap[l] != Vector2.INF: ter._choose(l)
			for i in 25: await _frame()
			for i in 30:
				await _frame()
				if round_ > 0: sum[k] += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 90.0
	var out := view
	for k in mats.size(): out += "  %s %.2f" % [names[k], sum[k]]
	print("AB ", out)

## One frame, also while the window is covered and the system stops drawing it.
func _frame() -> void:
	await get_tree().process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
