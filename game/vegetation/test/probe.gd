extends Node3D
# Checks that a compute shader can drive one indirect MultiMesh with several surfaces.
const SRC := "#version 450
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) restrict buffer A { float d[]; } a;
layout(set=0,binding=1,std430) restrict buffer B { uint c[]; } b;
void main(){ uint i=gl_GlobalInvocationID.x; uint o=i*16u;
 for(uint k=0u;k<16u;k++) a.d[o+k]=0.0;
 a.d[o]=1.0;a.d[o+5]=1.0;a.d[o+10]=1.0; a.d[o+3]=float(i%8u)*2.0-7.0; a.d[o+7]=float(i/8u)*2.0-4.0; a.d[o+11]=-15.0;
 a.d[o+12]=float(i)/64.0;
 if(i==0u){ b.c[1]=20u; b.c[4]=0u; b.c[6]=30u; b.c[9]=32u; } }"
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.make_current()
	var m := ArrayMesh.new()
	for me: PrimitiveMesh in [BoxMesh.new(), SphereMesh.new()]:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, me.get_mesh_arrays())
	for i in 2:
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded; varying float v; void vertex(){v=INSTANCE_CUSTOM.x;} void fragment(){ALBEDO=vec3(v,%d.0,0.2);}" % i
		var ma := ShaderMaterial.new(); ma.shader = s
		m.surface_set_material(i, ma)
	var mm := RenderingServer.multimesh_create()
	RenderingServer.multimesh_set_mesh(mm, m.get_rid())
	RenderingServer.multimesh_allocate_data(mm, 64, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
	var inst := RenderingServer.instance_create2(mm, get_world_3d().scenario)
	RenderingServer.instance_set_custom_aabb(inst, AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100)))
	set_meta("keep", m)
	RenderingServer.call_on_render_thread(func():
		var rd := RenderingServer.get_rendering_device()
		var src := RDShaderSource.new(); src.source_compute = SRC
		var sp := rd.shader_compile_spirv_from_source(src)
		print("err '", sp.compile_error_compute, "'")
		var sh := rd.shader_create_from_spirv(sp)
		var cb := RenderingServer.multimesh_get_command_buffer_rd_rid(mm)
		print("cmd ", rd.buffer_get_data(cb).to_int32_array())
		var us: Array[RDUniform] = []
		for r: RID in [RenderingServer.multimesh_get_buffer_rd_rid(mm), cb]:
			var u := RDUniform.new(); u.binding = us.size(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.add_id(r); us.append(u)
		var set_ := rd.uniform_set_create(us, sh, 0)
		var p := rd.compute_pipeline_create(sh)
		var l := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(l, p); rd.compute_list_bind_uniform_set(l, set_, 0)
		rd.compute_list_dispatch(l, 1, 1, 1); rd.compute_list_end()
		print("cmd ", rd.buffer_get_data(cb).to_int32_array()))
