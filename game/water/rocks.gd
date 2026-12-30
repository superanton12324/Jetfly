extends Node3D
## Boulders in the steep reaches of the rivers. The river shader draws foam round everything that stands in its water.
var materials: Array[ShaderMaterial] = []

## lines: [points about 14 m apart, half width, colour per point]
func build(lines: Array, foam: Texture2D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://water/rock.gdshader")
	mat.set_shader_parameter("foam_tex", foam)
	materials = [mat]
	var meshes := [_rock(3), _rock(8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for l: Array in lines:
		var p: PackedVector3Array = l[0]
		var i0 := 0
		while i0 < p.size() - 2:
			var i1 := mini(i0 + 70, p.size() - 2)
			var sets := [[], []]
			for i in range(i0, i1):
				var d := p[i + 1] - p[i]
				var run := Vector2(d.x, d.z).length()
				var fall := -d.y / maxf(run, 1.0)
				if fall < 0.028 or _in_lake(p[i]): continue
				var side := Vector3(-d.z, 0, d.x) / maxf(run, 1.0)
				# Rocks lie in groups with open water between them.
				var many := 1.0 + 5.0 * smoothstep(0.03, 0.12, fall) * (0.5 + 0.5 * sin(i * 0.9 + 2.0 * sin(i * 0.23)))
				for k in int(many + rng.randf()):
					var s := rng.randf_range(-1.0, 1.0)
					s = signf(s) * pow(absf(s), 0.7)
					var size := 0.7 + 2.6 * pow(rng.randf(), 3.0) + 0.5 * absf(s)
					var at := p[i] + d * rng.randf() + side * s * float(l[1]) * 0.98
					at.y -= size * rng.randf_range(0.10, 0.45)
					var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3(1.0, rng.randf_range(0.6, 0.95), rng.randf_range(0.7, 1.2)) * size)
					sets[rng.randi() & 1].append([Transform3D(b, at), l[2][i]])
			for m in 2: _add(meshes[m], mat, sets[m], p[(i0 + i1) / 2])
			i0 = i1

func _in_lake(p: Vector3) -> bool:
	for w: Dictionary in World.layout.water:
		if w.type == "lake" and absf(p.y - w.level) < 2.0 and Vector2((p.x - w.center[0]) / w.radius[0], (p.z - w.center[1]) / w.radius[1]).length() < 1.05: return true
	return false

func _add(mesh: Mesh, mat: Material, list: Array, o: Vector3) -> void:
	if list.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(list[i][0].basis, list[i][0].origin - o))
		var c: Color = list[i][1]
		mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, o.y))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.position = o
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.visibility_range_end = 2600.0
	add_child(n)

## A ball cut by random planes: blunt faces and worn corners.
func _rock(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var cuts := []
	for i in 15: cuts.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.58, 0.86)])
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 2.0
	box.subdivide_width = 5; box.subdivide_height = 5; box.subdivide_depth = 5
	var a := box.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i].normalized()
		for c: Array in cuts:
			var over: float = p.dot(c[0]) - c[1]
			if over > 0.0: p -= c[0] * over
		v[i] = p
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	for i: int in a[Mesh.ARRAY_INDEX]: s.add_vertex(v[i])
	s.generate_normals()
	return s.commit()
