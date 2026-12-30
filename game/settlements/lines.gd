extends RefCounted
## Bridges, wires and moving traffic from baked.bin. S is settlements.gd.
static func draw(S, o: Dictionary) -> void:
	for at: Vector3 in o.bridge:
		var m: Array = o.bridge[at]; var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m[0]; a[Mesh.ARRAY_NORMAL] = m[1]; a[Mesh.ARRAY_TEX_UV] = m[2]; a[Mesh.ARRAY_TEX_UV2] = m[3]; a[Mesh.ARRAY_COLOR] = m[4]; a[Mesh.ARRAY_INDEX] = m[5]
		S.add_mesh(a, S.solid_mat(7000.0), at, 7000.0, true)
	for c: Vector2i in o.wire:
		var m: Array = o.wire[c]; var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m[0]; a[Mesh.ARRAY_NORMAL] = m[1]; a[Mesh.ARRAY_TEX_UV] = m[2]; a[Mesh.ARRAY_INDEX] = m[3]
		S.add_mesh(a, S.K.mats.wire, Vector3(c.x * 1024.0, 0, c.y * 1024.0), 3500.0, false)
	if o.path.is_empty(): return
	var d: PackedFloat32Array = o.path.duplicate(); var rows := ceili(d.size() / 4096.0)
	d.resize(rows * 4096)
	var tex := ImageTexture.create_from_image(Image.create_from_data(1024, rows, false, Image.FORMAT_RGBAF, d.to_byte_array()))
	for k in ["vehicle", "glow_moving"]: S.K.mats[k].set_shader_parameter("paths", tex)
	var lamps := {}
	for f in o.cars:
		var e: Dictionary = o.cars[f]; var box := AABB(e.lo - Vector3.ONE * 8.0, e.hi - e.lo + Vector3.ONE * 16.0)
		for id: String in e.types:
			S.add_mm(S.K.meshes(id)[0], S.K.mats.vehicle, e.types[id], 0.0, 1600.0, false, box)
			if not lamps.has(id): lamps[id] = _lamps(S.K.meshes(id)[0].get_aabb())
			S.add_mm(lamps[id], S.K.mats.glow_moving, e.types[id], 0.0, 9000.0, false, box)

## Two head lights and two tail lights as quads; UV.x tells which, the vertex is the lamp's place.
static func _lamps(b: AABB) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	for e in [[-1.0, b.position.z - 0.05], [1.0, b.end.z + 0.05]]:
		for s in [-1.0, 1.0]:
			var k := v.size()
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(Vector3(s * b.size.x * 0.36, 0.72, e[1])); u.append(Vector2(e[0], 0)); u2.append(c); n.append(Vector3.UP)
			ix.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = u2; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
