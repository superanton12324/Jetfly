extends Node3D
## Smoke, dust devils, blown snow and peak clouds from spots.bin, in MultiMeshes per map square. The shader does all the moving.
const CELL := 3000.0
const REACH := [3200.0, 4500.0, 9000.0, 16000.0]   # per kind, see plume.gdshader
var mat := ShaderMaterial.new()
var smoke := ShaderMaterial.new()
var snow: ShaderMaterial
var fires: Array[Vector3] = []
var _cells := {}
var _nodes := []
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 11
	mat.shader = preload("res://ambient/plume.gdshader")
	for k in ["tex_a", "tex_b"]: mat.set_shader_parameter(k, VfxPool.tex("puff" + k.substr(3)))
	mat.render_priority = 1
	smoke.shader = preload("res://ambient/smoke.gdshader")
	smoke.set_shader_parameter("noise", VfxPool.noise())
	smoke.render_priority = 1
	snow = smoke.duplicate()
	var o := {}
	if FileAccess.file_exists("res://ambient/spots.bin"): o = bytes_to_var(FileAccess.get_file_as_bytes("res://ambient/spots.bin"))
	for c: Vector4 in o.get("chimneys", PackedVector4Array()):
		var p := Vector3(c.x, c.y, c.z)
		if c.w > 2.0: _smoke(p, Vector3(2.4, 42, 34), Vector3(2.4, 0.8, 1.0), Color(0.85, 0.85, 0.86, 0.6), 7000.0)
		else:
			var g := _rng.randf_range(0.62, 0.86)
			_smoke(p, Vector3(0.45, _rng.randf_range(5, 9), _rng.randf_range(8, 17)), Vector3(_rng.randf_range(0.9, 1.7), 0.55, 1.0), Color(g, g, g * 1.04, _rng.randf_range(0.22, 0.42)), 3200.0)
	_field_fires()
	for p: Vector3 in o.get("devils", PackedVector3Array()):
		var tall := _rng.randf_range(70, 190)
		_plume(1, p, 26, Vector3(5, tall * 0.22, 9.0), Vector3(0, 0, tall * 0.11), Color(0.84, 0.66, 0.46, 0.62), 0.1, 0.0, tall)
	for p: Vector3 in o.get("ridges", PackedVector3Array()):
		for i in 2: _smoke(p + Vector3(i * 34.0, -6.0, i * 13.0), Vector3(22, _rng.randf_range(80, 140), 15), Vector3(0.7, 1.9, 0.6), Color(0.93, 0.95, 0.98, 0.34), REACH[2], 2)
	for p: Vector3 in o.get("caps", PackedVector3Array()):
		for i in 7: _add(3, p + Vector3(_rng.randfn(0, 170), _rng.randf_range(-90, 50), _rng.randfn(0, 170)), Vector3(_rng.randf_range(260, 460), 0, 90), Vector3(0, 0.35, 0), 0.0, Color(0.95, 0.96, 0.98, 0.42), i / 7.0, _rng.randf_range(0.15, 0.5), REACH[3])
	_finish()

## Farmers burning straw: a low, brown and wide smoke that leans with the wind.
func _field_fires() -> void:
	var farms := []
	for l: Dictionary in World.land.get("lots", []):
		if l.use == "farm" and l.region == "grass": farms.append(l.pos)
	var n := 0
	for i in range(2, farms.size(), 11):
		for k in 12:
			var a := k * TAU / 12.0
			var x: float = farms[i][0] + cos(a) * 260.0; var z: float = farms[i][2] + sin(a) * 260.0
			var b: Image = World.land_b
			var u := Vector2i(int((x / World.SIZE + 0.5) * b.get_width()), int((z / World.SIZE + 0.5) * b.get_height())).clampi(0, b.get_width() - 1)
			if b.get_pixelv(u).a > 0.1 or World.water_level_at(x, z) > -900.0: continue
			fires.append(Vector3(x, World.height_at(x, z), z))
			for j in 3: _smoke(Vector3(x + j * 9.0 - 9.0, World.height_at(x, z) + 0.3, z + j * 5.0), Vector3(5, 85, 75), Vector3(2.0, 0.75, 1.0), Color(0.55, 0.52, 0.48, 0.75), 11000.0)
			n += 1
			break
		if n >= 3: return

func _smoke(p: Vector3, size_life: Vector3, move: Vector3, col: Color, reach: float, kind := 0) -> void:
	var key := Vector4(floorf(p.x / CELL), floorf(p.z / CELL), kind, reach)
	if not _cells.has(key): _cells[key] = []
	_cells[key].append([Transform3D(Basis(size_life, move, Vector3(_rng.randf(), 1.0, 0.0)), p), col, Color(reach / 10000.0, 0, 0, 0)])

## Strip of n parts, x -1..1, y 0..1.
static func strip(n: int) -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for i in n + 1:
		for x: float in [-1.0, 0.0, 1.0]: v.append(Vector3(x, float(i) / n, 0))
		if i < n:
			for k in 2:
				var b := i * 3 + k
				ix.append_array([b, b + 1, b + 3, b + 1, b + 4, b + 3])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _plume(kind: int, p: Vector3, count: int, size_life: Vector3, move: Vector3, col: Color, picture: float, reach := 0.0, tall := 0.0) -> void:
	var seed_ := _rng.randf()
	for i in count: _add(kind, p, size_life, move, tall, col, (i + 0.4 * _rng.randf()) / count, picture, reach if reach > 0.0 else REACH[kind], seed_)

func _add(kind: int, p: Vector3, size_life: Vector3, move: Vector3, tall: float, col: Color, phase: float, picture: float, reach: float, seed_ := -1.0) -> void:
	var key := Vector4(floorf(p.x / CELL), floorf(p.z / CELL), kind, reach)
	if not _cells.has(key): _cells[key] = []
	_cells[key].append([Transform3D(Basis(size_life, move, Vector3(seed_ if seed_ >= 0.0 else _rng.randf(), 1.0, tall)), p), col, Color(kind, phase, picture, reach / 10000.0)])

func _finish() -> void:
	var band := strip(18)
	for key: Vector4 in _cells:
		var a: Array = _cells[key]
		var mid := Vector3.ZERO
		for e in a: mid += (e[0] as Transform3D).origin / a.size()
		var far := 0.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = band if int(key.z) % 2 == 0 else VfxPool.quad(); mm.instance_count = a.size()
		for i in a.size():
			var t: Transform3D = a[i][0]
			far = maxf(far, t.origin.distance_to(mid))
			t.origin -= mid
			mm.set_instance_transform(i, t); mm.set_instance_color(i, a[i][1]); mm.set_instance_custom_data(i, a[i][2])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm; n.material_override = smoke if key.z == 0.0 else snow if key.z == 2.0 else mat; n.position = mid
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var r := far + 650.0
		n.custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
		n.visibility_range_end = key.w + far
		add_child(n)
		_nodes.append([n, int(key.z), key.w + far])
	_cells.clear()

func quality(q: int) -> void:
	for e in _nodes: e[0].visibility_range_end = e[2] * [0.5, 0.75, 1.0, 1.2][q]

## Strength of each kind; those at zero are not drawn at all.
func gain(g: Vector4) -> void:
	mat.set_shader_parameter("gain", g)
	smoke.set_shader_parameter("gain", g.x)
	snow.set_shader_parameter("gain", g.z)
	for e in _nodes: e[0].visible = g[e[1]] > 0.01
