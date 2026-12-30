extends CompositorEffect
## Shared base of the post effects: shaders, textures and passes, all on the render thread.
## Every RID is owned by one of two lists, so nothing is left behind on resize or at exit.
const F16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const R11 := RenderingDevice.DATA_FORMAT_B10G11R11_UFLOAT_PACK32
const DIR := "res://fx/gpu/"

var main_size := Vector2i.ZERO      # window size; other viewports get no effects
var dt := 0.016                     # seconds since the last frame, set by postfx.gd

var rd: RenderingDevice
var _shaders := {}; var _pipes := {}; var _sets := {}
var _own: Array[RID] = []; var _sized: Array[RID] = []
var _linear: RID; var _nearest: RID; var _ubo: RID; var _ubo_size := 0
var t := {}                         # textures by name
var size := Vector2i.ZERO
var ok := false
var _dead := false
var frame := 0
# Camera of this frame and the last one.
var cam := Transform3D.IDENTITY; var proj := Projection.IDENTITY
var prev_cam := Transform3D.IDENTITY; var prev_proj := Projection.IDENTITY
var jitter := Vector2.ZERO; var cut := true

func _files() -> Dictionary: return {}          # id -> [file, defines]
func _make_sized() -> void: pass
func _setup_more() -> void: pass

func start() -> void:
	RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	if _dead or ok: return
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	for f in 2:
		var s := RDSamplerState.new()
		s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR if f == 0 else RenderingDevice.SAMPLER_FILTER_NEAREST
		s.mag_filter = s.min_filter; s.mip_filter = s.min_filter
		var m := RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
		s.repeat_u = m; s.repeat_v = m; s.repeat_w = m
		var r := rd.sampler_create(s)
		_own.append(r)
		if f == 0: _linear = r
		else: _nearest = r
	_ubo_size = 128 * 16
	_ubo = rd.uniform_buffer_create(_ubo_size)
	_own.append(_ubo)
	var files := _files()
	for id: String in files:
		if not _compile(id, files[id][0], files[id][1]): return
	_setup_more()
	ok = true

func _compile(id: String, file: String, define: String) -> bool:
	var s := RDShaderSource.new()
	s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	s.source_compute = "#version 450\n" + define + "\n" + FileAccess.get_file_as_string(DIR + "common.comp") + "\n" + FileAccess.get_file_as_string(DIR + file)
	var spirv := rd.shader_compile_spirv_from_source(s)
	if spirv.compile_error_compute != "":
		push_error("fx shader %s: %s" % [id, spirv.compile_error_compute])
		return false
	_shaders[id] = rd.shader_create_from_spirv(spirv, "fx_" + id)
	_pipes[id] = rd.compute_pipeline_create(_shaders[id])
	_own.append(_shaders[id])
	return true

func make(w: int, h: int, fmt: int, bag: Array[RID]) -> RID:
	var f := RDTextureFormat.new()
	f.width = maxi(w, 1); f.height = maxi(h, 1); f.format = fmt
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var r := rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(r, Color(0, 0, 0, 0), 0, 1, 0, 1)
	bag.append(r)
	return r

func _uniform(binding: int, type: int, id: RID) -> RDUniform:
	var u := RDUniform.new()
	u.binding = binding; u.uniform_type = type; u.add_id(id)
	return u

## Runs one shader: images get the first bindings of set 1, sampled textures follow.
func go(id: String, images: Array, textures: Array, px: Vector2i, push := PackedByteArray(), group := 8) -> void:
	var k := [id, images, textures]
	var sets: Array = _sets.get(k, [])
	if sets.is_empty() or not rd.uniform_set_is_valid(sets[1]):
		var u: Array[RDUniform] = []
		for i in images.size(): u.append(_uniform(i, RenderingDevice.UNIFORM_TYPE_IMAGE, images[i]))
		for i in textures.size(): u.append(_uniform(images.size() + i, RenderingDevice.UNIFORM_TYPE_TEXTURE, textures[i]))
		if not _sets.has(id):
			_sets[id] = rd.uniform_set_create([_uniform(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, _ubo),
				_uniform(1, RenderingDevice.UNIFORM_TYPE_SAMPLER, _linear), _uniform(2, RenderingDevice.UNIFORM_TYPE_SAMPLER, _nearest)], _shaders[id], 0)
		sets = [_sets[id], rd.uniform_set_create(u, _shaders[id], 1)]
		_sets[k] = sets
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, _pipes[id])
	rd.compute_list_bind_uniform_set(l, sets[0], 0)
	rd.compute_list_bind_uniform_set(l, sets[1], 1)
	if not push.is_empty(): rd.compute_list_set_push_constant(l, push, push.size())
	rd.compute_list_dispatch(l, ceili(px.x / float(group)), ceili(px.y / float(group)), 1)
	rd.compute_list_end()

func floats(a: Array) -> PackedByteArray: return PackedFloat32Array(a).to_byte_array()

func _resize(s: Vector2i) -> void:
	for r in _sized: rd.free_rid(r)
	_sized.clear()
	_sets.clear()                  # sets die with their textures; the shared ones live on in the driver
	size = s; cut = true
	_make_sized()

## Reads the camera. False when this viewport is not ours.
func begin(data: RenderData) -> RenderSceneBuffersRD:
	if not ok or _dead: return null
	var buf := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := data.get_render_scene_data()
	if buf == null or scene == null: return null
	var s := buf.get_internal_size()
	if s.x < 8 or s.y < 8 or (main_size.x > 0 and absi(buf.get_target_size().x - main_size.x) > 4): return null
	if s != size: _resize(s)
	frame += 1
	prev_cam = cam; prev_proj = proj
	cam = scene.get_cam_transform(); proj = scene.get_cam_projection()
	# Turn y up again and take the sub-pixel jitter out; rays get it back on their own.
	if proj.y.y < 0.0:
		for i in 4: proj[i] = Vector4(proj[i].x, -proj[i].y, proj[i].z, proj[i].w)
	jitter = Vector2(proj.z.x, proj.z.y)
	proj.z.x = 0.0; proj.z.y = 0.0
	var turned := cam.basis.z.dot(prev_cam.basis.z)
	if cam.origin.distance_to(prev_cam.origin) > 120.0 or turned < 0.8 or absf(proj.y.y / prev_proj.y.y - 1.0) > 0.15: cut = true
	if cut: prev_cam = cam; prev_proj = proj
	return buf

## The first 16 vec4 of the parameter block; see common.comp.
func camera_params() -> PackedFloat32Array:
	var tx := 1.0 / proj.x.x; var ty := 1.0 / proj.y.y
	var r := cam.basis.x * tx; var u := cam.basis.y * ty
	var f := -cam.basis.z + r * jitter.x + u * jitter.y
	var n := proj.w.z / (1.0 + proj.z.z); var fr := proj.w.z / maxf(proj.z.z, 1e-9)
	var d := cam.origin - prev_cam.origin
	var p := PackedFloat32Array([
		cam.origin.x, cam.origin.y, cam.origin.z, fmod(Time.get_ticks_msec() / 1000.0, 3600.0),
		d.x, d.y, d.z, frame % 64,
		size.x, size.y, 1.0 / size.x, 1.0 / size.y,
		n, fr, 1.0 if cut else 0.0, float(size.y) / size.x,
		r.x, r.y, r.z, 0, u.x, u.y, u.z, 0, f.x, f.y, f.z, 0])
	var now := proj * Projection(Transform3D(cam.basis.inverse(), Vector3.ZERO))
	var old := prev_proj * Projection(Transform3D(prev_cam.basis.inverse(), Vector3.ZERO))
	for m: Projection in [now, old]:
		for i in 4: p.append_array([m[i].x, m[i].y, m[i].z, m[i].w])
	return p

func upload(p: PackedFloat32Array) -> void:
	var b := p.to_byte_array()
	rd.buffer_update(_ubo, 0, mini(b.size(), _ubo_size), b)

## A world point on the screen: xy in 0..1, z = depth in metres (negative behind the camera).
func project(p: Vector3) -> Vector3:
	var v := cam.affine_inverse() * p
	var z := -v.z
	var w := maxf(z, 0.05)
	return Vector3(0.5 + 0.5 * v.x * proj.x.x / w, 0.5 - 0.5 * v.y * proj.y.y / w, z)

func free_gpu() -> void:
	_dead = true
	RenderingServer.call_on_render_thread(_free_now)

func _free_now() -> void:
	ok = false
	if rd == null: return
	for r in _sized + _own:
		if r.is_valid(): rd.free_rid(r)
	_sized.clear(); _own.clear(); _sets.clear(); _pipes.clear(); _shaders.clear(); t.clear()
