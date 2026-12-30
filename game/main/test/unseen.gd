extends Node
## The world must rest while the window cannot be seen, and wake exactly as it was. LIMIT=100 tools/gd run res://main/test/unseen.tscn -- --test --mode=menu
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var main: Node = load("res://main/main.tscn").instantiate()
	add_child(main)
	var found := []
	while found.is_empty():
		await wait(0.5)
		found = main.get_children().filter(func(n: Node) -> bool: return n.get_script() == preload("res://main/unseen.gd"))
	var rest: Node = found[0]
	rest.set_process(false)
	await wait(2.0)
	var modes := func() -> Array: return rest.world.map(func(n: Node) -> int: return n.process_mode)
	rest.show_world(true)
	var was: Array = modes.call()
	check("all parts of the world known", rest.world.size() == main.WORLD_MODULES.size())
	for round_ in 3:
		rest.show_world(false); rest.show_world(false)
		check("rests", modes.call().all(func(m: int) -> bool: return m == PROCESS_MODE_DISABLED) and Engine.max_fps == 10)
		await wait(1.0)
		rest.show_world(true); rest.show_world(true)
		check("wakes as it was", modes.call() == was and Engine.max_fps == 0)
		await wait(1.0)
	get_tree().quit()
func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func check(t: String, ok: bool) -> void: print("ok   " if ok else "FAIL ", t)
