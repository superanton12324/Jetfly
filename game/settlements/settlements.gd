extends Node3D
## Towns, farms, roads' furniture and traffic. Everything was placed by bake.tscn (baked.bin); here it becomes MultiMeshes with distance limits.
const Kit := preload("res://settlements/kit.gd")
const NEAR := 520.0              # real models until here, simple shapes beyond (quality 2)
const DETAIL := 180.0            # window frames, rails, sills
const SMALL_SHADOW := 90.0
const HOUSE_SHADOW := 450.0
const SCALE := [0.6, 0.8, 1.0, 1.25]
# How far each prop is drawn; the rest 520 m.
const REACH := {"mast": 750, "garden_set": 260, "graves_s": 350, "port_crane": 6000, "quay": 5000, "pier": 2500, "wood_pole": 1300, "lamp_post": 800, "boat_fish": 2500, "boat_sail": 2500, "boat_small": 1500, "container": 1800, "terrace": 1400, "hedge": 460, "stone_wall": 380,
	"plank_fence": 320, "pool": 1500, "lorry": 1200, "bale": 900, "bales": 1000, "shed": 480, "playground": 900, "cow": 800, "cow_b": 800, "sheep": 700, "tractor": 900, "trailer": 900, "car_a": 480, "car_b": 480, "van": 500, "pickup": 480, "beds": 300, "letterbox": 250, "picket": 170}
# too small or too flat for a shadow anyone would miss
const NO_SHADOW := ["letterbox", "beds", "pool", "sign_town", "sign_round", "picket", "graves_s", "field_fence", "gate", "garden_set", "bale", "pier", "sheep"]
const LIT := [[0.0, 0.17], [2.0, 0.09], [4.5, 0.08], [6.5, 0.34], [9.0, 0.2], [17.0, 0.3], [20.0, 0.42], [22.0, 0.32], [24.0, 0.17]]
var K: Kit
var _shadows := true
var _no := PackedStringArray()      # test only: -- --no=hedge,villa leaves models out
var _ranged := []                # [node, start, end]
var _mats := []                  # [material, parameter, value at quality 2]
var _by_reach := {}
var _night := -1.0

func _ready() -> void:
	name = "Settlements"
	var path := "res://settlements/baked.bin"
	if not FileAccess.file_exists(path): return
	var o: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(path))
	K = Kit.new()
	_mats = [[K.mats.far, "start", NEAR], [K.mats.far, "reach", 11000.0], [K.mats.glow, "reach", 14000.0], [K.mats.pool, "reach", 4500.0], [K.mats.wire, "reach", 3500.0], [K.mats.patch, "reach", 5000.0], [K.mats.vehicle, "reach", 1600.0], [K.mats.glow_moving, "reach", 9000.0]]
	var skip := ""      # test only: -- --skip=far,trees
	for a in OS.get_cmdline_user_args(): if a.begins_with("--skip="): skip = a
	_shadows = not "shadows" in skip
	for a in OS.get_cmdline_user_args(): if a.begins_with("--no="): _no = a.substr(5).split(",")
	for part in ["instances", "far", "lights", "patches", "trees", "solid"]:
		if not part in skip: call("_" + part, o)
	if not "lines" in skip: load("res://settlements/lines.gd").draw(self, o)
	if not "lines" in skip:
		var t: Node = load("res://settlements/traffic.gd").new(); t.setup(o, K); add_child(t)
	Settings.changed.connect(_on_setting)
	_quality()

func _on_setting(k, _v) -> void:
	if k == "quality": _quality()

func _quality() -> void:
	var f: float = SCALE[clampi(int(Settings.get_value("quality")), 0, 3)]
	for e: Array in _ranged:
		if is_instance_valid(e[0]):
			e[0].visibility_range_begin = e[1] * f; e[0].visibility_range_end = e[2] * f
	for m: Array in _mats: m[0].set_shader_parameter(m[1], m[2] * f)

func _process(_d: float) -> void:
	# share of rooms with light through the day
	var h := float(Settings.get_value("time_of_day")); var s := 0.1
	for i in LIT.size() - 1:
		if h >= LIT[i][0] and h <= LIT[i + 1][0]: s = remap(h, LIT[i][0], LIT[i + 1][0], LIT[i][1], LIT[i + 1][1])
	if absf(s - _night) > 0.01:
		_night = s
		for k in ["building", "far", "vehicle"]: K.mats[k].set_shader_parameter("lit_share", s)
		for m in _by_reach.values(): m.set_shader_parameter("lit_share", s)

## The building material with its own distance; end: size at the far end (1 = just stays until it is swapped).
func solid_mat(reach: float, end := 0.0) -> ShaderMaterial:
	var key := Vector2(reach, end)
	if not _by_reach.has(key):
		var m: ShaderMaterial = K.mat("building")
		m.set_shader_parameter("end_scale", end)
		_by_reach[key] = m
		_mats.append([m, "reach", reach])
	return _by_reach[key]

func add_mm(mesh: Mesh, mat: Material, data: PackedFloat32Array, start: float, end: float, shadow: bool, box := AABB()) -> MultiMeshInstance3D:
	data = data.duplicate()      # arrays come by reference; the same places are used for several meshes
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = data.size() / 16
	var mid := Vector3.ZERO; var n := mm.instance_count
	if box.size == Vector3.ZERO:
		var lo := Vector3.INF; var hi := -Vector3.INF
		for i in range(0, data.size(), 16):
			var p := Vector3(data[i + 3], data[i + 7], data[i + 11]); lo = lo.min(p); hi = hi.max(p)
		mid = (lo + hi) * 0.5
		for i in range(0, data.size(), 16): data[i + 3] -= mid.x; data[i + 7] -= mid.y; data[i + 11] -= mid.z
	mm.buffer = data
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.material_override = mat
	g.position = mid
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if box.size != Vector3.ZERO: g.custom_aabb = box
	var rad := (mm.get_aabb().size.length() if box.size == Vector3.ZERO else box.size.length()) * 0.5
	_ranged.append([g, maxf(start - rad, 0.0), end + rad])
	add_child(g)
	return g

func _instances(o: Dictionary) -> void:
	for cell in o.inst:
		for id: String in o.inst[cell]:
			if id in _no: continue
			var d: PackedFloat32Array = o.inst[cell][id]
			var ms: Array = K.meshes(id)
			var is_house: bool = K.meta(id).has("far") and not REACH.has(id)
			var end: float = NEAR if is_house else float(REACH.get(id, 280 if id.begins_with("sign") else 420))
			var big: bool = end > 1000.0
			var g := add_mm(ms[0], solid_mat(end, 0.93 if is_house else 0.0), d, 0.0, end, big and not id in NO_SHADOW)
			if not big and _shadows and not id in NO_SHADOW:      # small things: a shadow close by only
				var sh := MultiMeshInstance3D.new()
				sh.multimesh = g.multimesh; sh.material_override = g.material_override; sh.position = g.position
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				_ranged.append([sh, 0.0, (HOUSE_SHADOW if is_house else SMALL_SHADOW) + g.multimesh.get_aabb().size.length() * 0.5]); add_child(sh)
			if id == "mast": add_mm(K.meshes("mast_far")[0], solid_mat(6500.0), d, 700.0, 6500.0, false)
			if ms[1]: add_mm(ms[1], solid_mat(minf(DETAIL, end), 0.985), d, 0.0, minf(DETAIL, end), false)

func _far(o: Dictionary) -> void:
	var shapes := [_unit(0), _unit(1), _unit(2), _unit(1)]
	for cell in o.far:
		for kind: int in o.far[cell]:
			add_mm(shapes[kind], K.mats.far, o.far[cell][kind], NEAR * 0.8, 11000.0, false)

## Unit shape: 0 saddle roof, 1 flat, 2 hip.
func _unit(kind: int) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var face := func(p: Array, nn: Vector3, id: float) -> void:
		var b := v.size()
		var out: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		for q in p: v.append(q); n.append(nn); uv.append(Vector2(id, 0))
		var flip := out.dot(nn) > 0.0        # Godot's front faces run clockwise
		for i in range(1, p.size() - 1): ix.append_array([b, b + i + 1, b + i] if flip else [b, b + i, b + i + 1])
	for s in [-0.5, 0.5]:
		face.call([Vector3(s, 0, -0.5), Vector3(s, 0, 0.5), Vector3(s, 1, 0.5), Vector3(s, 1, -0.5)], Vector3(s * 2, 0, 0), 0.0)
		face.call([Vector3(-0.5, 0, s), Vector3(0.5, 0, s), Vector3(0.5, 1, s), Vector3(-0.5, 1, s)], Vector3(0, 0, s * 2), 1.0)
		if kind == 0:
			face.call([Vector3(-0.5, 1, s), Vector3(0.5, 1, s), Vector3(0, 2, s)], Vector3(0, 0, s * 2), 1.0)
			face.call([Vector3(s, 1, -0.5), Vector3(s, 1, 0.5), Vector3(0, 2, 0.5), Vector3(0, 2, -0.5)], Vector3(s * 2, 0.5, 0), 2.0)
		elif kind == 2:
			var a := 0.12
			face.call([Vector3(s, 1, -0.5), Vector3(s, 1, 0.5), Vector3(0, 2, a), Vector3(0, 2, -a)], Vector3(s * 2, 0.5, 0), 2.0)
			face.call([Vector3(-0.5, 1, s), Vector3(0.5, 1, s), Vector3(0, 2, a * s * 2)], Vector3(0, 0.5, s * 2), 2.0)
	if kind == 1: face.call([Vector3(-0.5, 1, -0.5), Vector3(0.5, 1, -0.5), Vector3(0.5, 1, 0.5), Vector3(-0.5, 1, 0.5)], Vector3.UP, 2.0)
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _quad(size: float, flat: bool) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var s := size * 0.5
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-s, 0, -s), Vector3(s, 0, -s), Vector3(s, 0, s), Vector3(-s, 0, s)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var u := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_TEX_UV] = u if flat else PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]); a[Mesh.ARRAY_TEX_UV2] = u
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _lights(o: Dictionary) -> void:
	var q := _quad(0.2, false); var p := _quad(1.0, true)
	for cell in o.glow: add_mm(q, K.mats.glow, o.glow[cell][0], 0.0, 14000.0, false)
	for cell in o.pool: add_mm(p, K.mats.pool, o.pool[cell][0], 0.0, 4500.0, false)

func _patches(o: Dictionary) -> void:
	for cell: Vector2i in o.patch:
		var P: Array = o.patch[cell]
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = P[0]; a[Mesh.ARRAY_NORMAL] = P[1]; a[Mesh.ARRAY_TEX_UV] = P[2]; a[Mesh.ARRAY_TEX_UV2] = P[3]; a[Mesh.ARRAY_COLOR] = P[4]; a[Mesh.ARRAY_INDEX] = P[5]
		add_mesh(a, K.mats.patch, Vector3(cell.x * 1024.0, 0, cell.y * 1024.0), 5000.0, false)

func add_mesh(a: Array, mat: Material, at: Vector3, end: float, shadow: bool) -> MeshInstance3D:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var g := MeshInstance3D.new()
	g.mesh = m; g.material_override = mat; g.position = at
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ranged.append([g, 0.0, end + m.get_aabb().size.length() * 0.5])
	add_child(g)
	return g

## Garden trees borrow the meshes, pictures and light of vegetation/.
func _trees(o: Dictionary) -> void:
	var veg: Node = null
	for n in get_parent().get_children():
		if n.get("_mats") is Array and n.get("_spec") is PackedVector4Array: veg = n
	if veg == null or veg._mats.is_empty(): return
	var mats := []
	for i in 2:
		var m := ShaderMaterial.new(); m.shader = load("res://settlements/%s.gdshader" % ["tree_near", "tree_card"][i])
		for k in ["leaf_a", "leaf_n", "imp_a", "imp_n", "species", "noise_tex"]: m.set_shader_parameter(k, veg._mats[i].get_shader_parameter(k))
		mats.append(m); _mats.append([m, "swap", 130.0]); _mats.append([m, "reach", 5500.0])
	var card := _card(); var N: int = (JSON.parse_string(FileAccess.get_file_as_string("res://vegetation/data/species.json")).species as Array).size()
	var all: ArrayMesh = load("res://vegetation/data/plants.res"); var one := {}
	for cell in o.trees:
		for s: int in o.trees[cell]:
			var d: PackedFloat32Array = o.trees[cell][s]
			if not one.has(s):
				var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all.surface_get_arrays(N + s)); one[s] = m
			add_mm(one[s], mats[0], d, 0.0, 150.0, false)
			var g := add_mm(card, mats[1], d, 0.0, 5500.0, false)
			g.extra_cull_margin = 20.0

func _card() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## One static body for each square kilometre. Shapes go in before the body enters the world, so the physics engine builds each body once.
func _solid(o: Dictionary) -> void:
	for cell in o.solid:
		var b := StaticBody3D.new()
		b.add_to_group("solid")
		b.position = Vector3(cell.x * 1024.0 + 512.0, 0, cell.y * 1024.0 + 512.0)
		for s: Array in o.solid[cell]:
			var x := BoxShape3D.new(); x.size = Vector3(s[3], s[4], s[5]).max(Vector3.ONE * 0.1)
			var id := b.create_shape_owner(b)
			b.shape_owner_add_shape(id, x)
			b.shape_owner_set_transform(id, Transform3D(Basis(Vector3.UP, s[6]), Vector3(s[0], s[1], s[2]) - b.position))
		add_child(b)
