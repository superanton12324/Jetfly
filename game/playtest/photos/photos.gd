extends Node
## Takes the show pictures in one run, at full quality. Pictures go to the folder given with --out.
##   RES=2560x1440 LIMIT=560 tools/gd run res://playtest/photos/photos.tscn -- --shot=x --wait=1000000 --quit=540 --mode=menu --out=<folder> [--pics=name,name] (beginnings of names; not --only, that filters the modules of main.gd)
## list.json: name, plane, at [x, height, z], heading, bank, pitch, hour, weather, speed, burner, and one of
##   view "cockpit" | "chase" | "wing", or cam [x, y, z] in the aircraft's own directions (light fighter sizes), or far [x, y, z] metres in the world. look: how far ahead of the aircraft the far camera points.
var main: Node
var cam := Camera3D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.set_value("quality", 3, false); Settings.set_value("raytracing", 2, false); Settings.set_value("render_scale", 1.0, false)
	main = load("res://main/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	cam.near = 0.2; cam.far = 60000.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	while Game.jet == null or main.nodes.size() < 16: await wait(0.25)
	await wait(3.0)
	var only := String(Shot.args.get("pics", "")).split(",", false)
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://playtest/photos/list.json")):
		if only.is_empty() or Array(only).any(func(o: String): return String(s.name).begins_with(o)): await take(s)
	get_tree().quit()

func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout

func take(s: Dictionary) -> void:
	Settings.set_value("time_of_day", s.get("hour", 17.0), false)
	Settings.set_value("weather", int(s.get("weather", 0)), false)
	Settings.set_value("aircraft", s.get("plane", "light"), false)
	Game.start_free_roam(&"air")
	await wait(0.4)
	while Game.jet == null: await wait(0.1)
	var jet: Node3D = Game.jet
	var view: String = s.get("view", "")
	if jet.camera_rig.mode != StringName(view if view else "chase"): jet.camera_rig.set_mode(StringName(view if view else "chase"))
	main.nodes.hud.visible = view == "cockpit"
	get_viewport().scaling_3d_scale = 1.0
	var b := Basis(Vector3.UP, -deg_to_rad(s.heading)) * Basis(Vector3.RIGHT, deg_to_rad(s.get("pitch", 0.0))) * Basis(Vector3.BACK, -deg_to_rad(s.get("bank", 0.0)))
	var place := Vector3(s.at[0], s.at[1], s.at[2])
	var v: float = s.get("speed", 190.0)
	var inside := view != ""
	var fly: float = 2.2 if inside else (1.3 if s.get("burner", false) else 0.45)      # inside, the pilot's head needs time to settle
	# Hold the aircraft at the place until land, trees and shadows are there
	for i in int(s.get("hold", 20 if inside else 12)):
		jet.reset(Transform3D(b, place), v)
		if s.has("far") or s.has("cam"): _aim(s, jet)
		await wait(0.3)
	jet.reset(Transform3D(b, place + b.z * v * fly), v)
	for a: String in ["throttle_up", "afterburner"]: if s.get("burner", false): Input.action_press(a)
	if s.has("key"): Input.action_press(s.key)
	await wait(fly)
	if not inside: _let_go()
	var crashed: bool = jet.model.crashed
	if not inside:      # the flight cameras must move with the jet, so inside pictures are taken in flight
		get_tree().paused = true
		await get_tree().process_frame
		await get_tree().process_frame
		_aim(s, jet)
		for i in 24: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [Shot.args.out, s.name])
	print("PHOTO %s crashed=%s height %.0f over ground %.0f" % [s.name, crashed, jet.global_position.y, jet.model.agl])
	get_tree().paused = false
	_let_go()
	cam.current = false

func _aim(s: Dictionary, jet: Node3D) -> void:
	var x := jet.get_global_transform_interpolated()
	cam.fov = s.get("fov", 40.0)
	if s.has("cam"):
		var c: Vector3 = Vector3(s.cam[0], s.cam[1], s.cam[2]) * (jet.craft.chase.x / 17.5)
		cam.global_transform = Transform3D(Basis.looking_at(x.basis * (Vector3(0, 0, 0.5) - c), Vector3.UP), x * c)
	else:
		var at := x.origin + Vector3(s.far[0], s.far[1], s.far[2])
		var ground := World.surface_at(at.x, at.z)
		at.y = maxf(at.y, ground + 6.0)
		var to: Vector3 = x.origin + Vector3(s.get("look", [0, 0, 0])[0], s.get("look", [0, 0, 0])[1], s.get("look", [0, 0, 0])[2])
		cam.global_transform = Transform3D(Basis.looking_at(to - at, Vector3.UP), at)
	cam.make_current()

func _let_go() -> void:
	for a: String in ["throttle_up", "afterburner", "turn_left", "turn_right"]: Input.action_release(a)
