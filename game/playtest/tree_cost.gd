extends SceneTree
## Headless: what a tree check costs. tools/gd script res://playtest/tree_cost.gd
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var q := load("res://vegetation/tree_query.gd")
	var w := root.get_node("World")
	var n := 0; var worst := 0; var t0 := Time.get_ticks_usec()
	for i in 400:
		var p := Vector3(6500 + i * 5.0, 0, -8000)
		p.y = w.height_at(p.x, p.z) + 12.0
		var a := Time.get_ticks_usec()
		if q.hit(p, 1.5): n += 1
		if i > 0: worst = maxi(worst, Time.get_ticks_usec() - a)
	print("TREES %d hits of 400, %.0f us each, worst %d" % [n, (Time.get_ticks_usec() - t0) / 400.0, worst])
	quit()
