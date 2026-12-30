extends MeshInstance3D
## A soft moving ribbon from the jet to the next gate and on towards the one after. The shader bends it.
static var _strip: ArrayMesh
var _mat := ShaderMaterial.new()

func _init() -> void:
	if _strip == null:
		var vs := PackedVector3Array(); var ix := PackedInt32Array()
		for i in 97:
			for s in [-1.0, 1.0]:
				vs.append(Vector3(i / 96.0, s, 0))
			if i > 0:
				var a := i * 2 - 2
				ix.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_INDEX] = ix
		_strip = ArrayMesh.new()
		_strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = _strip
	_mat.shader = load("res://challenges/guide.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -40000.0, Vector3.ONE * 80000.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func aim(next: Transform3D, after: Transform3D) -> void:
	_mat.set_shader_parameter("gate", next.origin)
	_mat.set_shader_parameter("gate_dir", -next.basis.z)
	_mat.set_shader_parameter("after", after.origin)

func _process(_dt: float) -> void:
	var jet := Game.jet
	if jet == null or not visible:
		return
	var x := jet.get_global_transform_interpolated() if jet.is_inside_tree() else jet.transform
	_mat.set_shader_parameter("jet", x.origin)
	_mat.set_shader_parameter("jet_dir", jet.state.velocity.normalized())
