extends Node
## Pictures and jitter numbers from the real scene. Run:
## tools/gd run res://flight/test_view.tscn -- --only=jet,terrain --shot=shots/flight_x.png --wait=99999 --view=<plan>
## Plans are listed in _plan(). Each picture is saved as shots/flight_<plan>_<n>.png.
var jet: Node3D
var n := 0
var plan := ""

func _ready() -> void:
	plan = Shot.args.get("view", "cams")
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _run() -> void:
	for i in 5:
		await get_tree().process_frame
	jet = Game.jet
	await _plan()
	get_tree().quit()

func wait(sec: float) -> void:
	# Game time, so a busy computer does not change what the pictures show
	var end := Engine.get_physics_frames() + int(sec * 120.0)
	while Engine.get_physics_frames() < end:
		await get_tree().process_frame

func pic(label := "") -> void:
	await RenderingServer.frame_post_draw
	n += 1
	var path := "shots/flight_%s_%d.png" % [plan, n]
	get_viewport().get_texture().get_image().save_png(path)
	var m = jet.model
	print("PIC %s %s %s v %.0f agl %.0f g %.1f a %.1f bank %.0f thr %.2f ab %.1f warn '%s' cam %s" % [path, label, m.crash_reason, m.speed, m.agl, m.g_load, rad_to_deg(m.alpha), rad_to_deg(m.bank), m.throttle, m.ab, m.warning, jet.camera_rig.mode])

func _plan() -> void:
	match plan:
		"cams":
			await wait(1.5)
			for c in [&"chase", &"close", &"cockpit", &"wing", &"tower"]:
				jet.camera_rig.set_mode(c)
				await wait(1.0)
				await pic(c)
		"turn":
			await wait(1.0)
			Input.action_press("roll_right"); await wait(0.45); Input.action_release("roll_right")
			await pic("rolled")
			Input.action_press("pitch_up"); await wait(1.2)
			await pic("pulling")
			await wait(2.0); await pic("still pulling")
			Input.action_release("pitch_up"); await wait(1.5); await pic("released")
		"mouse":
			await wait(1.0)
			jet.pilot.aim_active = true
			jet.pilot.aim_dir = Vector3(1, 0.1, 0).normalized()
			for i in 4:
				await wait(1.3); await pic("aim")
		"takeoff":
			await wait(1.0); await pic("parked")
			jet.model.throttle = 1.0; jet.model.afterburner_on = true
			await wait(10.0); await pic("rolling")
			Input.action_press("pitch_up")
			while jet.model.on_ground and not jet.model.crashed: await wait(0.1)
			await pic("lift-off"); await wait(1.0); Input.action_release("pitch_up"); await wait(2.0); await pic("climbing")
		"input":
			await wait(1.0)
			jet.pilot._mouse = Vector2(400, -100); await wait(0.1)
			print("aim ", jet.aim_active, " ", jet.aim_dir)
			await wait(6.0); print("path ", jet.model.vel.normalized())
			Input.action_press("roll_left"); await wait(0.5); print("key takes over: aim ", jet.aim_active, " bank ", rad_to_deg(jet.model.bank)); Input.action_release("roll_left")
			Input.action_press("throttle_up"); await wait(3.0); print("throttle ", jet.model.throttle, " ab on ", jet.model.afterburner_on)
			Input.action_release("throttle_up"); Input.action_press("throttle_down"); await wait(0.5); Input.action_release("throttle_down")
			print("throttle ", jet.model.throttle, " ab on ", jet.model.afterburner_on)
			var t0 := Time.get_ticks_usec()
			for i in 2000: jet._physics_process(1.0 / 120.0)
			var t1 := Time.get_ticks_usec()
			for i in 2000: jet.camera_rig._process(0.008); jet.pilot.update_view(0.008, Vector3.FORWARD)
			print("COST physics tick %.1f us, camera and input frame %.1f us" % [(t1 - t0) / 2000.0, (Time.get_ticks_usec() - t1) / 2000.0])
		"crash":
			jet.reset(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 240, 3000)), 200.0)
			Settings.set_value("assist", false, false)
			for i in 40:
				await wait(0.1)
				if jet.model.crashed: break
			await wait(0.4); await pic("crash"); await wait(3.5); await pic("later")
			print("time scale ", Engine.time_scale)
			Game.restart(); await wait(0.5); await pic("restarted")
		"wall":
			# Three blocks: one ahead of the nose, one only a wing can touch, and a runway slab that must be harmless
			for c: Array in [[Vector3(0, 60, 500), Vector3(30, 60, 10), 41.0, 120.0], [Vector3(6.5, 60, 500), Vector3(5, 60, 10), 60.0, 200.0], [Vector3(0, 39.55, 500), Vector3(60, 1, 900), 41.0, 30.0]]:
				var body := StaticBody3D.new(); var shape := CollisionShape3D.new(); var box := BoxShape3D.new()
				box.size = c[1]; shape.shape = box; body.add_child(shape); add_child(body)
				body.global_position = c[0]
				jet.reset(Transform3D(Basis.IDENTITY, Vector3(0, c[2] + 5.0, 800)), c[3])
				await wait(6.0)
				print("WALL hit '%s' at %s" % [jet.model.crash_reason, jet.model.pos])
				body.queue_free(); await wait(0.1)
			jet.reset(Transform3D(Basis.IDENTITY, Vector3(0, 900, 800)), 200.0); jet.hold = true
			await wait(1.0); print("hold ", jet.model.pos); jet.hold = false; await wait(1.0); print("free ", jet.model.pos)
			Game.to_menu(); await wait(0.1); print("menu: visible ", jet.visible, " camera ", get_viewport().get_camera_3d(), " mode ", jet.camera_rig.mode); await pic("menu")
			Game.start_free_roam(&"air"); await wait(0.5); await pic("back")
		"jitter":
			await _jitter()

## How steadily the jet sits in the picture at high speed: frame-to-frame second differences in pixels.
func _jitter() -> void:
	for c in [&"chase", &"cockpit", &"wing"]:
		jet.reset(Transform3D(Basis(Vector3.UP, -1.2), Vector3(-12000, 3000, 9000)), 520.0)
		jet.model.throttle = 1.0; jet.model.afterburner_on = true
		jet.camera_rig.set_mode(c)
		Settings.set_value("camera_shake", 0.0, false)
		await wait(2.0)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var pts: Array[Vector2] = []; var far: Array[Vector2] = []
		var local := Vector3(0, 0.5, -5.5) if c == &"cockpit" else Vector3(0, 0, -7)
		for i in 150:
			await RenderingServer.frame_pre_draw
			var x: Transform3D = jet.get_global_transform_interpolated()
			pts.append(cam.unproject_position(x * local))
			far.append(cam.unproject_position(cam.global_position + Vector3(0.93, 0, -0.36) * 20000.0))
		var worst := 0.0; var sum := 0.0; var fw := 0.0
		for i in range(2, pts.size()):
			var d := (pts[i] - 2.0 * pts[i - 1] + pts[i - 2]).length()
			worst = maxf(worst, d); sum += d
			fw = maxf(fw, (far[i] - 2.0 * far[i - 1] + far[i - 2]).length())
		print("JITTER %s at %.0f m/s: jet mean %.3f px, worst %.3f px; horizon worst %.3f px" % [c, jet.model.speed, sum / (pts.size() - 2), worst, fw])
