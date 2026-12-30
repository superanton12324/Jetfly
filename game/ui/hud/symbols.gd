extends "res://ui/hud/pen.gd"
## Flight symbols: horizon and pitch ladder, flight path marker, tapes, landing guide.
## Two layouts: outside view (at the screen edges) and cockpit (narrow, fixed to the nose at infinity).
const KNOT := 1.943844
const FOOT := 3.28084
const GREEN := Color(0.74, 1.0, 0.80)   # cockpit glass only
const AHEAD := 0.05                     # smallest forward part of a visible direction

var hud: Node                           # hud.gd
var st: JetState
var size := Vector2(1600, 900)

var _inv := Basis.IDENTITY
var _eye := Vector3.ZERO
var _half := Vector2.ZERO
var _p := Vector4.ZERO                  # projection terms
var _focal := 640.0
var _txt := {}                          # numbers that change a few times per second
var _txt_time := 0.0
var _flat := Vector3.FORWARD

func _process(d: float) -> void:
	_txt_time -= d
	queue_redraw()

func setup_camera(cam: Camera3D) -> void:
	var t := cam.get_camera_transform()
	var m := cam.get_camera_projection()
	size = get_viewport_rect().size
	_inv = t.basis.orthonormalized().transposed()
	_eye = t.origin
	_half = size * 0.5
	_p = Vector4(m.x.x, m.y.y, m.z.x, m.z.y)
	_focal = _half.y * m.y.y

## Canvas position of a world direction (a point infinitely far away). INF when it is behind the camera.
func project(dir: Vector3) -> Vector2:
	var c := _inv * dir
	if c.z > -AHEAD * dir.length():
		return Vector2.INF
	return Vector2(_half.x * (1.0 - (_p.x * c.x + _p.z * c.z) / c.z), _half.y * (1.0 + (_p.y * c.y + _p.w * c.z) / c.z))

func _paint() -> void:
	st = hud.state
	var cam := get_viewport().get_camera_3d()
	if st == null or cam == null:
		return
	setup_camera(cam)
	if _txt_time <= 0.0:
		_txt_time = 0.09
		_update_numbers()
	var b: Basis = hud.jet_basis()
	var nose := -b.z
	var vel := st.velocity.normalized() if st.velocity.length() > 12.0 else nose
	var on_nose := project(nose)
	# Symbols that lie on the world make sense only when the camera looks along the flight.
	var forward := (_inv * nose).z < -0.4
	if hud.cockpit:
		ink = GREEN
		var s := _focal / 640.0
		hud.glass = Vector3(on_nose.x, on_nose.y, 236.0 * s) if forward else Vector3.ZERO
		if not forward:
			return
		var up := project(nose + b.y * 0.05) - on_nose
		set_clip(Vector4(on_nose.x, on_nose.y, 236.0 * s, 26.0 * s))
		_ladder(vel, 5.0, 17.0, 34.0 * s, 80.0 * s, 104.0 * s, 0.9, s)
		_landing(vel, s)
		_path_marker(vel, 0.95, on_nose, 190.0 * s, s)
		set_xf(Transform2D(up.angle() + PI * 0.5, Vector2(s, s), 0.0, on_nose))
		_cockpit_frame()
		set_xf(Transform2D.IDENTITY)
	else:
		ink = S.TEXT
		set_clip(Vector4.ZERO)
		if forward and not st.crashed:
			_ladder(vel, 10.0, 28.0, 118.0, 176.0, 320.0, 0.6, 1.0)
			_landing(vel, 1.0)
			_path_marker(vel, 0.9, _half, INF, 1.0)
			if not st.on_ground:
				_nose_cross(on_nose, 0.8)
		_outside_frame()

# ---------- symbols that lie on the world ----------

func _ladder(ref: Vector3, step: float, reach: float, inner: float, outer: float, wide: float, alpha: float, s: float) -> void:
	var flat := Vector3(ref.x, 0.0, ref.z)
	if flat.length() > 0.02:
		_flat = flat.normalized()
	var right := _flat.cross(Vector3.UP)
	var at := rad_to_deg(asin(clampf(ref.y, -1.0, 1.0)))
	for k in range(ceili((at - reach) / step), floori((at + reach) / step) + 1):
		# Past 90 degrees the bars continue down the other side of the sky.
		var deg := k * step
		var a := deg_to_rad(deg)
		var o := project(_flat * cos(a) + Vector3.UP * sin(a))
		if o == Vector2.INF:
			continue
		var beside := project(_flat * cos(a) + Vector3.UP * sin(a) + right * 0.05)
		if beside == Vector2.INF:
			continue
		var u := (beside - o).normalized()
		if k == 0:
			# Both ends have elevation zero, so this line lies on the true horizon.
			line(o - u * wide, o - u * inner, Color(ink, minf(alpha + 0.2, 1.0)), 1.8)
			line(o + u * inner, o + u * wide, Color(ink, minf(alpha + 0.2, 1.0)), 1.8)
			continue
		var c := Color(ink, alpha * (1.0 - smoothstep(reach * 0.6, reach, absf(deg - at))))
		if is_equal_approx(absf(deg), 90.0):
			ring(o, 15.0 * s, c)
			if deg < 0.0:
				var v := u.orthogonal()
				line(o - (u + v) * 10.0 * s, o + (u + v) * 10.0 * s, c)
				line(o - (u - v) * 10.0 * s, o + (u - v) * 10.0 * s, c)
			continue
		# End ticks point towards the horizon.
		var t := a - signf(deg) * 0.014
		var tick := (project(_flat * cos(t) + Vector3.UP * sin(t)) - o).normalized() * 7.0 * s
		for e: float in [-1.0, 1.0]:
			var q := o + u * outer * e
			line(o + u * inner * e, q, c, 1.6, 0.0 if deg > 0.0 else 2.0)
			line(q, q + tick, c)
			draw_set_transform(q + u * 7.0 * s * e, u.angle(), Vector2(s, s))
			label(Vector2(0, 5), str(roundi(absf(deg) if absf(deg) <= 90.0 else 180.0 - absf(deg))), 14, c, roundi(-e))
		draw_set_transform_matrix(xf)

func _path_marker(vel: Vector3, alpha: float, mid: Vector2, limit: float, s: float) -> void:
	var p := project(vel)
	if p == Vector2.INF:
		return
	if p.distance_to(mid) > limit:
		p = mid + (p - mid).limit_length(limit)
		alpha *= 0.5
	var c := Color(ink, alpha)
	ring(p, 7.0 * s, c, 1.8)
	line(p + Vector2(-20, 0) * s, p + Vector2(-7, 0) * s, c, 1.8)
	line(p + Vector2(7, 0) * s, p + Vector2(20, 0) * s, c, 1.8)
	line(p + Vector2(0, -14) * s, p + Vector2(0, -7) * s, c, 1.8)

func _nose_cross(p: Vector2, alpha: float) -> void:
	var c := Color(ink, alpha)
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		line(p + v * 4.0, p + v * 11.0, c)

## Crossed needles around the flight path marker, runway outline and distance.
func _landing(vel: Vector3, s: float) -> void:
	var l: Dictionary = hud.landing
	if l.is_empty():
		return
	var c := Color(S.ACCENT, l.alpha)
	var pts := PackedVector2Array()
	for v: Vector3 in l.corners:
		var e := project(v - _eye)
		if e == Vector2.INF:
			break
		pts.append(e)
	if pts.size() == 4 and l.dist > 500.0:
		poly(pts, Color(c, c.a * 0.9), 1.6, true)
	for g: Array in l.get("gates", []):
		var q := PackedVector2Array()
		for v: Vector3 in g:
			var e := project(v - _eye)
			if e != Vector2.INF:
				q.append(e)
		if q.size() == 4:
			for i in 4:
				# Corners only, so the gates stay soft.
				line(q[i], q[i].lerp(q[(i + 1) % 4], 0.22), Color(c, c.a * 0.55))
				line(q[i], q[i].lerp(q[(i + 3) % 4], 0.22), Color(c, c.a * 0.55))
	var p := project(vel)
	if p == Vector2.INF:
		return
	var r := 46.0 * s
	var x := clampf(l.loc / 2.5, -1.0, 1.0) * r
	var y := clampf(l.slope / 1.0, -1.0, 1.0) * r
	for i: float in [-1.0, -0.5, 0.5, 1.0]:
		ring(p + Vector2(i * r, 0), 0.8, Color(c, c.a * 0.75))
		ring(p + Vector2(0, i * r), 0.8, Color(c, c.a * 0.75))
	line(p + Vector2(x, -r), p + Vector2(x, r), c, 2.0)
	line(p + Vector2(-r, y), p + Vector2(r, y), c, 2.0)
	label(p + Vector2(0, -r - 10.0 * s), l.text, 17, c, 0)

static func distance_text(m: float) -> String:
	if m < 995.0:
		return "%d m" % (roundi(m / 10.0) * 10)
	return ("%.1f km" % (m / 1000.0))

# ---------- screen layout, outside view ----------

func _outside_frame() -> void:
	var dx := minf(_half.x - 56.0, 1000.0)
	var top: float = 40.0 + hud.safe_top
	var cy := roundf(_half.y - 20.0)
	var xl := _half.x - dx + 78.0
	var xr := _half.x + dx - 78.0
	_heading_tape(Vector2(_half.x, top), 210.0, 4.2, 1.0)
	_tape(Vector2(xl, cy), 150.0, -1.0, _speed(), true)
	_tape(Vector2(xr, cy), 150.0, 1.0, _height(), false)
	var m := Color(S.TEXT, 0.84)
	var y := cy + 190.0
	for k: String in ["mach", "g", "aoa"]:
		label(Vector2(xl - 38.0, y), k.to_upper(), 15, m, 1)
		label(Vector2(xl - 28.0, y), _txt[k], 18, S.TEXT)
		y += 23.0
	y = cy + 190.0
	label(Vector2(xr + 80.0, y), _txt.vs, 18, S.TEXT, 1)
	label(Vector2(xr - 48.0, y), "CLIMB", 15, m, 1)
	if _txt.ralt != "":
		label(Vector2(xr + 80.0, y + 23.0), _txt.ralt, 18, S.TEXT, 1)
		label(Vector2(xr - 48.0, y + 23.0), "RADAR", 15, m, 1)
	_engine(Vector2(xr + 80.0, size.y - 46.0), 196.0)

## Throttle bar with a separate afterburner part, and lamps above it.
func _engine(p: Vector2, w: float) -> void:
	var x0 := p.x - w
	var xm: float = x0 + w * 0.76 if hud.craft.has_ab() else p.x + 3.0
	line(Vector2(x0, p.y), Vector2(xm - 3.0, p.y), Color(S.TEXT, 0.28), 5.0)
	if hud.craft.has_ab():
		line(Vector2(xm + 3.0, p.y), Vector2(p.x, p.y), Color(S.ACCENT, 0.30), 5.0)
	if st.throttle > 0.005:
		line(Vector2(x0, p.y), Vector2(lerpf(x0, xm - 3.0, clampf(st.throttle, 0, 1)), p.y), S.TEXT, 5.0)
	var burning := st.afterburner > 0.03
	if burning:
		line(Vector2(xm + 3.0, p.y), Vector2(lerpf(xm + 3.0, p.x, clampf(st.afterburner, 0, 1)), p.y), S.ACCENT, 5.0)
	label(Vector2(x0, p.y - 13.0), "AFTERBURNER" if burning else "THROTTLE", 15, S.ACCENT if burning else Color(S.TEXT, 0.84))
	label(Vector2(p.x, p.y - 13.0), _txt.thr, 18, S.TEXT, 1)
	xm = x0 + w * 0.76
	var y := p.y - 44.0
	for l: Array in _lamps():
		label(Vector2(x0, y), l[0], 15, l[1])
		line(Vector2(xm + 3.0, y - 5.0), Vector2(p.x, y - 5.0), Color(l[1], l[1].a * 0.28), 2.0)
		line(Vector2(xm + 3.0, y - 5.0), Vector2(lerpf(xm + 3.0, p.x, l[2]), y - 5.0), l[1], 2.0)
		y -= 22.0

## Name, colour and position (0..1) for everything that sticks out right now.
func _lamps() -> Array:
	var out := []
	var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
	for v: Array in [["GEAR", st.gear], ["FLAPS", st.flaps], ["AIRBRAKE", st.airbrake], ["WHEEL BRAKE", st.wheel_brake if st.on_ground else 0.0]]:
		if v[1] > 0.02:
			var moving: bool = v[0] == "GEAR" and v[1] < 0.98
			out.append([v[0], Color(S.ACCENT, blink) if moving else Color(S.TEXT, 0.92), clampf(v[1], 0, 1)])
	return out

# ---------- cockpit glass ----------

func _cockpit_frame() -> void:
	_nose_cross(Vector2.ZERO, 0.9)
	_heading_tape(Vector2(0, 158), 92.0, 5.4, 0.85)
	_tape(Vector2(-122, 0), 92.0, -1.0, _speed(), true, 0.62)
	_tape(Vector2(122, 0), 92.0, 1.0, _height(), false, 0.62)
	label(Vector2(-166, 116), "M " + _txt.mach, 14, ink)
	label(Vector2(-154, 134), "G " + _txt.g, 14, ink)
	label(Vector2(-134, 152), "A " + _txt.aoa, 14, ink)
	if _txt.ralt != "":
		label(Vector2(166, 116), "R " + _txt.ralt, 14, ink, 1)
	label(Vector2(154, 134), _txt.vs, 14, ink, 1)
	label(Vector2(134, 152), ("AB " if st.afterburner > 0.03 else "") + _txt.thr, 14, ink, 1)
	var y := -150.0
	for l: Array in _lamps():
		label(Vector2(0, y), l[0], 14, Color(ink, l[1].a), 0)
		y -= 17.0

# ---------- shared parts ----------

func _speed() -> float:
	return st.airspeed * (3.6 if hud.metric else KNOT)

func _height() -> float:
	return st.altitude * (1.0 if hud.metric else FOOT)

func _update_numbers() -> void:
	_txt.mach = ("%.2f" % st.mach)
	_txt.g = ("%.1f" % st.g_load).replace("-", "−")
	_txt.aoa = ("%.1f°" % st.aoa).replace("-", "−")
	_txt.thr = "%d%%" % roundi(st.throttle * 100.0)
	var vs := st.vertical_speed
	_txt.vs = ("%+d m/s" % roundi(vs) if hud.metric else "%+d ft/min" % (roundi(vs * FOOT * 0.6) * 100)).replace("-", "−")
	_txt.ralt = ""
	if st.agl < 750.0:
		_txt.ralt = "%d m" % maxi(roundi(st.agl), 0) if hud.metric else "%d ft" % maxi(roundi(st.agl * FOOT), 0)

## Vertical scale. side -1: numbers left of the marks. small below 1: the narrow cockpit version.
func _tape(p: Vector2, half: float, side: float, v: float, is_speed: bool, small := 1.0) -> void:
	var minor := 10.0
	var ppu := 0.95                     # canvas units per knot
	if hud.metric:
		minor = 20.0
		ppu = 0.60 if is_speed else 0.50
	elif not is_speed:
		minor = 100.0
		ppu = 0.105
	ppu *= lerpf(1.0, small, 0.5)
	var big := small == 1.0
	var fs := 16 if big else 13
	var gap := 19.0 if big else 16.0
	var k0 := ceili((v - half / ppu) / minor)
	for k in range(maxi(k0, 0) if is_speed else k0, floori((v + half / ppu) / minor) + 1):
		var y := p.y + (v - k * minor) * ppu
		var a := 0.85 * (1.0 - smoothstep(0.62, 1.0, absf(y - p.y) / half))
		var major := posmod(k, 5) == 0
		line(Vector2(p.x, y), Vector2(p.x + side * (9.0 if major else 5.0), y), Color(ink, a))
		if major:
			var clear := smoothstep(gap - 3.0, gap + 3.0, absf(y - p.y))
			label(Vector2(p.x + side * 15.0, y + fs * 0.35), str(roundi(k * minor)).replace("-", "−"), fs, Color(ink, a * clear), roundi(-side))
	# Current value: a box with its point on the scale.
	var h := 13.0 if big else 11.0
	var x := p.x + side * 13.0
	var far := x + side * (66.0 if big else 52.0)
	poly(PackedVector2Array([Vector2(p.x + side * 3.0, p.y), Vector2(x, p.y - 6), Vector2(x, p.y - h), Vector2(far, p.y - h),
		Vector2(far, p.y + h), Vector2(x, p.y + h), Vector2(x, p.y + 6)]), ink, 1.8, true)
	var n := roundi(v) if is_speed or hud.metric else roundi(v / 10.0) * 10
	label(Vector2(maxf(x, far) - 7.0, p.y + (7.5 if big else 6.0)), str(n).replace("-", "−"), 21 if big else 17, ink, 1)
	if big:
		var unit := ("km/h" if hud.metric else "kt") if is_speed else ("m" if hud.metric else "ft")
		label(Vector2((x + far) * 0.5, p.y - half - 8.0), unit, 14, Color(ink, 0.72), 0)

func _heading_tape(p: Vector2, half: float, ppd: float, alpha: float) -> void:
	var hd := st.heading
	var big := alpha == 1.0
	for k in range(ceili((hd - half / ppd) / 5.0), floori((hd + half / ppd) / 5.0) + 1):
		var x := p.x + (k * 5.0 - hd) * ppd
		var a := alpha * 0.85 * (1.0 - smoothstep(0.62, 1.0, absf(x - p.x) / half))
		var major := posmod(k, 2) == 0
		line(Vector2(x, p.y), Vector2(x, p.y - (8.0 if major else 5.0)), Color(ink, a))
		if major:
			var deg := posmod(k * 5, 360)
			var quarter := deg % 90 == 0
			label(Vector2(x, p.y + 17.0), (["N", "E", "S", "W"][deg / 90] as String) if quarter else "%03d" % deg, 16 if big else 13, Color(ink, a), 0)
	poly(PackedVector2Array([Vector2(p.x, p.y - 10), Vector2(p.x - 5, p.y - 18), Vector2(p.x + 5, p.y - 18)]), ink, 1.6, true)
	var info: Dictionary = hud.challenge
	if not info.is_empty() and info.has_next:
		var to: Vector3 = info.next_point - st.position
		var x := p.x + clampf(wrapf(rad_to_deg(atan2(to.x, -to.z)) - hd, -180.0, 180.0) * ppd, -half, half)
		poly(PackedVector2Array([Vector2(x, p.y - 10), Vector2(x + 5, p.y - 15), Vector2(x, p.y - 20), Vector2(x - 5, p.y - 15)]), S.ACCENT, 1.8, true)
