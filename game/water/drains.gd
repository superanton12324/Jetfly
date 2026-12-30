extends Node3D
## Drainage: concrete headwalls where a road crosses a stream, pipes that run out into rivers, lakes and the sea,
## the silty plume in the water below them, and round settling tanks beside the outfall of each town.
const CELL := 2048.0
var materials: Array[ShaderMaterial] = []
var _concrete := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _plume := ShaderMaterial.new()
var _rivers: Array = []      # pairs of Vector2
var _at := {}                # mesh name -> cell -> list of transforms
var counts := {}

func build(land: Dictionary, foam: Texture2D) -> void:
	_concrete.shader = preload("res://water/concrete.gdshader")
	_water.shader = preload("res://water/spill.gdshader")
	_plume.shader = preload("res://water/plume.gdshader")
	_plume.render_priority = -8
	materials = [_concrete, _water, _plume]
	for m in materials: m.set_shader_parameter("foam_tex", foam)
	for w: Dictionary in World.layout.water:
		if w.type != "river": continue
		for i in w.points.size() - 1:
			_rivers.append([Vector2(w.points[i][0], w.points[i][1]), Vector2(w.points[i + 1][0], w.points[i + 1][1])])
	for c: Dictionary in land.get("culverts", []):
		var d := Vector2(c.dir[0], c.dir[-1]).normalized()
		if d == Vector2.ZERO: continue
		var p := Vector3(c.pos[0], c.pos[1], c.pos[2])
		var road := _road(p.x, p.z)
		if c.has("length"): road = float(c.length) * 0.5 - 1.2
		var r := clampf(float(c.get("width", 3.0)) * 0.26, 0.5, 1.2)
		for s: float in [1.0, -1.0]:
			_put("head", _x(p + Vector3(d.x, 0, d.y) * s * (road + 1.2), d * s, r))
	for o: Dictionary in land.get("outfalls", []):
		var d := Vector2(o.dir[0], o.dir[-1]).normalized()
		if d == Vector2.ZERO: continue
		var p := Vector3(o.pos[0], o.pos[1], o.pos[2])
		var level := maxf(World.water_level_at(p.x + d.x * 12.0, p.z + d.y * 12.0), World.water_level_at(p.x, p.z))
		if level < -900.0: level = p.y
		# Stand on the bank: go back until the ground is above the water.
		var q := Vector2(p.x, p.z)
		for i in 12:
			if World.height_at(q.x, q.y) > level + 0.1: break
			q -= d * 3.0
		p = Vector3(q.x, level, q.y)
		var size := clampf(float(o.get("width", 1.6)) * 0.4, 0.5, 1.0)
		# Concrete only where people live or drive; elsewhere the brook just runs out.
		var people := _near_people(p.x, p.z)
		if people:
			_put("pipe", _x(p, d, size))
			_put("spill", _x(p, d, size))
		var run := d
		var near := _river_dir(q)
		if near != Vector2.ZERO: run = (d * 0.35 + near).normalized()
		_put("plume", _x(p + Vector3(d.x, 0, d.y) * 3.0, run, 1.0 if people else 0.55))
	_tanks(land)
	var meshes := {"head": _head(false), "pipe": _head(true), "spill": _spill(), "plume": _flat(26.0, 90.0), "tank": _tank(), "tank_water": _disc(8.6, 0.75)}
	var mats := {"head": _concrete, "pipe": _concrete, "spill": _water, "plume": _plume, "tank": _concrete, "tank_water": _water}
	var reach := {"head": 1100.0, "pipe": 1300.0, "spill": 1100.0, "plume": 5000.0, "tank": 3500.0, "tank_water": 3500.0}
	for kind: String in _at:
		for cell: Vector2i in _at[kind]:
			var list: Array = _at[kind][cell]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[kind]
			mm.instance_count = list.size()
			var o := Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
			for i in list.size(): mm.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - o))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = mats[kind]
			n.position = o
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "tank" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			n.visibility_range_end = reach[kind] + CELL * 0.7
			add_child(n)
	if Shot.args.has("water_info"): print("water drains ", counts)

func _put(kind: String, x: Transform3D) -> void:
	var c := Vector2i(floori(x.origin.x / CELL), floori(x.origin.z / CELL))
	if not _at.has(kind): _at[kind] = {}
	if not _at[kind].has(c): _at[kind][c] = []
	_at[kind][c].append(x)
	counts[kind] = counts.get(kind, 0) + 1

## Local +z points along the flow.
static func _x(p: Vector3, d: Vector2, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3(d.y, 0, -d.x), Vector3.UP, Vector3(d.x, 0, d.y)).scaled(Vector3.ONE * s), p)

func _road(x: float, z: float) -> float:
	var n := World.land_a.get_width()
	if n < 64: return 4.0
	var c := World.land_a.get_pixel(clampi(int((x + World.HALF) / World.SIZE * n), 0, n - 1), clampi(int((z + World.HALF) / World.SIZE * n), 0, n - 1))
	return clampf(c.g * 16.0, 2.0, 12.0) if c.r < 0.4 else 4.0

func _near_people(x: float, z: float) -> bool:
	var n := World.land_a.get_width(); var m := World.land_b.get_width()
	if n < 64: return true
	for k in 9:
		var q := Vector2(x + (k % 3 - 1) * 55.0, z + (k / 3 - 1) * 55.0) / World.SIZE + Vector2(0.5, 0.5)
		q = q.clamp(Vector2.ZERO, Vector2(0.9999, 0.9999))
		if World.land_a.get_pixelv(Vector2i(q * n)).r < 0.95 or World.land_b.get_pixelv(Vector2i(q * m)).r > 0.04: return true
	return World.biome_at(x, z)[0] > 0.6

func _river_dir(p: Vector2) -> Vector2:
	for s: Array in _rivers:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) < 6400.0: return (s[1] - s[0]).normalized()
	return Vector2.ZERO

## Two settling tanks on flat, free ground near an outfall of each town.
func _tanks(land: Dictionary) -> void:
	for t: Dictionary in land.get("towns", []):
		if t.get("kind", "") == "hamlet": continue
		var c := Vector2(t.center[0], t.center[-1])
		var best := Vector2.INF
		for o: Dictionary in land.get("outfalls", []):
			var p := Vector2(o.pos[0], o.pos[2])
			if p.distance_to(c) < float(t.get("radius", 300.0)) + 900.0 and p.distance_to(c) < best.distance_to(c): best = p
		if best == Vector2.INF: continue
		for i in 40:
			var a := i * 2.4
			var q := best + Vector2(cos(a), sin(a)) * (55.0 + i * 5.0)
			if _free(q) and _free(q + Vector2(24, 0)):
				for k in 2:
					var w := q + Vector2(24.0 * k, 0)
					var x := Transform3D(Basis(Vector3.UP, a), Vector3(w.x, World.height_at(w.x, w.y), w.y))
					_put("tank", x); _put("tank_water", x)
					if OS.get_cmdline_user_args().has("--water_info"): print("water TANK ", x.origin)
				break

func _free(q: Vector2) -> bool:
	var u := (q + Vector2.ONE * World.HALF) / World.SIZE
	if u.x < 0.0 or u.y < 0.0 or u.x >= 1.0 or u.y >= 1.0: return false
	if World.normal_at(q.x, q.y).y < 0.9985 or World.water_level_at(q.x, q.y) > -900.0: return false
	var l := World.land_a.get_pixelv(Vector2i(u * World.land_a.get_width()))
	return World.land_b.get_pixelv(Vector2i(u * World.land_b.get_width())).a < 0.3 and l.r > 0.35 and l.b > 0.3 and World.aux.get_pixelv(Vector2i(u * World.aux.get_width())).a < 0.15

# ---- models, unit size: pipe radius 1, water level 0
func _mesh(f: Callable) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	f.call(s)
	s.generate_normals()
	return s.commit()

static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col := Color.WHITE) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		s.set_color(col); s.add_vertex(p)

static func _box(s: SurfaceTool, x: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for n: Basis in [Basis(), Basis(Vector3.UP, PI), Basis(Vector3.UP, PI / 2), Basis(Vector3.UP, -PI / 2), Basis(Vector3.RIGHT, PI / 2), Basis(Vector3.RIGHT, -PI / 2)]:
		var q := []
		for p: Vector3 in [Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]: q.append(x * ((n * p) * h))
		_quad(s, q[0], q[1], q[2], q[3])

## A wall with a round opening, wings and a cap. For outfalls the pipe sits higher and sticks out.
func _head(outfall: bool) -> ArrayMesh:
	var cy := 1.7 if outfall else 0.35
	var top := 3.3 if outfall else 2.1
	return _mesh(func(s: SurfaceTool) -> void:
		var n := 16
		var ring := []; var frame := []
		for i in n + 1:
			var d := Vector2.from_angle(i * TAU / n)
			ring.append(Vector3(d.x, cy + d.y, 0.25))
			var k := minf(2.3 / maxf(absf(d.x), 0.001), ((top - cy) if d.y > 0.0 else (cy + 1.6)) / maxf(absf(d.y), 0.001))
			frame.append(Vector3(d.x * k, cy + d.y * k, 0.25))
		var deep := Vector3(0, 0, -2.2)
		for i in n:
			# The wall face runs clockwise seen from the front, as Godot wants it.
			_quad(s, frame[i + 1], frame[i], ring[i], ring[i + 1])
			_quad(s, ring[i], ring[i + 1], ring[i + 1] + deep, ring[i] + deep, Color(0.35, 0.35, 0.35))
			_quad(s, ring[i + 1] + deep, ring[i] + deep, Vector3(0, cy, -1.95), Vector3(0, cy, -1.95), Color(0.03, 0.03, 0.03))
			if outfall:
				var o := Vector3(0, 0, 0.7); var c := Vector3(0, cy, 0.25)
				var a: Vector3 = (ring[i] - c) * 1.18 + c; var b: Vector3 = (ring[i + 1] - c) * 1.18 + c
				_quad(s, b, a, a + o, b + o)
				_quad(s, b + o, a + o, ring[i] + o, ring[i + 1] + o)
				_quad(s, ring[i] + o, ring[i + 1] + o, ring[i + 1], ring[i], Color(0.5, 0.5, 0.5))
		_box(s, Transform3D(Basis(), Vector3(0, top + 0.12, 0.1)), Vector3(5.0, 0.3, 0.75))
		for q: float in [-1.0, 1.0]:
			_box(s, Transform3D(Basis(Vector3.UP, q * 0.75), Vector3(q * 3.1, top * 0.5 - 0.95, 0.95)), Vector3(0.35, top + 1.0, 2.6))
		if outfall: _box(s, Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, -0.35, 1.7)), Vector3(4.2, 0.4, 3.2)))

## Water that arcs out of the pipe. UV = across, metres along; COLOR.r = 1.
func _spill() -> ArrayMesh:
	return _mesh(func(s: SurfaceTool) -> void:
		var old := []
		for i in 9:
			var t := i / 8.0
			var w := lerpf(0.72, 0.95, t)
			var row := []
			for k in 5:
				var u := k * 0.5 - 1.0
				row.append([Vector3(u * w, maxf(1.0 - 1.1 * t * t, -0.03) + 0.22 * u * u * (1.0 - t), 0.1 + t * 2.4), Vector2(u, t * 3.0)])
			if i > 0:
				for k in 4:
					for q: Array in [old[k], old[k + 1], row[k + 1], old[k], row[k + 1], row[k]]:
						s.set_color(Color(1, 0, 0)); s.set_uv(q[1]); s.add_vertex(q[0])
			old = row)

func _flat(w: float, l: float) -> ArrayMesh:
	return _mesh(func(s: SurfaceTool) -> void:
		for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			s.set_uv(q); s.add_vertex(Vector3(q.x * w * 0.5, 0.08, q.y * l)))

func _disc(r: float, y: float) -> ArrayMesh:
	return _mesh(func(s: SurfaceTool) -> void:
		for i in 32:
			for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(i * TAU / 32), Vector2.from_angle((i + 1) * TAU / 32)]:
				s.set_color(Color(0, 0, 0)); s.set_uv(q); s.add_vertex(Vector3(q.x * r, y, q.y * r)))

func _tank() -> ArrayMesh:
	return _mesh(func(s: SurfaceTool) -> void:
		var up := Vector3(0, 1.3, 0); var dn := Vector3(0, -1.5, 0)
		for i in 32:
			var a := Vector2.from_angle(i * TAU / 32); var b := Vector2.from_angle((i + 1) * TAU / 32)
			var p := Vector3(a.x, 0, a.y); var q := Vector3(b.x, 0, b.y)
			_quad(s, p * 9.0 + up, q * 9.0 + up, q * 9.0 + dn, p * 9.0 + dn)
			_quad(s, p * 8.6 + up, q * 8.6 + up, q * 9.0 + up, p * 9.0 + up)
			_quad(s, q * 8.6 + up, p * 8.6 + up, p * 8.6, q * 8.6, Color(0.45, 0.47, 0.42))
		_box(s, Transform3D(Basis(), Vector3(4.4, 1.55, 0)), Vector3(9.0, 0.18, 0.9))
		_box(s, Transform3D(Basis(), Vector3(0, 1.1, 0)), Vector3(1.4, 1.6, 1.4)))
