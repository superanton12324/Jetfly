class_name VfxRibbon
extends MeshInstance3D
## A trail made of world points: contrail, wing-tip vortex or exhaust smoke.
var now := 0.0
var gap := 6.0                # metres between stored points
var _n := 0
var _data := PackedFloat32Array()
var _tex: ImageTexture
var _head := 0
var _count := 0
var _last := Vector3.INF
var _flown := 0.0
var _shown_until := -1.0
var _life := 1.0
var _mat := ShaderMaterial.new()

func _init(points := 128, step := 6.0, params := {}) -> void:
	_n = points; gap = step
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-60000, -2000, -60000), Vector3(120000, 30000, 120000))
	_mat.shader = load("res://vfx/shaders/ribbon.gdshader")
	for k: String in params:
		_mat.set_shader_parameter(k, params[k])
	_life = params.get("life", 60.0)
	_mat.set_shader_parameter("noise", VfxPool.noise())
	_mat.set_shader_parameter("size", points)
	material_override = _mat
	_data.resize(points * 8)
	_tex = ImageTexture.create_from_image(_image())
	_mat.set_shader_parameter("points", _tex)
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for i in points:
		for s in 2:
			v.append(Vector3(i, s * 2 - 1, 0)); uv.append(Vector2(s, 0))
		if i > 0:
			var k := i * 2
			ix.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = m
	visible = false

func _image() -> Image:
	return Image.create_from_data(_n, 2, false, Image.FORMAT_RGBAF, _data.to_byte_array())

func clear() -> void:
	_count = 0; _last = Vector3.INF; _shown_until = -1.0; visible = false

## Ends the trail here; what is already drawn stays and fades.
func cut(dt: float) -> void:
	now += dt
	if visible:
		if now > _shown_until: clear()
		_mat.set_shader_parameter("now", now)

func push(p: Vector3, strength: float, dt: float) -> void:
	if strength <= 0.004 and now + dt > _shown_until:
		# Nothing to show: keep no points at all.
		now += dt; _count = 0; _last = p; visible = false
		return
	now += dt
	if strength > 0.004: _shown_until = now + _life
	if _last == Vector3.INF: _last = p
	var d := p.distance_to(_last)
	if d >= gap or _count == 0:
		_flown = fposmod(_flown + d, 1.0e5)
		_head = (_head + 1) % _n
		var i := _head * 4; var j := (_n + _head) * 4
		_data[i] = p.x; _data[i + 1] = p.y; _data[i + 2] = p.z; _data[i + 3] = now
		_data[j] = strength; _data[j + 1] = _flown
		_count = mini(_count + 1, _n - 1)
		_last = p; d = 0.0
		_tex.update(_image())
		_mat.set_shader_parameter("head", _head)
		_mat.set_shader_parameter("count", _count)
	visible = true
	_mat.set_shader_parameter("tip", Vector4(p.x, p.y, p.z, now))
	_mat.set_shader_parameter("tip_b", Vector4(strength, _flown + d, 0, 0))
	_mat.set_shader_parameter("now", now)
