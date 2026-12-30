extends Node3D
## The ground: a clipmap of fixed grids around the camera. Grid positions come from one uniform, not from the
## node transforms, so the snapping gives no false motion vectors. The transforms only serve culling.
const LEVELS := 9
const CELL := 2.0
const HALF_CELLS: Array[int] = [64, 88, 112, 160]   # by quality, half a level's width in cells
const AGL_K := 1.1                                   # height above ground counts as distance

# Copies of the shader with some regions only, see REGIONS in the shader. The last one knows them all.
# Bits: 1 grassland, 2 mountains, 4 desert, 8 canyon, 16 tropics, 32 fjord, 64 volcano, 128 autumn.
const KINDS: Array[int] = [1, 1 | 2, 1 | 4 | 8, 2 | 32, 1 | 16 | 64, 1 | 2 | 128, 1 | 2 | 4 | 8, 1 | 2 | 16 | 32, 255]

var _mat := ShaderMaterial.new()                     # knows all regions
var _mats: Array[ShaderMaterial] = []                # one for each of KINDS, then the same for far away
var _regions: Array[PackedByteArray] = []            # region bits on grids of 128, 64, 32 ... cells
var _kind: Array = []                                # [level][16] the material in use
var _light := preload("res://terrain/terrain_light.gd").new()
var _meshes: Array[ArrayMesh] = []
var _inst: Array = []        # [level][16] RIDs, 4 of them in the middle
var _snap: Array[Vector2] = []
var _finest := -1
var _half := 0
var _sun: DirectionalLight3D
var _look_for_sun := 0.0
var _frames := 0

# The tiles live on the server only, so hiding the node has to be passed on.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		for l in _inst:
			for r in l: RenderingServer.instance_set_layer_mask(r, 1 if is_visible_in_tree() else 0)

func _ready() -> void:
	process_priority = 1000    # after everything that moves the camera
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mats = make_mats(preload("res://terrain/terrain.gdshader").code)
	_mat = _mats[KINDS.size() - 1]
	_map_regions()
	set_param("det_a", (load("res://terrain/tex/detail_a.res") as Resource).make())
	set_param("det_b", (load("res://terrain/tex/detail_b.res") as Resource).make())
	set_param("noise_tex", preload("res://terrain/tex/noise.res"))
	var b: Dictionary = World.layout.base
	set_param("base_rect", Vector4(b.center[0], b.center[1], b.flat_half[0], b.flat_half[1]))
	_light.setup(World._keep[0])
	set_param("slope_tex", _light.slope_tex)
	set_param("height_soft", _light.soft_tex)
	Settings.changed.connect(func(k, _v): if k == "quality": _build())
	_build()

func set_param(key: String, v: Variant) -> void:
	for m in _mats: m.set_shader_parameter(key, v)

static func make_mats(code: String) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for k in KINDS + KINDS.map(func(b): return b | 256):
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = code.replace("#define REGIONS 255", "#define REGIONS %d" % k)
		out.append(m)
	return out

## Which regions can show in each 256 m cell. The shader shifts the borders by up to 330 m, hence the two cells around.
func _map_regions() -> void:
	const N := 128
	var a := World.biome_a.duplicate() as Image; var b := World.biome_b.duplicate() as Image
	a.resize(N * 2, N * 2, Image.INTERPOLATE_BILINEAR); b.resize(N * 2, N * 2, Image.INTERPOLATE_BILINEAR)
	var da := a.get_data(); var db := b.get_data()
	var raw := PackedByteArray(); raw.resize(N * N)
	for i in N * N * 4:
		var sum := 0; var bits := 0
		for c in 4: sum += da[i * 4 + c] * da[i * 4 + c] + db[i * 4 + c] * db[i * 4 + c]
		for c in 4:
			if da[i * 4 + c] * da[i * 4 + c] * 60 > sum: bits |= 1 << c
			if db[i * 4 + c] * db[i * 4 + c] * 60 > sum: bits |= 16 << c
		raw[(i / (N * 2) / 2) * N + (i % (N * 2)) / 2] |= bits
	var wide := PackedByteArray(); wide.resize(N * N)
	for z in N:
		for x in N:
			var bits := 0
			for v in range(maxi(z - 2, 0), mini(z + 3, N)):
				for u in range(maxi(x - 2, 0), mini(x + 3, N)): bits |= raw[v * N + u]
			wide[z * N + x] = bits
	_regions = [wide]
	var n := N
	while n > 1:
		var f := _regions[-1]; var h := PackedByteArray()
		n /= 2
		h.resize(n * n)
		for i in n * n:
			var j := (i / n) * 4 * n + (i % n) * 2
			h[i] = f[j] | f[j + 1] | f[j + 2 * n] | f[j + 2 * n + 1]
		_regions.append(h)

## Gives the tiles of a level the smallest shader that knows all their regions.
func _choose(l: int) -> void:
	var c := CELL * (1 << l); var w := _half / 2 * c
	var g := 0      # grid where a tile covers about 5 x 5 cells
	while g < 7 and 1024.0 * (1 << g) < w: g += 1
	var n := 128 >> g; var size := 256.0 * (1 << g)
	for i in 16:
		var from := _snap[l] + Vector2(i % 4 - 2, i / 4 - 2) * w
		var p := ((from + Vector2(-c, -c) + Vector2(16384, 16384)) / size).floor(); var q := ((from + Vector2(w + c, w + c) + Vector2(16384, 16384)) / size).floor()
		var bits := 0
		for z in range(clampi(int(p.y), 0, n - 1), clampi(int(q.y), 0, n - 1) + 1):
			for x in range(clampi(int(p.x), 0, n - 1), clampi(int(q.x), 0, n - 1) + 1): bits |= _regions[g][z * n + x]
		var k := 0
		while bits & ~KINDS[k]: k += 1
		if l >= 4: k += KINDS.size()
		if k != _kind[l][i]:
			_kind[l][i] = k
			RenderingServer.instance_geometry_set_material_override(_inst[l][i], _mats[k].get_rid())

func _exit_tree() -> void:
	_clear()
	_light.free_gpu()

func _clear() -> void:
	for l in _inst:
		for r in l: RenderingServer.free_rid(r)
	_inst.clear()
	_snap.clear()
	_kind.clear()

func _build() -> void:
	_clear()
	var q := clampi(int(Settings.get_value("quality")), 0, 3)
	_half = HALF_CELLS[q]
	set_param("half_cells", float(_half))
	set_param("quality", q)
	_meshes.clear()
	for i in 16:
		_meshes.append(_tile(i))
	var scen := get_world_3d().scenario
	for l in LEVELS:
		var row := []
		for i in 16:
			var r := RenderingServer.instance_create2(_meshes[i].get_rid(), scen)
			RenderingServer.instance_geometry_set_material_override(r, _mat.get_rid())
			RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
			RenderingServer.instance_set_visible(r, false)
			row.append(r)
		_inst.append(row)
		var none := PackedInt32Array(); none.resize(16); none.fill(-1)
		_kind.append(none)
		_snap.append(Vector2.INF)
	_finest = -1

static func _is_middle(i: int) -> bool:
	return (i % 4 == 1 or i % 4 == 2) and (i / 4 == 1 or i / 4 == 2)

## One of 4 x 4 tiles of a level, in cells. Ring tiles reach one cell inwards, where they lie exactly
## on the finer level's outer edge, so no gap can show.
func _tile(i: int) -> ArrayMesh:
	var w := _half / 2
	var x0 := (i % 4 - 2) * w; var z0 := (i / 4 - 2) * w
	var x1 := x0 + w; var z1 := z0 + w
	if not _is_middle(i):
		if x1 == -w: x1 += 1
		if x0 == w: x0 -= 1
		if z1 == -w: z1 += 1
		if z0 == w: z0 -= 1
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	var n := x1 - x0 + 1
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			v.append(Vector3(x, 0, z))
	for z in z1 - z0:
		for x in x1 - x0:
			var a := z * n + x
			ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])   # diagonal from (0,0) to (1,1)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(x0 - 1, -600, z0 - 1), Vector3(x1 - x0 + 2, 4000, z1 - z0 + 2))
	return m

func _process(d: float) -> void:
	_follow_sun(d)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.get_global_transform_interpolated().origin
	var agl := maxf(p.y - World.surface_at(clampf(p.x, -16380, 16380), clampf(p.z, -16380, 16380)), 0.0)
	set_param("cam", Vector4(p.x, p.y, p.z, agl * AGL_K))
	var finest := 0
	while finest < LEVELS - 1 and agl * AGL_K > _half * CELL * (1 << finest):
		finest += 1
	for l in LEVELS:
		var c := CELL * (1 << l)
		var s := ((Vector2(p.x, p.z) / (2.0 * c)) + Vector2(0.5, 0.5)).floor() * 2.0 * c
		if s != _snap[l]:
			_snap[l] = s
			var x := Transform3D(Basis.from_scale(Vector3(c, 1, c)), Vector3(s.x, 0, s.y))
			for r in _inst[l]: RenderingServer.instance_set_transform(r, x)
			_choose(l)
		if finest != _finest:
			for i in 16:
				RenderingServer.instance_set_visible(_inst[l][i], l > finest or (l == finest))
				if l > finest and _is_middle(i): RenderingServer.instance_set_visible(_inst[l][i], false)
				if l < finest: RenderingServer.instance_set_visible(_inst[l][i], false)
	_finest = finest

func _follow_sun(d: float) -> void:
	_look_for_sun -= d
	if _look_for_sun <= 0.0 or not is_instance_valid(_sun):
		_look_for_sun = 1.0
		_sun = null
		for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			if l.is_visible_in_tree() and (_sun == null or l.light_energy > _sun.light_energy): _sun = l
	_frames += 1
	if _frames == 3:     # the texture exists on the GPU by now
		RenderingServer.global_shader_parameter_set("g_sun_vis", _light.sun_tex)
	if _sun: _light.update(_sun.global_basis.z, _frames < 20)
