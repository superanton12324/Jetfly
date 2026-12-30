class_name VfxPool
extends MultiMeshInstance3D
## Ring buffer of particles that need no simulation: the shader works out each one from its launch values.
## Exact at any speed, because every particle is born at its own place and time.
var now := 0.0
var _next := 0
var _size := 0
var _last_death := -1.0
var _mat: ShaderMaterial
static var _quad: ArrayMesh
static var _tex := {}

func _init(amount := 64, shader := "puff", params := {}) -> void:
	_size = amount
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-40000, -2000, -40000), Vector3(80000, 30000, 80000))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://vfx/shaders/%s.gdshader" % shader)
	for k: String in params:
		_mat.set_shader_parameter(k, params[k])
	material_override = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad()
	mm.instance_count = amount
	multimesh = mm
	clear()

## Flip-book textures as shader parameters.
static func book(n: String, more := {}) -> Dictionary:
	var d := {"tex_a": tex(n + "_a"), "tex_b": tex(n + "_b"), "has_motion": false}
	if ResourceLoader.exists("res://vfx/tex/%s_m.res" % n):
		d["tex_m"] = tex(n + "_m"); d["has_motion"] = true
	d.merge(more, true)
	return d

static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load("res://vfx/tex/%s.res" % n)
	return _tex[n]

static func noise() -> ImageTexture3D:
	if not _tex.has("noise3"):
		var all: Image = load("res://vfx/tex/noise3.res")
		var im: Array[Image] = []
		for z in 64:
			im.append(all.get_region(Rect2i(0, z * 64, 64, 64)))
		var t := ImageTexture3D.new()
		t.create(Image.FORMAT_RGBA8, 64, 64, 64, false, im)
		_tex["noise3"] = t
	return _tex["noise3"]

static func quad() -> ArrayMesh:
	if _quad == null:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_quad = ArrayMesh.new()
		_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _quad

func param(n: StringName, v: Variant) -> void:
	_mat.set_shader_parameter(n, v)

## sizes = (start, end) in metres. extra = (rise m/s, heat or stretch, first frame 0..1, share of the wind). delay in seconds.
func emit(p: Vector3, v: Vector3, sizes: Vector2, life: float, drag: float, col: Color, extra := Color(0, 0, 0, 0), delay := 0.0) -> void:
	var born := now + delay
	multimesh.set_instance_transform(_next, Transform3D(Basis(v, Vector3(sizes.x, sizes.y, life), Vector3(born, randf(), drag)), p))
	multimesh.set_instance_color(_next, col)
	multimesh.set_instance_custom_data(_next, extra)
	_next = (_next + 1) % _size
	_last_death = maxf(_last_death, born + life)
	visible = true

func clear() -> void:
	for i in _size:
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(0, 0, 0.01), Vector3(-1000, 0, 1)), Vector3.ZERO))
	_last_death = -1.0
	visible = false

func tick(dt: float) -> void:
	now += dt
	if visible:
		_mat.set_shader_parameter("now", now)
		if now > _last_death:
			visible = false
