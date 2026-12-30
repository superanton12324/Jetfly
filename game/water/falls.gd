extends Node3D
## Waterfalls: a sheet that follows the ground from each lip in falls.json, a foam pool and mist at the foot.
## The path is traced on the current height map, so a small change of the world only moves the fall.
const STEP := 5.0
const ACROSS := 9
var materials: Array[ShaderMaterial] = []

func build(foam: Texture2D) -> void:
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://water/falls.gdshader")
	var pool := ShaderMaterial.new()
	pool.shader = preload("res://water/pool.gdshader")
	pool.render_priority = -10
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://water/mist.gdshader")
	materials = [sheet, pool, mist]
	for m in materials: m.set_shader_parameter("foam_tex", foam)
	var file := FileAccess.get_file_as_string("res://water/falls.json")
	if file.is_empty(): return
	for f: Array in JSON.parse_string(file):
		_fall(float(f[0]), float(f[1]), float(f[2]))

func _trace(x: float, z: float) -> PackedVector3Array:
	var p := PackedVector3Array([Vector3(x, World.height_at(x, z), z)])
	var d := Vector2.ZERO
	for i in 220:
		var n := World.normal_at(x, z)
		var g := Vector2(n.x, n.z)
		if g.length() < 0.015: break
		d = (d * 0.5 + g.normalized()).normalized()
		x += d.x * STEP; z += d.y * STEP
		var h := World.height_at(x, z)
		if h > p[-1].y + 1.0: break
		var l := World.water_level_at(x, z)
		if l > h:
			p.append(Vector3(x, l, z))
			break
		p.append(Vector3(x, h, z))
	return p

func _fall(x: float, z: float, width: float) -> void:
	var path := _trace(x, z)
	if path.size() < 6: return
	var n := path.size()
	# Water shoots over ledges instead of hugging them.
	var line := path.duplicate()
	for pass_ in 3:
		for i in range(1, n - 1): line[i] = Vector3(line[i].x * 0.5 + (line[i - 1].x + line[i + 1].x) * 0.25, maxf(line[i].y, (line[i - 1].y + line[i + 1].y) * 0.5), line[i].z * 0.5 + (line[i - 1].z + line[i + 1].z) * 0.25)
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var col := PackedColorArray()
	var run := 0.0
	var origin := line[n - 1]
	for i in n:
		var a := line[maxi(i - 1, 0)]; var b := line[mini(i + 1, n - 1)]
		var dir := (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x).normalized()
		var out := side.cross(dir).normalized()
		if out.y < 0.0: out = -out
		if i > 0: run += line[i].distance_to(line[i - 1])
		var steep := clampf(-dir.y * 1.3, 0.0, 1.0)
		var w := width * (0.55 + 0.9 * float(i) / n) * (1.25 - 0.4 * steep)
		for k in ACROSS:
			var s := k * 2.0 / (ACROSS - 1) - 1.0
			v.append(line[i] - origin + side * s * w + out * (0.9 + 1.5 * (1.0 - s * s) + 0.5 * sin(s * 7.0 + i * 0.7) * (1.0 - absf(s))))
			nn.append((out + side * s * 0.5).normalized())
			uv.append(Vector2(s, run))
			col.append(Color(steep, minf(i / 3.0, 1.0), w / 32.0))
		if i > 0:
			for k in ACROSS - 1:
				var q := (i - 1) * ACROSS + k
				ix.append_array([q, q + 1, q + ACROSS + 1, q, q + ACROSS + 1, q + ACROSS])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_node(m, materials[0], origin, 0.0)
	var drop := line[0].y - origin.y
	var r := width * 2.2 + drop * 0.05
	var q := PlaneMesh.new()
	q.size = Vector2(r, r) * 2.0
	_node(q, materials[1], origin + Vector3(0, 0.25, 0), 6000.0)
	_mist(origin, width, drop)

func _node(m: Mesh, mat: Material, at: Vector3, reach: float) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.position = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.visibility_range_end = reach
	add_child(i)

## Mist is a handful of soft cards that move in the shader, no particle system needed.
func _mist(at: Vector3, width: float, drop: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 26
	var size := 14.0 + width * 1.2 + drop * 0.05
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), fposmod(i * 0.381 + 0.2, 1.0), size, float(i) / mm.instance_count))
	mm.custom_aabb = AABB(Vector3(-2, 0, -2) * size, Vector3(4, 4, 4) * size)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = materials[2]
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.visibility_range_end = 7000.0
	add_child(n)
