extends CompositorEffect
## All GPU work of the sky: air tables, cloud field, haze volume, cloud march and the pass that lays both over the picture.
## sky.gd fills in the plain variables; everything with an underscore runs on the render thread.
const TILE := 24576.0
const FIELD := Vector3i(512, 512, 64)
const LIGHT := Vector3i(256, 256, 32)
const SKIP := Vector3i(128, 128, 16)
const PANO := Vector2i(512, 256)
const SHADOW := 1024
const F16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT

# Set by sky.gd each frame.
var sun := Vector4(0, 1, 0, 9); var moon := Vector4(0, -1, 0, 0); var key := Vector4(0, 1, 0, 9)
var air := Vector4(1, 0.015, 0.6, 0.2)
var glow := Vector4.ZERO; var flash := Vector4.ZERO
var rain := 0.0; var dark := 0.0; var valley := 0.0; var valley_depth := 90.0
var cirrus := 0.3; var drift := Vector3.ZERO; var clock := 0.0
var detail := 0.62; var fog := 0.0; var shower := 0.0; var wind := Vector2.ZERO; var reach := 48000.0; var fall := Vector4(0, 1, 0, 1)
var steps := 80; var divide := 2; var main_size := Vector2i.ZERO
var sun_vis: Texture2D
var instant := false              # finish all queued work at once
var quick := 0                    # frames left in which the sky map is renewed fast
# Read by sky.gd.
var front := {}; var back := {}   # weather settings of the two cloud fields
var blend := 0.0
var back_ready := false
var pano_round := 0
var shadow_map := PackedByteArray()

var sky_tex := Texture2DRD.new(); var pano_tex := Texture2DRD.new(); var shadow_tex := Texture2DRD.new()
var veil_tex := Texture2DRD.new(); var far_tex := Texture3DRD.new()

var _rd: RenderingDevice
var _shaders := {}; var _pipes := {}; var _sets := {}; var _own: Array[RID] = []; var _sized: Array[RID] = []
var _clamp: RID; var _wrap: RID; var _ubo: RID
var _t := {}                      # textures by name
var _slot := 0                    # which cloud field is in front
var _jobs: Array = []
var _shadow_row := SHADOW; var _pano_row := 0
var _size := Vector2i.ZERO; var _csize := Vector2i.ZERO; var _hist := false
var _prev_cam := Vector3.ZERO; var _prev_clip := Projection.IDENTITY; var _frame := 0
var _air_done := Vector4.ZERO; var _sky_key := []; var _light_key := Vector3.ZERO
var _height: RID; var _ready_gpu := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	RenderingServer.call_on_render_thread(_setup)

func _make(size: Vector3i, fmt: int, bag: Array[RID]) -> RID:
	var f := RDTextureFormat.new()
	f.width = size.x; f.height = size.y; f.depth = maxi(size.z, 1); f.format = fmt
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D if size.z > 0 else RenderingDevice.TEXTURE_TYPE_2D
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var r := _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(r, Color(0, 0, 0, 1), 0, 1, 0, 1)
	bag.append(r)
	return r

func _compile(id: String, file: String, swap := {}, define := "") -> void:
	var dir := "res://sky/gpu/"
	var body := FileAccess.get_file_as_string(dir + file)
	for k: String in swap: body = body.replace(k, swap[k])
	var s := RDShaderSource.new()
	s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	s.source_compute = "#version 450\n" + define + "\n" + FileAccess.get_file_as_string(dir + "common.comp") + "\n" + body
	var spirv := _rd.shader_compile_spirv_from_source(s)
	if spirv.compile_error_compute != "":
		push_error("sky shader %s: %s" % [id, spirv.compile_error_compute])
		return
	_shaders[id] = _rd.shader_create_from_spirv(spirv, id)
	_pipes[id] = _rd.compute_pipeline_create(_shaders[id])
	_own.append(_shaders[id])

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	for wrap in 2:
		var s := RDSamplerState.new()
		s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		var m := RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if wrap else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
		s.repeat_u = m; s.repeat_v = m; s.repeat_w = m
		var r := _rd.sampler_create(s)
		_own.append(r)
		if wrap: _wrap = r
		else: _clamp = r
	_ubo = _rd.uniform_buffer_create(_params(Projection.IDENTITY, Transform3D.IDENTITY).size())
	_own.append(_ubo)
	for n: String in ["transmittance", "multiscatter", "skyview", "noise", "shadow", "ambient", "floor", "haze", "clouds", "resolve", "composite", "cirrus"]:
		_compile(n, n + ".comp")
	_compile("pano", "clouds.comp", {}, "#define PANO")
	_compile("shape", "field.comp", {"FORMAT": "r8"})
	_compile("light", "field.comp", {"FORMAT": "rg16f"})
	if _pipes.size() < 15: return
	var R8 := RenderingDevice.DATA_FORMAT_R8_UNORM
	var RGBA8 := RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	_t.trans = _make(Vector3i(256, 64, 0), F16, _own)
	_t.multi = _make(Vector3i(32, 32, 0), F16, _own)
	_t.sky = _make(Vector3i(192, 160, 0), F16, _own)
	_t.ambient = _make(Vector3i(4, 1, 0), F16, _own)
	_t.pano = _make(Vector3i(PANO.x, PANO.y, 0), F16, _own)
	_t.shadow = _make(Vector3i(SHADOW, SHADOW, 0), R8, _own)
	_t.cirrus = _make(Vector3i(1024, 1024, 0), R8, _own)
	_t.floor = _make(Vector3i(256, 256, 0), F16, _own)
	_t.white = _make(Vector3i(1, 1, 0), F16, _own)
	_rd.texture_clear(_t.white, Color(1e4, 1e4, 1, 1), 0, 1, 0, 1)
	_t.haze = _make(Vector3i(112, 64, 48), F16, _own)
	_t.noise = _make(Vector3i(128, 128, 128), RGBA8, _own)
	_t.detail = _make(Vector3i(64, 64, 64), RGBA8, _own)
	for i in 2:
		_t["field%d" % i] = _make(FIELD, R8, _own)
		_t["skip%d" % i] = _make(SKIP, R8, _own)
		_t["light%d" % i] = _make(LIGHT, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, _own)
	_height = RenderingServer.texture_get_rd_texture(World.textures["g_height"].get_rid())
	_upload(Projection.IDENTITY, Transform3D.IDENTITY)
	_go("noise", [_t.noise], [], Vector3i(32, 32, 32), _ints([0, 0, 0, 0]))
	_go("noise", [_t.detail], [], Vector3i(16, 16, 16), _ints([1, 0, 0, 0]))
	_go("cirrus", [_t.cirrus], [_t.noise], Vector3i(128, 128, 1))
	var maps := [_height]
	for n: String in ["g_biome_a", "g_biome_b", "g_water", "g_land_b"]:
		maps.append(RenderingServer.texture_get_rd_texture(World.textures[n].get_rid()) if World.textures.has(n) else _t.white)
	_go("floor", [_t.floor], maps, Vector3i(32, 32, 1))
	sky_tex.texture_rd_rid = _t.sky
	pano_tex.texture_rd_rid = _t.pano
	shadow_tex.texture_rd_rid = _t.shadow
	far_tex.texture_rd_rid = _t.haze
	_ready_gpu = true

func _ints(a: Array) -> PackedByteArray: return PackedInt32Array(a).to_byte_array()

func _uniform(binding: int, type: int, id: RID) -> RDUniform:
	var u := RDUniform.new()
	u.binding = binding; u.uniform_type = type; u.add_id(id)
	return u

## Runs one shader. Images get the first bindings, textures follow; `gap` leaves bindings out in between.
func _go(id: String, images: Array, textures: Array, groups: Vector3i, push := PackedByteArray(), gap := 0) -> void:
	var k := [id, images, textures]
	var sets: Array = _sets.get(k, [])
	if sets.is_empty() or not _rd.uniform_set_is_valid(sets[1]):
		var u: Array[RDUniform] = []
		for i in images.size(): u.append(_uniform(i, RenderingDevice.UNIFORM_TYPE_IMAGE, images[i]))
		for i in textures.size(): u.append(_uniform(images.size() + gap + i, RenderingDevice.UNIFORM_TYPE_TEXTURE, textures[i]))
		var a: RID = sets[0] if not sets.is_empty() else _rd.uniform_set_create([
			_uniform(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, _ubo), _uniform(1, RenderingDevice.UNIFORM_TYPE_SAMPLER, _clamp),
			_uniform(2, RenderingDevice.UNIFORM_TYPE_SAMPLER, _wrap)], _shaders[id], 0)
		sets = [a, _rd.uniform_set_create(u, _shaders[id], 1)]
		_sets[k] = sets
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipes[id])
	_rd.compute_list_bind_uniform_set(l, sets[0], 0)
	_rd.compute_list_bind_uniform_set(l, sets[1], 1)
	if not push.is_empty(): _rd.compute_list_set_push_constant(l, push, push.size())
	_rd.compute_list_dispatch(l, groups.x, groups.y, groups.z)
	_rd.compute_list_end()

func _layer(w: Dictionary) -> Vector3:
	return Vector3(w.get("base", 1500.0), w.get("top", 2700.0), w.get("ext", 0.03))

func _params(proj: Projection, cam: Transform3D) -> PackedByteArray:
	var a := _layer(front); var b := _layer(back)
	var tx := 1.0 / proj.x.x if proj.x.x != 0.0 else 1.0
	var ty := 1.0 / proj.y.y if proj.y.y != 0.0 else 1.0
	var r := cam.basis.x * tx; var u := cam.basis.y * ty
	var f := -cam.basis.z + r * proj.z.x + u * proj.z.y
	var n := proj.w.z / (1.0 + proj.z.z) if _ready_gpu else 0.1
	var fr := proj.w.z / maxf(proj.z.z, 1e-9) if _ready_gpu else 1000.0
	var c: float = lerpf(front.get("shut", 0.0), back.get("shut", 0.0), blend)
	var moved := cam.origin - _prev_cam
	var weight := 0.0 if not _hist or moved.length() > 400.0 else 0.93
	var p := PackedFloat32Array([
		cam.origin.x, cam.origin.y, cam.origin.z, clock,
		sun.x, sun.y, sun.z, sun.w, moon.x, moon.y, moon.z, moon.w, key.x, key.y, key.z, key.w,
		air.x, air.y, air.z, air.w, a.x, a.y, a.z, cirrus, b.x, b.y, b.z, blend,
		drift.x, drift.y, drift.z, _frame % 64, _size.x, _size.y, _csize.x, _csize.y,
		glow.x, glow.y, glow.z, c, flash.x, flash.y, flash.z, flash.w,
		steps, reach, detail, weight, reach, rain, dark, World.SIZE, n, fr, valley, valley_depth,
		r.x, r.y, r.z, 0, u.x, u.y, u.z, 0, f.x, f.y, f.z, 0])
	for i in 4:
		var v: Vector4 = _prev_clip[i]
		p.append_array([v.x, v.y, v.z, v.w])
	p.append_array([moved.x, moved.y, moved.z, 1.0, fog, shower, wind.x, wind.y])
	return p.to_byte_array()

func _upload(proj: Projection, cam: Transform3D) -> void:
	var b := _params(proj, cam)
	_rd.buffer_update(_ubo, 0, b.size(), b)

## Asks for a new cloud field behind the current one.
func start_back(w: Dictionary) -> void:
	back = w; back_ready = false; blend = 0.0
	_jobs.append_array([["shape", 1, 0], ["skip", 1, 0], ["light", 1, 0]])

func swap_fields() -> void:
	front = back; _slot = 1 - _slot; blend = 0.0; back_ready = false
	# Light work under way for the old front is void; work on the new one goes on under its new place.
	_jobs = _jobs.filter(func(j): return j[1] == 1)
	for j in _jobs: j[1] = 0
	_shadow_row = 0

func _field_push(mode: int, slice: int, w: Dictionary) -> PackedByteArray:
	var p := _ints([mode, slice])
	p.append_array(PackedFloat32Array([w.base, w.top, w.cover, w.kind, w.ext, w.get("seed", 0.0)]).to_byte_array())
	return p

func _work() -> void:
	if front.is_empty(): return
	var k := Vector3(key.x, key.y, key.z)
	if k.distance_to(_light_key) > 0.004 and not _jobs.any(func(j): return j[0] == "light" and j[1] == 0):
		_light_key = k
		_jobs.append(["light", 0, 0])
		if back_ready: _jobs.append(["light", 1, 0])
	var budget := 1 << 20 if instant else 4
	while not _jobs.is_empty() and budget > 0:
		var j: Array = _jobs[0]
		var s: int = _slot if j[1] == 0 else 1 - _slot
		var w: Dictionary = front if j[1] == 0 else back
		var field: RID = _t["field%d" % s]
		match j[0]:
			"shape": _go("shape", [field], [_t.noise], Vector3i(64, 64, 1), _field_push(0, j[2], w))
			"skip": _go("shape", [_t["skip%d" % s]], [field], Vector3i(16, 16, 1), _field_push(1, j[2], w))
			"light": _go("light", [_t["light%d" % s]], [field], Vector3i(32, 32, 1), _field_push(2, j[2], w))
		j[2] += 1; budget -= 1
		if j[2] >= {"shape": FIELD.z, "skip": SKIP.z, "light": LIGHT.z}[j[0]]:
			_jobs.pop_front()
			if j[0] == "light":
				_shadow_row = 0
				if j[1] == 1: back_ready = true
	if blend > 0.0 and _shadow_row >= SHADOW: _shadow_row = 0
	if _shadow_row < SHADOW:
		var rows := SHADOW if instant else 128
		_go("shadow", [_t.shadow], [_t["light%d" % _slot], _t["light%d" % (1 - _slot)]], Vector3i(SHADOW / 8, rows / 8, 1), _ints([_shadow_row, 0, 0, 0]))
		_shadow_row += rows
		if _shadow_row >= SHADOW:
			_rd.texture_get_data_async(_t.shadow, 0, func(d: PackedByteArray): shadow_map = d)

func _air(cam: Vector3) -> void:
	if air != _air_done:
		_air_done = air
		_go("transmittance", [_t.trans], [], Vector3i(32, 8, 1))
		_go("multiscatter", [_t.multi], [_t.trans], Vector3i(4, 4, 1))
		_sky_key = []
	var k := [sun, moon, glow, roundf(log(maxf(cam.y, 20.0)) * 24.0)]
	if k != _sky_key:
		_sky_key = k
		_go("skyview", [_t.sky], [_t.trans, _t.multi], Vector3i(24, 20, 1))
		_go("ambient", [_t.ambient], [_t.sky, _t.trans], Vector3i(1, 1, 1))

func _cloud_inputs() -> Array:
	var b := 1 - _slot
	return [_t["field%d" % _slot], _t["field%d" % b], _t["skip%d" % _slot], _t["skip%d" % b], _t["light%d" % _slot], _t["light%d" % b],
		_t.detail, _t.noise, _t.trans, _t.sky, _t.ambient, _t.cirrus]

func _resize(s: Vector2i) -> void:
	var old: Array[RID] = _sized.duplicate()
	_sized.clear(); _sets.clear()
	_size = s; _csize = Vector2i(ceili(s.x / float(divide)), ceili(s.y / float(divide))); _hist = false
	var c := Vector3i(_csize.x, _csize.y, 0)
	for n: String in ["now", "veil", "old"]: _t[n] = _make(c, F16, _sized)
	_t.now_depth = _make(c, RenderingDevice.DATA_FORMAT_R32G32_SFLOAT, _sized)
	_t.old_depth = _make(c, RenderingDevice.DATA_FORMAT_R32G32_SFLOAT, _sized)
	# The old picture goes away only after the materials have the new one.
	(func():
		if not _ready_gpu: return
		veil_tex.texture_rd_rid = _t.veil
		RenderingServer.call_on_render_thread(func():
			for r in old: _rd.free_rid(r))).call_deferred()

func _render_callback(_type: int, data: RenderData) -> void:
	if not _ready_gpu or front.is_empty(): return
	var buf := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := data.get_render_scene_data()
	if buf == null or scene == null: return
	var s := buf.get_internal_size()
	# Other viewports (previews in menus) have their own size and get no haze.
	if s.x <= 0 or (main_size.x > 0 and absi(buf.get_target_size().x - main_size.x) > 4): return
	if s != _size or _csize.x != ceili(s.x / float(divide)): _resize(s)
	var cam := scene.get_cam_transform(); var proj := scene.get_cam_projection()
	# Godot hands over a flipped, reversed projection. Turn y back up; near and far are read from it in _params.
	if proj.y.y < 0.0:
		for i in 4: proj[i] = Vector4(proj[i].x, -proj[i].y, proj[i].z, proj[i].w)
	_frame += 1
	_upload(proj, cam)
	_air(cam.origin)
	_work()
	var vis: RID = _t.white
	if sun_vis and sun_vis is Texture2DRD and (sun_vis as Texture2DRD).texture_rd_rid.is_valid(): vis = (sun_vis as Texture2DRD).texture_rd_rid
	var inputs := _cloud_inputs()
	var rows := PANO.y if instant else (64 if quick > 0 else 8)
	quick = maxi(quick - 1, 0)
	_go("pano", [_t.pano], inputs, Vector3i(PANO.x / 8, rows / 8, 1), _ints([_pano_row, 0, 0, 0]), 1)
	_pano_row += rows
	if _pano_row >= PANO.y: _pano_row = 0; pano_round += 1
	_go("haze", [_t.haze], [_t.trans, _t.multi, _height, _t.floor, vis, _t.shadow, _t.ambient, _t.noise], Vector3i(14, 8, 1))
	var color := buf.get_color_layer(0); var depth := buf.get_depth_layer(0)
	var g := Vector3i(ceili(_csize.x / 8.0), ceili(_csize.y / 8.0), 1)
	_go("clouds", [_t.now, _t.now_depth], inputs + [depth, _t.haze], g)
	_go("resolve", [_t.veil], [_t.now, _t.now_depth, _t.old, _t.old_depth], g)
	_rd.texture_copy(_t.veil, _t.old, Vector3.ZERO, Vector3.ZERO, Vector3(_csize.x, _csize.y, 1), 0, 0, 0, 0)
	_rd.texture_copy(_t.now_depth, _t.old_depth, Vector3.ZERO, Vector3.ZERO, Vector3(_csize.x, _csize.y, 1), 0, 0, 0, 0)
	_go("composite", [color], [depth, _t.veil, _t.now_depth, _t.haze, _t.ambient, _t.sky], Vector3i(ceili(s.x / 8.0), ceili(s.y / 8.0), 1),
		PackedFloat32Array([fall.x, fall.y, fall.z, fall.w]).to_byte_array())
	_hist = true
	_prev_cam = cam.origin
	_prev_clip = proj * Projection(Transform3D(cam.basis.inverse(), Vector3.ZERO))

func free_gpu() -> void:
	for t: Object in [sky_tex, pano_tex, shadow_tex, veil_tex, far_tex]: t.texture_rd_rid = RID()
	_ready_gpu = false
	RenderingServer.call_on_render_thread(func():
		for r in _sized + _own:
			if r.is_valid(): _rd.free_rid(r))
