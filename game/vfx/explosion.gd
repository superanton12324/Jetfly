extends Node3D
## Crash effect. explode(pos, on_water, velocity) may be called again and again; clear() removes everything.
## Built once and kept, so that nothing has to load at the moment of the crash.
@export var auto_free := false       # for one-shot use: removes itself when the smoke is gone
const LAST := 75.0
const COLUMN := 42.0                 # seconds the wreck keeps smoking

var _smoke := VfxPool.new(90, "puff", VfxPool.book("puff", {"contrast": 0.9}))
var _trail := VfxPool.new(110, "puff", VfxPool.book("puff"))
var _fire := VfxPool.new(40, "puff", VfxPool.book("explosion", {"upright": true, "baked_fade": true}))
var _tall := VfxPool.new(3, "puff", VfxPool.book("column", {"upright": true, "baked_fade": true}))
var _spray := VfxPool.new(16, "puff", VfxPool.book("spray", {"upright": true, "baked_fade": true}))
var _sparks := VfxPool.new(170, "spark", {"stretch": 0.028})
var _pools: Array[VfxPool] = [_smoke, _trail, _fire, _tall, _spray, _sparks]
var _light := OmniLight3D.new()
var _scorch := Decal.new()
var _shock := MeshInstance3D.new()
var _foam := MeshInstance3D.new()
var _bits := MultiMeshInstance3D.new()
var _body: Array[Dictionary] = []
var _t := -1.0
var _water := false
var _at := Vector3.ZERO
var _air := false
var _next_smoke := 0.0
var _next_fire := 0.0
var _seed := 0.0

func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _ready() -> void:
	for i in _pools.size():
		add_child(_pools[i])
		_pools[i].material_override.render_priority = [0, 1, 2, 2, 3, 4][i]
	_light.omni_range = 160.0; _light.omni_attenuation = 1.3; _light.shadow_enabled = false; _light.visible = false
	_light.light_volumetric_fog_energy = 0.0
	_scorch.texture_albedo = VfxPool.tex("scorch")
	_scorch.size = Vector3(44, 14, 44); _scorch.upper_fade = 0.4; _scorch.lower_fade = 0.4; _scorch.normal_fade = 0.2
	_scorch.visible = false
	var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 48; ball.rings = 24
	_shock.mesh = ball
	_shock.material_override = _mat("shock"); _shock.visible = false
	var plane := PlaneMesh.new(); plane.size = Vector2(90, 90)
	_foam.mesh = plane
	_foam.material_override = _mat("foam"); _foam.visible = false
	_foam.material_override.set_shader_parameter("noise", VfxPool.noise())
	_foam.material_override.render_priority = -1
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _shard(); mm.instance_count = 22
	_bits.multimesh = mm; _bits.visible = false
	_bits.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	for n: Node3D in [_light, _scorch, _shock, _foam, _bits]:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
	set_process(false)

static func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://vfx/shaders/%s.gdshader" % n)
	return m

## A bent, torn plate.
static func _shard() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var top := [Vector3(-0.9, 0.0, -0.4), Vector3(-0.2, 0.22, -0.65), Vector3(0.75, 0.1, -0.35), Vector3(0.95, -0.12, 0.3), Vector3(0.1, 0.16, 0.55), Vector3(-0.6, 0.02, 0.4)]
	var mid := Vector3(0.05, 0.3, -0.02)
	for i in 6:
		var a: Vector3 = top[i]; var b: Vector3 = top[(i + 1) % 6]; var dn := Vector3(0, -0.12, 0)
		for v: Vector3 in [mid, a, b, mid + dn * 2.0, b + dn, a + dn, a, a + dn, b, b, a + dn, b + dn]:
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.22, 0.23); m.metallic = 0.6; m.roughness = 0.55; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()

func clear() -> void:
	_t = -1.0
	for p in _pools: p.clear()
	for n: Node3D in [_light, _scorch, _shock, _foam, _bits]: n.visible = false
	_body.clear()
	set_process(false)

func explode(pos: Vector3, on_water: bool, velocity := Vector3.ZERO) -> void:
	clear()
	if Settings.get_value("quality") < 1: _smoke.param("has_motion", false)
	var ground := World.surface_at(pos.x, pos.z)
	_air = pos.y > ground + 9.0          # hit a building or a mast high up
	_at = pos if _air else Vector3(pos.x, ground, pos.z)
	_water = on_water and not _air
	_t = 0.0; _next_smoke = 0.7; _next_fire = 1.1; _seed = randf() * 100.0
	global_position = _at
	var go := velocity.limit_length(260.0)
	go.y = absf(go.y) * 0.25
	var flat := Vector3(go.x, 0, go.z)
	_shock.visible = true
	_light.visible = true
	_light.global_position = _at + Vector3.UP * 12.0
	if _water:
		_splash(flat)
	else:
		_blast(flat)
	_throw(flat)
	set_process(true)

func _ring(i: int, n: int, jitter := 0.5) -> Vector3:
	var a := TAU * (i + jitter * randf()) / n
	return Vector3(cos(a), 0, sin(a))

func _blast(flat: Vector3) -> void:
	var dark := Color(0.055, 0.05, 0.045)
	_fire.emit(_at, flat * 0.10, Vector2(58, 84), 7.0, 0.8, dark, Color(1.5, 1.0, 0, 0.3))
	for i in 5:
		var d := _ring(i, 5)
		_fire.emit(_at + d * randf_range(5, 10) + flat * 0.05, d * 7.0 + flat * randf_range(0.05, 0.28), Vector2(26, 46) * randf_range(0.8, 1.15), randf_range(4.2, 6.0), 0.9, dark, Color(1.5, 1.05, 0, 0.4), 0.04 + 0.09 * i)
	var dust := ground_tint(_at) if not _air else Color(0.4, 0.38, 0.35)
	if not _air:
		for i in 18:
			var d := _ring(i, 18)
			dust.a = randf_range(0.35, 0.6)
			_smoke.emit(_at + d * 5.0 + Vector3.UP * 1.5, d * randf_range(42, 62) + flat * 0.12, Vector2(4, randf_range(12, 18)), randf_range(2.4, 3.8), 2.1, dust, Color(0.7, 0, 0.1, 0.4))
		_scorch.visible = true
		var n := World.normal_at(_at.x, _at.z)
		var x := n.cross(Vector3.FORWARD.rotated(Vector3.UP, _seed)).normalized()
		_scorch.global_transform = Transform3D(Basis(x, n, x.cross(n)), _at)
	for i in 120:
		var d := Vector3(randfn(0, 1), absf(randfn(0, 1)) + 0.25, randfn(0, 1)).normalized()
		_sparks.emit(_at + Vector3.UP * 2.0, d * randf_range(18, 75) + flat * randf_range(0.0, 0.4), Vector2(0.28, 0.07), randf_range(0.9, 2.8), 0.9, Color(9, 5.2, 2.0, 1), Color(1, 0, 0, 0), randf() * 0.1)

func _splash(flat: Vector3) -> void:
	var white := Color(0.86, 0.90, 0.93)
	_fire.emit(_at, Vector3.ZERO, Vector2(20, 26), 2.6, 1.0, Color(0.3, 0.29, 0.28, 0.8), Color(2.0, 0.8, 0, 0.3))
	_tall.emit(_at, flat * 0.02, Vector2(74, 80), 6.4, 1.0, white, Color(0, 0, 0, 0.15))
	_tall.emit(_at + flat.normalized() * 9.0, flat * 0.05, Vector2(46, 52), 5.2, 1.0, white, Color(0, 0, 0, 0.15), 0.18)
	for i in 9:
		var d := _ring(i, 9)
		_spray.emit(_at + d * randf_range(8, 15) + flat * randf_range(0.0, 0.12), d * 5.0 + flat * 0.05, Vector2(20, 28) * randf_range(0.8, 1.3), randf_range(2.6, 3.6), 1.0, white, Color(0, 0, 0, 0.2), 0.05 + randf() * 0.3)
	for i in 16:
		var d := _ring(i, 16)
		_smoke.emit(_at + d * randf_range(3, 10) + Vector3.UP * randf_range(2, 14), d * randf_range(4, 12) + Vector3.UP * randf_range(0, 6), Vector2(8, 24), randf_range(4.5, 8.0), 0.8, Color(0.88, 0.91, 0.94, randf_range(0.16, 0.34)), Color(-0.7, 0, 0.1, 0.8), 0.4 + randf() * 1.4)
	_foam.visible = true
	_foam.global_position = _at + Vector3.UP * 0.25

func _throw(flat: Vector3) -> void:
	_bits.visible = true
	for i in 22:
		var d := Vector3(randfn(0, 1), absf(randfn(0, 0.9)) + 0.45, randfn(0, 1)).normalized()
		_body.append({"p": _at + Vector3.UP * 1.5 + d * 2.0, "v": d * randf_range(14, 46) + flat * randf_range(0.05, 0.42),
			"r": Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), "axis": Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(),
			"spin": randf_range(4, 15), "s": Vector3(randf_range(0.5, 1.5), randf_range(0.6, 1.3), randf_range(0.4, 1.4)) * (1.5 if i < 5 else 0.75),
			"smoke": i < 7, "next": 0.0, "rest": false})

static func ground_tint(p: Vector3) -> Color:
	var b := World.biome_at(p.x, p.z)
	var c := [Vector3(0.44, 0.39, 0.29), Vector3(0.55, 0.54, 0.52), Vector3(0.74, 0.59, 0.41), Vector3(0.66, 0.42, 0.28), Vector3(0.76, 0.70, 0.57), Vector3(0.46, 0.45, 0.42), Vector3(0.17, 0.16, 0.155), Vector3(0.42, 0.34, 0.24)]
	var s := Vector3.ZERO; var w := 0.001
	for i in 8:
		s += c[i] * b[i]; w += b[i]
	if b[1] / w > 0.4 and p.y > 1150.0:
		return Color(0.86, 0.89, 0.93)
	s /= w
	return Color(s.x, s.y, s.z) if w > 0.05 else Color(0.5, 0.46, 0.4)

func _process(dt: float) -> void:
	_t += dt
	for p in _pools: p.tick(dt)
	# Light: a flash, then the fireball, then a flicker from the wreck.
	var burn := 0.0 if _water else clampf(1.0 - _t / 24.0, 0.0, 1.0)
	var e := 26.0 * exp(-_t * 9.0) + (0.0 if _water else 13.0 * exp(-_t * 1.25)) + burn * (0.9 + 0.35 * sin(_t * 17.0 + 2.0 * sin(_t * 7.3)))
	_light.light_energy = e
	_light.light_color = Color(1.0, 0.86, 0.66).lerp(Color(1.0, 0.45, 0.16), clampf(_t * 1.6, 0, 1))
	_light.visible = e > 0.02
	_shock.visible = _t < 0.42
	if _shock.visible:
		_shock.scale = Vector3.ONE * (4.0 + 330.0 * _t)
		_shock.material_override.set_shader_parameter("strength", 0.32 * pow(1.0 - _t / 0.42, 2.0))
	if _foam.visible:
		_foam.material_override.set_shader_parameter("age", _t)
		_foam.visible = _t < 26.0
	if not _water:
		_wreck()
	_move_bits(dt)
	if _t > LAST:
		if auto_free: queue_free()
		else: _t = LAST; set_process(false)

func _wreck() -> void:
	var left := 1.0 - _t / COLUMN
	if left > 0.0 and _t > _next_smoke:
		_next_smoke = _t + lerpf(0.7, 0.34, left)
		var g := randf_range(0.022, 0.045)
		_smoke.emit(_at + Vector3(randfn(0, 2), 3.0, randfn(0, 2)), Vector3(randfn(0, 1.2), randf_range(5, 8), randfn(0, 1.2)), Vector2(12, randf_range(46, 60)) * lerpf(0.6, 1.0, left), 19.0, 0.35, Color(g, g * 0.96, g * 0.92, lerpf(0.5, 0.95, left)), Color(4.0, 0, 0.05, 0.85))
	if _t < 24.0 and _t > _next_fire:
		var k := 1.0 - _t / 24.0
		_next_fire = _t + randf_range(0.28, 0.5)
		var d := _ring(randi() % 7, 7) * randf_range(0.0, 7.0)
		_fire.emit(_at + d, Vector3(0, 0.5, 0), Vector2(7, 13) * randf_range(0.7, 1.2) * lerpf(0.5, 1.1, k), randf_range(2.4, 3.4), 0.6, Color(0.04, 0.036, 0.033, 0.85), Color(3.0, 1.1, 0.0, 0.7))

func _move_bits(dt: float) -> void:
	if not _bits.visible: return
	var mm := _bits.multimesh
	for i in _body.size():
		var b := _body[i]
		if not b.rest:
			b.v.y -= 9.8 * dt
			b.v *= exp(-0.22 * dt)
			b.p += b.v * dt
			b.r = Basis(b.axis, b.spin * dt) * b.r
			var h := World.surface_at(b.p.x, b.p.z)
			if b.p.y < h + 0.15:
				if World.water_level_at(b.p.x, b.p.z) > World.NO_WATER:
					_spray.emit(Vector3(b.p.x, h, b.p.z), Vector3.ZERO, Vector2(5, 7), 1.3, 1.0, Color(0.86, 0.9, 0.93), Color(0, 0, 0, 0))
					b.s = Vector3.ONE * 0.001; b.rest = true
				else:
					b.p.y = h + 0.15
					if not _water and b.v.length() > 9.0:
						var c := ground_tint(b.p); c.a = 0.5
						_trail.emit(b.p, Vector3(b.v.x * 0.15, 2.0, b.v.z * 0.15), Vector2(1.5, 6.0), 1.6, 1.5, c, Color(0.4, 0, 0.1, 0.5))
					b.v = Vector3(b.v.x * 0.55, absf(b.v.y) * 0.34, b.v.z * 0.55); b.spin *= 0.6
					if b.v.length() < 2.0: b.rest = true
			if b.smoke and not b.rest and _t > b.next and _t < 5.0:
				b.next = _t + 0.075
				_trail.emit(b.p, b.v * 0.12, Vector2(1.0, 5.0), 2.2, 1.2, Color(0.05, 0.047, 0.045, 0.7), Color(0.8, 0, 0.05, 0.6))
		mm.set_instance_transform(i, Transform3D((b.r as Basis) * Basis.from_scale(b.s), b.p - _at))
	if _t > 40.0: _bits.visible = false
