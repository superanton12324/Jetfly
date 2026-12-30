extends SceneTree
## Measures openings: tools/gd script res://explore/test/survey.gd
func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	for m in ["landmarks", "settlements", "airbase"]:
		var s: Node = load("res://%s/%s.tscn" % [m, m]).instantiate()
		root.add_child(s)
	for i in 6: await physics_frame
	var W := root.get_node("World")
	var sp := root.world_3d.direct_space_state
	# Road bridges: room between water or ground and the underside of the deck
	var n := 0
	for r: Dictionary in W.land.get("roads", []):
		for b in r.get("bridges", []):
			var p: Array = r.points
			var a := Vector3(p[b[0]][0], p[b[0]][1], p[b[0]][2]); var e := Vector3(p[b[1]][0], p[b[1]][1], p[b[1]][2])
			var mid := (a + e) * 0.5
			var low: float = 0.0
			for k in 21:
				var q := a.lerp(e, k / 20.0)
				low = maxf(low, q.y - W.surface_at(q.x, q.z))
			if low > 7.0 or a.distance_to(e) > 120.0:
				print("ROAD %s len %.0f room %.1f mid %s dir %s" % [r.kind, a.distance_to(e), low, mid.round(), ((e - a) * Vector3(1, 0, 1)).normalized().snapped(Vector3.ONE * 0.01)])
			n += 1
	print("bridges ", n)
	var S: Dictionary = root.get_child(root.get_child_count() - 3).S
	for id in ["fjord_bridge", "canyon_bridge", "viaduct", "dam", "stone_bridge", "covered_bridge", "carrier", "cargo_ship", "lighthouse", "solar", "observatory", "castle", "temple", "water_huts", "harbour", "ferry", "salt_track"]:
		var d: Dictionary = S[id].duplicate(); d.erase("path"); print(id, " ", str(d).left(420))
	for i in 12: if S.has("turbine_%d" % i): print("turbine_%d %s" % [i, str(S["turbine_%d" % i].pos)])
	# Side view of each bridge: open cells of 4 m below the deck
	for id in ["fjord_bridge", "canyon_bridge", "viaduct", "stone_bridge", "covered_bridge", "dam"]:
		var a := Vector3(S[id].a[0], S[id].a[1], S[id].a[2]); var b := Vector3(S[id].b[0], S[id].b[1], S[id].b[2])
		var d := ((b - a) * Vector3(1, 0, 1)).normalized(); var side := d.cross(Vector3.UP)
		var l := a.distance_to(b); var step := maxf(l / 70.0, 1.0)
		var floor_ := 1e9
		for k in 71: floor_ = minf(floor_, W.surface_at(a.lerp(b, k / 70.0).x, a.lerp(b, k / 70.0).z))
		print("%s length %.0f deck %.1f floor %.1f step %.1f dir %s" % [id, l, a.y, floor_, step, d.snapped(Vector3.ONE * 0.01)])
		var y := a.y + 6.0
		while y > floor_ - 1.0:
			var row := ""
			for k in 71:
				var c := a.lerp(b, k / 70.0); c.y = y
				var q := PhysicsRayQueryParameters3D.create(c - side * 40.0, c + side * 40.0); q.hit_from_inside = true
				row += "." if sp.intersect_ray(q).is_empty() and W.surface_at(c.x, c.z) < y else ("~" if W.surface_at(c.x, c.z) >= y else "#")
			print("%7.1f %s" % [y, row])
			y -= maxf((a.y - floor_) / 16.0, 1.5)
	quit()
