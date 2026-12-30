extends "res://challenges/rules/rule.gd"
## Fly through all gates in order. A missed gate costs five seconds.
const PENALTY := 5.0
var course: RefCounted
var gates: Array[Node3D] = []
var at := 0
var missed := 0
var word := "Ring"
var _away := 0.0

func prepare() -> void:
	with_ghost = true
	course = Course.from_hints(c)
	for p in course.check():
		push_warning("challenges: %s: %s" % [c.id, p])
	start = course.start
	start_speed = c.speed
	word = "Gate" if c.type == "gates" else "Ring"
	for i in course.rings.size():
		var r: Dictionary = course.rings[i]
		var n := Ring.new()
		g.stage.add_child(n)
		n.setup(r.pos, r.dir, r.radius, i == course.rings.size() - 1)
		gates.append(n)
	g.total = gates.size()
	g.objective = "Fly through all %d %s" % [gates.size(), "gates" if c.type == "gates" else "rings"]
	_point()

func _point() -> void:
	g.progress = at
	g.has_next = at < gates.size()
	if g.has_next:
		gates[at].show_next()
		g.next_point = gates[at].position
		g.guide.aim(gates[at].transform, gates[at + 1].transform if at + 1 < gates.size() else gates[at].transform)
	if at + 1 < gates.size():
		gates[at + 1].show_after()

func tick(dt: float, s: JetState, from: Vector3) -> void:
	# The gate after counts too: whoever goes through it has skipped this one.
	for k in 2:
		if at + k >= gates.size():
			break
		var r: Node3D = gates[at + k]
		var hit := crossing(from, s.position, r.transform)
		if hit.is_empty():
			continue
		var off: float = hit.at.length()
		if off <= r.radius + 4.0:
			if k == 1:
				_miss()
			# Exact time of the crossing inside this step.
			g.time -= dt * (1.0 - hit.part)
			_pass()
			g.time += dt * (1.0 - hit.part) if g.phase == g.RUN else 0.0
			return
		if k == 0 and hit.ahead and off < maxf(r.radius * 7.0, 420.0):
			_miss()
			if at >= gates.size():
				_done()
			return
	_away = _away + dt if at < gates.size() and s.velocity.dot(gates[at].position - s.position) < 0.0 else 0.0
	if _away > 3.0 and g.message == "":
		g.say("Turn back, the %s is behind you" % word.to_lower(), 1.5)

func _pass() -> void:
	var d: String = g.split(at, gates.size())
	gates[at].passed()
	at += 1
	g.say("%s %d of %d%s" % [word, at, gates.size(), "" if d == "" else "   " + d], 1.6)
	_point()
	if at >= gates.size():
		_done()

func _miss() -> void:
	missed += 1
	g.time += PENALTY
	g.splits.append(g.time)
	g.gate_missed.emit(at)
	gates[at].missed()
	at += 1
	g.say("%s missed   +%d s" % [word, int(PENALTY)], 2.0)
	_point()

func _done() -> void:
	g.finish(g.time, details())

func details() -> Array:
	return [{"label": "%s hit" % ("Gates" if c.type == "gates" else "Rings"), "value": "%d of %d" % [gates.size() - missed, gates.size()]},
		{"label": "Penalty seconds", "value": "%d s" % int(missed * PENALTY)},
		{"label": "Course length", "value": number(course.length() / 1000.0) + " km"}]
