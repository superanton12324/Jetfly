extends Node3D
## Picture stand for the jet: --jcam=x,y,z --jlook=x,y,z --jfov=40 --gear=0.5 --stick=x,y --rud=1 --flaps=1 --brake=1
## --thr=1 --ab=1 --canopy=1 --cockpit --night=1 --sun=elevation,azimuth --parked  (jet space, metres)
var state := JetState.new()

func f(k: String, d := 0.0) -> float:
	return float(Shot.args.get(k, str(d)))

func v3(k: String, d: Vector3) -> Vector3:
	if not Shot.args.has(k): return d
	var p: PackedStringArray = Shot.args[k].split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _ready() -> void:
	var parked: bool = Shot.args.has("parked")
	var j: Node3D = load("res://jet/jet_parked.tscn" if parked else "res://jet/jet_visual.tscn").instantiate()
	var s := state
	s.gear = f("gear", 1.0); s.rudder = f("rud"); s.flaps = f("flaps"); s.airbrake = f("brake"); s.canopy = f("canopy")
	s.throttle = f("thr"); s.engine_rpm = f("thr"); s.afterburner = f("ab"); s.on_ground = s.gear > 0.99
	if Shot.args.has("stick"):
		var p: PackedStringArray = Shot.args.stick.split(","); s.stick = Vector2(float(p[0]), float(p[1]))
	s.airspeed = f("kt", 390.0) * 0.5144; s.altitude = f("alt", 2140.0); s.agl = s.altitude; s.mach = s.airspeed / 335.0
	s.heading = f("hdg", 47.0); s.pitch = f("pitch", 6.0); s.roll = f("roll", -18.0); s.aoa = f("aoa", 4.0); s.g_load = f("g", 1.6)
	s.vertical_speed = 21.0; s.warning = String(Shot.args.get("warn", ""))
	var body := Node3D.new(); add_child(body)
	if Shot.args.has("cockpit"):
		body.basis = Basis(Vector3.RIGHT, deg_to_rad(s.pitch)) * Basis(Vector3.BACK, deg_to_rad(-s.roll))
	if not parked:
		j.bind(s)
		j.night_override = f("night")
	body.add_child(j)
	s.basis = body.global_basis; s.position = Vector3.ZERO; s.velocity = -body.global_basis.z * s.airspeed
	var night := f("night")
	var sun := DirectionalLight3D.new(); add_child(sun)
	var e: PackedStringArray = String(Shot.args.get("sun", "30,-150")).split(",")
	sun.rotation_degrees = Vector3(-float(e[0]), float(e[1]), 0)
	sun.light_color = Color(1, 0.91, 0.78); sun.light_energy = 2.4 * (1.0 - night); sun.light_angular_distance = 0.5
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0
	var w := WorldEnvironment.new(); w.environment = Environment.new(); add_child(w)
	var env := w.environment
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new(); env.sky.sky_material = sky
	sky.sky_top_color = Color(0.20, 0.33, 0.55); sky.sky_horizon_color = Color(0.70, 0.72, 0.74); sky.ground_horizon_color = Color(0.62, 0.62, 0.60); sky.ground_bottom_color = Color(0.20, 0.20, 0.19)
	sky.energy_multiplier = lerpf(1.0, 0.03, night)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.ssao_enabled = true; env.glow_enabled = true
	if not Shot.args.has("cockpit") and not Shot.args.has("air"):
		var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = Vector2(200, 200); g.position.y = -1.95; add_child(g)
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.355, 0.34); m.roughness = 0.85; g.material_override = m
	var c := Camera3D.new(); c.near = 0.05; c.far = 4000.0
	if Shot.args.has("cockpit"):
		j.set_cockpit_view(true)
		j.get_node("PilotEye").add_child(c); c.fov = f("jfov", 70.0); c.rotation_degrees = Vector3(f("tilt", -8.0), f("pan"), 0)
	else:
		add_child(c); c.fov = f("jfov", 34.0); c.position = v3("jcam", Vector3(-12, 1.2, -15)); c.look_at(v3("jlook", Vector3(0, 0, -0.8)))
	c.make_current()
	get_viewport().msaa_3d = Viewport.MSAA_4X
