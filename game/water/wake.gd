extends Node3D
## Spray and a foam track on the water when the jet flies low and fast.
const POINTS := 48
const GAP := 14.0          # metres between track points
const LIFE := 7.0
const LOW := 28.0
var materials: Array[ShaderMaterial] = []
var _spray := GPUParticles3D.new()
var _track := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _pts: Array = []       # [position, side, strength, age]
var _strength := 0.0

func build(foam: Texture2D) -> void:
	var tm := ShaderMaterial.new()
	tm.shader = preload("res://water/wake.gdshader")
	tm.render_priority = -8
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://water/spray.gdshader")
	materials = [tm, sm]
	for m in materials: m.set_shader_parameter("foam_tex", foam)
	_track.mesh = _mesh
	_track.material_override = tm
	_track.custom_aabb = AABB(Vector3(-20000, -10, -20000), Vector3(40000, 3000, 40000))
	_track.visible = false
	_spray.amount = 420
	_spray.lifetime = 1.7
	_spray.local_coords = false
	_spray.emitting = false
	_spray.visibility_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 120, 1000))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(5, 0.3, 4)
	p.direction = Vector3(0, 0.75, 0.5)
	p.spread = 38.0
	p.initial_velocity_min = 7.0; p.initial_velocity_max = 21.0
	p.gravity = Vector3(0, -9.8, 0)
	p.damping_min = 1.0; p.damping_max = 4.0
	p.scale_min = 0.7; p.scale_max = 1.5
	_spray.process_material = p
	_spray.draw_pass_1 = QuadMesh.new()
	_spray.material_override = sm
	for n: GeometryInstance3D in [_track, _spray]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
	Game.mode_changed.connect(func(_m): _pts.clear(); _strength = 0.0)

func _process(d: float) -> void:
	var s: JetState = Game.jet.state if is_instance_valid(Game.jet) else null
	var want := 0.0
	var at := Vector3.ZERO
	if s and not s.crashed and s.airspeed > 60.0 and s.position.y < 1400.0:
		var behind := s.position + s.basis.z * 9.0
		var level := World.water_level_at(behind.x, behind.z)
		if level > World.NO_WATER + 1.0:
			var h := behind.y - level
			at = Vector3(behind.x, level + (get_parent().wave_height(behind.x, behind.z) if level < 0.1 else 0.0), behind.z)
			want = clampf((LOW - h) / (LOW - 6.0), 0.0, 1.0) * clampf((s.airspeed - 60.0) / 120.0, 0.0, 1.0)
	_strength = want if want < _strength else lerpf(_strength, want, minf(d * 6.0, 1.0))
	_spray.emitting = _strength > 0.03
	if _spray.emitting:
		var f := Vector3(s.velocity.x, 0, s.velocity.z).normalized()
		_spray.global_transform = Transform3D(Basis(Vector3.UP.cross(-f).normalized(), Vector3.UP, -f), at)
		_spray.amount_ratio = clampf(0.25 + 0.75 * _strength, 0.0, 1.0)
		_spray.speed_scale = 1.0
		if _pts.is_empty() or (_pts[-1][0] as Vector3).distance_to(at) > GAP:
			_pts.append([at, Vector3(-f.z, 0, f.x), _strength, 0.0])
			if _pts.size() > POINTS * 3: _pts.pop_front()
	if _pts.is_empty():
		_track.visible = false
		return
	for p: Array in _pts: p[3] += d
	while not _pts.is_empty() and _pts[0][3] > LIFE: _pts.pop_front()
	_mesh.clear_surfaces()
	_track.visible = _pts.size() > 1
	if not _track.visible: return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _pts.size():
		var p: Array = _pts[i]
		var gap: float = 0.0 if i == 0 or i == _pts.size() - 1 or (p[0] as Vector3).distance_to(_pts[i - 1][0]) > GAP * 4.0 else 1.0
		var w: float = 4.0 + 3.2 * p[3]
		for side: float in [-1.0, 1.0]:
			_mesh.surface_set_color(Color(p[2] * gap, p[3] / LIFE, 0))
			_mesh.surface_set_uv(Vector2(side, w))
			_mesh.surface_add_vertex(p[0] + p[1] * side * w + Vector3(0, 0.2, 0))
	_mesh.surface_end()
