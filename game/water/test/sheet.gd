extends Node3D
## Many views of the whole game in one sheet, for water, base and plants.
## tools/gd run res://water/test/sheet.tscn -- --views=<file> [--pick=a,b] [--sheet=shots/x.jpg] [--cols=3] [--w=640] [--only=...] [--cost=Node,Node]
## A view: name cam look hour weather [key=value ...]   keys: fov, q (quality), fly (m/s, forward)
var a: Dictionary

func _ready() -> void:
	a = Shot.args
	Shot.active = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if not a.has("only"): a.only = "sky,terrain,water,vegetation,airbase,landmarks,settlements,ambient,fx"
	get_tree().create_timer(140.0, true, false, true).timeout.connect(func(): print("SHEET timeout"); get_tree().quit(3))
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _run() -> void:
	var cam := Camera3D.new()
	cam.near = 0.3; cam.far = 60000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var pick: PackedStringArray = a.pick.split(",") if a.has("pick") else PackedStringArray()
	var tiles: Array[Image] = []
	var w := int(a.get("w", "640"))
	for line in FileAccess.get_file_as_string(a.views).split("\n", false):
		var f := line.split(" ", false)
		if f.size() < 5 or line.begins_with("#") or (not pick.is_empty() and not pick.has(f[0])): continue
		var o := {}
		for i in range(5, f.size()): o[f[i].get_slice("=", 0)] = f[i].get_slice("=", 1)
		Settings.set_value("quality", int(o.get("q", "2")), false)
		Settings.set_value("time_of_day", float(f[3]), false)
		Settings.set_value("weather", int(f[4]), false)
		cam.fov = float(o.get("fov", "65"))
		var fly := float(o.get("fly", "0"))
		cam.global_position = Shot.vec(f[1]); cam.look_at(Shot.vec(f[2]))
		cam.global_position += cam.global_basis.z * fly * 0.75
		var sky := get_tree().get_first_node_in_group("sky")
		if sky and sky.has_method("snap"): sky.snap()
		cam.make_current()
		await _frames(int(a.get("wait", "45")), cam, fly)
		if DisplayServer.window_can_draw(): await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, w * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
		tiles.append(img)
		if a.has("cost"): await _cost(f[0], rid, cam)
	if a.has("sheet") and not tiles.is_empty():
		var cols := mini(int(a.get("cols", "3")), tiles.size()); var s := tiles[0].get_size()
		var out := Image.create(s.x * cols, s.y * ceili(tiles.size() / float(cols)), false, Image.FORMAT_RGB8)
		for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
		out.save_jpg(a.sheet, 0.9)
	print("SHEET done ", tiles.size())
	get_tree().quit()

func _frames(n: int, cam: Camera3D, fly := 0.0) -> void:
	for i in n:
		await get_tree().process_frame
		if fly > 0.0: cam.global_position -= cam.global_basis.z * fly / 60.0
		if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)

## GPU ms with everything, and what goes away with each named module switched off.
func _cost(tag: String, rid: RID, cam: Camera3D) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var all := await _gpu(rid, cam)
	var s := "COST %s all=%.2f" % [tag, all]
	for n: String in a.cost.split(","):
		var m := get_tree().root.find_child(n, true, false)
		if m == null:
			s += " %s=?" % n
			continue
		_toggle(m, false)
		var off := await _gpu(rid, cam)
		_toggle(m, true)
		s += " %s=%.2f" % [n, all - off]
	print(s)

func _toggle(m: Node, on: bool) -> void:
	if m.has_method("show_water"): m.show_water(on)
	elif "off" in m: m.off = not on
	else: m.visible = on

func _gpu(rid: RID, cam: Camera3D) -> float:
	await _frames(12, cam)
	var v := []
	for i in 40:
		await _frames(1, cam)
		v.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	v.sort()
	return v[18]
