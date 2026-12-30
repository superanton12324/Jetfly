extends RefCounted
## Runs the ocean FFT on the main rendering device and offers the results as Texture2DArrayRD.
const N := 256
const LEN := [1024.0, 149.0, 17.0]      # tile length of each cascade in metres
const KMAX := [0.42, 4.2, 45.0]       # upper wave number of each cascade
const CASCADES := 3

var disp := Texture2DArrayRD.new()    # xyz displacement, w foam
var grad := Texture2DArrayRD.new()    # xy slope, z foam, w curvature
var slope_var := PackedVector4Array() # leftover slope variance for mip 0..8, one component per cascade
var last_gpu_ms := 0.0
var rd: RenderingDevice
var _pipe := {}
var _sh := {}
var _rids: Array[RID] = []
var _sets := {}
var _mips := []
var _first := true
var _disp_rid: RID
var _grad_rid: RID
var _copy: RID
var _waiting := false
var heights := PackedFloat32Array()    # 64 x 64 heights of the long waves, a few frames old, for wave_height in water.gd

func setup() -> void:
	RenderingServer.call_on_render_thread(_init_rd)

func free_all() -> void:
	disp.texture_rd_rid = RID()
	grad.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(_free_rd)

func _tex(fmt: int, layers: int, mips: int) -> RID:
	var f := RDTextureFormat.new()
	f.format = fmt
	f.width = N; f.height = N
	f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	f.array_layers = layers
	f.mipmaps = mips
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var r := rd.texture_create(f, RDTextureView.new())
	_rids.append(r)
	return r

func _uset(sh: String, imgs: Array) -> RID:
	var us: Array[RDUniform] = []
	for i in imgs.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = i
		u.add_id(imgs[i])
		us.append(u)
	var s := rd.uniform_set_create(us, _sh[sh], 0)
	return s

func _init_rd() -> void:
	rd = RenderingServer.get_rendering_device()
	for n in ["spectrum", "modulate", "fft", "assemble", "mip"]:
		var f: RDShaderFile = load("res://water/ocean_%s.glsl" % n)
		_sh[n] = rd.shader_create_from_spirv(f.get_spirv())
		_pipe[n] = rd.compute_pipeline_create(_sh[n])
		_rids.append(_sh[n])
	var h0 := _tex(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT, CASCADES, 1)
	var f_ := _tex(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT, CASCADES * 2, 1)
	_disp_rid = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, CASCADES, 9)
	_grad_rid = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, CASCADES, 9)
	var views := {}
	for t: RID in [_disp_rid, _grad_rid]:
		var v := []
		for m in 9:
			v.append(rd.texture_create_shared_from_slice(RDTextureView.new(), t, 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D_ARRAY))
		views[t] = v
		var chain := []
		for m in 8:
			chain.append(_uset("mip", [v[m], v[m + 1]]))
		_mips.append(chain)
	_sets.spectrum = _uset("spectrum", [h0])
	_sets.modulate = _uset("modulate", [h0, f_])
	_sets.fft = _uset("fft", [f_])
	_sets.assemble = _uset("assemble", [f_, views[_disp_rid][0], views[_grad_rid][0]])
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.width = 64; f.height = 64
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_copy = rd.texture_create(f, RDTextureView.new())
	_rids.append(_copy)
	disp.texture_rd_rid = _disp_rid
	grad.texture_rd_rid = _grad_rid

func _free_rd() -> void:
	# Freeing a texture or shader also frees the views and uniform sets made from it.
	for r in _rids:
		if r.is_valid():
			rd.free_rid(r)
	_rids.clear()

## CPU copy of the energy function, summed to slope variance above each mip's cut-off.
func compute_variance(wind: Vector2, fetch: float, gain: float) -> void:
	slope_var.clear()
	var u := maxf(wind.length(), 1.0)
	var wp := 22.0 * pow(9.81 * 9.81 / (u * fetch), 1.0 / 3.0)
	var alpha := 0.076 * pow(u * u / (fetch * 9.81), 0.22)
	for m in 9:
		var out := [0.0, 0.0, 0.0]
		for c in CASCADES:
			var lo: float = maxf(0.0 if c == 0 else KMAX[c - 1], TAU / LEN[c])
			var cut: float = PI * N / LEN[c] / pow(2.0, m) * 0.7
			var a := maxf(lo, cut); var b: float = KMAX[c]
			if a < b:
				var steps := 48
				for i in steps:
					var k := a * pow(b / a, (i + 0.5) / steps)
					var w := sqrt(9.81 * k)
					var s := gain * alpha * 96.2 / pow(w, 5.0) * exp(-1.25 * pow(wp / w, 4.0))
					out[c] += s * (0.5 * sqrt(9.81 / k)) * k * k * k * log(b / a) / steps * exp(-k * k * 0.00008)
		slope_var.append(Vector4(out[0], out[1], out[2], 0.0))

func set_wind(wind: Vector2, fetch: float, swell: float, gain: float) -> void:
	compute_variance(wind, fetch, gain)
	RenderingServer.call_on_render_thread(_spectrum.bind(wind, fetch, swell, gain))

func _spectrum(wind: Vector2, fetch: float, swell: float, gain: float) -> void:
	var pc := PackedFloat32Array([LEN[0], LEN[1], LEN[2], N, KMAX[0], KMAX[1], KMAX[2], swell, wind.x, wind.y, fetch, 11.0, gain, 0, 0, 0]).to_byte_array()
	var l := rd.compute_list_begin()
	_disp(l, "spectrum", _sets.spectrum, pc, N / 8, N / 8, CASCADES)
	rd.compute_list_end()

func _disp(l: int, pipe: String, s: RID, pc: PackedByteArray, x: int, y: int, z: int) -> void:
	rd.compute_list_bind_compute_pipeline(l, _pipe[pipe])
	rd.compute_list_bind_uniform_set(l, s, 0)
	if not pc.is_empty():
		rd.compute_list_set_push_constant(l, pc, pc.size())
	rd.compute_list_dispatch(l, x, y, z)
	rd.compute_list_add_barrier(l)

## count: how many cascades move this frame. High up the short waves are too small to see.
func update(time: float, dt: float, choppy: float, foam_bias: float, count := CASCADES) -> void:
	RenderingServer.call_on_render_thread(_frame.bind(time, dt, choppy, foam_bias, count))

func _frame(time: float, dt: float, choppy: float, foam_bias: float, count: int) -> void:
	var l := rd.compute_list_begin()
	_disp(l, "modulate", _sets.modulate, PackedFloat32Array([LEN[0], LEN[1], LEN[2], N, time, 0, 0, 0]).to_byte_array(), N / 8, N / 8, count)
	_disp(l, "fft", _sets.fft, PackedInt32Array([0, 0, 0, 0]).to_byte_array(), N, count * 2, 1)
	_disp(l, "fft", _sets.fft, PackedInt32Array([1, 0, 0, 0]).to_byte_array(), N, count * 2, 1)
	_disp(l, "assemble", _sets.assemble, PackedFloat32Array([choppy, dt, foam_bias, 1.0 if _first else 0.0]).to_byte_array(), N / 8, N / 8, count)
	_first = false
	for m in 8:
		var g := maxi(1, (N >> (m + 1)) / 8)
		for c in _mips.size():
			rd.compute_list_bind_compute_pipeline(l, _pipe.mip)
			rd.compute_list_bind_uniform_set(l, _mips[c][m], 0)
			rd.compute_list_dispatch(l, g, g, count)
		rd.compute_list_add_barrier(l)
	rd.compute_list_end()
	if not _waiting:
		_waiting = true
		rd.texture_copy(_disp_rid, _copy, Vector3.ZERO, Vector3.ZERO, Vector3(64, 64, 1), 2, 0, 0, 0)
		rd.texture_get_data_async(_copy, 0, _got)

func _got(data: PackedByteArray) -> void:
	_waiting = false
	var h := PackedFloat32Array()
	h.resize(4096)
	for i in 4096: h[i] = data.decode_half(i * 8 + 2)
	_store.call_deferred(h)

func _store(h: PackedFloat32Array) -> void: heights = h
