extends Node3D
## Contact sheets of the models: tools/gd run res://settlements/test/models.tscn -- --ids=villa,row_a|all --sheet=shots/settlements_m.jpg [--cols=6] [--w=300] [--night]
const Kit := preload("res://settlements/kit.gd")
func _ready() -> void:
	Shot.active = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_tree().create_timer(100.0).timeout.connect(func(): get_tree().quit(3))
	var a: Dictionary = Shot.args
	var K := Kit.new()
	K.mats.building.set_shader_parameter("reach", 1e6)
	RenderingServer.global_shader_parameter_set("g_sun_dir", Vector3(0.5, 0.6, 0.6).normalized())
	RenderingServer.global_shader_parameter_set("g_night", 1.0 if a.has("night") else 0.0)
	var l := DirectionalLight3D.new(); l.shadow_enabled = true; l.light_energy = 0.05 if a.has("night") else 2.6; add_child(l)
	l.look_at_from_position(Vector3(0.5, 0.6, 0.6), Vector3.ZERO); l.directional_shadow_max_distance = 300.0
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.45, 0.55, 0.68) * (0.05 if a.has("night") else 1.0); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.6, 0.7, 0.85); e.environment.ambient_light_energy = 0.03 if a.has("night") else 0.7; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; add_child(e)
	var y := 3000.0
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.23, 0.27, 0.15); ground.material_override = gm; ground.position.y = y; add_child(ground)
	var cam := Camera3D.new(); cam.fov = 30; cam.far = 3000; add_child(cam); cam.make_current()
	var ids: Array = Array(a.get("ids", "").split(","))
	if a.get("ids", "all") == "all":
		ids = []
		for f in DirAccess.get_files_at("res://settlements/models/meta"): ids.append(f.get_basename())
	var from := int(a.get("from", "0")); ids = ids.slice(from, from + int(a.get("n", "48")))
	var w := int(a.get("w", "300")); var cols := int(a.get("cols", "6")); var h := w * 3 / 4
	var out := Image.create(w * cols, h * ceili(ids.size() / float(cols)), false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new(); r.seed = 7
	for i in ids.size():
		var ms: Array = K.meshes(ids[i]); var nodes := []
		var box: AABB = ms[0].get_aabb()
		var sets: Array = [r.randi() % 12, r.randi() % 8, r.randi() % 16, r.randf()]
		for m in ms:
			if m == null: continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis(), Vector3(0, y, 0))); mm.set_instance_custom_data(0, Color(sets[0], sets[1], sets[2], sets[3]))
			var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = K.mats.building; add_child(g); nodes.append(g)
		var top := box.end.y; var size := Vector3(box.size.x, maxf(top, 0.5), box.size.z)
		var c := Vector3(box.get_center().x, y + top * 0.45, box.get_center().z)
		var back := -1.0 if a.has("back") else 1.0
		cam.position = c + Vector3(1.0 * back, 0.55, 0.62).normalized() * size.length() * 1.75; cam.look_at(c)
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8); img.resize(w, w * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
		var iw := img.get_width(); var ih := mini(h, img.get_height())
		out.blit_rect(img, Rect2i(0, (img.get_height() - ih) / 2, iw, ih), Vector2i(i % cols * w, i / cols * h))
		for g in nodes: g.queue_free()
	out.save_jpg(a.sheet, 0.88)
	print("MODELS ", ids)
	get_tree().quit()
