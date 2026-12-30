extends Node3D
## Test range for the post effects: shiny spheres, boxes, fast movers, a sun and terrain,
## so that no other module is needed. Arguments (after "--"):
##   --move=x,y,z  camera speed in m/s     --chase  camera follows a jet-like body at 250 m/s
##   --probe       print the engine buffers and motion vectors   --nofx  leave the effects out
##   --godot=ssr,ssil,ssao   use the engine's own effects        --state=mach:1.0,g_load:7
##   --sun=azimuth,elevation in degrees
var _t := 0.0
var _movers: Array[Node3D] = []
var _jet: Node3D
var state := JetState.new()
var _cam_speed := Vector3.ZERO
var _cam_base := Vector3.INF
var _terrain: MeshInstance3D

func _ready() -> void:
	var a: Dictionary = Shot.args
	var scale := float(Settings.get_value("render_scale"))
	get_viewport().scaling_3d_scale = scale
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	Settings.changed.connect(func(k, v): if k == "render_scale": get_viewport().scaling_3d_scale = v)
	_light(a)
	_ground()
	_objects()
	if a.has("chase") or a.has("state"):
		_make_jet(a)
	if a.has("move"):
		var p: PackedStringArray = a.move.split(",")
		_cam_speed = Vector3(float(p[0]), float(p[1]), float(p[2]))
	if a.has("probe"):
		add_child(load("res://fx/probe.gd").new())
	elif not a.has("nofx"):
		add_child(load("res://fx/postfx.tscn").instantiate())

func _light(a: Dictionary) -> void:
	var az := 215.0; var el := 18.0
	if a.has("sun"):
		az = float(a.sun.get_slice(",", 0)); el = float(a.sun.get_slice(",", 1))
	var d := Vector3(sin(deg_to_rad(az)) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), -cos(deg_to_rad(az)) * cos(deg_to_rad(el)))
	var l := DirectionalLight3D.new()
	l.name = "Sun"
	l.shadow_enabled = true
	l.light_energy = 2.2
	l.light_color = Color(1.0, 0.86, 0.68)
	l.directional_shadow_max_distance = 900.0
	add_child(l)
	l.look_at_from_position(d, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("g_sun_dir", d)
	RenderingServer.global_shader_parameter_set("g_sun_color", Vector3(1.0, 0.86, 0.68) * 2.2)
	var e := WorldEnvironment.new()
	e.add_to_group("world_env")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = Color(0.16, 0.30, 0.52); m.sky_horizon_color = Color(0.72, 0.66, 0.58)
	m.ground_bottom_color = Color(0.20, 0.19, 0.17); m.ground_horizon_color = Color(0.62, 0.58, 0.52)
	m.sun_angle_max = 6.0; m.sun_curve = 0.08
	env.sky.sky_material = m
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.64, 0.62); env.fog_density = 0.00006
	for g in str(a.get("godot", "")).split(",", false):
		env.set(g + "_enabled", true)
	e.environment = env
	add_child(e)

## A camera-centred grid that snaps to its cells, like a terrain clipmap.
func _ground() -> void:
	_terrain = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(12000, 12000); p.subdivide_width = 599; p.subdivide_depth = 599
	_terrain.mesh = p
	_terrain.custom_aabb = AABB(Vector3(-6000, -300, -6000), Vector3(12000, 3600, 12000))
	var m := ShaderMaterial.new()
	m.shader = load("res://fx/test_ground.gdshader")
	_terrain.material_override = m
	_terrain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_terrain)

func _mat(c: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.metallic = metallic; m.roughness = rough
	return m

func _add(mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh; i.material_override = m
	i.position = Vector3(pos.x, 40.0 + pos.y, pos.z)
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(i)
	return i

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = s; return b

func _objects() -> void:
	# Wet runway strip, walls and a hall that is open towards +z.
	_add(_box(Vector3(60, 0.3, 700)), Vector3(0, 0.05, 0), _mat(Color(0.06, 0.06, 0.065), 0.0, 0.12))
	var wall := _mat(Color(0.62, 0.60, 0.56), 0.0, 0.8)
	var metal := _mat(Color(0.55, 0.57, 0.60), 0.9, 0.32)
	_add(_box(Vector3(1.5, 14, 40)), Vector3(38, 7, -10), metal)
	_add(_box(Vector3(1.5, 14, 40)), Vector3(78, 7, -10), wall)
	_add(_box(Vector3(41, 1.5, 40)), Vector3(58, 14.5, -10), wall)
	_add(_box(Vector3(41, 14, 1.5)), Vector3(58, 7, -30), _mat(Color(0.65, 0.18, 0.10), 0.0, 0.8))
	_add(_box(Vector3(41, 0.4, 40)), Vector3(58, 0.1, -10), _mat(Color(0.35, 0.36, 0.37), 0.0, 0.35))
	for i in 5:
		var s := SphereMesh.new(); s.radius = 3.0; s.height = 6.0; s.radial_segments = 96; s.rings = 48
		_add(s, Vector3(-16.0 + i * 8.0, 3.4, -12), _mat(Color(0.75, 0.75, 0.78) if i % 2 == 0 else Color(0.9, 0.55, 0.25), 1.0 if i < 3 else 0.0, 0.04 + 0.14 * i))
	_add(_box(Vector3(5, 5, 5)), Vector3(46, 2.7, -2), _mat(Color(0.2, 0.45, 0.25), 0.0, 0.7))
	_add(_box(Vector3(4, 8, 4)), Vector3(64, 4.2, -14), _mat(Color(0.85, 0.80, 0.70), 0.0, 0.6))
	for i in 24:
		_add(_box(Vector3(2.0, 3.0 + 2.0 * (i % 3), 2.0)), Vector3(-45.0, 2.0, -200.0 + i * 17.0), wall)
	# Fast movers: three across, one turning blade.
	for i in 3:
		_movers.append(_add(_box(Vector3(6, 2, 2)), Vector3(0, 9.0 + 3.5 * i, -24), _mat(Color(0.8, 0.75, 0.3), 0.2, 0.4)))
	_movers.append(_add(_box(Vector3(12, 0.8, 0.8)), Vector3(-24, 9, -14), _mat(Color(0.8, 0.8, 0.8), 0.5, 0.3)))

func _part(mesh: Mesh, pos: Vector3, rot: Vector3, scl: Vector3, m: Material) -> void:
	var i := MeshInstance3D.new()
	i.mesh = mesh; i.position = pos; i.rotation_degrees = rot; i.scale = scl; i.material_override = m
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_jet.add_child(i)

func _make_jet(a: Dictionary) -> void:
	_jet = Node3D.new()
	_jet.set_script(load("res://fx/test_jet.gd"))
	_jet.state = state
	_jet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_jet)
	var grey := _mat(Color(0.42, 0.45, 0.48), 0.25, 0.34)
	var body := CapsuleMesh.new(); body.radius = 0.9; body.height = 15.0; body.radial_segments = 48
	_part(body, Vector3.ZERO, Vector3(90, 0, 0), Vector3.ONE, grey)
	_part(_box(Vector3(10, 0.15, 3.2)), Vector3(0, 0, 1.5), Vector3.ZERO, Vector3.ONE, grey)
	_part(_box(Vector3(0.15, 3, 2.6)), Vector3(0, 1.8, 5.8), Vector3.ZERO, Vector3.ONE, grey)
	_part(_box(Vector3(5.4, 0.12, 1.8)), Vector3(0, 0, 6.2), Vector3.ZERO, Vector3.ONE, grey)
	var c := SphereMesh.new(); c.radius = 0.7; c.height = 1.4
	_part(c, Vector3(0, 0.75, -3.6), Vector3.ZERO, Vector3(0.8, 0.8, 2.2), _mat(Color(0.05, 0.045, 0.03), 0.6, 0.05))
	state.airspeed = 250.0; state.g_load = 1.0; state.on_ground = false; state.gear = 0.0
	state.velocity = Vector3(0, 0, -250)
	for kv in str(a.get("state", "")).split(",", false):
		state.set(kv.get_slice(":", 0), str_to_var(kv.get_slice(":", 1)))
	Game.register_jet(_jet)

func _process(d: float) -> void:
	if Shot.args.has("fixed"):
		d = float(Shot.args.fixed)
	_t += d
	for i in _movers.size():
		if i < 3:
			_movers[i].position.x = 60.0 * sin(_t * (1.0 + 0.6 * i) + i)
		else:
			_movers[i].rotation.z = _t * 18.0
	var cam := get_viewport().get_camera_3d()
	if _jet:
		var alt := float(Shot.args.get("alt", "60"))
		var z := 1500.0 - fmod(_t * 250.0, 3000.0) if Shot.args.has("chase") else 0.0
		_jet.position = Vector3(float(Shot.args.get("jetx", "-120")), 40.0 + alt + sin(_t * 1.3) * 0.6, z)
		_jet.rotation = Vector3(0.03, 0, 0.12 * sin(_t * 0.7))
		state.position = _jet.position; state.basis = _jet.basis
		if cam and Shot.args.has("chase"):
			var o: PackedStringArray = str(Shot.args.get("off", "4,4.5,19")).split(",")
			cam.position = _jet.position + Vector3(float(o[0]), float(o[1]), float(o[2]))
			cam.look_at(_jet.position + Vector3(0, 1.0, -8.0))
	elif cam and _cam_speed != Vector3.ZERO:
		if _cam_base == Vector3.INF:
			_cam_base = cam.position
			_t = 0.0
		cam.position = _cam_base + _cam_speed * fmod(_t, 6.0)
	if cam:
		_terrain.position = Vector3(snappedf(cam.position.x, 20.0), 0, snappedf(cam.position.z, 20.0))
