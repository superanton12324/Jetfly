extends Node3D
## What moves in the city besides the cars: ferries, tugs and yachts with wakes, helicopters, an airship, steam from the streets. Also the airport: lamps and parked airliners.
const Mats := preload("res://fleet/plane_materials.gd")
# model, speed m/s, height, size, points of the closed way (x, z), length and width of the wake
const WAYS := [
	["ferry", 8.0, 0.0, 1.0, [[-4720, 14600], [-4950, 14690], [-5400, 14650], [-5640, 14340], [-5560, 14270], [-5300, 14520], [-4950, 14600]], 160.0, 16.0],
	["ferry", 7.5, 0.0, 1.0, [[-4560, 14610], [-4200, 14600], [-3700, 14330], [-3340, 13800], [-3330, 13480], [-3340, 13000], [-3270, 12900], [-3220, 13050], [-3270, 13480], [-3280, 13850], [-3620, 14400], [-4200, 14690]], 150.0, 16.0],
	["barge", 4.0, 0.0, 1.0, [[-6080, 14300], [-6150, 13000], [-6120, 11700], [-6120, 10900], [-6220, 10820], [-6300, 11000], [-6280, 12000], [-6260, 13400], [-6200, 14380]], 120.0, 11.0],
	["tug", 4.0, 0.0, 1.0, [[-6080, 14300], [-6150, 13000], [-6120, 11700], [-6120, 10900], [-6220, 10820], [-6300, 11000], [-6280, 12000], [-6260, 13400], [-6200, 14380]], 90.0, 9.0, 47.0],
	["tug", 6.0, 0.0, 1.0, [[-3420, 11300], [-3430, 12300], [-3420, 13100], [-3370, 13200], [-3330, 13000], [-3200, 12300], [-3230, 11300], [-3340, 11220]], 90.0, 9.0],
	["yacht", 11.0, 0.0, 1.0, [[-4000, 14900], [-3700, 15300], [-4500, 15700], [-5500, 15500], [-5300, 15000]], 90.0, 6.0],
	["yacht", 13.0, 0.0, 1.0, [[-6000, 15100], [-7200, 15200], [-7400, 15800], [-6200, 15900]], 100.0, 6.0],
	["heli", 46.0, 235.0, 1.0, [[-3450, 10900], [-3330, 12000], [-3330, 13300], [-3900, 14550], [-4900, 14700], [-5850, 13600], [-6000, 12000], [-5850, 10700], [-4600, 10250]], 0.0, 0.0],
	["heli", 40.0, 190.0, 1.0, [[-3300, 12900], [-2300, 13200], [-1600, 12600], [-2300, 11700], [-3300, 11700]], 0.0, 0.0],
	["heli", 38.0, 160.0, 1.0, [[-5850, 12400], [-6100, 11900], [-6400, 13000], [-5900, 13900], [-5500, 14350], [-5950, 13300]], 0.0, 0.0],
	["airship", 9.0, 590.0, 1.0, [[-3600, 11500], [-3300, 12700], [-3800, 14000], [-4700, 14300], [-5600, 13500], [-5700, 12200], [-5300, 11200], [-4400, 10900]], 0.0, 0.0],
]
var city: Node3D
var _all := []      # {node, curve, speed, at, rotor}
var _steam: ShaderMaterial

func setup(c: Node3D) -> void: city = c

func _ready() -> void:
	name = "Life"
	var foam := ShaderMaterial.new(); foam.shader = load("res://city/wake.gdshader"); foam.set_shader_parameter("tex_macro", load("res://landmarks/tex/macro.res"))
	var reach := {"heli": 4500.0, "airship": 16000.0}
	for w: Array in WAYS:
		var n := Node3D.new(); n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var air: bool = w[2] > 1.0
		var c := Curve3D.new(); var P: Array = w[4]; c.bake_interval = 6.0
		for i in P.size() + 1:
			var p := Vector3(P[i % P.size()][0], w[2], P[i % P.size()][1]); var a := Vector3(P[(i + P.size() - 1) % P.size()][0], w[2], P[(i + P.size() - 1) % P.size()][1]); var b := Vector3(P[(i + 1) % P.size()][0], w[2], P[(i + 1) % P.size()][1])
			var t := (b - a) * 0.5; var s := minf(p.distance_to(a), p.distance_to(b)) * 0.36; t = t.normalized() * s; c.add_point(p, -t, t)
		var m := MeshInstance3D.new(); m.mesh = city._models[w[0]]; m.material_override = city.prop_mat(reach.get(w[0], 9000.0)); m.set_instance_shader_parameter("own", 0.0) if false else null
		m.visibility_range_end = reach.get(w[0], 9000.0) * 1.3; n.add_child(m); var rotor: MeshInstance3D = null
		if w[0] == "heli":
			rotor = MeshInstance3D.new(); rotor.mesh = city._models.rotor; rotor.material_override = m.material_override; rotor.position.y = 3.05; rotor.visibility_range_end = 2500.0; n.add_child(rotor)
		if w[5] > 0.0:
			var q := PlaneMesh.new(); q.size = Vector2(w[5], w[6] * 3.0); q.subdivide_width = 12
			var k := MeshInstance3D.new(); k.mesh = q; k.material_override = foam; k.position = Vector3(-w[5] * 0.5 + 12.0, 0.55, 0); k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.visibility_range_end = 5000.0; n.add_child(k)
		var body := StaticBody3D.new(); body.add_to_group("solid"); var bs := CollisionShape3D.new(); var bx := BoxShape3D.new(); var ab: AABB = m.mesh.get_aabb(); bx.size = ab.size * (Vector3(0.95, 0.75, 0.8) if air else Vector3(0.95, 1, 0.95)); bs.shape = bx; bs.position = ab.get_center(); body.add_child(bs); n.add_child(body)
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false): if w[0] != "airship" or g != m: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lamp := _lamp(n, Vector3(0, ab.end.y + 1.0, 0), Color(1, 0.06, 0.03, 1.0), 1.2)
		if not air: lamp = _lamp(n, Vector3(ab.end.x - 3.0, ab.end.y * 0.8, 0), Color(1, 0.95, 0.85, 0), 0.8)
		add_child(n); _all.append({"node": n, "curve": c, "speed": w[1], "at": (w[7] if w.size() > 7 else 0.0) + 137.0 * _all.size() * (0.0 if w[0] in ["tug", "barge"] else 1.0), "rotor": rotor, "air": air})
	_steaming(); _airport()

func _lamp(to: Node3D, at: Vector3, c: Color, size: float) -> MultiMeshInstance3D:
	var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.use_custom_data = true; x.mesh = city._card(); x.instance_count = 1
	x.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO)); x.set_instance_custom_data(0, c)
	var g := MultiMeshInstance3D.new(); g.multimesh = x; g.material_override = city.mats.glow; g.position = at; g.extra_cull_margin = 60.0; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(g); return g

func _process(d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(Vector3(-4000, 0, 12500)) > 20000.0 * 20000.0: return
	for o: Dictionary in _all:
		var c: Curve3D = o.curve; var l := c.get_baked_length(); o.at = fposmod(o.at + o.speed * d, l)
		var p := c.sample_baked(o.at); var q := c.sample_baked(fposmod(o.at + 14.0, l)); var x := (q - p).normalized()
		if x.length_squared() < 0.5: continue
		var y := Vector3.UP
		if o.air and o.rotor: y = (Vector3.UP + x * 0.10).normalized()
		var z := x.cross(y).normalized(); o.node.transform = Transform3D(Basis(z.cross(-y) if false else x, y, z).orthonormalized(), p + Vector3.UP * (0.0 if o.air else World.wave_at(p.x, p.z) * 0.5))
		if o.rotor: o.rotor.rotate_y(d * 31.0)

func _steaming() -> void:
	_steam = ShaderMaterial.new(); _steam.shader = load("res://ambient/smoke.gdshader"); _steam.set_shader_parameter("noise", VfxPool.noise()); _steam.render_priority = 1
	var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.use_custom_data = true; x.use_colors = true; x.mesh = load("res://ambient/plumes.gd").strip(20)
	var S: Array = city.places.steam; x.instance_count = S.size(); var r := RandomNumberGenerator.new(); r.seed = 3
	for i in S.size():
		var p := Vector3(S[i][0], S[i][1], S[i][2]); var big := p.y > 30.0
		x.set_instance_transform(i, Transform3D(Basis(Vector3(2.0 if big else 0.7, 26.0 if big else r.randf_range(4, 8), 22.0 if big else r.randf_range(6, 11)), Vector3(1.6 if big else r.randf_range(1.0, 1.9), 0.6 if big else 0.22, 1.0), Vector3(r.randf(), 0, 0)), p))
		x.set_instance_color(i, Color(0.88, 0.88, 0.9, 0.6 if big else 0.42)); x.set_instance_custom_data(i, Color(0.6 if big else 0.16, 0, 0, 0))
	var g := MultiMeshInstance3D.new(); g.multimesh = x; g.material_override = _steam; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-5800, 0, 10300), Vector3(4700, 300, 4300)); g.visibility_range_end = 9000.0; add_child(g)

func _airport() -> void:
	for e: Array in city.places.mm:
		if e[0] != "air": continue
		var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.use_custom_data = true; x.mesh = QuadMesh.new(); x.mesh.size = Vector2(2, 2); x.instance_count = e[3].size() / 16; x.buffer = e[3]
		var g := MultiMeshInstance3D.new(); g.name = "AirportLamps"; g.multimesh = x; g.position = e[2]; g.material_override = ShaderMaterial.new(); (g.material_override as ShaderMaterial).shader = load("res://airbase/lights.gdshader")
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.extra_cull_margin = 200.0; add_child(g)
	if not ResourceLoader.exists("res://city/data/liner.res"): return
	var mesh: ArrayMesh = load("res://city/data/liner.res"); var skin := Mats.skin("marmalade", true); var detail := Mats.detail(); var glass := Mats.glass()
	for j: Array in city.places.jets:
		var g := MeshInstance3D.new(); g.mesh = mesh
		for i in mesh.get_surface_count(): g.set_surface_override_material(i, {"fl_skin": skin, "fl_glass": glass}.get(mesh.surface_get_name(i), detail))
		g.position = Vector3(j[0], CityField.LEVEL + 0.05 + 3.95, j[1]); g.rotation.y = float(j[2]); g.visibility_range_end = 7000.0; add_child(g)
		var body := StaticBody3D.new(); body.add_to_group("solid")
		for b: Array in [[Vector3(4.2, 5.4, 36), Vector3(0, 0, 1)], [Vector3(34, 1.4, 8), Vector3(0, -0.6, 2)], [Vector3(1, 7, 5), Vector3(0, 5, 17)]]:
			var s := CollisionShape3D.new(); s.shape = BoxShape3D.new(); s.shape.size = b[0]; s.position = b[1]; body.add_child(s)
		g.add_child(body)
