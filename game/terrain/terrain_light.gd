extends RefCounted
## Runs light.glsl: sun visibility whenever the sun moves, sky occlusion and slopes once.
const RES := 2048
const STEP := 16.0
const SUN_RADIUS := 0.0055     # radians, a little more than the real sun
var sun_tex := Texture2DRD.new()
var slope_tex := Texture2DRD.new()
var soft_tex := Texture2DRD.new()      # heights at half size with smaller and smaller averages
var _rd: RenderingDevice
var _height_rs: RID
var _shader: RID; var _pipe: RID; var _samp: RID
var _height: RID; var _ping: Array[RID] = []; var _sky: Array[RID] = []; var _out: RID; var _slope: RID
var _views: Array[RID] = []; var _soft: RID; var _soft_views: Array[RID] = []
var _sets := {}
var _dir := Vector3.ZERO; var _job := -1; var _passes := 0; var _tans := Vector2.ZERO
var _slope_res := 0

func setup(height: Texture2D) -> void:
	_height_rs = height.get_rid()
	_slope_res = height.get_width()
	RenderingServer.call_on_render_thread(_init_gpu)

func _tex(res: int, fmt: int, mips := 1) -> RID:
	var f := RDTextureFormat.new()
	f.width = res; f.height = res; f.format = fmt; f.mipmaps = mips
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	return _rd.texture_create(f, RDTextureView.new())

func _init_gpu() -> void:
	_rd = RenderingServer.get_rendering_device()
	_height = RenderingServer.texture_get_rd_texture(_height_rs)
	_shader = _rd.shader_create_from_spirv((load("res://terrain/light.glsl") as RDShaderFile).get_spirv())
	_pipe = _rd.compute_pipeline_create(_shader)
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_samp = _rd.sampler_create(s)
	for i in 2:
		_ping.append(_tex(RES, RenderingDevice.DATA_FORMAT_R32G32_SFLOAT))
		_sky.append(_tex(RES, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT))
	_out = _tex(RES, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	_rd.texture_clear(_out, Color(1, 1, 1, 0.5), 0, 1, 0, 1)
	var mips := 10
	_slope = _tex(_slope_res, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, mips)
	for m in mips:
		_views.append(_rd.texture_create_shared_from_slice(RDTextureView.new(), _slope, 0, m))
	_run(4, _height, _height, _height, _views[0], _slope_res)
	for m in range(1, mips):
		_run(5, _views[m - 1], _height, _height, _views[m], _slope_res >> m)
	var half := _slope_res >> 1
	_soft = _tex(half, RenderingDevice.DATA_FORMAT_R32_SFLOAT, mips - 1)
	for m in mips - 1:
		_soft_views.append(_rd.texture_create_shared_from_slice(RDTextureView.new(), _soft, 0, m))
		_run(5, _height if m == 0 else _soft_views[m - 1], _height, _height, _soft_views[m], half >> m)
	for k in 4:
		_run(3, _height, _sky[k % 2], _height, _sky[1 - k % 2], RES, 0.0, k)
	sun_tex.texture_rd_rid = _out
	slope_tex.texture_rd_rid = _slope
	soft_tex.texture_rd_rid = _soft

func _run(mode: int, a: RID, b: RID, c: RID, dst: RID, res: int, reach := 0.0, step := 0) -> void:
	var key := [a, b, c, dst]
	if not _sets.has(key):
		var u: Array[RDUniform] = []
		for i in 4:
			var q := RDUniform.new()
			q.binding = i
			q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i == 3 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			if i < 3: q.add_id(_samp)
			q.add_id(key[i])
			u.append(q)
		_sets[key] = _rd.uniform_set_create(u, _shader, 0)
	var h := Vector2(_dir.x, _dir.z).normalized()
	var pc := PackedFloat32Array([h.x, h.y, _tans.x, _tans.y, reach, World.SIZE]).to_byte_array()
	pc.append_array(PackedInt32Array([mode, step]).to_byte_array())
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	_rd.compute_list_bind_uniform_set(l, _sets[key], 0)
	_rd.compute_list_set_push_constant(l, pc, pc.size())
	_rd.compute_list_dispatch(l, ceili(res / 8.0), ceili(res / 8.0), 1)
	_rd.compute_list_end()

## Call once per frame with the direction towards the sun.
func update(sun: Vector3, all_now: bool) -> void:
	if _job < 0 and sun.distance_to(_dir) > 0.0012:
		_dir = sun
		var el := asin(clampf(sun.y, -1.0, 1.0))
		_tans = Vector2(tan(clampf(el + SUN_RADIUS, 0.002, 1.5)), tan(clampf(el - SUN_RADIUS, 0.001, 1.5)))
		var far := clampf(3000.0 / _tans.y, STEP * 2.0, World.SIZE)
		_passes = ceili(log(far / STEP) / log(2.0))
		_job = 0
	if _job >= 0:
		var last := _passes + 1 if all_now else _job
		RenderingServer.call_on_render_thread(_sweep.bind(_job, last, _passes))
		_job = last + 1 if last <= _passes else -1

func _sweep(from: int, to: int, passes: int) -> void:
	for k in range(from, to + 1):
		if k == 0:
			_run(0, _height, _height, _height, _ping[0], RES, STEP)
		elif k <= passes:
			_run(1, _ping[(k - 1) % 2], _height, _height, _ping[k % 2], RES, STEP * pow(2.0, k - 1))
		else:
			_run(2, _height, _ping[passes % 2], _sky[0], _out, RES)

func free_gpu() -> void:
	sun_tex.texture_rd_rid = RID()
	slope_tex.texture_rd_rid = RID()
	soft_tex.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(func():
		for r: RID in _views + _soft_views + [_slope, _soft, _out] + _ping + _sky + [_samp, _shader]:
			if r.is_valid(): _rd.free_rid(r))
