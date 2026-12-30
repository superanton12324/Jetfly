extends Node3D
## The ground of the air base: paving, lamps, parked and moving things. Everything is placed by data/layout.json (tools/layout.py).
const DIR := "res://airbase/"
const CHUNK := 200.0
const JET_UP := 1.945        # height of the parked jet's origin above the paving
const FLEET := {"halberd": 2.32, "mastiff": 2.22, "hornbill": 1.8, "marmalade": 3.95}      # the same for the other aircraft
const Mats := preload("res://fleet/plane_materials.gd")
## How far each prop is drawn (metres). Others: 700.
const REACH := {"jet": 6000.0, "transport": 9000.0, "helicopter": 4000.0, "container_a": 3500.0, "container_b": 3500.0, "container_c": 3500.0,
	"blast_wall": 3000.0, "mast": 5000.0, "antenna": 9000.0, "beacon": 6000.0, "fuel_truck": 2500.0, "fire_truck": 2500.0, "truck": 2500.0, "car": 2000.0,
	"fence": 900.0, "street": 1500.0, "flagpole": 2000.0, "windsock": 3000.0, "cone": 250.0, "extinguisher": 250.0, "crew_a": 500.0, "crew_b": 500.0,
	"lamp_edge": 350.0, "lamp_taxi": 250.0, "ladder": 600.0, "crate": 900.0, "approach_bar": 1500.0, "jeep": 1800.0,
	"halberd": 5000.0, "mastiff": 5000.0, "hornbill": 3500.0, "marmalade": 9000.0, "launcher": 3000.0, "radar_truck": 3000.0, "berm": 4000.0}
const SMALL := ["cone", "extinguisher", "lamp_edge", "lamp_taxi", "fence", "street", "antenna"]   # no shadow

var layout: Dictionary
var night := -1.0
var prop_mat: ShaderMaterial
var _meshes := {}
var _floods: Array[SpotLight3D] = []
var _movers: Array[Dictionary] = []
var _walkers: Array[Dictionary] = []
var _props: Node3D
var _tick := 0.0
var _jet_up := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "data/layout.json"))
	prop_mat = _material("prop", {"noise_tex": "noise"})
	_ground()
	_lamps()
	_load_models()
	_place()
	_cloths()
	_solids()
	_floodlights()
	_routes()
	if ResourceLoader.exists(DIR + "buildings/buildings.tscn"):
		add_child(load(DIR + "buildings/buildings.tscn").instantiate())
	Settings.changed.connect(func(k: String, _v: Variant) -> void:
		if k == "quality": _quality())
	_quality()

func _material(shader: String, textures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	for k: String in textures:
		m.set_shader_parameter(k, load(DIR + "data/%s.res" % textures[k]))
	return m

# ---------- ground ----------
func _ground() -> void:
	var m: Dictionary = layout.map
	var mat := _material("ground", {"paved_tex": "paved", "zones_tex": "zones", "cells_tex": "cells", "segs_tex": "segs", "asphalt_tex": "asphalt",
		"concrete_tex": "concrete", "macro_tex": "macro", "noise_tex": "noise", "glyph_tex": "glyphs"})
	mat.set_shader_parameter("map_rect", Vector4(m.x0, m.z0, m.w * m.px, m.h * m.px))
	mat.set_shader_parameter("map_range", m.range)
	mat.set_shader_parameter("cell_size", m.cell)
	# Tiles of 40 m, only where something is paved, in blocks that can be culled.
	var blocks := {}
	for t: Array in layout.tiles:
		var k := Vector2i(floori(t[0] / 640.0), floori(t[1] / 640.0))
		if not blocks.has(k):
			blocks[k] = PackedVector3Array()
		var a := Vector3(t[0], 0, t[1]); var b := a + Vector3(40, 0, 0); var c := a + Vector3(40, 0, 40); var d := a + Vector3(0, 0, 40)
		blocks[k].append_array(PackedVector3Array([a, b, c, a, c, d]))
	var holder := Node3D.new()
	holder.name = "Ground"
	holder.position.y = 40.05
	add_child(holder)
	for k: Vector2i in blocks:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = blocks[k]
		var n := PackedVector3Array()
		n.resize(blocks[k].size())
		n.fill(Vector3.UP)
		arr[Mesh.ARRAY_NORMAL] = n
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

# ---------- lamps ----------
func _lamps() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.mesh.size = Vector2(2, 2)
	mm.instance_count = layout.lights.size()
	for i in layout.lights.size():
		var l: Array = layout.lights[i]
		var a := deg_to_rad(l[4])
		# Yaw 0 shines to +z, towards a pilot who lands on heading 360.
		var dir := Vector2(sin(a), cos(a)) if int(l[0]) != 8 else Vector2(sin(a), -cos(a))
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(l[1], 40.05 + l[2], l[3])))
		mm.set_instance_custom_data(i, Color(l[0] / 32.0, l[5] / 4.0 if int(l[0]) == 6 else l[5], dir.x * 0.5 + 0.5, dir.y * 0.5 + 0.5))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Lamps"
	mi.multimesh = mm
	mi.material_override = _material("lights")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1000, 30, -2500), Vector3(3000, 100, 5000))
	add_child(mi)

func _floodlights() -> void:
	for m: Array in layout.masts:
		var a := deg_to_rad(m[2])
		var s := SpotLight3D.new()
		s.light_color = Color(1.0, 0.86, 0.68)
		s.spot_range = 200.0
		s.spot_angle = 74.0
		s.spot_attenuation = 0.7
		s.light_specular = 0.5
		s.distance_fade_enabled = true
		s.distance_fade_begin = 3500.0
		s.distance_fade_length = 1500.0
		s.visible = false
		add_child(s)
		var from := Vector3(m[0], 64.0, m[1])
		s.look_at_from_position(from, from + Vector3(sin(a) * 75.0, -24.0, -cos(a) * 75.0))
		_floods.append(s)

# ---------- models ----------
func _load_models() -> void:
	# The textured jet from jet/ brings its own materials; the plain one here is the stand-in.
	_jet_up = JET_UP if ResourceLoader.exists("res://jet/jet_parked.glb") else 0.0
	for f in ["models/props.glb", "models/jet_parked.glb"]:
		if not ResourceLoader.exists(DIR + f) or (_jet_up > 0.0 and f.contains("jet")):
			continue
		var n: Node = load(DIR + f).instantiate()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(m.name)] = m.mesh
		n.free()
	if _jet_up > 0.0: _meshes["jet"] = JetParked.shared_mesh()
	_meshes["fence"] = _fence_mesh()
	for id: String in FLEET:
		var path := "res://city/data/liner.res" if id == "marmalade" else DIR + "models/%s_parked.res" % id
		if not ResourceLoader.exists(path): continue
		var mesh: ArrayMesh = load(path).duplicate()
		for i in mesh.get_surface_count():
			var n := mesh.surface_get_name(i)
			mesh.surface_set_material(i, Mats.skin(id, true) if n == "fl_skin" else (Mats.glass() if n == "fl_glass" else Mats.detail()))
		_meshes[id] = mesh

func _fence_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector2 in [Vector2(-12, 0), Vector2(12, 0), Vector2(12, 2.95), Vector2(-12, 0), Vector2(12, 2.95), Vector2(-12, 2.95)]:
		st.set_uv(Vector2(v.x + 12.0, v.y))
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3(v.x, v.y, 0))
	return st.commit()

func _place() -> void:
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	var fence := _material("fence")
	for kind: String in layout.props:
		if not _meshes.has(kind):
			continue
		var chunks := {}
		var size := CHUNK if REACH.get(kind, 700.0) < 1600.0 else CHUNK * 3.0
		for p: Array in layout.props[kind]:
			var k := Vector2i(floori(p[0] / size), floori(p[1] / size))
			if not chunks.has(k):
				chunks[k] = []
			# Yaw is a compass heading, except for the fence where it follows the run.
			var b := Basis(Vector3.UP, -deg_to_rad(p[2]))
			chunks[k].append(Transform3D(b, Vector3(p[0], 40.05 + p[3] + (_jet_up if kind == "jet" else float(FLEET.get(kind, 0.0))), p[1])))
		for k: Vector2i in chunks:
			var list: Array = chunks[k]
			var mid := Vector3.ZERO
			for t: Transform3D in list:
				mid += t.origin / list.size()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _meshes[kind]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - mid))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = mid
			mi.material_override = _surface(kind, fence)
			mi.set_meta("reach", REACH.get(kind, 700.0) + size * 0.5)
			if kind in SMALL:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_props.add_child(mi)

func _surface(kind: String, fence: Material = null) -> Material:
	if (kind == "jet" and _jet_up > 0.0) or FLEET.has(kind): return null
	return fence if kind == "fence" else prop_mat

func _quality() -> void:
	var f: float = [0.45, 0.7, 1.0, 1.4][clampi(int(Settings.get_value("quality")), 0, 3)]
	for m: GeometryInstance3D in _props.get_children():
		m.visibility_range_end = m.get_meta("reach") * f

func _cloths() -> void:
	for k in ["windsock", "flagpole"]:
		var is_flag: bool = k == "flagpole"
		var mat := _material("cloth")
		mat.set_shader_parameter("flag", is_flag)
		var mesh := _flag_mesh() if is_flag else _sock_mesh()
		for p: Array in layout.props.get(k, []):
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.position = Vector3(p[0], 40.05 + (10.9 if is_flag else 6.0), p[1])
			mi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 8, 10))
			mi.visibility_range_end = 3000.0
			add_child(mi)

func _grid(nx: int, ny: int, f: Callable) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx:
		for j in ny:
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := Vector2(float(i + o.x) / nx, float(j + o.y) / ny)
				st.set_uv(Vector2(u.y, u.x))
				st.add_vertex(f.call(u))
	st.index()
	st.generate_normals()
	return st.commit()

func _sock_mesh() -> Mesh:
	return _grid(14, 14, func(u: Vector2) -> Vector3:
		var r := lerpf(0.45, 0.20, u.x)
		return Vector3(0.15 + u.x * 3.6, sin(u.y * TAU) * r, cos(u.y * TAU) * r))

func _flag_mesh() -> Mesh:
	return _grid(20, 8, func(u: Vector2) -> Vector3: return Vector3(0.06 + u.x * 2.7, -u.y * 1.8, 0.0))

func _solids() -> void:
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.add_to_group("solid")
	add_child(body)
	for s: Array in layout.solids:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(s[2], s[3], s[4])
		c.position = Vector3(s[0], 40.0 + s[3] * 0.5, s[1])
		c.rotation.y = -deg_to_rad(s[5])
		body.add_child(c)

# ---------- traffic ----------
func _routes() -> void:
	for r: Dictionary in layout.routes:
		if not _meshes.has(r.kind):
			continue
		var c := Curve3D.new()
		c.bake_interval = 2.0
		for p: Array in r.pts:
			c.add_point(Vector3(p[0], 40.05, p[1]))
		for i in int(r.count):
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			body.add_to_group("solid")
			var mi := MeshInstance3D.new()
			mi.mesh = _meshes[r.kind]
			mi.material_override = _surface(r.kind)
			if r.kind == "jet": mi.position.y = _jet_up
			mi.visibility_range_end = REACH.get(r.kind, 2000.0)
			body.add_child(mi)
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			var box: AABB = mi.mesh.get_aabb()
			cs.shape.size = box.size * Vector3(0.7, 0.8, 0.9)
			cs.position = box.get_center() + mi.position
			body.add_child(cs)
			add_child(body)
			_movers.append({"node": body, "curve": c, "speed": float(r.speed), "v": float(r.speed), "at": float(r.gap) * i, "wheelbase": 5.0 if r.kind == "jet" else 3.0})
	_drive(0.0)
	_squads()

func _drive(d: float) -> void:
	var jet_pos := Vector3(1e6, 0, 0)
	if is_instance_valid(Game.jet) and Game.jet.get("state"):
		jet_pos = Game.jet.state.position
	for m: Dictionary in _movers:
		var n: Node3D = m.node
		var c: Curve3D = m.curve
		# Everybody stops for a jet that is close and in front.
		var to := jet_pos - n.position
		var block: bool = to.length_squared() < 6400.0 and to.dot(-n.basis.z) > -5.0
		m.v = move_toward(m.v, 0.0 if block else m.speed, d * 4.0)
		m.at = fposmod(m.at + m.v * d, c.get_baked_length())
		var p := c.sample_baked(m.at, true)
		var q := c.sample_baked(fposmod(m.at + m.wheelbase, c.get_baked_length()), true)
		if p.distance_squared_to(q) > 0.01:
			n.transform = Transform3D(Basis.looking_at(q - p), p)

## People who march on the parade ground, run round the track or jog along the hangars.
func _squads() -> void:
	var mat := _material("march", {"noise_tex": "noise"})
	for r: Dictionary in layout.get("squads", []):
		var c := Curve3D.new()
		c.bake_interval = 1.0
		for p: Array in r.pts: c.add_point(Vector3(p[0], 40.06, p[1]))
		c.add_point(c.get_point_position(0))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes["crew_b"]
		mm.instance_count = int(r.rows * r.cols)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Squad"
		mi.multimesh = mm
		mi.material_override = mat
		var box := AABB(c.get_point_position(0), Vector3.ZERO)
		for i in c.point_count: box = box.expand(c.get_point_position(i))
		mi.custom_aabb = box.grow(4.0)
		mi.visibility_range_end = 900.0
		add_child(mi)
		_walkers.append({"mm": mm, "curve": c, "speed": float(r.speed), "at": float(r.get("at", 0.0)), "rows": int(r.rows), "cols": int(r.cols), "gap": r.gap, "mid": box.get_center(), "reach": 900.0 + box.size.length() * 0.5})

func _march(d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for w: Dictionary in _walkers:
		w.at = fposmod(w.at + w.speed * d, w.curve.get_baked_length())
		if cam.global_position.distance_to(w.mid) > w.reach: continue
		var c: Curve3D = w.curve
		var run: bool = w.speed > 2.0
		for i in w.rows:
			var s := fposmod(w.at - i * w.gap[0], c.get_baked_length())
			var p := c.sample_baked(s, true)
			var f := (c.sample_baked(fposmod(s + 1.2, c.get_baked_length()), true) - p).normalized()
			if f.is_zero_approx(): continue
			var b := Basis.looking_at(f)
			for j in w.cols:
				var k: int = i * w.cols + j
				w.mm.set_instance_transform(k, Transform3D(b, p + b.x * (j - (w.cols - 1) * 0.5) * w.gap[1]))
				# In step when they march; everybody has a rhythm of their own when they run.
				w.mm.set_instance_custom_data(k, Color(fposmod(w.at / (2.6 if run else 1.5) + (k * 0.37 if run else 0.0), 1.0), 0.75 if run else 0.42, 0, 0))

func _process(d: float) -> void:
	_drive(d)
	_march(d)
	_tick -= d
	if _tick > 0.0:
		return
	_tick = 0.25
	var now := _night_now()
	if absf(now - night) > 0.004:
		night = now
		for s in _floods:
			s.visible = night > 0.03
			s.light_energy = 70.0 * night

## Same curve as g_night in sky/, but the masts come on at sunset. Without a sky the clock decides.
func _night_now() -> float:
	var sky := get_tree().get_first_node_in_group("sky")
	if sky and sky.has_method("sun_at"):
		var el := rad_to_deg(asin(sky.sun_at(sky.tod).y))
		return maxf(smoothstep(-3.0, -10.0, el), 0.5 * smoothstep(2.0, -3.0, el))
	var h: float = Settings.get_value("time_of_day")
	return clampf(maxf(smoothstep(17.4, 18.8, h), 1.0 - smoothstep(5.2, 6.6, h)), 0.0, 1.0)
