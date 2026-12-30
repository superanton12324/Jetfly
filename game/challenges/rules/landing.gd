extends "res://challenges/rules/rule.gd"
## Land on the marked spot. Points for place 400, sink rate 250, centre line 200 and speed 150.
const IDEAL_SPEED := 68.0
var rings: Array[Node3D] = []
var aim := Vector3.ZERO
var way := Vector3.FORWARD         # landing direction
var width := 45.0
var touched := false
var first := {}
var sink := 0.0
var bounces := 0
var _since := 0.0
var _fell := 0.0
var _was_down := false
var _off := false
var _ends := Vector2.ZERO

func prepare() -> void:
	with_guide = false
	var h: Dictionary = c.course
	var r: Dictionary = World.layout.base.runway
	width = r.width
	_ends = Vector2(r.z_min, r.z_max)
	aim = Vector3(r.x, 0, r.z_max - h.aim)
	aim.y = World.height_at(aim.x, aim.z)
	var slope := tan(deg_to_rad(h.slope))
	start = Transform3D(Basis.IDENTITY.rotated(Vector3.RIGHT, -deg_to_rad(h.slope)),
		aim + Vector3(h.get("offset", 0.0), h.distance * slope + 2.0, h.distance))
	start_speed = c.speed
	for d: float in [0.72, 0.5, 0.3, 0.15]:
		var n := Ring.new()
		g.stage.add_child(n)
		n.setup(aim + Vector3(0, h.distance * d * slope + 2.0, h.distance * d), Vector3(0, -slope, -1).normalized(), lerpf(22.0, 60.0, d))
		n.show_after()
		rings.append(n)
	# The touchdown field: a long, faintly lit frame lying on the runway.
	var field := Ring.new()
	g.stage.add_child(field)
	field.setup(aim + Vector3.UP * 0.35, Vector3.DOWN, 20.0, false, Vector2(width * 0.42, 75.0))
	field.show_next()
	g.show_time = false
	g.has_next = true
	g.next_point = aim
	g.total = 1000
	g.objective = "Land on the marked field"

func tick(dt: float, s: JetState, from: Vector3) -> void:
	for n in rings:
		var hit := crossing(from, s.position, n.transform)
		if not hit.is_empty() and hit.at.length() < n.radius:
			n.passed()
	if not s.on_ground:
		_fell = -s.vertical_speed
	if s.on_ground and not _was_down:
		var info: Dictionary = Game.jet.last_touchdown if "last_touchdown" in Game.jet else {}
		var fell: float = maxf(info.get("vertical_speed", _fell), 0.0)
		sink = maxf(sink, fell)
		if touched:
			bounces += 1
		else:
			touched = true
			first = {"pos": s.position, "speed": s.airspeed}
			g.has_next = false
			g.say("Down: %s m/s. Brake!" % number(fell), 2.5)
			g.objective = "Brake, and stay on the runway"
	_was_down = s.on_ground
	if not touched:
		if s.gear < 0.5 and s.position.distance_to(aim) < 4000.0 and g.message == "":
			g.say("Lower the landing gear", 1.0)
		if s.position.z < _ends.x - 1500.0:
			g.fail("Passed the runway without landing")
		return
	_since += dt
	var p := s.position
	if s.on_ground and (absf(p.x - aim.x) > width * 0.5 or p.z < _ends.x or p.z > _ends.y):
		_off = true
	if s.airspeed < 30.0 or _since > 40.0 or (_off and s.airspeed < 45.0):
		_score()

static func fade(v: float, good: float, bad: float) -> float:
	return clampf((bad - v) / (bad - good), 0.0, 1.0)

func _score() -> void:
	var along := absf(first.pos.z - aim.z)
	var side := absf(first.pos.x - aim.x)
	var place := 400.0 * fade(along, 40.0, 700.0)
	var soft := 250.0 * fade(sink, 1.2, 5.5)
	var mid := 200.0 * fade(side, 1.5, 18.0)
	var pace := 150.0 * fade(absf(first.speed - IDEAL_SPEED), 5.0, 26.0)
	var minus := bounces * 40.0 + (250.0 if _off else 0.0)
	var sum := maxf(place + soft + mid + pace - minus, 0.0)
	g.score = roundi(sum)
	g.progress = g.score
	var d := [{"label": "Spot: %d m from the middle of the field" % roundi(along), "value": "%d of 400" % roundi(place)},
		{"label": "Softness: %s m/s" % number(sink), "value": "%d of 250" % roundi(soft)},
		{"label": "Centre line: %s m off" % number(side), "value": "%d of 200" % roundi(mid)},
		{"label": "Speed: %d km/h" % roundi(first.speed * 3.6), "value": "%d of 150" % roundi(pace)}]
	if minus > 0.0:
		d.append({"label": "Off the runway" if _off else "Bounce", "value": "−%d" % roundi(minus)})
	g.finish(sum, d)
