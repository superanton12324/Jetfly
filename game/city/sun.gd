extends RefCounted
## The shadow height of the city (sun.glsl): one pass each frame while the sun moves.
const STEP := 2.0
var tex := Texture2DRD.new()
var size := Vector2i(3072, 2432)
var ready_ := false
var _rd: RenderingDevice; var _shader: RID; var _pipe: RID; var _samp: RID; var _height_rs: RID; var _height: RID; var _t: Array[RID] = []; var _sets := {}
var _dir := Vector3.ZERO; var _job := -1; var _passes := 0; var _tans := Vector2.ZERO; var _show := 0

func setup(height: Texture2D) -> void:
	_height_rs = height.get_rid(); RenderingServer.call_on_render_thread(_init_gpu)

func _init_gpu() -> void:
	_rd = RenderingServer.get_rendering_device(); _height = RenderingServer.texture_get_rd_texture(_height_rs)
	_shader = _rd.shader_create_from_spirv((load("res://city/sun.glsl") as RDShaderFile).get_spirv()); _pipe = _rd.compute_pipeline_create(_shader)
	var s := RDSamplerState.new(); s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; _samp = _rd.sampler_create(s)
	_t = [RID(), RID(), _picture()]; tex.texture_rd_rid = _t[2]; ready_ = true

func _picture() -> RID:
	var f := RDTextureFormat.new(); f.width = size.x; f.height = size.y; f.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var r := _rd.texture_create(f, RDTextureView.new()); _rd.texture_clear(r, Color(-1000, -1000, 0, 0), 0, 1, 0, 1); return r

func _run(src: RID, dst: RID, mode: int, reach: float) -> void:
	var key := [src, dst]
	if not _sets.has(key):
		var a := RDUniform.new(); a.binding = 0; a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; a.add_id(_samp); a.add_id(src)
		var b := RDUniform.new(); b.binding = 1; b.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; b.add_id(dst); _sets[key] = _rd.uniform_set_create([a, b], _shader, 0)
	var h := Vector2(_dir.x, _dir.z).normalized(); var pc := PackedFloat32Array([h.x, h.y, _tans.x, _tans.y, reach]).to_byte_array()
	pc.append_array(PackedInt32Array([mode]).to_byte_array()); pc.append_array(PackedFloat32Array([size.x * STEP, size.y * STEP]).to_byte_array())
	var l := _rd.compute_list_begin(); _rd.compute_list_bind_compute_pipeline(l, _pipe); _rd.compute_list_bind_uniform_set(l, _sets[key], 0)
	_rd.compute_list_set_push_constant(l, pc, pc.size()); _rd.compute_list_dispatch(l, ceili(size.x / 8.0), ceili(size.y / 8.0), 1); _rd.compute_list_end()

func update(sun: Vector3, all_now: bool) -> void:
	if not ready_: return
	if _job < 0 and sun.distance_to(_dir) > 0.003:
		_dir = sun; var el := asin(clampf(sun.y, -1.0, 1.0)); _tans = Vector2(tan(clampf(el + 0.006, 0.02, 1.5)), tan(clampf(el - 0.006, 0.015, 1.5)))
		_passes = ceili(log(clampf(460.0 / _tans.y, 8.0, 7000.0) / STEP) / log(2.0)); _job = 0
	if _job >= 0:
		var last := _passes if all_now else _job
		RenderingServer.call_on_render_thread(_sweep.bind(_job, last, _passes)); _job = last + 1 if last < _passes else -1

func _sweep(from: int, to: int, passes: int) -> void:
	if not _t[0].is_valid(): _t[0] = _picture(); _t[1] = _picture()      # 60 MB, only while the sun moves
	for k in range(from, to + 1):      # works in two spare pictures, the last pass writes the one that is shown
		var dst := _t[2] if k == passes else _t[k % 2]
		if k == 0: _run(_height, _t[0], 0, STEP)
		else: _run(_t[(k - 1) % 2], dst, 1, STEP * pow(2.0, k - 1))
	if to == passes: _sets.clear(); _rd.free_rid(_t[0]); _rd.free_rid(_t[1]); _t[0] = RID(); _t[1] = RID()      # their sets go with them

func free_gpu() -> void:
	tex.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(func():
		for r: RID in _t + [_samp, _shader]:
			if r.is_valid(): _rd.free_rid(r))
