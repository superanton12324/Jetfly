extends Node3D
## Everything the jet leaves in the air and on the ground. Child of the jet at its origin; bind() gives it the JetState.
## Trails are built from world points and particles are born along the path, so speed and frame rate do not matter.
const JUMP := 200.0                  # metres in one frame that count as a teleport

var state: JetState = null
var explosion: Node3D
var _clock := 0.0
var plane := PlaneSpec.new()
var _flames: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]     # one for each engine
var _faces: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]
var _vapour := MeshInstance3D.new()
var _glow := OmniLight3D.new()
var _contrails: Array[VfxRibbon] = []
var _exhausts: Array[VfxRibbon] = []
var _tips: Array[VfxRibbon] = []
var _puffs: VfxPool                  # tyre smoke and dust
var _flakes: VfxPool                 # leaves and grass
var _tails: Array[Vector3] = []      # where smoke and contrails begin
var _last := Transform3D.IDENTITY
var _fresh := true
var _was_crashed := false
var _wheel_air := [0.0, 0.0, 0.0]    # seconds since each wheel left the ground
var _wheel_burn := [0.0, 0.0, 0.0]   # tyre smoke left to give
var _owed := 0.0
var _owed_dust := 0.0
var _wing := 0.0; var _root := 0.0; var _cone := 0.0; var _vortex := 0.0

func bind(s: JetState) -> void:
	state = s
	restart()

func set_plane(p: PlaneSpec) -> void:
	plane = p
	if is_node_ready():
		_place()
		restart()

func _ready() -> void:
	var tube := _tube(1.15, 12.5); var hot := _mat("flame", 5)
	var quad := QuadMesh.new(); quad.size = Vector2(0.86, 0.86)
	var glow := _mat("hot_face", 4)
	for i in 2:
		_flames[i].mesh = tube; _flames[i].material_override = hot
		_faces[i].mesh = quad; _faces[i].material_override = glow
	var box := BoxMesh.new(); box.size = Vector3(13, 7, 15)
	_vapour.mesh = box
	_vapour.material_override = _mat("vapour", 3)
	_vapour.custom_aabb = AABB(Vector3(-6.5, -2.9, -5), Vector3(13, 7, 15))
	for m: MeshInstance3D in [_flames[0], _flames[1], _faces[0], _faces[1], _vapour]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(m.material_override as ShaderMaterial).set_shader_parameter("noise", VfxPool.noise())
		add_child(m)
	_glow.light_color = Color(1.0, 0.52, 0.24); _glow.omni_range = 26.0; _glow.omni_attenuation = 1.4
	_glow.shadow_enabled = false; _glow.visible = false
	add_child(_glow)
	for i in 2: _contrails.append(VfxRibbon.new(1500, 40.0, {"albedo": Vector3(0.95, 0.96, 0.98), "opacity": 0.85, "life": 190.0, "width0": 1.6, "width1": 34.0,
		"spread_time": 45.0, "appear": 0.10, "lump": 34.0, "erosion": 0.62, "near_fade": 30.0, "sway": 16.0}))
	for i in 2: _exhausts.append(VfxRibbon.new(96, 9.0, {"albedo": Vector3(0.30, 0.27, 0.24), "opacity": 0.16, "life": 3.2, "width0": 0.7, "width1": 4.2,
		"spread_time": 1.4, "appear": 0.015, "lump": 9.0, "erosion": 0.5, "near_fade": 9.0}))
	for i in 2:
		_tips.append(VfxRibbon.new(128, 5.0, {"albedo": Vector3(0.95, 0.96, 0.98), "opacity": 0.9, "life": 1.5, "width0": 0.09, "width1": 0.55,
			"spread_time": 0.8, "appear": 0.0, "lump": 2.6, "erosion": 0.35, "near_fade": 1.0}))
	_puffs = VfxPool.new(280, "puff", VfxPool.book("puff"))
	_flakes = VfxPool.new(260, "flake")
	for n: Node in _contrails + _exhausts + _tips + [_puffs, _flakes]: add_child(n)
	explosion = load("res://vfx/explosion.tscn").instantiate()
	add_child(explosion)
	Game.mode_changed.connect(func(_m): restart())
	Settings.changed.connect(func(_k, _v): _quality())
	_quality()
	_place()

func _quality() -> void:
	var q := clampi(Settings.get_value("quality"), 0, 3)
	_flames[0].material_override.set_shader_parameter("steps", [10, 14, 20, 28][q])
	_vapour.material_override.set_shader_parameter("steps", [10, 14, 20, 28][q])
	_puffs.param("has_motion", q > 0)

static func _mat(n: String, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://vfx/shaders/%s.gdshader" % n)
	m.render_priority = priority
	return m

## Closed cylinder from z = 0 to z = length.
static func _tube(r: float, length: float) -> ArrayMesh:
	var c := CylinderMesh.new(); c.top_radius = r * 1.04; c.bottom_radius = r * 1.04; c.height = length; c.radial_segments = 20; c.rings = 1
	var st := SurfaceTool.new()
	st.append_from(c, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, length * 0.5)))
	return st.commit()

func _place() -> void:
	if _glow.get_parent() == null: return
	var mid := Vector3.ZERO
	for v: Vector3 in plane.nozzles: mid += v / plane.nozzles.size()
	for i in 2:
		var on := i < plane.nozzles.size()
		_flames[i].visible = false; _faces[i].visible = false
		if on:
			_flames[i].position = plane.nozzles[i] + Vector3(0, 0, -0.12)
			_faces[i].position = plane.nozzles[i] + Vector3(0, 0, -0.75)
			_flames[i].scale = Vector3.ONE * maxf(plane.flame, 0.1); _faces[i].scale = Vector3.ONE * maxf(plane.hot, 0.1)
	_glow.position = mid + Vector3(0, 0, 2.4)
	_vapour.position = plane.vapour_at; _vapour.scale = Vector3.ONE * maxf(plane.vapour, 0.1)
	# Engines side by side leave one trail, engines under the wings two
	_tails.assign(plane.nozzles if plane.nozzles.size() > 1 and plane.nozzles[0].distance_to(plane.nozzles[1]) > 3.0 else [mid])

## Forgets all trails, for a new flight.
func restart() -> void:
	_fresh = true
	_was_crashed = false
	_wing = 0.0; _root = 0.0; _cone = 0.0; _vortex = 0.0
	_wheel_burn = [0.0, 0.0, 0.0]; _wheel_air = [0.0, 0.0, 0.0]
	if _contrails.is_empty(): return
	for r: VfxRibbon in _contrails + _exhausts + _tips: r.clear()
	_puffs.clear(); _flakes.clear()
	explosion.clear()

func _process(dt: float) -> void:
	if state == null or not is_visible_in_tree():
		return
	_clock = fposmod(_clock + dt, 600.0)
	var s := state
	var x := get_global_transform_interpolated()
	if _was_crashed and not s.crashed:
		restart()
	if s.crashed and not _was_crashed:
		_was_crashed = true
		var p := s.position
		explosion.explode(p, World.water_level_at(p.x, p.z) > World.NO_WATER, s.velocity)
	if not _fresh and x.origin.distance_to(_last.origin) > JUMP:
		restart()
	if _fresh:
		_last = x; _fresh = false
	var alive := not s.crashed
	_engine(s, alive)
	_air(s, x, dt, alive)
	if alive:
		_ground(s, x, dt)
	_puffs.tick(dt); _flakes.tick(dt)
	_last = x

func _engine(s: JetState, alive: bool) -> void:
	var ab := s.afterburner if alive else 0.0
	var lit := ab > 0.02 and plane.flame > 0.0
	if lit:
		var m: ShaderMaterial = _flames[0].material_override
		m.set_shader_parameter("power", ab)
		m.set_shader_parameter("air", clampf(s.altitude / 12000.0, 0.0, 1.0))
		m.set_shader_parameter("clock", _clock)
	var heat := clampf(0.42 * s.engine_rpm * s.engine_rpm + 0.6 * ab, 0.0, 1.0) if alive and plane.hot > 0.0 else 0.0
	for i in plane.nozzles.size():
		_flames[i].visible = lit
		_faces[i].visible = heat > 0.02
	_faces[0].material_override.set_shader_parameter("heat", heat)
	_faces[0].material_override.set_shader_parameter("clock", _clock)
	_glow.visible = lit
	_glow.light_energy = ab * (3.4 + 0.5 * sin(_clock * 47.0) + 0.35 * sin(_clock * 83.0))

func _air(s: JetState, x: Transform3D, dt: float, alive: bool) -> void:
	if not alive:
		for r: VfxRibbon in _contrails + _exhausts + _tips: r.cut(dt)
		_vapour.visible = false
		return
	var damp := clampf(1.1 - s.altitude / 7000.0, 0.25, 1.0)     # more water in low air
	var q := clampf((s.airspeed - 70.0) / 90.0, 0.0, 1.0)
	var pull := maxf(s.g_load, 0.0) + maxf(s.aoa - 9.0, 0.0) * 0.16
	var ease := 1.0 - exp(-dt * 7.0)
	_wing = lerpf(_wing, smoothstep(4.6, 8.2, pull) * q * damp, ease)
	_root = lerpf(_root, clampf(smoothstep(3.6, 7.0, pull) + smoothstep(13.0, 22.0, s.aoa) * 0.8, 0.0, 1.0) * q * damp, ease)
	_vortex = lerpf(_vortex, smoothstep(2.9, 5.5, pull) * q * lerpf(0.5, 1.0, damp), ease)
	_cone = lerpf(_cone, smoothstep(0.935, 0.975, s.mach) * (1.0 - smoothstep(1.02, 1.07, s.mach)) * clampf(1.25 - s.altitude / 5000.0, 0.0, 1.0), 1.0 - exp(-dt * 4.0))
	_vapour.visible = plane.vapour > 0.0 and maxf(_wing, maxf(_root, _cone)) > 0.02
	if _vapour.visible:
		var m: ShaderMaterial = _vapour.material_override
		m.set_shader_parameter("wing", _wing if _wing > 0.02 else 0.0)
		m.set_shader_parameter("root", _root if _root > 0.02 else 0.0)
		m.set_shader_parameter("cone", _cone if _cone > 0.02 else 0.0)
		m.set_shader_parameter("mach", s.mach)
		m.set_shader_parameter("clock", _clock)
	_tips[0].push(x * plane.tips[0], _vortex, dt)
	_tips[1].push(x * plane.tips[1], _vortex, dt)
	for i in _tails.size():
		var tail: Vector3 = x * _tails[i]
		_contrails[i].push(tail, smoothstep(5700.0, 6500.0, s.altitude) * smoothstep(0.3, 0.7, s.engine_rpm), dt)
		_exhausts[i].push(tail, plane.smoke * smoothstep(0.5, 0.95, s.engine_rpm) * (1.0 - 0.7 * s.afterburner) * smoothstep(30.0, 90.0, s.airspeed), dt)

func _ground(s: JetState, x: Transform3D, dt: float) -> void:
	# Tyre smoke: each wheel by itself, when it meets the ground after a time in the air.
	var speed := s.velocity.length()
	for i in 3:
		var w := plane.wheels[i]
		var p := x * w
		if s.on_ground and s.gear > 0.9 and p.y < World.surface_at(p.x, p.z) + 0.10:
			if _wheel_air[i] > 0.35 and speed > 35.0 * plane.vs:
				_wheel_burn[i] = 0.34 if i > 0 else 0.2
			_wheel_air[i] = 0.0
		else:
			_wheel_air[i] += dt
		if _wheel_burn[i] > 0.0:
			var a := _last * w
			var n := clampi(ceili(p.distance_to(a) / 0.8), 1, 10)
			for k in n:
				var g := a.lerp(p, (k + randf()) / n); g.y = World.surface_at(g.x, g.z) + 0.25
				var c := randf_range(0.62, 0.74)
				_puffs.emit(g, s.velocity * randf_range(0.10, 0.26) + Vector3(randfn(0, 1.2), randf_range(0.6, 2.0), randfn(0, 1.2)), Vector2(1.3, randf_range(4.5, 8.0)), randf_range(1.4, 2.8), 1.5,
					Color(c, c, c * 1.02, (0.27 if i > 0 else 0.18) * minf(_wheel_burn[i] * 5.0, 1.0)), Color(0.5, 0, 0.1, 0.7))
			_wheel_burn[i] -= dt
	# The wake of a very low pass tears loose what lies on the ground. The water module makes its own spray.
	var low := smoothstep(30.0, 7.0, s.agl) * smoothstep(70.0, 170.0, speed)
	if low < 0.03 or s.on_ground: return
	var dir := s.velocity / speed
	var flat := Vector3(dir.x, 0, dir.z).normalized(); var side := Vector3(-flat.z, 0, flat.x)
	var step := (x.origin - _last.origin).length()
	var back := x.origin - dir * (5.0 + s.agl * 0.7)
	if World.water_level_at(back.x, back.z) > World.NO_WATER: return
	var b := World.biome_at(back.x, back.z)
	var loose := clampf(b[2] + b[3] * 0.8 + b[4] * 0.7 + b[6] * 0.7 + b[1] * 0.6 + b[7] * 0.22 + b[0] * 0.18 + b[5] * 0.15, 0.0, 1.0)
	_owed_dust += step / 3.6 * lerpf(0.45, 1.0, loose)
	var tint: Color = explosion.ground_tint(back)
	while _owed_dust > 1.0:
		_owed_dust -= 1.0
		var sg := 1.0 if randf() < 0.5 else -1.0
		var p := back + dir * randf() * step + side * sg * randf_range(1.5, 7.0)
		p.y = World.height_at(p.x, p.z) + 1.0
		var c := tint; c.a = low * lerpf(0.12, 0.80, loose) * randf_range(0.6, 1.0)
		_puffs.emit(p, side * sg * randf_range(3, 10) + flat * speed * randf_range(0.10, 0.30) + Vector3.UP * randf_range(1, 5), Vector2(4.5, randf_range(12, 21)), randf_range(2.6, 4.6), 1.1, c, Color(0.8, 0, 0.1, 0.8))
	var leafy := clampf(b[7] + 0.7 * b[0] + 0.5 * b[5], 0.0, 1.0) * low
	_owed += step / 1.6 * leafy
	while _owed > 1.0:
		_owed -= 1.0
		var p := back + dir * randf() * step + side * randfn(0, 5.0)
		p.y = World.height_at(p.x, p.z) + randf_range(0.2, 1.5)
		var autumn := randf() < b[7] / maxf(b[7] + b[0] + b[5], 0.01)
		var c := Color(0.52, 0.27, 0.09).lerp(Color(0.60, 0.44, 0.14), randf()) if autumn else Color(0.25, 0.29, 0.11).lerp(Color(0.46, 0.42, 0.22), randf())
		c.a = 0.95
		_flakes.emit(p, side * randfn(0, 5.0) + flat * speed * randf_range(0.05, 0.22) + Vector3.UP * randf_range(4, 14), Vector2(randf_range(0.16, 0.34), 0.0), randf_range(2.0, 4.0), 1.2, c, Color(-1.6, 0.65 if autumn else 0.22, 0, 0.8))
