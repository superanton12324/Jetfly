extends SceneTree
## Helper: finds straight water for the lagoon stunt and prints courses that run in the canyon.
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World")
	var best := []
	for x in range(-15000, -5200, 400):
		for z in range(-6000, 6001, 500):
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0); var ok := 0
				for r in range(0, 5000, 50):
					var p := Vector2(x, z) + d * r
					if p.x > -5300 or absf(p.y) > 6400 or W.water_level_at(p.x, p.y) < -900.0 or W.surface_at(p.x, p.y) > 2.0: break
					ok = r
				best.append([ok, x, z, k])
	best.sort_custom(func(a, b): return a[0] > b[0])
	print("water runs ", best.slice(0, 4))
	var n := 0; for b in best: if b[0] >= 2400: n += 1
	print("runs of 2.4 km or more: ", n)
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://challenges/courses.json"))
	for id: String in c:
		var e: Variant = c[id]
		if e is Dictionary: print(id, " ", e.keys())
	quit()
