extends SceneTree
## The aircraft of the fleet as single parked meshes with simpler versions for the distance.
## tools/gd script res://airbase/tools/fleet_parked.gd   (the airliner comes from city/bake.gd)
func _init() -> void:
	for id: String in ["halberd", "mastiff", "hornbill"]:
		var root: Node3D = (load("res://fleet/models/%s.glb" % id) as PackedScene).instantiate()
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fleet/data/%s.json" % id))
		var parts := {}
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if String(m.name) in info.get("inside", []) or String(m.name) in ["Pilot", "Head", "HideInside"]: continue
			var t := m.transform
			var up := m.get_parent()
			while up is Node3D and up != root:
				t = up.transform * t
				up = up.get_parent()
			for i in m.mesh.get_surface_count():
				var n: String = m.mesh.surface_get_material(i).resource_name
				n = n if n in ["fl_skin", "fl_glass"] else "fl_detail"
				if not parts.has(n): parts[n] = SurfaceTool.new()
				(parts[n] as SurfaceTool).append_from(m.mesh, i, t)
		var im := ImporterMesh.new()
		for n: String in parts:
			(parts[n] as SurfaceTool).index()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, parts[n].commit_to_arrays(), [], {}, null, n)
		im.generate_lods(60.0, 60.0, [])
		var mesh := im.get_mesh()
		print(id, " ", parts.keys(), " ", mesh.get_faces().size() / 3, " triangles, ", error_string(ResourceSaver.save(mesh, "res://airbase/models/%s_parked.res" % id, ResourceSaver.FLAG_COMPRESS)))
		root.free()
	quit()
