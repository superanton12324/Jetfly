extends SceneTree
## The mouse wheel with simple steering: tools/gd script res://flight/test/wheel.gd -- --test --mode=free --only=jet,challenges,hud,menu,audio,explore,school
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	load("res://school/save.gd").use("user://test_school.cfg"); load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var main: Node = load("res://main/main.tscn").instantiate(); root.add_child(main)
	await create_timer(1.0).timeout
	var game := root.get_node("Game"); game.start_challenge(&"school_2")
	await create_timer(1.5).timeout
	var bad := 0
	for d: Array in [[MOUSE_BUTTON_WHEEL_UP, 1.0], [MOUSE_BUTTON_WHEEL_DOWN, -1.0]]:
		var before: float = game.jet.model.throttle
		for i in 3:
			var e := InputEventMouseButton.new(); e.button_index = d[0]; e.pressed = true; Input.parse_input_event(e); await process_frame
		await create_timer(0.4).timeout
		var now: float = game.jet.model.throttle
		if (now - before) * d[1] < 0.2: bad += 1
		print("WHEEL %+d: throttle %.2f to %.2f" % [d[1], before, now])
	print("WHEEL problems=%d" % bad); quit(bad)
