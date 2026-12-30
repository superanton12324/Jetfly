extends SceneTree
## Which open hill tops lie below the storm clouds? Helper for the kite.
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World"); var out := []; var n := {}
	for x in range(2500, 15000, 100):
		for z in range(-15000, -3000, 100):
			var h: float = W.height_at(x, z)
			var k := int(h / 200.0) * 200; n[k] = n.get(k, 0) + 1
			if h < 250.0 or h > 900.0: continue
			var low := 0.0; var top := true
			for i in 8:
				var q := Vector2.from_angle(i * TAU / 8.0)
				if W.height_at(x + q.x * 150.0, z + q.y * 150.0) > h: top = false
				low += h - W.height_at(x + q.x * 500.0, z + q.y * 500.0)
			if top: out.append([roundi(low / 8.0), x, z, roundi(h), snappedf(W.normal_at(x, z, 20.0).y, 0.01)])
	out.sort_custom(func(a, b): return a[0] > b[0])
	print("heights ", n); print("tops ", out.size()); for o in out.slice(0, 14): print(o)
	quit()
