extends Node
## Loads the base and switches modes: load time, script time, free runway. tools/gd run res://airbase/test/restart.tscn
func _ready() -> void:
	var t := Time.get_ticks_msec()
	var b: Node3D = load("res://airbase/airbase.tscn").instantiate()
	add_child(b)
	print("CHECK load ms ", Time.get_ticks_msec() - t)
	for i in 3:
		Game.start_free_roam(&"runway"); await get_tree().process_frame
		Game.restart(); await get_tree().process_frame
		Game.set_paused(true); await get_tree().process_frame
		Game.to_menu(); await get_tree().process_frame
	t = Time.get_ticks_usec()
	for i in 200: b._process(0.016)
	print("CHECK script ms per frame ", (Time.get_ticks_usec() - t) / 200000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = BoxShape3D.new()
	for r: Array in [["runway", Vector3(58, 30, 3400), Vector3(0, 56, 0)], ["spawn", Vector3(30, 10, 40), Vector3(0, 46, 1350)], ["apron", Vector3(500, 20, 1400), Vector3(510, 51, 0)]]:
		q.shape.size = r[1]
		q.transform.origin = r[2]
		print("CHECK solids on ", r[0], " ", b.get_world_3d().direct_space_state.intersect_shape(q, 64).size())
	get_tree().quit()
