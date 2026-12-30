extends SceneTree
## Loads the scene without a window and flies rays through every published opening.
##   tools/gd script res://landmarks/test/check.gd
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var t := Time.get_ticks_msec()
	var sc: PackedScene = load("res://landmarks/landmarks.tscn")
	var s: Node3D = sc.instantiate()
	if s.get_script() == null or not (s.get_script() as GDScript).can_instantiate():
		print("SCRIPT BROKEN"); quit(1); return
	root.add_child(s)
	print("start ms ", Time.get_ticks_msec() - t, "  nodes ", s.get_child_count())
	for i in 4: await physics_frame
	var space := root.world_3d.direct_space_state
	var W := root.get_node("World")
	var ball := SphereShape3D.new(); ball.radius = 6.0      # about a jet's wing
	var pl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/places.json"))
	for p: Dictionary in pl.places:
		if not p.has("gap"): continue
		var g: Dictionary = p.gap
		var c := Vector3(g.center[0], g.center[1], g.center[2]); var d := Vector3(g.dir[0], 0, g.dir[2]).normalized(); var side := d.cross(Vector3.UP)
		var n := 0; var bad := []; var ground := 0
		for i in range(-10, 11):
			for j in range(-6, 7):
				var o: Vector3 = c + side * (i / 10.0) * (g.width * 0.5 - 6.0) + Vector3.UP * (j / 6.0) * (g.height * 0.5 - 6.0)
				var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.transform.origin = o - d * 150.0; q.motion = d * 300.0
				n += 1
				if space.cast_motion(q)[0] < 1.0 or not space.intersect_shape(q, 1).is_empty(): bad.append([i, j])
				for k in range(-15, 16):
					var e := o + d * k * 10.0
					if W.surface_at(e.x, e.z) > e.y - 5.0: ground += 1; break
		# The rock itself must be there: a ray up from the middle has to hit it.
		var r := PhysicsRayQueryParameters3D.create(c, c + Vector3.UP * 200.0)
		var hit := space.intersect_ray(r)
		print("%-14s %dx%d  paths %d  blocked %d %s  ground in way %d  roof %.0f m above centre" % [p.id, g.width, g.height, n, bad.size(), str(bad.slice(0, 8)), ground, hit.position.y - c.y if hit else -1.0])
	quit()
