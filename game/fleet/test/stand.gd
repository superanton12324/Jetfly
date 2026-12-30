extends Node3D
## Picture stand for the fleet: --plane=halberd --jcam=x,y,z --jlook=x,y,z --jfov=34 --gear=0..1 --stick=x,y --rud --flaps --brake --thr --ab --rpm
## --cockpit --night=1 --sun=elevation,azimuth --air
var state := JetState.new()
func f(k: String, d := 0.0) -> float: return float(Shot.args.get(k, str(d)))
func v3(k: String, d: Vector3) -> Vector3:
	if not Shot.args.has(k): return d
	var p: PackedStringArray = Shot.args[k].split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _ready() -> void:
	var id: String = Shot.args.get("plane", "halberd")
	var j: Node3D
	if id == "light": j = load("res://jet/jet_visual.tscn").instantiate()
	else: j = PlaneVisual.new(); j.id = id
	var s := state
	s.gear = f("gear", 1.0); s.rudder = f("rud"); s.flaps = f("flaps"); s.airbrake = f("brake"); s.throttle = f("thr"); s.engine_rpm = f("rpm", f("thr")); s.afterburner = f("ab"); s.on_ground = s.gear > 0.99
	if Shot.args.has("stick"): var p: PackedStringArray = Shot.args.stick.split(","); s.stick = Vector2(float(p[0]), float(p[1]))
	s.airspeed = f("ms", 150.0); s.altitude = 1240.0; s.heading = f("hdg", 47.0); s.pitch = f("pitch", 0.0); s.roll = f("roll", 0.0); s.aoa = f("aoa", 0.0); s.vertical_speed = 4.0
	var body := Node3D.new(); add_child(body)
	body.basis = Basis(Vector3.RIGHT, deg_to_rad(s.pitch)) * Basis(Vector3.BACK, deg_to_rad(-s.roll))
	j.bind(s); j.night_override = f("night"); body.add_child(j)
	var night := f("night"); var sun := DirectionalLight3D.new(); add_child(sun)
	var e: PackedStringArray = String(Shot.args.get("sun", "34,-150")).split(","); sun.rotation_degrees = Vector3(-float(e[0]), float(e[1]), 0)
	sun.light_color = Color(1, 0.91, 0.78); sun.light_energy = 2.4 * (1.0 - night); sun.light_angular_distance = 0.5; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 90.0
	var w := WorldEnvironment.new(); w.environment = Environment.new(); add_child(w); var env := w.environment
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); var sky := ProceduralSkyMaterial.new(); env.sky.sky_material = sky
	sky.sky_top_color = Color(0.20, 0.33, 0.55); sky.sky_horizon_color = Color(0.70, 0.72, 0.74); sky.ground_horizon_color = Color(0.62, 0.62, 0.60); sky.ground_bottom_color = Color(0.20, 0.20, 0.19); sky.energy_multiplier = lerpf(1.0, 0.03, night)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.ssao_enabled = true; env.glow_enabled = true
	if not Shot.args.has("cockpit") and not Shot.args.has("air"):
		var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = Vector2(300, 300); add_child(g)
		g.position.y = float(j.info.ground) if id != "light" else -1.95
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.355, 0.34); m.roughness = 0.85; g.material_override = m
	var c := Camera3D.new(); c.near = 0.05; c.far = 4000.0
	if Shot.args.has("cockpit"):
		j.set_cockpit_view(true); j.get_node("PilotEye").add_child(c); c.fov = f("jfov", 70.0); c.rotation_degrees = Vector3(f("tilt", -8.0), f("pan"), 0)
	else: add_child(c); c.fov = f("jfov", 34.0); c.position = v3("jcam", Vector3(-15, 2.2, -19)); c.look_at(v3("jlook", Vector3(0, 0, -0.5)))
	c.make_current(); get_viewport().msaa_3d = Viewport.MSAA_4X
