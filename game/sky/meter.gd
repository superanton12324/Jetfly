extends CompositorEffect
## Measures how bright the finished picture is, for the automatic exposure in sky.gd.
var level := -1.5            # mean log2 brightness
var fresh := false
var main_size := Vector2i.ZERO
var _rd: RenderingDevice; var _shader: RID; var _pipe: RID; var _samp: RID; var _buf: RID
var _set: RID; var _for: RID; var _n := 0

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	var s := RDShaderSource.new()
	s.source_compute = "#version 450\nlayout(set = 1, binding = 2) uniform sampler LINEAR_CLAMP;\n" + FileAccess.get_file_as_string("res://sky/gpu/meter.comp")
	s.source_compute = s.source_compute.replace("set = 1", "set = 0")
	var v := _rd.shader_compile_spirv_from_source(s)
	if v.compile_error_compute != "":
		push_error("sky meter: " + v.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(v); _pipe = _rd.compute_pipeline_create(_shader)
	var p := RDSamplerState.new()
	p.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; p.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_samp = _rd.sampler_create(p)
	_buf = _rd.storage_buffer_create(16)

func _render_callback(_type: int, data: RenderData) -> void:
	_n += 1
	if not _pipe.is_valid() or _n % 3 != 0: return
	var buf := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buf == null or (main_size.x > 0 and absi(buf.get_target_size().x - main_size.x) > 4): return
	var c := buf.get_color_layer(0)
	if c != _for or not _rd.uniform_set_is_valid(_set):
		_for = c
		var u: Array[RDUniform] = []
		for k in [[0, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _buf], [1, RenderingDevice.UNIFORM_TYPE_TEXTURE, c], [2, RenderingDevice.UNIFORM_TYPE_SAMPLER, _samp]]:
			var q := RDUniform.new()
			q.binding = k[0]; q.uniform_type = k[1]; q.add_id(k[2]); u.append(q)
		_set = _rd.uniform_set_create(u, _shader, 0)
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	_rd.compute_list_bind_uniform_set(l, _set, 0)
	_rd.compute_list_dispatch(l, 1, 1, 1)
	_rd.compute_list_end()
	_rd.buffer_get_data_async(_buf, func(d: PackedByteArray):
		var v := d.decode_float(0)
		if is_finite(v): level = v; fresh = true)

func free_gpu() -> void:
	RenderingServer.call_on_render_thread(func():
		for r: RID in [_buf, _samp, _shader]:
			if r.is_valid(): _rd.free_rid(r))
