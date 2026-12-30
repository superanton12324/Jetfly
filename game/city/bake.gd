extends SceneTree
## Turns data/raw.bin (city/build/bake.py) into quick loading Godot data: meshes.res and places.bin.
var f: FileAccess
func _raw(b: Array) -> PackedByteArray: f.seek(int(b[0])); return f.get_buffer(int(b[1]))
func _v2(b: Array) -> PackedVector2Array: return _raw(b).to_vector2_array()

func _initialize() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/base/city_raw/raw.json"))
	f = FileAccess.open("res://world/base/city_raw/raw.bin", FileAccess.READ)
	var lib := {"city": [], "model": {}}
	for m: Dictionary in j.mesh:
		if m.kind in ["m", "p"]: continue      # the same faces are in the large cells f and g
		var a := []; a.resize(Mesh.ARRAY_MAX); var n := int(m.n)
		a[Mesh.ARRAY_VERTEX] = _raw(m.v).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = _raw(m.nr).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = _v2(m.uv); a[Mesh.ARRAY_TEX_UV2] = _v2(m.uv2)
		var c := PackedColorArray(); c.resize(n); var b := _raw(m.c)
		if m.fac:
			for i in n: c[i] = Color8(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3])
		else:      # painted things: the root of the colour, so dark paint keeps its steps
			var q := b.to_float32_array()
			for i in n: c[i] = Color(sqrt(q[i * 4]), sqrt(q[i * 4 + 1]), sqrt(q[i * 4 + 2]), q[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = c
		var ix := PackedInt32Array(); ix.resize(n / 4 * 6)
		for i in n / 4:
			var k := i * 6; var v := i * 4
			ix[k] = v; ix[k + 1] = v + 1; ix[k + 2] = v + 2; ix[k + 3] = v; ix[k + 4] = v + 2; ix[k + 5] = v + 3
		a[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		if m.kind == "model": lib.model[m.name] = mesh
		else: lib.city.append([m.kind, Vector3(m.at[0], m.at[1], m.at[2]), mesh])
	var r := Resource.new(); r.set_meta("lib", lib)
	print("meshes ", error_string(ResourceSaver.save(r, "res://city/data/meshes.res", ResourceSaver.FLAG_COMPRESS)))
	var o := {"mm": [], "tiles": [[], []], "solid": {}, "air": PackedFloat32Array()}
	for i: Dictionary in j.inst:
		var d := _raw(i.d).to_float32_array(); var w := int(i.w); var n := int(i.n); var at := Vector3(i.at[0], 0, i.at[2]); var out := PackedFloat32Array()
		match i.kind:
			"prop", "car", "glow", "air", "tree":
				out.resize(n * 16)
				for k in n:
					var e := k * w; var p := Vector3(d[e], d[e + 1], d[e + 2]) - at; var t: Transform3D; var c: Color
					if i.kind == "prop": t = Transform3D(Basis(Vector3.UP, d[e + 3]).scaled_local(Vector3(d[e + 4], d[e + 5], d[e + 6])), p); c = Color(d[e + 7], d[e + 8], d[e + 9], d[e + 10])
					elif i.kind == "car":
						var s := Vector3(d[e + 3], d[e + 4], d[e + 5]); var x := s.normalized(); var z := x.cross(Vector3.UP).normalized()
						t = Transform3D(Basis(x, z.cross(x), z), p); c = Color(d[e + 6] + 1024.0 * 0.0, s.length(), d[e + 7] + 32.0 * d[e + 8], d[e + 9])
					elif i.kind == "glow": t = Transform3D(Basis().scaled(Vector3.ONE * d[e + 3]), p); c = Color(d[e + 4], d[e + 5], d[e + 6], d[e + 7])
					elif i.kind == "air": t = Transform3D(Basis(), p); c = Color(d[e + 3] / 32.0, d[e + 4], d[e + 5] * 0.5 + 0.5, d[e + 6] * 0.5 + 0.5)
					else: t = Transform3D(Basis(Vector3.UP, d[e + 3]).scaled(Vector3.ONE * d[e + 4]), p); c = Color(d[e + 5], d[e + 6], 0, 0)
					var g := k * 16; var b := t.basis; var u := t.origin
					out[g] = b.x.x; out[g + 1] = b.y.x; out[g + 2] = b.z.x; out[g + 3] = u.x
					out[g + 4] = b.x.y; out[g + 5] = b.y.y; out[g + 6] = b.z.y; out[g + 7] = u.y
					out[g + 8] = b.x.z; out[g + 9] = b.y.z; out[g + 10] = b.z.z; out[g + 11] = u.z
					out[g + 12] = c.r; out[g + 13] = c.g; out[g + 14] = c.b; out[g + 15] = c.a
				o.mm.append([i.kind, i.name, at, out])
			"tile":
				for k in n: o.tiles[int(d[k * 4 + 3])].append(Vector2(d[k * 4], d[k * 4 + 2]))
			"box":
				var key := Vector2i(floori(at.x / 512.0), floori(at.z / 512.0))
				o.solid[key] = [d, []]
			"hull":
				var key := Vector2i(floori(at.x / 512.0), floori(at.z / 512.0)); var P := _raw(j.blob.hull_points).to_vector3_array()
				if not o.solid.has(key): o.solid[key] = [PackedFloat32Array(), []]
				for k in n: o.solid[key][1].append(P.slice(int(d[k * 5 + 3]), int(d[k * 5 + 3]) + int(d[k * 5 + 4])))
	for k in ["spots", "steam", "pads", "jets", "ships", "styles", "ground"]: o[k] = j[k]
	var s := FileAccess.open_compressed("res://city/data/places.bin", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD); s.store_buffer(var_to_bytes(o)); s.close()
	s = FileAccess.open_compressed("res://city/data/maps.bin", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD); s.store_buffer(_raw(j.blob.ground)); s.store_buffer(_raw(j.blob.height)); s.close()
	var mi := Image.create_from_data(int(j.map[0]), int(j.map[1]), false, Image.FORMAT_RGBA8, _raw(j.blob.map)); mi.generate_mipmaps(); ResourceSaver.save(ImageTexture.create_from_image(mi), "res://city/data/map.res", ResourceSaver.FLAG_COMPRESS)
	_liner()
	print("places ", o.mm.size(), " multimeshes, ", o.solid.size(), " cells of solids")
	quit()

## The passenger jet of the fleet as one parked mesh with simpler versions for the distance.
func _liner() -> void:
	var root: Node3D = (load("res://fleet/models/marmalade.glb") as PackedScene).instantiate()
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fleet/data/marmalade.json")); var parts := {}
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) in info.inside or String(m.name) in ["Pilot", "Head", "HideInside"]: continue
		var t := m.transform; var up := m.get_parent()
		while up is Node3D and up != root: t = up.transform * t; up = up.get_parent()
		for i in m.mesh.get_surface_count():
			var n: String = m.mesh.surface_get_material(i).resource_name; n = n if n in ["fl_skin", "fl_glass"] else "fl_detail"
			if not parts.has(n): parts[n] = SurfaceTool.new()
			(parts[n] as SurfaceTool).append_from(m.mesh, i, t)
	var im := ImporterMesh.new(); var names := []
	for n: String in parts: (parts[n] as SurfaceTool).index(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, parts[n].commit_to_arrays(), [], {}, null, n); names.append(n)
	im.generate_lods(60.0, 60.0, []); var mesh := im.get_mesh(); print("liner ", names, " ", mesh.get_faces().size() / 3, " triangles, ", error_string(ResourceSaver.save(mesh, "res://city/data/liner.res", ResourceSaver.FLAG_COMPRESS))); root.free()
