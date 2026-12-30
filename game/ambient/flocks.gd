extends Node3D
## Birds and grazing animals. A few groups are moved to fitting places ahead of the camera; the shader moves each animal.
## All flee from the jet. Nothing is drawn at night, birds stay away from storms.
const KINDS := {
	"gull": {"n": 44, "scale": 1.15, "ring": 36.0, "rise": 16.0, "high": [14, 60], "speed": 3.0, "beat": 9.0, "glide": 0.7, "turn": 0.22, "body": Color(0.93, 0.93, 0.92), "wing": Color(0.62, 0.65, 0.69)},
	"crow": {"n": 40, "scale": 0.85, "ring": 34.0, "rise": 12.0, "high": [14, 45], "speed": 5.0, "beat": 12.0, "glide": 0.2, "turn": 0.28, "body": Color(0.05, 0.05, 0.06), "wing": Color(0.07, 0.07, 0.08)},
	"starling": {"n": 90, "scale": 0.48, "ring": 26.0, "rise": 15.0, "high": [25, 60], "speed": 7.0, "beat": 17.0, "glide": 0.15, "turn": 0.6, "body": Color(0.08, 0.07, 0.07), "wing": Color(0.12, 0.10, 0.09)},
	"geese": {"n": 19, "scale": 1.05, "ring": 20.0, "rise": 2.0, "high": [90, 170], "speed": 17.0, "beat": 8.0, "glide": 0.0, "turn": 0.0, "vee": true, "body": Color(0.45, 0.40, 0.35), "wing": Color(0.28, 0.25, 0.23)},
	"eagle": {"n": 4, "scale": 1.5, "ring": 90.0, "rise": 50.0, "high": [80, 220], "speed": 2.0, "beat": 5.0, "glide": 1.0, "turn": 0.13, "body": Color(0.25, 0.16, 0.09), "wing": Color(0.17, 0.11, 0.07)},
	"egret": {"n": 30, "scale": 0.95, "ring": 22.0, "rise": 7.0, "high": [7, 22], "speed": 6.0, "beat": 7.0, "glide": 0.3, "turn": 0.2, "body": Color(0.95, 0.94, 0.92), "wing": Color(0.92, 0.92, 0.92)},
	"flamingo": {"n": 34, "scale": 1.0, "ring": 32.0, "rise": 5.0, "high": [5, 18], "speed": 9.0, "beat": 8.0, "glide": 0.1, "turn": 0.15, "body": Color(0.95, 0.83, 0.82), "wing": Color(0.90, 0.68, 0.68)},
	"deer": {"n": 9, "scale": 1.0, "ring": 24.0, "ground": true, "body": Color(0.37, 0.29, 0.22), "wing": Color(0.29, 0.23, 0.18)},
	"goat": {"n": 8, "scale": 0.72, "ring": 20.0, "ground": true, "body": Color(0.52, 0.45, 0.36), "wing": Color(0.30, 0.24, 0.18)},
	"antelope": {"n": 10, "scale": 0.82, "ring": 30.0, "ground": true, "body": Color(0.60, 0.48, 0.36), "wing": Color(0.66, 0.56, 0.45)},
}
const FAR := 1500.0
var groups: Array[Dictionary] = []
var active := 6
var _bird: ArrayMesh; var _beast: ArrayMesh
var _next := 0; var _wait := 0.0

func build() -> void:
	_bird = _bird_mesh(); _beast = _beast_mesh()
	for i in 10:
		var n := MultiMeshInstance3D.new()
		var m := ShaderMaterial.new()
		m.shader = preload("res://ambient/flock.gdshader")
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.custom_aabb = AABB(Vector3(-700, -300, -700), Vector3(1400, 900, 1400))
		n.visible = false
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _beast if i >= 7 else _bird
		mm.instance_count = 10 if i >= 7 else 90
		for k in mm.instance_count: mm.set_instance_custom_data(k, Color(randf(), randf(), randf(), k))
		n.multimesh = mm
		add_child(n)
		# Seven groups of birds, three herds.
		groups.append({"node": n, "mat": m, "beast": i >= 7, "on": false, "pos": Vector3.ZERO, "scare": 0.0, "run": 0.0, "clock": randf() * 60.0, "beat": randf() * 60.0, "dir": Vector2.RIGHT, "away": Vector2.RIGHT, "high": 30.0})

func clear() -> void:
	for g in groups: g.on = false; g.node.visible = false

func tick(dt: float, cam: Camera3D, jet: Vector3, jet_v: Vector3, day: bool, calm: bool) -> void:
	var eye := cam.global_position
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.12
		_next = (_next + 1) % groups.size()
		var g: Dictionary = groups[_next]
		var allowed: bool = day and (g.beast or calm) and (_next - 7 < maxi(active - 3, 1) if g.beast else _next < active)
		var off: Vector3 = g.pos - eye
		var gone: bool = off.length() > FAR or (off.length() > 450.0 and off.dot(-cam.global_basis.z) < 0.0) or g.run > 500.0
		if g.on and (not allowed or gone):
			g.on = false; g.node.visible = false
		if not g.on and allowed: _settle(g, cam, eye)
	for g in groups:
		if g.on: _live(g, dt, jet, jet_v)

func _live(g: Dictionary, dt: float, jet: Vector3, jet_v: Vector3) -> void:
	var k: Dictionary = KINDS[g.kind]
	# The noise of the jet arrives a little ahead of it.
	if g.scare <= 0.0:
		var near := jet + jet_v * 0.7
		var d := minf(jet.distance_to(g.pos), near.distance_to(g.pos))
		if d < (230.0 if g.beast else 260.0) and jet_v.length() > 25.0:
			g.scare = 1.0
			var a := Vector2(g.pos.x - jet.x, g.pos.z - jet.z)
			var side := Vector2(-jet_v.z, jet_v.x).normalized()
			if side.dot(a) < 0.0: side = -side
			g.away = (side + a.normalized() * 0.4).normalized()
			g.mat.set_shader_parameter("away", g.away)
	if g.scare > 0.0:
		g.run += dt * lerpf(2.0, 13.0 if g.beast else 24.0, minf(g.run * 0.12 + 0.1, 1.0))
	g.beat = fposmod(g.beat + dt * (14.0 if g.beast else float(k.beat) * (1.7 if g.scare > 0.0 else 1.0)), 6000.0)
	if g.beast: _pose(g); return
	g.clock = fposmod(g.clock + dt * float(k.turn), 6000.0)
	g.pos += Vector3(g.dir.x, 0, g.dir.y) * float(k.speed) * dt
	g.pos.y = lerpf(g.pos.y, World.surface_at(g.pos.x, g.pos.z) + g.high, 1.0 - exp(-dt * 0.5))
	_pose(g)

static func _pose(g: Dictionary) -> void:
	g.node.transform = Transform3D(Vector3(1, g.clock, g.beat), Vector3(g.run, 1, 0), Vector3(0, 0, 1), g.pos)

## Looks for a fitting place ahead of the camera, far enough away to appear unseen.
func _settle(g: Dictionary, cam: Camera3D, eye: Vector3) -> void:
	var f := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z)
	f = f.normalized() if f.length() > 0.05 else Vector2.RIGHT
	var at := Vector2(eye.x, eye.z) + f.rotated(randf_range(-0.55, 0.55)) * randf_range(700, 1250)
	if absf(at.x) > World.HALF - 300.0 or absf(at.y) > World.HALF - 300.0: return
	var top := World.surface_at(at.x, at.y)
	if eye.y - top > (500.0 if g.beast else 900.0): return
	var water := World.water_level_at(at.x, at.y) > -900.0
	var kind := _kind_for(g.beast, at, top, water)
	if kind == "": return
	place(g, kind, at, f.orthogonal().rotated(randf_range(-0.6, 0.6)) * (1.0 if randf() < 0.5 else -1.0))

func place(g: Dictionary, kind: String, at: Vector2, dir: Vector2) -> void:
	var k: Dictionary = KINDS[kind]
	g.kind = kind; g.on = true; g.scare = 0.0; g.run = 0.0; g.dir = dir
	g.high = 0.0 if g.beast else randf_range(k.high[0], k.high[1])
	g.pos = Vector3(at.x, World.surface_at(at.x, at.y) + g.high, at.y)
	_pose(g)
	g.node.multimesh.visible_instance_count = k.n
	for p in ["scale", "ring", "body", "wing"]: g.mat.set_shader_parameter(p, Vector3(k[p].r, k[p].g, k[p].b) if k[p] is Color else k[p])
	g.mat.set_shader_parameter("rise", k.get("rise", 0.0)); g.mat.set_shader_parameter("glide", k.get("glide", 0.0))
	g.mat.set_shader_parameter("vee", k.get("vee", false)); g.mat.set_shader_parameter("ground", g.beast)
	g.mat.set_shader_parameter("heading", g.dir if float(k.get("speed", 0.0)) > 4.0 else Vector2.ZERO)
	g.node.visible = true

func _kind_for(beast: bool, at: Vector2, top: float, water: bool) -> String:
	var b := World.biome_at(at.x, at.y)
	if beast:
		if water or (absf(at.x) < 1900.0 and absf(at.y) < 2700.0): return ""
		var im: Image = World.land_b
		var u := Vector2i(((at / World.SIZE + Vector2(0.5, 0.5)) * im.get_width())).clampi(0, im.get_width() - 1)
		var l := im.get_pixelv(u); var steep := World.normal_at(at.x, at.y, 25.0).y
		if l.r > 0.05 or l.a > 0.4 or steep < 0.72: return ""
		if b[1] + b[5] > 0.5: return "goat" if top > 60.0 else ""
		if b[2] + b[3] > 0.5: return "antelope" if steep > 0.95 else ""
		return "deer" if b[0] + b[7] > 0.5 and steep > 0.9 else ""
	if water and top < 2.0: return ["gull", "gull", "egret", "flamingo"].pick_random() if b[4] > 0.4 else "gull"
	if b[4] + b[6] > 0.5: return ["egret", "gull"].pick_random()
	if b[1] > 0.5 or b[3] > 0.5 or (b[5] > 0.5 and top > 200.0): return "eagle"
	if b[2] > 0.5: return "eagle" if randf() < 0.3 else ""
	if b[5] > 0.5: return "gull"
	return ["crow", "crow", "starling", "geese"].pick_random()

static func _tri(st: SurfaceTool, p: Array, w: Array, col: float) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	if n.y < 0.0: n = -n
	for i in 3:
		st.set_normal(n); st.set_uv(Vector2(w[i], col)); st.add_vertex(p[i])

static func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0, 0.01, -0.36); var back := Vector3(0, 0, 0.26)
	var ring := [Vector3(-0.065, 0, -0.06), Vector3(0, 0.06, -0.06), Vector3(0.065, 0, -0.06), Vector3(0, -0.06, -0.06)]
	for i in 4:
		_tri(st, [nose, ring[i], ring[(i + 1) % 4]], [0, 0, 0], 0.0); _tri(st, [back, ring[i], ring[(i + 1) % 4]], [0, 0, 0], 0.0)
	_tri(st, [Vector3(0, 0, 0.16), Vector3(-0.1, 0, 0.42), Vector3(0.1, 0, 0.42)], [0, 0, 0], 0.6)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(0.04 * s, 0.03, -0.15); var b := Vector3(0.04 * s, 0.03, 0.12)
		var c := Vector3(0.44 * s, 0.03, -0.19); var d := Vector3(0.44 * s, 0.03, 0.07); var e := Vector3(1.0 * s, 0.03, 0.05)
		_tri(st, [a, c, b], [0, 0.42, 0], 0.7); _tri(st, [b, c, d], [0, 0.42, 0.42], 0.7); _tri(st, [c, e, d], [0.42, 1, 0.42], 1.0)
	return st.commit()

## Tube through rings [centre, half width, half height] with soft normals; leg = hinge weight at the last ring.
static func _tube(st: SurfaceTool, rings: Array, leg: float, col: float) -> void:
	const N := 6
	var axis: Vector3 = (rings[-1][0] - rings[0][0]).normalized()
	var side := Vector3.RIGHT; var up := side.cross(axis).normalized()
	for r in rings.size() - 1:
		for i in N:
			var q := []
			for c in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i + 1]]:
				var a: float = c[1] * TAU / N; var g: Array = rings[c[0]]
				q.append([g[0] + side * cos(a) * g[1] + up * sin(a) * g[2], side * cos(a) + up * sin(a), leg * c[0] / (rings.size() - 1.0)])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[k][1]); st.set_uv(Vector2(q[k][2], col)); st.add_vertex(q[k][0])

static func _beast_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [[Vector3(0, 1.02, 0.62), 0.03, 0.05], [Vector3(0, 1.0, 0.5), 0.17, 0.2], [Vector3(0, 0.98, 0.1), 0.18, 0.22], [Vector3(0, 0.98, -0.35), 0.17, 0.24], [Vector3(0, 1.05, -0.56), 0.08, 0.12]], 0, 0.0)
	_tube(st, [[Vector3(0, 1.02, -0.42), 0.1, 0.17], [Vector3(0, 1.3, -0.6), 0.075, 0.1], [Vector3(0, 1.55, -0.68), 0.06, 0.08]], 0, 0.0)
	_tube(st, [[Vector3(0, 1.58, -0.6), 0.05, 0.06], [Vector3(0, 1.57, -0.72), 0.085, 0.1], [Vector3(0, 1.5, -0.98), 0.035, 0.04]], 0, 0.3)
	_tube(st, [[Vector3(0, 1.08, 0.58), 0.05, 0.03], [Vector3(0, 0.88, 0.67), 0.02, 0.02]], 0, 1.0)
	for x: float in [-0.11, 0.11]:
		_tube(st, [[Vector3(x, 0.95, -0.38), 0.06, 0.09], [Vector3(x, 0.5, -0.4), 0.035, 0.045], [Vector3(x, 0.0, -0.4), 0.025, 0.03]], 1, 0.8)
		_tube(st, [[Vector3(x, 1.0, 0.4), 0.08, 0.14], [Vector3(x, 0.5, 0.48), 0.035, 0.05], [Vector3(x, 0.0, 0.44), 0.025, 0.03]], 1, 0.8)
		_tube(st, [[Vector3(x * 0.4, 1.62, -0.66), 0.03, 0.02], [Vector3(x * 1.2, 1.78, -0.62), 0.008, 0.008]], 0, 1.0)
	return st.commit()
