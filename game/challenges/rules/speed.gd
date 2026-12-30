extends "res://challenges/rules/rule.gd"
## Two wide gates on the salt. The mean speed between them counts, all of it below the limit.
var gates: Array[Node3D] = []
var half := Vector2(85, 30)
var limit := 60.0
var trap := 1000.0
var _entered := -1                # gate where the timed run began
var _t0 := 0.0
var _clock := 0.0
var top := 0.0

## Where the measured stretch lies: the salt track of the landmarks, else the middle of the valley.
static func track(h: Dictionary) -> Array:
	for p: Dictionary in Course.json("res://landmarks/placement.json").get("sites", {}).values():
		if p.id == "salt_track":
			var a := Vector2(p.a[0], p.a[2]); var b := Vector2(p.b[0], p.b[2])
			var d := (b - a).normalized()
			return [(a + b) * 0.5, d if d.y < 0.0 else -d]
	return [Vector2(h.x, h.gate_z), Vector2(0, -1)]

func prepare() -> void:
	with_ghost = true
	var h: Dictionary = c.course
	limit = h.limit; trap = h.trap; half = Vector2(h.width * 0.5, limit * 0.5)
	var t := track(h)
	var mid: Vector2 = t[0]; var d: Vector2 = t[1]
	var dir := Vector3(d.x, 0, d.y)
	for k in [-0.5, 0.5]:
		var p: Vector2 = mid + d * trap * float(k)
		var n := Ring.new()
		g.stage.add_child(n)
		n.setup(Vector3(p.x, World.surface_at(p.x, p.y) + half.y + 1.5, p.y), dir, half.y, false, half)
		gates.append(n)
		n.show_next()
	var from := mid - d * (trap * 0.5 + float(h.run_in))
	var high := 0.0
	for i in 60:
		var q := from.lerp(mid, i / 60.0)
		high = maxf(high, World.surface_at(q.x, q.y) - i * 3.0)
	start = Transform3D(Basis.looking_at(dir), Vector3(from.x, high + 120.0, from.y))
	start_speed = 260.0
	g.total = 2
	g.has_next = true
	g.next_point = gates[0].position
	g.guide.aim(gates[0].transform, gates[1].transform)
	g.objective = "As fast as you can between the gates, below %d m" % int(limit)

func tick(dt: float, s: JetState, from: Vector3) -> void:
	_clock += dt
	top = maxf(top, s.airspeed)
	for i in 2:
		var hit := crossing(from, s.position, gates[i].transform)
		if hit.is_empty():
			continue
		var now: float = _clock - dt * (1.0 - float(hit.part))
		var inside: bool = absf(hit.at.x) < half.x + 3.0 and absf(hit.at.y) < half.y + 3.0
		if _entered == 1 - i:
			if inside:
				g.split(1, 2)
				g.progress = 2
				gates[i].passed()
				var v: float = trap / (now - _t0) * 3.6
				g.score = roundi(v)
				g.finish(v, [{"label": "Speed between the gates", "value": "%d km/h" % roundi(v)}, {"label": "Top speed", "value": "%d km/h" % roundi(top * 3.6)},
					{"label": "Mach", "value": number(s.mach, 2)}])
			else:
				_again("Outside the gate, turn round and try again", 1 - i)
			return
		if _entered < 0:
			# Only a pass that heads for the other gate counts as a start.
			if hit.ahead != (i == 0):
				continue
			if inside:
				_entered = i; _t0 = now
				g.splits.clear()
				g.split(0, 2)
				g.progress = 1
				g.next_point = gates[1 - i].position
				g.guide.aim(gates[1 - i].transform, gates[1 - i].transform)
				g.say("The clock is running", 1.0)
			elif hit.at.length() < 1500.0:
				_again("Missed the gate, turn round and try again", 1 - i)
			return
	if _entered >= 0 and s.agl > limit + 2.0:
		_again("Above %d m, turn round and try again" % int(limit), 1 - _entered)
	elif _entered < 0 and s.agl > limit and s.position.distance_to(g.next_point) < 2500.0 and g.message == "":
		g.say("Get below %d m" % int(limit), 0.6)

func _again(text: String, gate: int) -> void:
	_entered = -1
	g.progress = 0
	g.next_point = gates[gate].position
	g.guide.aim(gates[gate].transform, gates[gate].transform)
	g.say(text, 3.5)

func frame(_dt: float) -> void:
	if Game.jet:
		g.score = roundi(Game.jet.state.airspeed * 3.6) if g.phase == g.RUN else g.score
