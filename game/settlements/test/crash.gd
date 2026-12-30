extends Node
## The real game with the real jet: flies into a house, a mast, a wooden pole, a bridge and moving vehicles, and photographs traffic with a red marker where traffic.gd believes it is.
##   tools/gd run res://settlements/test/crash.tscn [-- --only_pics]
var main: Node
var T: Node
func _ready() -> void:
	main = load("res://main/main.tscn").instantiate(); add_child(main)      # at once, so the clocks start together
	_go.call_deferred()

func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout

func fly(label: String, target: Vector3, dir: Vector3, back: float, speed := 130.0) -> void:
	var jet: Node3D = Game.jet
	var lift := Vector3.DOWN * (2.1 if label in ["bridge", "vehicle"] else 0.0)      # the assist lifts the nose this much on the way
	jet.reset(Transform3D(Basis.looking_at((dir * back + lift).normalized()), target - dir * back), speed)
	T.sync(); var near := INF; var t := 0.0
	while t < back / speed + 1.5 and not jet.model.crashed:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second; near = minf(near, jet.model.pos.distance_to(target))
	print("CRASH %-9s crashed %s reason '%s' %.0f m from the target, closest %.1f" % [label, jet.model.crashed, jet.model.crash_reason, jet.model.pos.distance_to(target), near])
	await wait(0.3); Engine.time_scale = 1.0

func _go() -> void:
	await wait(3.0)
	Game.start_free_roam(); await wait(1.0)
	for n in main.nodes.settlements.get_children(): if n.get("routes") is Dictionary: T = n
	var o: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://settlements/baked.bin"))
	# a tall house and a pole with free air in front: try directions until a ray sees nothing else
	var want := {"house": [], "mast": [], "pole": [], "bridge": []}
	for c in o.solid:
		for s: Array in o.solid[c]:
			if absf(s[3] - 2.6) < 0.01 and s[4] > 33.0: want.mast.append(s)
			elif absf(s[3] - 0.5) < 0.01 and absf(s[4] - 9.4) < 0.01: want.pole.append(s)
			elif s[4] > 20.0 and s[3] > 9.0 and s[5] > 9.0: want.house.append(s)
			elif s[4] < 1.3 and s[3] > 8.0 and s[5] > 9.0: want.bridge.append(s)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for k: String in want:
		var done := 0
		for s: Array in want[k]:
			if done >= 3: break
			var p := Vector3(s[0], s[1], s[2])
			if k == "house": p.y += s[4] * 0.3
			if k == "mast": p.y -= 2.0
			if k == "pole": p.y += 1.5
			if k == "bridge" and s[1] - World.height_at(s[0], s[2]) < 3.5: continue
			for a in 12:
				var d := Vector3(sin(a * TAU / 12), -0.03, cos(a * TAU / 12)).normalized()
				if k == "bridge" and absf(d.x * sin(s[6]) + d.z * cos(s[6])) > 0.4: continue
				var from := p - d * 150.0
				if from.y < World.height_at(from.x, from.z) + 4.0: continue
				var clear := true
				for i in range(1, 15):
					var q := from.lerp(p, i / 15.0)
					clear = clear and q.y > World.height_at(q.x, q.z) + 3.0 and not preload("res://vegetation/tree_query.gd").hit(q, 7.0)
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, p + d * 3.0))
				if not clear or h.is_empty() or h.position.distance_to(p) > 20.0: continue
				await fly(k, h.position, d, 45.0); done += 1; break
		if done == 0: print("CRASH ", k, " no free approach among ", want[k].size())
	# vehicles: aim at where one will be in a second
	var tries := 0
	for first: int in T.routes:
		if tries >= 10: break
		for v: Array in T.routes[first][1]:
			var now: float = T.at(first, v, T.clock + 0.33); var count: int = T.routes[first][0]
			if minf(fposmod(now, count / 2.0), count / 2.0 - fposmod(now, count / 2.0)) < 12.0: continue
			var at: Transform3D = T.place(first, now); var d := (-at.basis.x + Vector3.DOWN * 0.10).normalized(); var from := at.origin + Vector3.UP * 1.0 - d * 45.0
			var ok := true
			for i in 13:
				var q := from.lerp(at.origin + Vector3.UP, i / 13.0); ok = ok and q.y > World.height_at(q.x, q.z) + 1.4 and not preload("res://vegetation/tree_query.gd").hit(q, 6.0)
			if not ok or not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at.origin + Vector3.UP * 2.0 - d * 4.0)).is_empty(): continue
			tries += 1
			await fly("vehicle", at.origin + Vector3.UP, d, 45.0); break
	# script time with the jet low over the middle of Kingsford, and how far vehicles stray from their lane
	Game.jet.reset(Transform3D(Basis(), Vector3(-2128, World.height_at(-2128, 5872) + 30.0, 5872)), 100.0); Game.jet.hold = true
	await wait(0.5)
	var t0 := Time.get_ticks_usec(); for i in 500: T._physics_process(0.008)
	print("CRASH traffic script ms per tick %.3f, bodies in use %d" % [(Time.get_ticks_usec() - t0) / 500000.0, T.used])
	var pl = load("res://settlements/placer.gd").new(load("res://settlements/kit.gd").new(), World.land); var off := 0; var all := 0; var worst := -99.0
	for first: int in T.routes:
		var count: int = T.routes[first][0]
		for i in count:
			if T.path[(first + i) * 4 + 3] < 0.5: continue
			var x: Transform3D = T.place(first, i + 0.5); all += 1
			for side in [-0.9, 0.9]:
				var w: Vector3 = x * Vector3(side, 0, 0); var g: float = pl.road_gap(Vector2(w.x, w.z)); worst = maxf(worst, g)
				if g > 0.8: off += 1; break
	print("CRASH lane: %d of %d places have a wheel more than 0.8 m off the road, worst %.1f m" % [off, all, worst])
	# pictures
	for i in 3:
		if i == 1: OS.delay_msec(1500)      # a hitch
		await wait(0.6); T.sync(); await wait(0.3); print("CRASH clock error %.4f s, window_can_draw %s" % [T.last_error, DisplayServer.window_can_draw()])
	Game.jet.reset(Transform3D(Basis(), Vector3(-2600, 700, 3000)), 200.0); Game.jet.hold = true
	for n in ["hud", "menu"]: if main.nodes.has(n): main.nodes[n].visible = false
	var cam := Camera3D.new(); add_child(cam); cam.far = 30000.0; cam.fov = 50.0
	var red := StandardMaterial3D.new(); red.albedo_color = Color.RED; red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := MeshInstance3D.new(); mark.mesh = BoxMesh.new(); mark.mesh.size = Vector3(0.6, 0.6, 0.6); mark.material_override = red; add_child(mark)
	await wait(1.0)
	var worst_read := 0; var err := 0.0
	RenderingServer.frame_post_draw.disconnect(T._drawn)      # called by hand here, to time it
	for i in 20:
		T.sync(); await RenderingServer.frame_post_draw
		var t1 := Time.get_ticks_usec(); T._drawn(); worst_read = maxi(worst_read, Time.get_ticks_usec() - t1); await wait(0.1); err = maxf(err, absf(T.last_error))
	RenderingServer.frame_post_draw.connect(T._drawn)
	print("CRASH largest clock error in 20 readings %.4f s" % err)
	print("CRASH asking for the clock costs at most %.3f ms" % (worst_read / 1000.0))
	var pics := []
	for shot: Array in [["bridge", Vector3(-2683, 26, 3147)], ["end", Vector3.ZERO]]:
		var bf := -1; var bv := []; var bt := INF; var goal := 0.0
		for first: int in T.routes:
			var count: int = T.routes[first][0]
			for i in (count if shot[0] == "bridge" else 1):
				var idx: float = i if shot[0] == "bridge" else count / 2.0 - 1.5
				if shot[0] == "bridge" and T._pt(first, count, i).distance_to(shot[1]) > 12.0: continue
				for v: Array in T.routes[first][1]:
					var dt: float = fposmod(idx - T.at(first, v, T.clock), count) / v[1]
					if dt > 3.0 and dt < bt: bt = dt; bf = first; bv = v; goal = idx
		if bf < 0: print("no vehicle for ", shot[0]); continue
		await wait(bt - 1.6 if shot[0] == "bridge" else bt - 3.0)
		for k in 4:
			for f in 12:
				await get_tree().process_frame
				var x: Transform3D = T.place(bf, T.at(bf, bv, T.clock)); mark.position = x.origin + Vector3.UP * 2.6
				cam.look_at_from_position(x.origin + x.basis.z * 16.0 + Vector3.UP * 9.0 + x.basis.x * 5.0, x.origin); cam.current = true
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.resize(640, 360 * im.get_height() * 16 / im.get_width() / 9); im.convert(Image.FORMAT_RGB8); pics.append(im)
			await wait(0.9)
	var w: int = pics[0].get_width(); var hh: int = pics[0].get_height(); var sheet := Image.create(w * 4, hh * ceili(pics.size() / 4.0), false, Image.FORMAT_RGB8)
	for i in pics.size(): sheet.blit_rect(pics[i], Rect2i(0, 0, w, hh), Vector2i(i % 4 * w, i / 4 * hh))
	sheet.save_jpg("res://shots/settlements_traffic.jpg", 0.85)
	print("CRASH done"); get_tree().quit()
