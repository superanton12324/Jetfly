extends "res://challenges/rules/rings.gd"
## A ring course at low height, past radars that see everything above the limit unless a hill is in between.
const DomeShader := preload("res://challenges/dome.gdshader")
const RISE := 1.0 / 2.6           # seconds in full view until the end
const FALL := 1.0 / 7.0
var limit := 110.0
var radars: Array[Dictionary] = []
var peak := 0.0
var _look := 0.0
var _seen := false

func prepare() -> void:
	super()
	radars = place(course, c.course)
	limit = height_limit(course, radars, c.course.limit)
	g.objective = "Stay below %d m inside the radar domes" % int(limit)
	for r in radars:
		_dome(r)

## Radars stand on the highest ground close to the line.
static func place(o: RefCounted, h: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: float in h.radars:
		var p: Vector3 = o.line[int(f * (o.line.size() - 1))]
		var best := Vector3(p.x, -1e9, p.z)
		for k in 160:
			var q := Vector2(p.x, p.z) + Vector2.from_angle(k * 2.4) * (260.0 + 440.0 * sqrt(k / 160.0))
			var y: float = World.surface_at(q.x, q.y)
			if y > best.y and World.water_level_at(q.x, q.y) == World.NO_WATER:
				best = Vector3(q.x, y, q.y)
		out.append({"pos": best, "radius": float(h.dome)})
	return out

## The wished limit, or higher if the course itself has to fly higher somewhere inside a dome.
static func height_limit(o: RefCounted, list: Array[Dictionary], wish: float) -> float:
	var top := wish
	for p: Vector3 in o.line:
		for r in list:
			if p.distance_to(r.pos) < r.radius:
				top = maxf(top, snappedf(p.y - World.surface_at(p.x, p.z) + 22.0, 10.0))
	return top

func _dome(r: Dictionary) -> void:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.0; sph.height = 2.0; sph.radial_segments = 96; sph.rings = 48
	m.mesh = sph
	m.scale = Vector3.ONE * r.radius
	m.position = r.pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.mat = ShaderMaterial.new()
	r.mat.shader = DomeShader
	r.mat.set_shader_parameter("size", r.radius)
	m.material_override = r.mat
	g.stage.add_child(m)
	# The radar itself: a mast with a turning dish.
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.78, 0.79, 0.77); grey.roughness = 0.6
	var parts := [[CylinderMesh.new(), Vector3(0, 7, 0), Vector3(1.4, 7, 1.4)], [BoxMesh.new(), Vector3(9, 1.5, 0), Vector3(9, 3, 6)]]
	for e: Array in parts:
		var b := MeshInstance3D.new()
		b.mesh = e[0]; b.position = r.pos + e[1]; b.scale = e[2]; b.material_override = grey
		g.stage.add_child(b)
	var dish := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = Vector3(13, 4.5, 0.8)
	dish.mesh = box; dish.material_override = grey; dish.position = r.pos + Vector3(0, 16, 0)
	dish.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.stage.add_child(dish)
	r.dish = dish

func tick(dt: float, s: JetState, from: Vector3) -> void:
	super(dt, s, from)
	if g.phase != g.RUN:
		return
	_look -= dt
	if _look <= 0.0:
		_look = 0.07
		_seen = false
		for r in radars:
			var sees: bool = s.agl > limit and s.position.distance_to(r.pos) < r.radius and Course.hidden(r.pos + Vector3.UP * 16.0, s.position) < 0.0
			r.mat.set_shader_parameter("alarm", 1.0 if sees else 0.0)
			_seen = _seen or sees
	g.exposure = clampf(g.exposure + dt * (RISE if _seen else -FALL), 0.0, 1.0)
	peak = maxf(peak, g.exposure)
	if _seen and g.exposure > 0.1:
		g.say("Radar sees you, get below %d m" % int(limit), 0.5)
	if g.exposure >= 1.0:
		g.fail("The radar spotted you")

func frame(dt: float) -> void:
	for r in radars:
		r.dish.rotate_y(dt * 1.6)

func details() -> Array:
	var d := super()
	d.append({"label": "Peak radar exposure", "value": "%d %%" % roundi(peak * 100.0)})
	return d
