extends Node
## Start-up, script time, collision, quality, restart, menu and pause: tools/gd run res://settlements/test/check.tscn
func _ready() -> void: _go.call_deferred()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _go() -> void:
	var main: Node = load("res://main/main.tscn").instantiate()
	add_child(main)
	await _wait(20)
	var S: Node = main.nodes.settlements
	print("CHECK children ", S.get_child_count())
	# start-up measured on a second copy, so that files and shaders are already in memory for neither
	var mem := OS.get_static_memory_usage(); var t := Time.get_ticks_usec()
	var two: Node = load("res://settlements/settlements.tscn").instantiate(); main.add_child(two)
	print("CHECK build ms ", (Time.get_ticks_usec() - t) / 1000.0, " main memory MB ", (OS.get_static_memory_usage() - mem) / 1048576.0)
	two.queue_free(); await _wait(5)
	t = Time.get_ticks_usec()
	for i in 1000: S._process(0.016)
	print("CHECK script us per frame ", (Time.get_ticks_usec() - t) / 1000.0)
	# rays down through houses, and sideways through one
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var hit := 0; var all := 0; var miss := {}
	for l in World.land.lots:
		if l.use in ["harbour", "industry", "school"]: continue
		all += 1
		var found := false
		for u in [0.0, 3.0, -3.0, 6.0, -6.0]:
			var p := Vector3(l.pos[0] - sin(l.yaw) * u, 0, l.pos[2] - cos(l.yaw) * u); var g := World.height_at(p.x, p.z)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, g + 80.0, p.z), Vector3(p.x, g + 1.0, p.z))
			var r := space.intersect_ray(q)
			if r and r.collider.is_in_group("solid"): found = true; break
		if found: hit += 1
		else:
			# rays can pass between silos or beside a narrow house: ask the whole lot
			var g := World.height_at(l.pos[0], l.pos[2]); var sh := PhysicsShapeQueryParameters3D.new(); var bx := BoxShape3D.new()
			bx.size = Vector3(l.w - 1.0, 2.0, l.d - 1.0); sh.shape = bx; sh.transform = Transform3D(Basis(Vector3.UP, l.yaw), Vector3(l.pos[0], g + 3.0, l.pos[2]))
			var near := space.intersect_shape(sh, 4).filter(func(e): return e.collider.is_in_group("solid"))
			if near.is_empty(): miss[l.use + " " + l.region] = miss.get(l.use + " " + l.region, 0) + 1; print("CHECK miss ", l)
			else: hit += 1
	print("CHECK lots with a solid building ", hit, " of ", all, " ", miss)
	var was: int = Settings.get_value("quality")
	for q in 4:
		Settings.set_value("quality", q, false); await _wait(3)
		print("CHECK quality ", q, " range ", S._ranged[0][0].visibility_range_end)
	Settings.set_value("quality", was, false)
	for f in [func(): Game.start_free_roam(), func(): Game.restart(), func(): Game.set_paused(true), func(): Game.set_paused(false), func(): Game.to_menu(), func(): Game.start_free_roam()]:
		f.call(); await _wait(5)
		print("CHECK alive ", is_instance_valid(S) and S.is_inside_tree(), " ", S.get_child_count())
	print("CHECK done")
	get_tree().quit()
