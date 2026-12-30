extends RefCounted
## Building blocks for landmarks.gd: loads models, batches them, makes collision, ribbons on the ground and cables.
const DIR := "res://landmarks/"
var root: Node3D
var solid: ShaderMaterial        # houses, bridges, ships
var ground: ShaderMaterial
var wire: ShaderMaterial
var wire_thin: ShaderMaterial
var macro: Texture2D
var ranged: Array = []           # [node, range end at quality 2]
var _meshes := {}
var _meta := {}
var _shapes := {}
var _batch := {}                 # "cluster/model" -> [cluster, model, transforms, colours, range scale]

func _init(r: Node3D) -> void:
	root = r
	macro = load(DIR + "tex/macro.res")
	solid = mat("landmark")
	solid.set_shader_parameter("tex_albedo", load(DIR + "tex/albedo.res"))
	solid.set_shader_parameter("tex_normal", load(DIR + "tex/normal.res"))
	ground = mat("ground")
	ground.set_shader_parameter("tex_albedo", load(DIR + "tex/albedo.res"))
	ground.set_shader_parameter("tex_normal", load(DIR + "tex/normal.res"))
	wire = mat("wire")
	wire_thin = mat("wire_thin")

func mat(shader: String) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	m.set_shader_parameter("tex_macro", macro)
	return m

## [main mesh, detail mesh]; either may be null.
func meshes(id: String) -> Array:
	if not _meshes.has(id):
		var out = [null, null]
		var path = DIR + "models/%s.glb" % id
		if ResourceLoader.exists(path):
			var n: Node = load(path).instantiate()
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				out[1 if m.name.contains("_detail") else 0] = m.mesh
			n.free()
		else:
			push_warning("landmarks: model missing: " + id)
		_meshes[id] = out
	return _meshes[id]

func meta(id: String) -> Dictionary:
	if not _meta.has(id):
		var p = DIR + "models/meta/%s.json" % id
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else {}
		_meta[id] = d if d is Dictionary else {}
	return _meta[id]

func size_of(id: String) -> float:
	var m: Mesh = meshes(id)[0] if meshes(id)[0] else meshes(id)[1]
	return m.get_aabb().size.length() if m else 1.0

func _range(node: GeometryInstance3D, end: float) -> void:
	node.visibility_range_end = end
	node.visibility_range_end_margin = end * 0.06
	ranged.append([node, end])

## One model as its own node (big or moving things).
func put(id: String, at: Transform3D, parent: Node3D = null, m: Material = null, reach := 0.0, hit := true) -> Node3D:
	var n = Node3D.new()
	n.name = id
	n.transform = at
	(parent if parent else root).add_child(n)
	var s = size_of(id)
	for k in 2:
		var mesh: Mesh = meshes(id)[k]
		if mesh == null: continue
		var g = MeshInstance3D.new()
		g.mesh = mesh
		g.material_override = m if m else solid
		if k == 1: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_range(g, (500.0 + 3.0 * s) if k == 1 else (reach if reach > 0.0 else clampf(s * 110.0, 1500.0, 16000.0)))
		n.add_child(g)
	if hit: collide(id, [Transform3D.IDENTITY], n)
	return n

## Many of one model: collected here, built by flush().
func add(cluster: String, id: String, at: Transform3D, tint := Color.WHITE, hit := true) -> void:
	var key = cluster + "/" + id
	if not _batch.has(key): _batch[key] = [cluster, id, [], [], hit]
	_batch[key][2].append(at)
	_batch[key][3].append(tint)

func flush(m: Material = null, only := "") -> void:
	for key: String in _batch.keys():
		var b: Array = _batch[key]
		if only != "" and b[0] != only: continue
		_batch.erase(key)
		var mid = Vector3.ZERO
		for t: Transform3D in b[2]: mid += t.origin / b[2].size()
		var s = size_of(b[1])
		for k in 2:
			var mesh: Mesh = meshes(b[1])[k]
			if mesh == null: continue
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = b[2].size()
			for i in b[2].size():
				var t: Transform3D = b[2][i]
				mm.set_instance_transform(i, Transform3D(t.basis, t.origin - mid))
				mm.set_instance_color(i, b[3][i])
			var g = MultiMeshInstance3D.new()
			g.name = (b[1] + ("_d" if k else ""))
			g.multimesh = mm
			g.material_override = m if m else solid
			g.position = mid
			if k == 1: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r = mm.get_aabb().size.length() * 0.5
			_range(g, r + (350.0 + 6.0 * s if k == 1 else clampf(s * 230.0, 900.0, 9000.0)))
			root.add_child(g)
		if b[4]:
			var holder = Node3D.new()
			root.add_child(holder)
			collide(b[1], b[2], holder)

## Collision from the boxes or triangles in models/meta.
func collide(id: String, at: Array, parent: Node3D) -> void:
	if not _shapes.has(id):
		var list = []
		for s: Array in meta(id).get("solids", []):
			var b = BoxShape3D.new()
			b.size = Vector3(s[1][0], s[1][1], s[1][2]).max(Vector3.ONE * 0.1)
			list.append([b, Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Vector3(s[0][0], s[0][1], s[0][2]))])
		if meta(id).has("tris"):
			var f: Array = meta(id).tris
			var v = PackedVector3Array()
			v.resize(f.size() / 3)
			for i in v.size(): v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
			var c = ConcavePolygonShape3D.new()
			c.backface_collision = true
			c.set_faces(v)
			list.append([c, Transform3D.IDENTITY])
		_shapes[id] = list
	if _shapes[id].is_empty(): return
	var body = StaticBody3D.new()
	body.add_to_group("solid")
	for t: Transform3D in at:
		for s: Array in _shapes[id]:
			var c = CollisionShape3D.new()
			c.shape = s[0]
			c.transform = t * s[1]
			body.add_child(c)
	parent.add_child(body)

# ---- things made on the spot

## A strip that follows the ground. points: x, z. kind: see ground.gdshader.
func ribbon(points: PackedVector2Array, width: float, kind: int, step := 7.0, across := 4, reach := 7000.0) -> void:
	var c = Curve2D.new()
	for i in points.size():
		var t = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -t, t)
	c.bake_interval = 3.0
	var l = c.get_baked_length()
	var n = maxi(int(l / step), 1)
	# Pieces of about 600 m, so that far ones can be left out.
	var per = int(600.0 / step)
	var i0 = 0
	while i0 < n:
		var i1 = mini(i0 + per, n)
		var v = PackedVector3Array(); var nn = PackedVector3Array(); var uv = PackedVector2Array(); var col = PackedColorArray(); var ix = PackedInt32Array()
		var o = c.sample_baked(l * (i0 + i1) * 0.5 / n)
		for i in range(i0, i1 + 1):
			var d = l * i / n
			var p = c.sample_baked(d)
			var dir = (c.sample_baked(minf(d + 2.0, l)) - c.sample_baked(maxf(d - 2.0, 0.0))).normalized()
			for k in across + 1:
				var u = float(k) / across
				var q = p + dir.orthogonal() * (u - 0.5) * width
				v.append(Vector3(q.x - o.x, World.height_at(q.x, q.y) + 0.10, q.y - o.y))
				nn.append(World.normal_at(q.x, q.y, 6.0)); uv.append(Vector2(u, d)); col.append(Color(kind / 8.0, width / 100.0, 0.0))
		for i in i1 - i0:
			for k in across:
				var a = i * (across + 1) + k; var b = a + across + 1
				ix.append_array([a, a + 1, b, a + 1, b + 1, b])
		var g = MeshInstance3D.new()
		g.mesh = _mesh(v, nn, uv, col, ix)
		g.material_override = ground
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(o.x, 0, o.y)
		_range(g, reach)
		root.add_child(g)
		i0 = i1

func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, ix: PackedInt32Array) -> ArrayMesh:
	var a = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	if not col.is_empty(): a[Mesh.ARRAY_COLOR] = col
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Cables between pairs of points; sag in metres, radius in metres.
func cables(list: Array, parent: Node3D = null, reach := 3000.0) -> void:
	if list.is_empty(): return
	var v = PackedVector3Array(); var n = PackedVector3Array(); var uv = PackedVector2Array(); var ix = PackedInt32Array()
	var o: Vector3 = list[0][0]
	for e: Array in list:
		var a: Vector3 = e[0]; var b: Vector3 = e[1]; var sag: float = e[2]; var r: float = e[3]
		var seg = 1 if sag <= 0.0 else clampi(int(a.distance_to(b) / 12.0), 4, 24)
		var base = v.size()
		for i in seg + 1:
			var t = float(i) / seg
			var p = a.lerp(b, t) - Vector3(0, 4.0 * sag * t * (1.0 - t), 0)
			var d = (b - a - Vector3(0, 4.0 * sag * (1.0 - 2.0 * t), 0)).normalized()
			for s in [-1.0, 1.0]:
				v.append(p - o); n.append(d); uv.append(Vector2(s, r))
		for i in seg:
			var k = base + i * 2
			ix.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var g = MeshInstance3D.new()
	g.mesh = _mesh(v, n, uv, PackedColorArray(), ix)
	g.material_override = wire_thin if list[0][3] < 0.05 else wire
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = o
	_range(g, reach)
	(parent if parent else root).add_child(g)

## Rising steam or smoke.
func plume(m: ShaderMaterial, spots: Array, per: int, size: float, speed: float, spread: float, height: float, reach: float) -> MultiMeshInstance3D:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q = QuadMesh.new()
	mm.mesh = q
	mm.instance_count = spots.size() * per
	var mid = Vector3.ZERO
	for s: Vector3 in spots: mid += s / spots.size()
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i % spots.size()] - mid))
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.61803, 1.0), size * (0.8 + 0.4 * fposmod(i * 0.377, 1.0)), speed, spread))
	var g = MultiMeshInstance3D.new()
	g.multimesh = mm
	g.material_override = m
	g.position = mid
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ext = 60.0
	for s: Vector3 in spots: ext = maxf(ext, s.distance_to(mid) + 60.0)
	g.custom_aabb = AABB(Vector3(-ext - height, -20, -ext - height), Vector3(2 * (ext + height), height * 1.6 + 60, 2 * (ext + height)))
	_range(g, reach)
	root.add_child(g)
	return g
