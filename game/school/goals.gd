extends RefCounted
const Lessons := preload("res://school/lessons.gd")
## Knows when one step of a lesson is done. progress 0..1 is shown on the HUD; done ends the step.
## The director (school.gd) gives us marks and extras; everything else is read from JetState.
var g: Node3D                       # school.gd
var s := {}                         # the step from lessons.gd
var kind := ""
var progress := 0.0
var done := false
var time := 0.0
var turned := 0.0                   # roll or loop so far, radians
var next := 0                       # next mark
var _mid := false
var _start_dir := Vector3.FORWARD
var _start_y := 0.0
var _low_y := 0.0
var _idle := 0.0
var _held := 0.0
var _v0 := 0.0
var _far := 0.0
var _count := 0
var _sides := Vector2i.ZERO         # free look: left, right

func begin(st: JetState) -> void:
	kind = s.kind
	_restart_figure(st)
	_v0 = st.airspeed
	if kind == "party" and g.range_: g.range_.fireworks.show_off(Lessons.mark(s.from), 18, s.sec * 0.7)

## Something the pupil did with a key: a new camera, the logbook, a restart.
func did(what: String) -> void:
	if what != kind or done: return
	_count += 1
	progress = clampf(float(_count) / s.get("n", 1), 0.0, 1.0); done = _count >= s.get("n", 1)

func _restart_figure(st: JetState) -> void:
	turned = 0.0; _mid = false; _idle = 0.0
	_start_dir = Vector3(st.velocity.x, 0, st.velocity.z).normalized() if st.airspeed > 20.0 else -st.basis.z
	_start_y = st.position.y; _low_y = _start_y

func tick(dt: float, st: JetState, last: Vector3) -> void:
	time += dt
	match kind:
		"faster":
			progress = clampf((st.airspeed - _v0) / maxf(s.v - _v0, 1.0), 0.0, 1.0); done = st.airspeed >= s.v
		"slower":
			progress = clampf((_v0 - st.airspeed) / maxf(_v0 - s.v, 1.0), 0.0, 1.0); done = st.airspeed <= s.v
		"airborne":
			progress = clampf(st.airspeed / 80.0, 0.0, 0.9); done = not st.on_ground and st.agl > s.agl
		"gear_up": progress = 1.0 - st.gear; done = st.gear < 0.1
		"gear_down": progress = st.gear; done = st.gear > 0.9
		"under":
			progress = clampf(1.0 - (st.agl - s.agl) / 200.0, 0.0, 1.0); done = st.agl < s.agl
		"slow_hold":
			if st.airspeed < s.v and absf(st.vertical_speed) < 14.0: _held += dt
			else: g.tally.slow_bad += dt
			progress = _held / s.sec; done = _held >= s.sec
		"marks": _marks(st, last)
		"roll": _roll(dt, st)
		"loop": _loop(dt, st)
		"touch":                                # a bounce is not a landing yet
			_held = _held + dt if st.on_ground and absf(st.position.x) < 24.0 and absf(st.position.z) < 1520.0 else 0.0
			done = _held > 0.7
		"stop":
			progress = clampf(1.0 - st.airspeed / 80.0, 0.0, 1.0); done = st.on_ground and st.airspeed < s.v
		"shoot": progress = float(g.shooting.hits) / s.n; done = g.shooting.hits >= s.n
		"flares": progress = float(g.shooting.fooled) / s.n; done = g.shooting.fooled >= s.n
		"join":
			var d := st.position.distance_to(g.turnip.pos)
			if d < 520.0 and not _mid: _mid = true; g.tell(s.seen)
			_held = _held + dt if d < s.near else maxf(_held - dt * 0.5, 0.0)
			progress = _held / s.sec; done = _held >= s.sec
		"lead":
			var to: Vector3 = g.mark_pos[0]
			var d := Vector2(st.position.x - to.x, st.position.z - to.z).length()
			if _far == 0.0: _far = maxf(d, 1.0)
			progress = clampf(1.0 - d / _far, 0.0, 1.0)
			if progress > 0.4 and not _mid: _mid = true; g.half_way(st)
			done = d < 600.0 and st.position.distance_to(g.turnip.pos) < 900.0
		"watch": done = g.turnip.landed or time > s.sec
		"above": progress = clampf(st.agl / s.agl, 0.0, 1.0); done = st.agl > s.agl
		"party": progress = time / s.sec; done = time > s.sec
		"look_back": _hold(g.held(&"look_back"), dt)
		"smoke": _hold(g.tricks.smoking, dt)
		"horn": progress = float(g.tricks.horns) / s.n; done = g.tricks.horns >= s.n
		"free_look":
			var x: float = g.looking()
			if x > 0.35: _sides.x = 1
			elif x < -0.35: _sides.y = 1
			progress = 0.5 * (_sides.x + _sides.y); done = progress >= 1.0
		"photo":                                # a gamepad has no H
			if g.hud.photo: _mid = true
			progress = 0.5 if _mid else 0.0; done = _mid and not g.hud.photo or g.pad() and time > 8.0
		"taxi": _hold(st.on_ground and absf(st.position.x) < 3.0 and st.airspeed > 3.0 and st.airspeed < 20.0, dt, 1.5)
		"flaps":
			if g.held(&"flaps"): _mid = true
			var f: float = Game.jet.model.flaps
			progress = f if _mid else 0.0; done = _mid and f > 0.9
		"hunt": progress = float(g.range_.down) / maxi(g.range_.need, 1); done = g.range_.need > 0 and g.range_.down >= g.range_.need
		"pick": done = g.range_.weapon == s.weapon
		"lock": _hold(g.range_.locked, dt, 0.6)
		"dodge": progress = float(g.range_.evaded) / s.n; done = g.range_.evaded >= s.n
		"behind":
			var u: RefCounted = g.range_.near
			var ok := false
			if u:
				var to: Vector3 = u.pos - st.position
				ok = to.length() < s.near and to.angle_to(u.vel) < deg_to_rad(50.0) and to.angle_to(-st.basis.z) < deg_to_rad(40.0)
			_held = _held + dt if ok else maxf(_held - dt * 0.4, 0.0)
			progress = _held / s.sec; done = _held >= s.sec

func _hold(ok: bool, dt: float, sec := 0.0) -> void:
	if sec == 0.0: sec = s.sec
	_held = _held + dt if ok else maxf(_held - dt * 0.5, 0.0)
	progress = clampf(_held / sec, 0.0, 1.0); done = _held >= sec

func _marks(st: JetState, last: Vector3) -> void:
	var m: PackedVector3Array = g.mark_pos
	if next < m.size():
		var p := m[next]
		var d := Geometry3D.get_closest_point_to_segment(p, last, st.position).distance_to(p)
		# Taken at the closest point of the pass, so a hit in the middle counts as one
		if d < g.REACH and (d < 24.0 or (st.position - p).dot(st.velocity) > 0.0):
			g.took_mark(next, d); next += 1
	progress = float(next) / m.size()
	done = next >= m.size()

func _roll(dt: float, st: JetState) -> void:
	var r := st.angular_velocity.dot(-st.basis.z)
	turned += r * dt
	if absf(r) < 0.35:
		_idle += dt
		if _idle > 0.9: _restart_figure(st)
	else: _idle = 0.0
	_low_y = minf(_low_y, st.position.y)
	progress = clampf((absf(turned) if s.dir == 0.0 else maxf(turned * s.dir, 0.0)) / (TAU * 0.95), 0.0, 1.0)
	if progress >= 1.0:
		done = true; g.note("roll", clampf(1.0 - (_start_y - _low_y - 25.0) / 150.0, 0.0, 1.0))

func _loop(dt: float, st: JetState) -> void:
	var r := st.angular_velocity.dot(st.basis.x)
	if r > 0.2: turned += r * dt; _idle = 0.0
	else:
		_idle += dt
		if _idle > 0.7: _restart_figure(st)
	if turned > PI * 0.85 and not _mid:
		_mid = true
		if s.get("mid", "") != "": g.tell(s.mid)
	progress = clampf(turned / (TAU * 0.96), 0.0, 1.0)
	if progress >= 1.0:
		done = true
		var way := Vector3(st.velocity.x, 0, st.velocity.z).normalized()
		if g.manual: print("        loop: off %.0f deg, height %+.0f m" % [rad_to_deg(way.angle_to(_start_dir)), st.position.y - _start_y])
		g.note("loop", clampf(1.0 - (rad_to_deg(way.angle_to(_start_dir)) - 20.0) / 60.0, 0.0, 1.0) * clampf(1.0 - (absf(st.position.y - _start_y) - 200.0) / 800.0, 0.4, 1.0))
