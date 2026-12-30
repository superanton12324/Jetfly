extends RefCounted
## Flies every challenge with the real flight model. skill: v = top speed it dares, g = turns it plans for,
## ab = uses the afterburner, wobble = metres of sloppy steering.
var skill := {"v": 330.0, "g": 6.0, "ab": true, "wobble": 0.0}
var g: Node3D
var jet: Node3D
var m: RefCounted
var t := 0.0
var _i := 0
var _plan := PackedFloat32Array()
var _phase := 0
var _turned := 0.0
var _fix := Vector3.ZERO
var _away := Vector3.ZERO
var _figure := -1

func _init(runner: Node3D, j: Node3D, s: Dictionary) -> void:
	g = runner; jet = j; m = j.model; skill = s

func fly(dt: float) -> void:
	t += dt
	m.aim_on = true
	m.brake = 0.0
	match g.c.type:
		"rings", "gates", "radar": _rings()
		"speed": _speed()
		"landing": _landing(dt)
		"formation": _formation()
		"targets": _targets()
		"aerobatics": _aerobatics(dt)

func _go(p: Vector3) -> void:
	m.aim = (p - m.pos).normalized()

func _pace(want: float) -> void:
	var d: float = want - m.speed
	m.throttle = clampf(0.55 + d * 0.06, 0.0, 1.0)
	m.afterburner_on = skill.ab and d > 12.0
	m.brake = clampf((-d - 12.0) * 0.06, 0.0, 1.0)

func _rings() -> void:
	var l: PackedVector3Array = g.rule.course.line
	if _plan.is_empty():
		_plan.resize(l.size())
		for i in l.size():
			var b := (l[mini(i + 5, l.size() - 1)] - 2.0 * l[i] + l[maxi(i - 5, 0)]) / pow(150.0, 2.0) if i >= 5 and i < l.size() - 5 else Vector3.ZERO
			_plan[i] = minf(skill.v, sqrt((skill.g - 1.0) * 9.81 / maxf(b.length(), 1e-6)))
		for i in range(l.size() - 2, -1, -1):        # brake in time: 7 m/s2
			_plan[i] = minf(_plan[i], sqrt(_plan[i + 1] * _plan[i + 1] + 2.0 * 7.0 * 30.0))
	while _i < l.size() - 2 and (l[_i + 1] - m.pos).dot(l[_i + 1] - l[_i]) < 0.0:
		_i += 1
	var f: float = _i + m.speed * 1.45 / 30.0
	var k := int(f)
	var p: Vector3 = l[k].lerp(l[k + 1], f - k) if k < l.size() - 1 else l[-1] + (l[-1] - l[-3]).normalized() * (f - l.size() + 1) * 30.0
	p += Vector3(sin(t * 0.7), sin(t * 0.45 + 1.0) * 0.6, cos(t * 0.6)) * float(skill.wobble)
	_go(p)
	_pace(_plan[mini(_i + 2, l.size() - 1)])

func _speed() -> void:
	var a: Transform3D = g.rule.gates[0].transform
	var d := -a.basis.z
	var s: float = (m.pos - a.origin).dot(d) + m.speed * 1.5
	var p := a.origin + d * s
	var before := maxf(-s - 700.0, 0.0)
	p.y = maxf(a.origin.y + before * 0.055, World.surface_at(p.x, p.z) + 34.0)
	_go(p)
	m.throttle = 1.0 if skill.ab else 0.92
	m.afterburner_on = skill.ab

func _landing(_dt: float) -> void:
	var a: Vector3 = g.rule.aim
	var slope := tan(deg_to_rad(3.0))
	if m.on_ground:
		m.throttle = 0.0
		m.brake = 1.0
		m.aim = Vector3(clampf((a.x - m.pos.x) * 0.01, -0.1, 0.1), 0.0, -1.0).normalized()
		return
	var short := 130.0                 # the flare carries the jet this far
	var z: float = m.pos.z - m.speed * 2.2
	var p := Vector3(a.x + sin(t * 0.5) * float(skill.wobble), a.y + 1.95 + maxf(z - a.z - short, 0.0) * slope, z)
	if m.agl < 11.0:
		p = m.pos + Vector3((a.x - m.pos.x) * 0.5, -0.035 * m.speed * 2.0, -m.speed * 2.0)
	_go(p)
	_pace(74.0 if m.agl > 14.0 else 66.0)
	m.afterburner_on = false

func _formation() -> void:
	var r: RefCounted = g.rule
	var slot: Vector3 = r.slot.position
	var v: Vector3 = r.state.velocity
	var ahead: float = (slot - m.pos).dot(v.normalized())
	_go(slot + v * 1.5 + v.normalized() * clampf(ahead * 0.2, 0.0, 200.0) + Vector3(sin(t), cos(t * 0.8), 0) * float(skill.wobble))
	var want := v.length() + clampf(ahead * 0.16, -28.0, 70.0)
	m.throttle = clampf(0.5 + (want - m.speed) * 0.09, 0.0, 1.0)
	m.afterburner_on = want - m.speed > 25.0 and skill.ab
	m.brake = clampf((m.speed - want - 4.0) * 0.08, 0.0, 1.0)

func _targets() -> void:
	var r: RefCounted = g.rule
	var to: Vector3 = g.next_point - m.pos
	var far := to.length()
	var fwd: Vector3 = m.vel.normalized()
	r.fire = false
	if _phase == 0:                   # attack
		if far < 520.0 or m.agl < 75.0 or (to.normalized().dot(fwd) < 0.75 and far < 2200.0):
			_phase = 1
			_away = Vector3(fwd.x, 0.0, fwd.z).normalized()
		var dir := to.normalized()
		if g.has_aim and far < 2600.0 and dir.dot(fwd) > 0.97:
			var err: Vector3 = dir - (g.aim_point - m.pos).normalized()
			_fix = (_fix + err * 0.012).limit_length(0.09)
			r.fire = err.length() * far < 9.0 + float(skill.wobble) * 0.3 and far < 1500.0
		m.aim = (dir + _fix).normalized() if far < 2600.0 else (to + Vector3.UP * 330.0).normalized()
		if far >= 2600.0:
			_fix = Vector3.ZERO
	else:                             # climb away, then come round
		m.aim = (_away + Vector3.UP * (0.35 if m.agl < 420.0 else 0.0)).normalized()
		if (far > 1900.0 and to.normalized().dot(fwd) < 0.5 and m.agl > 330.0) or (to.normalized().dot(fwd) > 0.85 and far > 900.0 and m.agl > 260.0):
			_phase = 0
			_fix = Vector3.ZERO
	_pace(skill.v)

func _aerobatics(dt: float) -> void:
	var r: RefCounted = g.rule
	m.throttle = 1.0
	m.afterburner_on = m.speed < 270.0
	if m.speed > 290.0:
		m.throttle = 0.6
	var flat := Vector3(m.vel.x, 0, m.vel.z).normalized()
	if r.at >= r.list.size() or not r._on or r._best >= 0.0 or t < 1.5:
		m.aim = flat
		_phase = 0; _turned = 0.0
		return
	m.aim_on = false
	m.stick = Vector2.ZERO
	var v: Vector3 = m.vel.normalized()
	match r.list[r.at]:
		"roll":
			_turned += absf(m.omega.dot(v)) * dt
			if _turned < 6.0: m.stick.x = 1.0
			else: m.aim_on = true; m.aim = flat
		"loop":
			_turned += m.omega.dot(m.basis.x) * dt
			if _turned < 6.1: m.stick.y = 0.62
			else: m.aim_on = true; m.aim = flat
		"immelmann":
			if _phase == 0:
				_turned += m.omega.dot(m.basis.x) * dt
				m.stick.y = 0.66
				if _turned > 3.0: _phase = 1; _turned = 0.0
			else:
				_turned += absf(m.omega.dot(v)) * dt
				if _turned < 2.75: m.stick.x = 1.0
				else: m.aim_on = true; m.aim = flat
		"split_s":
			if _phase == 0:
				_turned += absf(m.omega.dot(v)) * dt
				m.stick.x = 1.0
				m.throttle = 0.4; m.afterburner_on = false
				if _turned > 2.95: _phase = 1; _turned = 0.0
			else:
				_turned += m.omega.dot(m.basis.x) * dt
				m.throttle = 0.4; m.afterburner_on = false
				if _turned < 3.05: m.stick.y = 0.7
				else: m.aim_on = true; m.aim = flat
