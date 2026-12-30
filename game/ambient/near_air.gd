extends Node3D
## Pollen, leaves, sand and snow around the camera, chosen by the country below it.
var _motes := MultiMeshInstance3D.new(); var _carpet := MultiMeshInstance3D.new()
var _wind := Vector2(4, 1)
var _mix := Vector4.ZERO; var _want := Vector4.ZERO; var _flow := 0.0; var _flow_want := 0.0
var _last := Vector3.ZERO
var _time := 0.0; var _way := Vector2.ZERO

func build() -> void:
	_setup(_motes, "motes", VfxPool.quad(), 520, func(_i): return Vector3.ZERO)
	var p := PlaneMesh.new(); p.size = Vector2(2, 2); p.subdivide_width = 6; p.subdivide_depth = 1
	_setup(_carpet, "drift", p, 130, func(_i): return Vector3(randf() * 900.0, 0, randf() * 900.0))
	_carpet.material_override.set_shader_parameter("noise", VfxPool.noise())

func _setup(n: MultiMeshInstance3D, shader: String, mesh: Mesh, count: int, at: Callable) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at.call(i)))
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), float(i) / count))
	n.multimesh = mm
	var m := ShaderMaterial.new(); m.shader = load("res://ambient/%s.gdshader" % shader); m.render_priority = 2
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.custom_aabb = AABB(Vector3(-40000, -3000, -40000), Vector3(80000, 20000, 80000)); n.visible = false
	add_child(n)

## Twice a second or so.
func look(eye: Vector3, hour: float, weather: int, q: int, wind: Vector2) -> void:
	_wind = wind
	var b := World.biome_at(eye.x, eye.z)
	var ground := World.surface_at(eye.x, eye.z); var over := eye.y - ground
	var wet := World.water_level_at(eye.x, eye.z) > -900.0
	var dry := 1.0 if weather < 3 else 0.0; var low := 1.0 - smoothstep(25.0, 70.0, over)
	var sunny := 1.0 if weather < 2 and hour > 6.0 and hour < 20.0 else 0.2
	var snow := b[1] * smoothstep(1250.0, 1500.0, ground); var sand := b[2] + 0.5 * b[3]
	_want = Vector4((b[0] + b[7] * 0.4 + b[1] * 0.3 * (1.0 - snow)) * 0.45 * sunny, b[7] * 0.55, sand * 0.5, snow * 0.8) * low * dry * [0.0, 0.5, 1.0, 1.0][q]
	var c := maxf(snow, sand * (0.35 if weather == 0 else 0.7)) * (1.0 - smoothstep(180.0, 420.0, over)) * (0.0 if wet else 1.0)
	_flow_want = c * dry if q > 0 else 0.0
	if _flow < 0.02: _carpet.material_override.set_shader_parameter("tint", Vector3(0.86, 0.9, 0.95) if snow > sand else Vector3(1.6, 1.42, 1.18))

func tick(dt: float, eye: Vector3) -> void:
	var speed := eye.distance_to(_last) / dt if dt > 0.0 else 0.0
	_last = eye
	_mix = _mix.lerp(_want if speed < 140.0 else Vector4.ZERO, 1.0 - exp(-dt * 2.0))
	_flow = lerpf(_flow, _flow_want, 1.0 - exp(-dt * 1.2))
	_motes.visible = _mix.x + _mix.y + _mix.z + _mix.w > 0.01
	_carpet.visible = _flow > 0.02
	_time = fposmod(_time + dt, 3600.0)
	_way += _wind * dt
	if _way.length() > 20000.0: _way = Vector2.ZERO
	if _motes.visible:
		_motes.basis = Basis(Vector3(1, _time, _way.x), Vector3(_way.y, 1, 0), Vector3(0, 0, 1))
		_motes.material_override.set_shader_parameter("mix4", _mix)
	if _carpet.visible:
		_carpet.material_override.set_shader_parameter("amount", _flow * 1.7)
		_carpet.material_override.set_shader_parameter("way", _way)
