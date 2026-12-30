extends Node3D
## Cannon with tracers and a marker where the rounds would land. Rounds are plain numbers, drawn with one MultiMesh.
const MUZZLE := 1030.0
const LIFE := 3.6
const MOST := 170
var shots := 0
var firing := false
var craft := Fleet.current()       # rate and muzzles
var aim_point := Vector3.ZERO
var has_aim := false
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _age := PackedFloat32Array()
var _due := 0.0
var _rng := RandomNumberGenerator.new()
var _mm := MultiMesh.new()

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.16, 1.0)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = box
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = _mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.62, 0.28)
	mat.emission_enabled = true; mat.emission = Color(1.0, 0.55, 0.2); mat.emission_energy_multiplier = 5.0
	mat.disable_fog = true
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(i)

## The marker for the place where the rounds land. Always the same size on screen.
static func pip() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2.ONE * 2.0
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = load("res://challenges/pip.gdshader")
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16000.0
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.visible = false
	return m

## Middle of the muzzles; with an index the place of that gun.
static func muzzle(s: JetState, i := -1) -> Vector3:
	var g := Fleet.current().guns
	if i >= 0: return s.position + s.basis * g[i % g.size()]
	var mid := Vector3.ZERO
	for v in g: mid += v / g.size()
	return s.position + s.basis * mid

## Moves the rounds. hit.call(from, to) returns true when a round struck something; ground hits call ground.call(point).
func step(dt: float, s: JetState, fire: bool, hit: Callable, ground: Callable) -> void:
	firing = fire
	_due = minf(_due + dt * craft.gun_rate, 3.0) if fire else minf(_due, 0.99)
	while fire and _due >= 1.0:
		_due -= 1.0
		if _p.size() < MOST:
			shots += 1
			var d := s.basis * Vector3(_rng.randfn(0, 0.0022), _rng.randfn(0, 0.0022), -1.0).normalized()
			_p.append(muzzle(s, shots)); _v.append(s.velocity + d * MUZZLE); _age.append(0.0)
	var i := 0
	while i < _p.size():
		var a := _p[i]
		_v[i] = _v[i] + Vector3(0, -9.81 * dt, 0)
		var b := a + _v[i] * dt
		_age[i] = _age[i] + dt
		var gone: bool = _age[i] > LIFE or hit.call(a, b)
		if not gone and b.y < World.surface_at(b.x, b.z):
			gone = true
			ground.call(Vector3(b.x, World.surface_at(b.x, b.z), b.z))
		if gone:
			var last := _p.size() - 1
			_p[i] = _p[last]; _v[i] = _v[last]; _age[i] = _age[last]
			_p.resize(last); _v.resize(last); _age.resize(last)
		else:
			_p[i] = b
			i += 1

func predict(s: JetState) -> void:
	var p := muzzle(s); var v := s.velocity - s.basis.z * MUZZLE
	has_aim = false
	for i in 40:
		var q := p + v * 0.08 + Vector3(0, -0.5 * 9.81 * 0.0064, 0)
		v.y -= 9.81 * 0.08
		if q.y < World.surface_at(q.x, q.z):
			var lo := 0.0; var hi := 1.0
			for k in 8:
				var m := (lo + hi) * 0.5
				var t := p.lerp(q, m)
				if t.y < World.surface_at(t.x, t.z): hi = m
				else: lo = m
			aim_point = p.lerp(q, hi)
			has_aim = true
			return
		p = q

func draw() -> void:
	_mm.visible_instance_count = _p.size()
	for i in _p.size():
		var d := _v[i].normalized()
		var long := minf(26.0, 4.0 + _age[i] * 300.0)
		var b := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
		b.z *= long
		_mm.set_instance_transform(i, Transform3D(b, _p[i] - d * long * 0.5))
