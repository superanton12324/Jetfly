extends Node
## Engine probe: which buffers exist, what the motion vectors hold, and whether the engine's
## SSAO/SSIL slots can be overwritten (--probe=fill) or the specular buffer cleared (--probe=spec).
const SRC := "#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0) uniform sampler2D src;
layout(set=0,binding=1,rgba32f) uniform writeonly image2D dst;
layout(set=0,binding=2,std140) uniform Scene { mat4 proj; mat4 inv_proj; } sc;
void main(){ ivec2 p=ivec2(gl_GlobalInvocationID.xy); vec4 c=texelFetch(src,p,0);
 if(p.y==0&&p.x<4) c=sc.proj[p.x]; if(p.y==1&&p.x<4) c=sc.inv_proj[p.x]; imageStore(dst,p,c); }"

class Probe extends CompositorEffect:
	var want := false
	var mode := ""
	var sh := RID()
	var pl := RID()
	var smp := RID()
	func _read(rd: RenderingDevice, tex: RID, ubo: RID, w: int, h: int) -> Image:
		if not sh.is_valid():
			var s := RDShaderSource.new()
			s.source_compute = SRC
			var spv := rd.shader_compile_spirv_from_source(s)
			if spv.compile_error_compute != "":
				print(spv.compile_error_compute)
			sh = rd.shader_create_from_spirv(spv)
			pl = rd.compute_pipeline_create(sh)
			smp = rd.sampler_create(RDSamplerState.new())
		var f := RDTextureFormat.new()
		f.width = w; f.height = h; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		var out := rd.texture_create(f, RDTextureView.new())
		var us: Array[RDUniform] = []
		for i in 3:
			var u := RDUniform.new()
			u.binding = i
			u.uniform_type = [RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, RenderingDevice.UNIFORM_TYPE_IMAGE, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER][i]
			if i == 0:
				u.add_id(smp)
			u.add_id([tex, out, ubo][i])
			us.append(u)
		var set_ := rd.uniform_set_create(us, sh, 0)
		var l := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(l, pl)
		rd.compute_list_bind_uniform_set(l, set_, 0)
		rd.compute_list_dispatch(l, (w + 7) / 8, (h + 7) / 8, 1)
		rd.compute_list_end()
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, rd.texture_get_data(out, 0))
		rd.free_rid(set_)
		rd.free_rid(out)
		return img
	func _fill(rd: RenderingDevice, tex: RID, fmt: String, v: Vector4, size: Vector2i) -> void:
		var s := RDShaderSource.new()
		s.source_compute = "#version 450\nlayout(local_size_x=8,local_size_y=8) in; layout(set=0,binding=0,%s) uniform writeonly image2D d; void main(){ imageStore(d,ivec2(gl_GlobalInvocationID.xy),vec4(%f,%f,%f,%f)); }" % [fmt, v.x, v.y, v.z, v.w]
		var spv := rd.shader_compile_spirv_from_source(s)
		if spv.compile_error_compute != "":
			print(spv.compile_error_compute)
		var shd := rd.shader_create_from_spirv(spv)
		var pipe := rd.compute_pipeline_create(shd)
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.add_id(tex)
		var set_ := rd.uniform_set_create([u], shd, 0)
		var l := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(l, pipe)
		rd.compute_list_bind_uniform_set(l, set_, 0)
		rd.compute_list_dispatch(l, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		rd.compute_list_end()
		rd.free_rid(shd)
	func _render_callback(t: int, d: RenderData) -> void:
		var b: RenderSceneBuffersRD = d.get_render_scene_buffers()
		var rd := RenderingServer.get_rendering_device()
		if mode == "fill" and t == 0 and b.has_texture("rb_ssao", "final"):
			_fill(rd, b.get_texture("rb_ssao", "final"), "r8", Vector4(0, 0, 0, 0), b.get_internal_size())
			_fill(rd, b.get_texture("rb_ssil", "final"), "rgba16f", Vector4(2, 0, 0, 1), b.get_internal_size())
		if mode == "ssr" and t == 0:
			for ctx in ["rb_ssr", "rb_ssao", "rb_ssil", "rb_sslf", "rb_ssds"]:
				for n in ["final", "ssr", "color", "hiz", "normal_roughness", "mip_level", "last_frame", "linear_depth"]:
					if b.has_texture(ctx, n):
						var f := b.get_texture_format(ctx, n)
						if want: print(ctx, "/", n, " ", f.width, "x", f.height, " fmt ", f.format, " mips ", f.mipmaps, " usage ", f.usage_bits)
						if ctx == "rb_ssr" and n in ["final", "ssr"] and f.usage_bits & RenderingDevice.TEXTURE_USAGE_STORAGE_BIT:
							_fill(rd, b.get_texture(ctx, n), "rgba16f", Vector4(3, 0, 0, 1), Vector2i(f.width, f.height))
		if not want:
			return
		want = false
		var ubo := d.get_render_scene_data().get_uniform_buffer()
		var size := b.get_internal_size()
		print("CALLBACK ", t, " internal ", size, " target ", b.get_target_size())
		var list := {"color": b.get_color_texture(), "specular": b.get_texture("forward_clustered", "specular"), "velocity": b.get_velocity_texture()}
		for k in list:
			var img := _read(rd, list[k], ubo, size.x, size.y)
			if k == "color":
				var pr := d.get_render_scene_data().get_cam_projection()
				print("  cam_projection ", pr)
				print("  ubo proj cols   ", img.get_pixel(0, 0), img.get_pixel(1, 0), img.get_pixel(2, 0), img.get_pixel(3, 0))
				print("  ubo inv_proj    ", img.get_pixel(0, 1), img.get_pixel(1, 1), img.get_pixel(2, 1), img.get_pixel(3, 1))
			for y in [0.1, 0.42, 0.55, 0.75, 0.95]:
				var s := "  %s y %.2f: " % [k, y]
				for x in [0.1, 0.3, 0.5, 0.7, 0.9]:
					var p := img.get_pixel(int(x * size.x), int(y * size.y))
					s += "(%.4f %.4f %.3f %.3f) " % [p.r, p.g, p.b, p.a]
				print(s)

var _fx: Array[Probe] = []
var _frame := 0

func _ready() -> void:
	var we := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	if we.compositor == null:
		we.compositor = Compositor.new()
	var list := we.compositor.compositor_effects
	for t in 5:
		var p := Probe.new()
		p.mode = str(Shot.args.probe)
		p.effect_callback_type = t as CompositorEffect.EffectCallbackType
		p.needs_motion_vectors = true
		p.needs_normal_roughness = true
		p.needs_separate_specular = true
		_fx.append(p)
		list.append(p)
	we.compositor.compositor_effects = list

func _process(_d: float) -> void:
	_frame += 1
	if _frame == 40:
		for p in _fx:
			p.want = p.effect_callback_type >= 2 or p.mode == "ssr"
