extends Node3D
## Trees, bushes, grass and loose rocks. A compute shader (scatter.glsl) places everything anew each frame straight into
## two indirect MultiMeshes, so nothing is streamed and the main thread does almost no work.
const DIR := "res://vegetation/"
const Trees := preload("res://vegetation/tree_query.gd")
const N := 38                       # kinds of plants and rocks, order as in build/models.py
const NEAR_CAP := 400
const MID_CAP := 3000
# By quality: distance where the forest starts to thin, where it ends, last mesh distance, far cards, shadow cards, grass radius, tufts, small plants.
const Q := [
	[1000.0, 2100.0, 130.0, 60000, 9000, 0.0, 1, 320.0],
	[1300.0, 2700.0, 180.0, 100000, 18000, 60.0, 9000, 520.0],
	[1600.0, 3300.0, 230.0, 150000, 30000, 95.0, 20000, 760.0],
	[2100.0, 4200.0, 330.0, 230000, 48000, 130.0, 36000, 1000.0],
]
const REACH := {"palm_a": 3000, "palm_b": 2400, "joshua": 1700, "cactus": 1300, "dead": 1800, "bush": 760, "sage": 480, "reed": 520,
	"boulder_a": 900, "boulder_b": 900, "spire": 3000, "krumm": 760, "log": 600, "drift": 420, "fruit": 1000, "sapling": 900, "beach": 760, "scree": 760, "slab": 900}
const HARD_STUFF := ["boulder_a", "boulder_b", "spire", "cactus", "dead", "log", "drift", "scree", "slab"]

var _mats: Array[ShaderMaterial] = []
var _mesh: ArrayMesh
var _shadow_mesh: ArrayMesh
var _mm := RID(); var _mm_s := RID()
var _inst := RID(); var _inst_s := RID()
var _paved: Texture2D
var _paved_rect := Vector4(0, 0, 0.001, 0.001)
var _spec := PackedVector4Array()
var _q := 2
var _frame := 0
var _gpu := {}                      # only touched on the render thread
var _tiles := 0
var _grass_tiles := 0
var _small_tiles := 0
var _small_first := 0
var _aabb_at := Vector3.INF
var _sun: DirectionalLight3D
var _sun_wait := 0.0
var _keep := []
var _shadow_reach := -1.0

func _ready() -> void:
	process_priority = 1001        # after everything that moves the camera
	process_mode = Node.PROCESS_MODE_ALWAYS
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "data/species.json"))
	for s: Dictionary in info.species:
		_spec.append(Vector4(s.w, s.hh, REACH.get(s.name, 9000), 0.0 if s.name in HARD_STUFF else 0.85))
	_spec.resize(48)
	var tex := {}
	for k in ["leaf_a", "leaf_n", "imp_a", "imp_n"]:
		tex[k] = (load(DIR + "data/%s.res" % k) as Resource).make()
	for f in ["plant", "impostor", "shadow"]:
		var m := ShaderMaterial.new()
		m.shader = load(DIR + f + ".gdshader")
		for k: String in tex: m.set_shader_parameter(k, tex[k])
		m.set_shader_parameter("species", _spec)
		if f != "shadow": m.set_shader_parameter("noise_tex", load("res://terrain/tex/noise.res"))
		_mats.append(m)
	_mesh = (load(DIR + "data/plants.res") as ArrayMesh).duplicate()
	for i in _mesh.get_surface_count(): _mesh.surface_set_material(i, _mats[0])
	_card(_mesh, _mats[1])
	_tuft(_mesh, _mats[0])
	_shadow_mesh = ArrayMesh.new()
	_card(_shadow_mesh, _mats[2])
	if ResourceLoader.exists("res://airbase/data/paved.res"):
		var lay: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://airbase/data/layout.json"))
		if lay is Dictionary and lay.has("map"):
			_paved = load("res://airbase/data/paved.res")
			_paved_rect = Vector4(lay.map.x0, lay.map.z0, lay.map.w * lay.map.px, lay.map.h * lay.map.px)
	Settings.changed.connect(func(k, _v): if k == "quality": _build())
	_build()

func _exit_tree() -> void:
	_clear()

func _clear() -> void:
	var g := _gpu
	_gpu = {}
	RenderingServer.call_on_render_thread(func():
		var rd := RenderingServer.get_rendering_device()
		for k in ["pipe", "pipe2", "shader", "shader2", "counts", "limits", "tiles", "info", "clamp", "wrap"]:
			if g.has(k): rd.free_rid(g[k]))
	for r in [_inst, _inst_s, _mm, _mm_s]:
		if r.is_valid(): RenderingServer.free_rid(r)
	_inst = RID(); _inst_s = RID(); _mm = RID(); _mm_s = RID()

static func _arrays(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> Array:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	return a

func _card(m: ArrayMesh, mat: Material) -> void:
	var v := PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(v, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedInt32Array([0, 2, 1, 0, 3, 2])))
	m.surface_set_material(m.get_surface_count() - 1, mat)

func _tuft(m: ArrayMesh, mat: Material) -> void:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var n := PackedVector3Array(); var t := PackedFloat32Array(); var c := PackedColorArray(); var u2 := PackedVector2Array()
	for k in 3:
		var a := k * PI / 3.0
		var x := Vector3(cos(a), 0, sin(a)) * 0.5; var o := Vector3(-sin(a), 0, cos(a)) * 0.12
		var b := v.size()
		v.append_array([o - x, o + x, o + x + Vector3(0, 0.8, 0), o - x + Vector3(0, 0.8, 0)])
		uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		ix.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
		for i in 4:
			n.append(Vector3.UP); t.append_array([x.x * 2.0, 0, x.z * 2.0, 1.0])
			c.append(Color(0.55 if i < 2 else 1.0, 0.0 if i < 2 else 1.0, k * 0.3, 1)); u2.append(Vector2(255, 0))
	var arr := _arrays(v, uv, ix)
	arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TANGENT] = t; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV2] = u2
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, mat)

static func _spiral(radius: int) -> PackedInt32Array:
	# Tiles sorted from near to far, so that near plants are drawn first and the lists run full at the far end.
	var l := []
	for z in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var d := x * x + z * z
			if d <= radius * radius: l.append(Vector3i(d, x, z))
	l.sort()
	var out := PackedInt32Array()
	for e: Vector3i in l: out.append_array([e.y, e.z])
	return out

func _build() -> void:
	_clear()
	_q = clampi(int(Settings.get_value("quality")), 0, 3)
	var q: Array = Q[_q]
	var far_start := N * (NEAR_CAP + MID_CAP)
	var grass_start: int = far_start + q[3]
	var scen := get_world_3d().scenario
	for k in 2:
		var mm := RenderingServer.multimesh_create()
		RenderingServer.multimesh_set_mesh(mm, [_mesh, _shadow_mesh][k].get_rid())
		RenderingServer.multimesh_allocate_data(mm, [grass_start + q[6], q[4]][k], RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		RenderingServer.multimesh_set_physics_interpolated(mm, false)
		var r := RenderingServer.instance_create2(mm, scen)
		RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF if k == 0 else RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		RenderingServer.instance_set_ignore_culling(r, false)
		if k == 0:
			_mm = mm; _inst = r
			RenderingServer.instance_set_custom_aabb(r, AABB(Vector3(-20000, -500, -20000), Vector3(40000, 4500, 40000)))
		else:
			_mm_s = mm; _inst_s = r
	_aabb_at = Vector3.INF
	var tiles := _spiral(ceili(q[1] / 64.0) + 1)
	_tiles = tiles.size() / 2
	var gt := _spiral(ceili(q[5] / 7.2) + 1)
	_grass_tiles = gt.size() / 2 if q[5] > 0.0 else 0
	tiles.append_array(gt)
	var st := _spiral(ceili(q[7] / 32.0) + 1)
	_small_tiles = st.size() / 2
	_small_first = tiles.size() / 2
	tiles.append_array(st)
	var info := _spec.to_byte_array()
	info.append_array(PackedFloat32Array([q[0], q[1], q[2], [0.6, 0.8, 1.0, 1.3][_q]]).to_byte_array())
	info.append_array(PackedInt32Array([NEAR_CAP, N * NEAR_CAP, far_start, grass_start, MID_CAP, q[3], q[4], q[6]]).to_byte_array())
	info.append_array(PackedFloat32Array([_paved_rect.x, _paved_rect.y, _paved_rect.z, _paved_rect.w]).to_byte_array())
	for i in 8:
		var c: Vector3 = Trees.NO_GO[i] if i < Trees.NO_GO.size() else Vector3(1e6, 1e6, 0)
		info.append_array(PackedFloat32Array([c.x, c.y, c.z, 0.0]).to_byte_array())
	var lim := PackedInt32Array()
	for i in N: lim.append_array([NEAR_CAP, i * NEAR_CAP, 0, 0])
	for i in N: lim.append_array([MID_CAP, N * NEAR_CAP + i * MID_CAP, 0, 0])
	lim.append_array([q[3], far_start, 0, 0, q[4], 0, 0, 0, q[6], grass_start, 0, 0])
	lim.resize(512)
	var tex: Array[RID] = []
	for n in ["g_height", "g_water", "g_biome_a", "g_biome_b", "g_aux"]: tex.append(World.textures[n].get_rid())
	var noise: Texture2D = load("res://terrain/tex/noise.res")
	var land_b: Texture2D = World.textures["g_land_b"]
	if World.land_b.get_width() <= 4: land_b = ImageTexture.create_from_image(Trees.land_b())      # not made yet: only the landmarks' clear circles
	_keep = [noise, land_b]
	tex.append(noise.get_rid())
	tex.append(_paved.get_rid() if _paved else noise.get_rid())
	tex.append(World.textures["g_land_a"].get_rid())
	tex.append(land_b.get_rid())
	_gpu = {}
	RenderingServer.call_on_render_thread(_init_gpu.bind(_gpu, _mm, _mm_s, tiles.to_byte_array(), info, lim.to_byte_array(), tex))

static func _uniform(binding: int, type: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.binding = binding; u.uniform_type = type
	for i: RID in ids: u.add_id(i)
	return u

func _init_gpu(g: Dictionary, mm: RID, mm_s: RID, tiles: PackedByteArray, info: PackedByteArray, lim: PackedByteArray, tex: Array[RID]) -> void:
	var rd := RenderingServer.get_rendering_device()
	g.shader = rd.shader_create_from_spirv((load(DIR + "scatter.glsl") as RDShaderFile).get_spirv())
	g.shader2 = rd.shader_create_from_spirv((load(DIR + "finish.glsl") as RDShaderFile).get_spirv())
	g.pipe = rd.compute_pipeline_create(g.shader)
	g.pipe2 = rd.compute_pipeline_create(g.shader2)
	g.counts = rd.storage_buffer_create(512)
	g.limits = rd.storage_buffer_create(lim.size(), lim)
	g.tiles = rd.storage_buffer_create(tiles.size(), tiles)
	g.info = rd.storage_buffer_create(info.size(), info)
	for k in 2:
		var s := RDSamplerState.new()
		s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		if k == 1:
			s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		g[["clamp", "wrap"][k]] = rd.sampler_create(s)
	var B := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	var us: Array[RDUniform] = []
	for r: RID in [RenderingServer.multimesh_get_buffer_rd_rid(mm), RenderingServer.multimesh_get_buffer_rd_rid(mm_s), g.counts, g.tiles, g.info]:
		us.append(_uniform(us.size(), B, [r]))
	for i in tex.size():
		us.append(_uniform(5 + i, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [g.wrap if i == 5 else g.clamp, RenderingServer.texture_get_rd_texture(tex[i])]))
	g.uset = rd.uniform_set_create(us, g.shader, 0)
	var u2: Array[RDUniform] = []
	for r: RID in [g.counts, g.limits, RenderingServer.multimesh_get_command_buffer_rd_rid(mm), RenderingServer.multimesh_get_command_buffer_rd_rid(mm_s)]:
		u2.append(_uniform(u2.size(), B, [r]))
	g.uset2 = rd.uniform_set_create(u2, g.shader2, 0)
	g.ready = true

var off := false                    # tests: hide everything
var cpu_us := 0                     # tests: time spent in the last _process
func _process(d: float) -> void:
	var t0 := Time.get_ticks_usec()
	_update(d)
	cpu_us = Time.get_ticks_usec() - t0

func _update(d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.projection != Camera3D.PROJECTION_PERSPECTIVE: return
	_frame += 1
	for i in 2: _mats[i].set_shader_parameter("frame", float(_frame % 16))
	var x := cam.get_global_transform_interpolated()
	var p := x.origin
	var pr := cam.get_camera_projection()
	var tx := 1.03 / pr.x.x; var ty := 1.03 / pr.y.y
	var pc := PackedFloat32Array([p.x, p.y, p.z, 0.0])
	for v: Vector3 in [Vector3(-1, 0, -tx), Vector3(1, 0, -tx), Vector3(0, -1, -ty), Vector3(0, 1, -ty)]:
		var n := (x.basis * v).normalized()
		pc.append_array([n.x, n.y, n.z, -n.dot(p)])
	_find_sun(d)
	var sd := Vector3.UP; var reach := 0.0
	if _sun and _sun.shadow_enabled:
		sd = _sun.global_basis.z
		reach = _sun.directional_shadow_max_distance if sd.y > 0.02 else 0.0
	pc.append_array([sd.x, sd.y, sd.z, reach])
	# No grass seen from high up: it is smaller than a pixel.
	var grass := Q[_q][5] as float
	var agl := p.y - World.height_at(clampf(p.x, -16380, 16380), clampf(p.z, -16380, 16380))
	if agl > grass * 0.8: grass = 0.0
	pc.append_array([grass, Q[_q][7], 0, 0])
	var high: bool = off or agl > Q[_q][1] * 1.02
	RenderingServer.instance_set_visible(_inst, not high)
	if p.distance_to(_aabb_at) > 60.0 or absf(reach - _shadow_reach) > 1.0:
		_aabb_at = p; _shadow_reach = reach
		var r := reach + 80.0
		var g := p.y - agl
		RenderingServer.instance_set_custom_aabb(_inst_s, AABB(Vector3(p.x - r, minf(g, p.y) - 250.0, p.z - r), Vector3(2.0 * r, 600.0, 2.0 * r)))
	RenderingServer.instance_set_visible(_inst_s, reach > 0.0 and agl < reach and not off)
	if not high:
		RenderingServer.call_on_render_thread(_scatter.bind(_gpu, pc.to_byte_array(), [[0, 0, _tiles], [2, _small_first, _small_tiles if agl < Q[_q][7] else 0], [1, _tiles, _grass_tiles if grass > 0.0 else 0]]))

func _find_sun(d: float) -> void:
	_sun_wait -= d
	if _sun_wait > 0.0 and is_instance_valid(_sun): return
	if _sun_wait > 0.0 and _frame > 5: return
	_sun_wait = 1.0
	_sun = null
	for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if l.is_visible_in_tree() and (_sun == null or l.light_energy > _sun.light_energy): _sun = l

func _scatter(g: Dictionary, pc: PackedByteArray, passes: Array) -> void:
	if not g.has("ready"): return
	var rd := RenderingServer.get_rendering_device()
	rd.buffer_clear(g.counts, 0, 512)
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, g.pipe)
	rd.compute_list_bind_uniform_set(l, g.uset, 0)
	for k: Array in passes:
		var n: int = k[2]
		if n == 0: continue
		var b := pc + PackedInt32Array([k[0], k[1], n, 0]).to_byte_array()
		rd.compute_list_set_push_constant(l, b, b.size())
		rd.compute_list_dispatch(l, n, 1, 1)
	rd.compute_list_add_barrier(l)
	rd.compute_list_bind_compute_pipeline(l, g.pipe2)
	rd.compute_list_bind_uniform_set(l, g.uset2, 0)
	var b2 := PackedInt32Array([2 * N + 2, 2 * N + 1, 2 * N + 2, 0]).to_byte_array()
	rd.compute_list_set_push_constant(l, b2, b2.size())
	rd.compute_list_dispatch(l, 1, 1, 1)
	rd.compute_list_end()
	if want_counts:
		want_counts = false
		var c := rd.buffer_get_data(g.counts).to_int32_array()
		print("VEG near ", c.slice(0, N), " mid ", c.slice(N, 2 * N), " far ", c[2 * N], " shadow ", c[2 * N + 1], " grass ", c[2 * N + 2])
var want_counts := false            # tests: print the list lengths once
