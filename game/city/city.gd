extends Node3D
## Brasswick. Everything was placed by build/bake.py + bake.gd; here it becomes meshes and MultiMeshes with distance limits, collision and light.
const CENTRE := Vector3(-4000, 0, 12400)
const SCALE := [0.6, 0.8, 1.0, 1.3]
const DETAILS := 1150.0      # ledges, parapets, plant rooms' pipes
const REACH := {"lamp": 900, "signal": 420, "tank": 1700, "ac": 600, "vent": 350, "duct": 700, "cooler": 1300, "planter": 700, "escape": 950, "stoop": 500, "awning": 650, "marquee": 1500, "roofsign": 3500, "billboard": 2600, "screen": 6000,
	"container": 4500, "carpark": 1100, "helipad": 2600, "crane": 15000, "boxship": 15000, "liner": 15000, "ferry": 9000, "tug": 4000, "barge": 7000, "yacht": 2500, "heli": 2000}
const CARS := ["sedan", "suv", "taxi", "van", "bus", "truck"]
const CAR_NEAR := 260.0
const CAR_FAR := 1500.0
const CAR_PARKED := 850.0
const LIT := [[0.0, 0.24], [2.0, 0.16], [4.5, 0.13], [6.5, 0.32], [9.0, 0.3], [16.5, 0.45], [18.5, 0.55], [21.0, 0.44], [23.0, 0.31], [24.0, 0.24]]
var sun := preload("res://city/sun.gd").new()
var mats := {}
var places := {}
var _ranged := []
var _mats := []      # [material, parameter, value at quality 2]
var _lit := -1.0
var _shared := {}      # parameters of all shaders of the city
var _skip := ""
var _models := {}
var _first := true
var _dark := true
var _lamps: Array[Node3D] = []      # glow cards and head lights

func _ready() -> void:
	name = "City"
	if not FileAccess.file_exists("res://city/data/places.bin"): return
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cityskip="): _skip = a      # test only
	var f := FileAccess.open_compressed("res://city/data/places.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD); places = bytes_to_var(f.get_buffer(f.get_length())); f.close()
	var lib: Dictionary = (load("res://city/data/meshes.res") as Resource).get_meta("lib"); _models = lib.model
	_maps(); _materials()
	if not "mass" in _skip: _houses(lib.city)
	if not "ground" in _skip: _ground()
	if not "props" in _skip: _things()
	if not "solid" in _skip: _solid()
	if not "trees" in _skip: _trees()
	if not "life" in _skip and ResourceLoader.exists("res://city/life.gd"):
		var l: Node3D = load("res://city/life.gd").new(); l.setup(self); add_child(l)
	Settings.changed.connect(func(k, _v): if k == "quality": _quality())
	_quality()

func _exit_tree() -> void: sun.free_gpu()

func _maps() -> void:
	var g: Array = places.ground; var w := int(g[0]); var h := int(g[1])
	var f := FileAccess.open_compressed("res://city/data/maps.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var gi := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, f.get_buffer(w * h * 4)); var hi := Image.create_from_data(w, h, false, Image.FORMAT_RH, f.get_buffer(w * h * 2)); f.close()
	hi.generate_mipmaps(); var ht := ImageTexture.create_from_image(hi); var gt := ImageTexture.create_from_image(gi)
	sun.size = Vector2i(w, h); sun.setup(ht)
	_shared = {"city_sun": sun.tex, "city_height": ht, "ground": gt, "place": gt, "flat_height": ht}
	for t in ["albedo", "normal", "macro"]: _shared["tex_" + t] = load("res://landmarks/tex/%s.res" % t)
	if ResourceLoader.exists("res://city/data/signs.res"): _shared.signs = load("res://city/data/signs.res")

func mat(shader: String, own := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://city/%s.gdshader" % shader)
	for k: String in _shared: m.set_shader_parameter(k, _shared[k])
	for k: String in own: m.set_shader_parameter(k, own[k])
	_mats.append([m, "", 0.0]); return m

func _materials() -> void:
	mats.facade = mat("facade")
	var t := {"a": [], "b": [], "c": [], "d": [], "e": [], "f": [], "g": []}
	for i in 40:
		var s: Dictionary = places.styles[mini(i, places.styles.size() - 1)]
		for k: String in t: t[k].append(Vector4(s[k][0], s[k][1], s[k][2], s[k][3]))
	var names := {"a": "s_wall", "b": "s_bay", "c": "s_deep", "d": "s_span", "e": "s_glass", "f": "s_trim", "g": "s_pane"}
	for k: String in t: mats.facade.set_shader_parameter(names[k], PackedVector4Array(t[k]))
	mats.ground = mat("ground"); mats.edge = mat("ground", {"edge": true}); mats.glow = mat("glow"); mats.beams = mat("beams")
	_mats.append([mats.glow, "reach", 15000.0]); _mats.append([mats.beams, "reach", 4500.0])

func prop_mat(reach: float, moving := false) -> ShaderMaterial:
	var k := "%s%d" % ["t" if moving else "p", int(reach)]
	if not mats.has(k): mats[k] = mat("traffic" if moving else "prop"); _mats.append([mats[k], "reach", reach])
	return mats[k]

func _quality() -> void:
	var f: float = SCALE[clampi(int(Settings.get_value("quality")), 0, 3)]
	for e: Array in _ranged:
		if is_instance_valid(e[0]): e[0].visibility_range_begin = e[1] * f; e[0].visibility_range_end = e[2] * f + e[3]
	for m: Array in _mats: if m[1] != "": m[0].set_shader_parameter(m[1], m[2] * f)

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if cam.global_position.distance_to(CENTRE) < 22000.0:
		sun.update(_sun_dir(), _first or Shot.active)
		if sun.ready_ and _first: _first = false; for m: Array in _mats: m[0].set_shader_parameter("sun_ready", 1.0)
	var h := float(Settings.get_value("time_of_day")); var l := 0.2
	for i in LIT.size() - 1:
		if h >= LIT[i][0] and h <= LIT[i + 1][0]: l = remap(h, LIT[i][0], LIT[i + 1][0], LIT[i][1], LIT[i + 1][1])
	var dark := _sun_dir().y < 0.3 or h < 6.0 or h > 18.0      # by day no lamp is seen, so none is drawn
	if dark != _dark:
		_dark = dark
		for g: Node3D in _lamps: g.visible = dark
	if absf(l - _lit) > 0.01: _lit = l; mats.facade.set_shader_parameter("lit_share", l)

func _sun_dir() -> Vector3:
	for n in get_parent().get_children():      # the light the terrain follows: sun by day, moon by night
		if n.get("_sun") is DirectionalLight3D: return n._sun.global_basis.z.normalized()
	return Vector3(0.4, 0.6, 0.3).normalized()

func range_(g: GeometryInstance3D, start: float, end: float, rad: float) -> void: _ranged.append([g, maxf(start - rad, 0.0), end, rad])

func _houses(list: Array) -> void:
	var paint := prop_mat(40000.0)
	for c: Array in list:
		var g := MeshInstance3D.new(); g.mesh = c[2]; g.position = c[1]; var fac: bool = c[0] in ["f", "d"]; var big: bool = c[0] in ["f", "g"]
		g.material_override = mats.facade if fac else paint
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big and not "shadow" in _skip else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not big: range_(g, 0.0, DETAILS if c[0] == "d" else 2200.0, 380.0)
		add_child(g)

func mm(mesh: Mesh, m: Material, data: PackedFloat32Array, at: Vector3, start: float, end: float, shadow := false, grow := 0.0) -> MultiMeshInstance3D:
	var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.use_custom_data = true; x.mesh = mesh; x.instance_count = data.size() / 16; x.buffer = data
	var g := MultiMeshInstance3D.new(); g.multimesh = x; g.material_override = m; g.position = at; g.extra_cull_margin = grow
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	range_(g, start, end, x.get_aabb().size.length() * 0.5 + x.get_aabb().get_center().length()); add_child(g); return g

func _join(kind: String, names: Array) -> Dictionary:      # one MultiMesh for several models in a cell
	var o := {}
	for e: Array in places.mm:
		if e[0] == kind and e[1] in names: var k: Vector3 = e[2]; if not o.has(k): o[k] = PackedFloat32Array()
		if e[0] == kind and e[1] in names: o[e[2]].append_array(e[3])
	return o

func _things() -> void:
	for e: Array in places.mm:
		if (e[1] + "!") in _skip or (e[0] + "!") in _skip: continue
		match e[0]:
			"prop":
				var r := float(REACH.get(e[1], 800)); var car: bool = e[1] in CARS
				mm(_models[e[1]], prop_mat(CAR_NEAR if car else r), e[3], e[2], 0.0, CAR_NEAR if car else r, e[1] in ["crane", "liner", "boxship", "tank"])
			"car": mm(_models[e[1]], prop_mat(CAR_NEAR + 40.0, true), e[3], e[2], 0.0, CAR_NEAR + 40.0, false, 240.0)
			"glow": _lamps.append(mm(_card(), mats.glow, e[3], e[2], 0.0, 15000.0, false, 60.0))
	if "far!" in _skip: return
	var far := _join("prop", CARS)
	for k: Vector3 in far: mm(_models.car_far, prop_mat(CAR_PARKED), far[k], k, CAR_NEAR * 0.93, CAR_PARKED)      # parked ones end sooner than the traffic
	far = _join("car", CARS)
	for k: Vector3 in far: mm(_models.car_far, prop_mat(CAR_FAR + 40.0, true), far[k], k, CAR_NEAR * 0.93, CAR_FAR, false, 240.0); _lamps.append(mm(_beam(), mats.beams, far[k], k, 0.0, 4500.0, false, 260.0))

static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	if not uv2.is_empty(): a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
var _c1: ArrayMesh
var _c2: ArrayMesh
func _card() -> ArrayMesh:
	if not _c1: _c1 = _mesh([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [], [0, 1, 2, 0, 2, 3])
	return _c1
func _beam() -> ArrayMesh:
	if not _c2:
		var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array()
		for s in [1.0, -1.0]: for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(Vector3(s * 2.4, q.x, q.y)); u.append(q); w.append(Vector2(s, 0))
		_c2 = _mesh(v, u, w, [0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	return _c2

func _ground() -> void:
	for e in 2:
		var cells := {}
		for t: Vector2 in places.tiles[e]:
			var k := Vector2i(floori(t.x / 1024.0), floori(t.y / 1024.0)); if not cells.has(k): cells[k] = []
			cells[k].append(t)
		for k: Vector2i in cells:
			var v := PackedVector3Array(); var ix := PackedInt32Array(); var n := PackedVector3Array(); var at := Vector3(k.x * 1024.0 + 512.0, 6.05, k.y * 1024.0 + 512.0)
			for t: Vector2 in cells[k]:
				var b := v.size(); var p := Vector3(t.x, 6.05, t.y) - at
				v.append_array([p, p + Vector3(32, 0, 0), p + Vector3(32, 0, 32), p + Vector3(0, 0, 32)]); ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3]); for i in 4: n.append(Vector3.UP)
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var g := MeshInstance3D.new(); g.mesh = m; g.material_override = mats.edge if e else mats.ground; g.position = at; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)

## One static body for each 512 m, built before it enters the world.
func _solid() -> void:
	for k: Vector2i in places.solid:
		var b := StaticBody3D.new(); b.add_to_group("solid"); b.position = Vector3(k.x * 512.0 + 256.0, 0, k.y * 512.0 + 256.0); var d: PackedFloat32Array = places.solid[k][0]
		for i in range(0, d.size(), 7):
			var x := BoxShape3D.new(); x.size = Vector3(d[i + 3], d[i + 4], d[i + 5]).abs().max(Vector3.ONE * 0.1); var id := b.create_shape_owner(b); b.shape_owner_add_shape(id, x)
			b.shape_owner_set_transform(id, Transform3D(Basis(Vector3.UP, d[i + 6]), Vector3(d[i], d[i + 1], d[i + 2]) - b.position))
		for h: PackedVector3Array in places.solid[k][1]:
			for i in h.size(): h[i] -= b.position
			var x := ConvexPolygonShape3D.new(); x.points = h; var id := b.create_shape_owner(b); b.shape_owner_add_shape(id, x)
		add_child(b)

## Street trees borrow the pictures and light of vegetation/, as settlements does.
func _trees() -> void:
	var veg: Node = null
	for n in get_parent().get_children(): if n.get("_mats") is Array and n.get("_spec") is PackedVector4Array: veg = n
	if veg == null or veg._mats.is_empty(): return
	var tm := []
	for i in 2:
		var m := ShaderMaterial.new(); m.shader = load("res://settlements/%s.gdshader" % ["tree_near", "tree_card"][i])
		for k in ["leaf_a", "leaf_n", "imp_a", "imp_n", "species", "noise_tex"]: m.set_shader_parameter(k, veg._mats[i].get_shader_parameter(k))
		tm.append(m); _mats.append([m, "swap", 130.0]); _mats.append([m, "reach", 6000.0])
	var species: Array = JSON.parse_string(FileAccess.get_file_as_string("res://vegetation/data/species.json")).species; var ids := []
	for s in ["oak", "beech", "birch", "maple_red"]: for i in species.size(): if species[i].name == s: ids.append(i)
	var all: ArrayMesh = load("res://vegetation/data/plants.res"); var one := {}
	var card := _mesh([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [], [0, 2, 1, 0, 3, 2])
	for e: Array in places.mm:
		if e[0] != "tree": continue
		var by := {}
		for i in range(0, e[3].size(), 16):
			var s: int = ids[int(e[3][i + 12] + 0.5)]; var r: float = e[3][i + 13]; if not by.has(s): by[s] = PackedFloat32Array()
			var row: PackedFloat32Array = e[3].slice(i, i + 16); var g := floorf(82.0 + 34.0 * r); row[12] = floorf(g * 0.95) + g * 256.0 + floorf(g * 0.9) * 65536.0; row[13] = 0.0; row[14] = 1.0; row[15] = s; by[s].append_array(row)
		for s: int in by:
			if not one.has(s): var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all.surface_get_arrays(species.size() + s)); one[s] = m
			mm(one[s], tm[0], by[s], e[2], 0.0, 150.0); mm(card, tm[1], by[s], e[2], 0.0, 6000.0, false, 20.0)
