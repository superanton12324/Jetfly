extends SceneTree
## Ground under the line from balloon to balloon in the river lesson: tools/gd script res://school/test/river.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World")
	var R: Array = load("res://school/lessons.gd").RIVER
	var worst := -1e9
	for i in range(1, R.size()):
		var a := Vector3(R[i - 1][0], 0, R[i - 1][2]); var b := Vector3(R[i][0], 0, R[i][2])
		a.y = W.surface_at(a.x, a.z) + R[i - 1][1]; b.y = W.surface_at(b.x, b.z) + R[i][1]
		var most := -1e9
		for k in 41:
			var p := a.lerp(b, k / 40.0)
			most = maxf(most, W.surface_at(p.x, p.z) - p.y)
		worst = maxf(worst, most)
		print("%d->%d %4dm water %.0f  ground against the line %.0f" % [i - 1, i, roundi(a.distance_to(b)), W.surface_at(b.x, b.z), most])
	print("RIVER worst=%.0f (must be below -15)" % worst)
	for r in W.layout.get("rivers", []):
		if r is Dictionary: print(r.get("name", "?"), " ", r.keys(), " n=", r.get("points", r.get("path", [])).size())
	quit(0)
