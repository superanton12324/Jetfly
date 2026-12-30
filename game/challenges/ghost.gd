extends Node3D
## The best run as a translucent jet. Recording: t, p, q (four numbers per sample).
var _d := {}
var _at := 0

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func setup(d: Dictionary) -> void:
	_d = d
	add_child(shape(load("res://challenges/ghost.gdshader")))
	at_time(0.0)

func at_time(t: float) -> void:
	var ts: PackedFloat32Array = _d.t
	visible = t <= ts[-1] and ts.size() > 1
	if not visible:
		return
	_at = 0 if t < ts[mini(_at, ts.size() - 1)] else _at
	while _at < ts.size() - 2 and ts[_at + 1] < t:
		_at += 1
	var k := clampf((t - ts[_at]) / maxf(ts[_at + 1] - ts[_at], 0.001), 0.0, 1.0)
	var p: PackedVector3Array = _d.p
	var pos := p[_at].cubic_interpolate(p[_at + 1], p[maxi(_at - 1, 0)], p[mini(_at + 2, p.size() - 1)], k)
	transform = Transform3D(Basis(_quat(_at).slerp(_quat(_at + 1), k)), pos)

func _quat(i: int) -> Quaternion:
	var q: PackedFloat32Array = _d.q
	return Quaternion(q[i * 4], q[i * 4 + 1], q[i * 4 + 2], q[i * 4 + 3]).normalized()

static var _mesh: ArrayMesh

## A small single-engine jet: lathed body, blended wings, tail.
static func shape(shader: Shader) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build()
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		m.material_override = mat
	return m

static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# z, half width, half height, centre height
	var body := [[-7.5, 0.02, 0.02, 0.0], [-6.3, 0.32, 0.3, 0.02], [-4.6, 0.58, 0.72, 0.12], [-3.2, 0.72, 0.98, 0.2], [-1.0, 0.98, 0.88, 0.05], [2.0, 1.05, 0.78, 0.0], [5.0, 0.72, 0.62, 0.0], [6.6, 0.5, 0.5, 0.0]]
	for i in body.size() - 1:
		for k in 12:
			var q := []
			for e: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var b: Array = body[e[0]]
				var a: float = e[1] * TAU / 12.0
				q.append(Vector3(cos(a) * b[1], sin(a) * b[2] + b[3], b[0]))
			_quad(st, q)
	for s: float in [-1.0, 1.0]:
		_fin(st, [Vector3(0.6 * s, 0, -3.6), Vector3(4.7 * s, 0, 1.2), Vector3(4.7 * s, 0, 2.2), Vector3(0.6 * s, 0, 2.6)], Vector3(0, 0.09, 0))
		_fin(st, [Vector3(0.6 * s, 0, 4.2), Vector3(2.8 * s, -0.1, 6.0), Vector3(2.8 * s, -0.1, 6.8), Vector3(0.6 * s, 0, 6.6)], Vector3(0, 0.06, 0))
	_fin(st, [Vector3(0, 0.5, 2.9), Vector3(0, 3.2, 5.7), Vector3(0, 3.2, 6.8), Vector3(0, 0.4, 6.3)], Vector3(0.08, 0, 0))
	st.generate_normals()
	return st.commit()

static func _quad(st: SurfaceTool, q: Array) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(q[i])

static func _fin(st: SurfaceTool, q: Array, half: Vector3) -> void:
	_quad(st, [q[0] + half, q[1] + half * 0.4, q[2] + half * 0.4, q[3] + half])
	_quad(st, [q[3] - half, q[2] - half * 0.4, q[1] - half * 0.4, q[0] - half])
