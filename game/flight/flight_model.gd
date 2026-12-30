extends RefCounted
## Six degrees of freedom jet with fly-by-wire. Pure numbers: no nodes, so tests can run it fast.
## SI units, radians. Body axes: -Z forward, +Y up, +X right wing.
## The pilot (or an aim direction) asks for load factor and roll rate. The fly-by-wire turns
## that into an angle of attack and body rates, limited by what the air can deliver.

signal crash(pos: Vector3, speed: float)
signal touchdown(vertical_speed: float, quality: float)
signal liftoff()

const Trees := preload("res://vegetation/tree_query.gd")
const G := 9.81
const Q_REF := 2670.0            # dynamic pressure at 66 m/s near sea level
const GUARD_TIMES: Array[float] = [0.8, 1.1, 1.5, 1.9, 2.3, 2.8, 3.3, 3.9, 4.5, 5.2, 6.0, 7.0, 8.0, 9.3, 10.7, 12.0]
const EDGE := 16200.0             # the world ends at 16384 m

## The aircraft: all its numbers. Set with set_plane().
var k := PlaneSpec.new()

# Pilot commands
var stick := Vector2.ZERO        # x roll right, y pull up
var rudder := 0.0
var turn := 0.0                  # turn keys: -1 left, 1 right; the jet banks, pulls and levels out by itself
var turn_active := false         # turning or still levelling out
var throttle := 0.0
var afterburner_on := false
var gear_down := true
var flap_target := 1.0
var flap_auto := true
var brake := 0.0
var assist := true
var arcade := false              # simple, direct flying; jet.gd turns it on together with assist
var aim_on := false
var aim := Vector3.FORWARD

# Motion
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var basis := Basis.IDENTITY
var omega := Vector3.ZERO        # world, rad/s

# Systems
var rpm := 0.0
var ab := 0.0
var gear := 1.0
var flaps := 1.0
var airbrake := 0.0
var steer := 0.0
var strut := Vector3.ZERO

# Results
var speed := 0.0
var mach := 0.0
var q := 0.0
var alpha := 0.0
var beta := 0.0
var gamma := 0.0
var bank := 0.0
var agl := 0.0
var g_load := 1.0
var on_ground := true
var stalling := false
var crashed := false
var crash_reason := ""           # ground, water, hard, hull, building, tree
var warning := ""
var pull_help := 0.0
var edge_turning := false
var stick_out := Vector2.ZERO    # what the control surfaces do, also when the computer flies

# Wheel contact points with free struts: nose, left, right
var wheels := PackedVector3Array([Vector3(0, -1.95, -3.05), Vector3(-1.18, -1.95, 0.35), Vector3(1.18, -1.95, 0.35)])
# Points that must never touch anything: nose, tail, wing tips
var hull := PackedVector3Array([Vector3(0, 0.0, -8.5), Vector3(0, 0.1, 6.4), Vector3(-4.8, 0.0, 1.8), Vector3(4.8, 0.0, 1.8)])

var _air_time := 0.0
var _centred_time := 0.0
var _gamma_ref := 0.0
var _bank_ref := 0.0
var _roll_centred := 0.0
var _theta_cmd := 0.0
var _guard_clock := 0
var _need := 0.0
var _turn_height := NAN          # height to hold during a level turn
var _auto_gear_done := false
var safe := false                # after a finish line: climb away by itself, nothing can crash
var _gear_wait := 0.0            # the automatic wheels leave the player's own choice alone for a while

func set_plane(p: PlaneSpec) -> void:
	k = p
	wheels = p.wheels.duplicate()
	hull = p.hull.duplicate()

func reset(xform: Transform3D, start_speed: float) -> void:
	basis = xform.basis.orthonormalized()
	pos = xform.origin
	omega = Vector3.ZERO
	stick = Vector2.ZERO; stick_out = Vector2.ZERO; rudder = 0.0; brake = 0.0; steer = 0.0
	ab = 0.0; afterburner_on = false; airbrake = 0.0; strut = Vector3.ZERO; g_load = 1.0; bank = 0.0
	safe = false; _gear_wait = 0.0
	crashed = false; crash_reason = ""; warning = ""; pull_help = 0.0; edge_turning = false; stalling = false; aim_on = false
	turn = 0.0; turn_active = false; _turn_height = NAN
	_need = 0.0; _air_time = 0.0; _theta_cmd = 0.0; _centred_time = 0.0; _roll_centred = 0.0
	flap_auto = true
	if start_speed < 40.0 * k.vs:
		basis = Basis(Vector3.UP, atan2(basis.z.x, basis.z.z))
		pos.y = World.height_at(pos.x, pos.z) - wheels[1].y - 0.12
		vel = -basis.z * start_speed
		on_ground = true
		_auto_gear_done = false
		gear_down = true; gear = 1.0; flaps = 1.0; throttle = 0.0
	else:
		vel = -basis.z * start_speed
		on_ground = false
		_air_time = 10.0
		_auto_gear_done = true
		gear_down = start_speed < 110.0 * k.vs
		gear = 1.0 if gear_down else 0.0
		flaps = gear
		_air_data()
		# Start trimmed: nose raised to the angle of attack that carries the weight.
		alpha = _alpha_for(cos(gamma) * k.mass * G, 0.0, 0.35)
		basis = basis.rotated(basis.x.normalized(), alpha)
		var drag := q * k.wing * (_drag_zero(mach) + 0.05 * gear + _induced(_lift(alpha))) + k.mass * G * sin(gamma)
		throttle = clampf(drag / (_static_thrust()), 0.15, 1.0)
	rpm = throttle
	flap_target = flaps
	_air_data()
	_gamma_ref = gamma
	_bank_ref = 0.0
	agl = pos.y - World.surface_at(pos.x, pos.z)

func set_gear(down: bool) -> void:
	_gear_wait = 12.0
	if on_ground and not down:
		return
	gear_down = down
	flap_auto = true

func toggle_flaps() -> void:
	flap_auto = false
	flap_target = 0.0 if flap_target > 0.5 else 1.0

func step(dt: float) -> void:
	if safe:
		var away := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
		aim_on = true; stick = Vector2.ZERO; turn = 0.0; aim = (away + Vector3.UP * 0.7).normalized()
	if crashed:
		return
	_systems(dt)
	_air_data()
	var ground := World.wave_surface_at(pos.x, pos.z)
	agl = pos.y - ground
	_guard(dt)
	if arcade:
		pull_help = 0.0      # the warning stays, but the player may fly into the ground

	# Air forces
	var fwd := -basis.z
	var v_hat := vel / speed if speed > 1.0 else fwd
	var qs := q * k.wing
	var height := maxf(agl + wheels[1].y, 0.0)
	var ground_effect := pow(clampf(1.0 - height / k.span, 0.0, 1.0), 2.0)
	var cl := _lift(alpha) * (1.0 + 0.08 * ground_effect)
	var sep := smoothstep(0.314, 0.663, absf(alpha))
	var cd := _drag_zero(mach) + _induced(cl) * (1.0 - 0.45 * ground_effect) + sep * 1.7 * pow(sin(alpha), 2.0) \
		+ 0.024 * gear + 0.03 * flaps + 0.075 * airbrake + 0.6 * beta * beta
	var thrust := _thrust()
	var lift_dir := basis.x.cross(v_hat).normalized()
	var force := lift_dir * (qs * cl) - v_hat * (qs * cd) - basis.x * (qs * 1.1 * beta) + fwd * thrust
	if not arcade or on_ground:
		g_load = lerpf(g_load, 1.0 if on_ground else force.dot(basis.y) / (k.mass * G), minf(dt * 20.0, 1.0))
	force.y -= k.mass * G

	# Fly-by-wire
	var authority := q / (Q_REF * k.vs * k.vs) * k.agility
	var limit := Vector3(minf(1.7 * authority, 7.0), minf(1.2 * authority, 3.0), minf(5.0 * authority, 16.0))
	var w := omega * basis
	var ang: Vector3
	if on_ground:
		ang = _ground_law(dt, w, limit)
		if arcade:
			force += fwd * k.mass * (k.run_push * throttle - k.run_brake * brake * minf(speed / 10.0, 1.0))      # short, lively take-off run
	elif arcade:
		force = _arcade_force(dt)
		ang = _arcade_turn(w)
	else:
		ang = _air_law(dt, w, limit, v_hat, force / k.mass, thrust, qs)

	# Wheels and ground contact
	var torque := Vector3.ZERO
	var was_on_ground := on_ground
	on_ground = false
	strut = Vector3.ZERO
	if agl < 45.0:
		var n := World.normal_at(pos.x, pos.z)
		var hg := World.height_at(pos.x, pos.z)
		var over_water := ground > hg + 0.05
		if hg < CityField.LEVEL + 0.2 and CityField.over(pos.x, pos.z):
			n = Vector3.UP      # the city is level; the drop at its quays is a wall, not a slope that reaches out over the land
		var heavy := k.mass / 12000.0
		for i in 3:
			var r := basis * (wheels[i] if gear > 0.95 else Vector3(wheels[i].x, k.belly, wheels[i].z))
			# Depth below the plane that touches the ground under the jet
			var depth := n.y * (hg - pos.y - r.y) - n.x * r.x - n.z * r.z
			if over_water:
				depth = ground - pos.y - r.y
			if depth <= 0.0:
				continue
			var vp := vel + omega.cross(r)
			var vn := vp.dot(n)
			if gear < 0.95 or over_water or n.y < 0.95 or vn < (-14.0 if arcade else -8.5 if assist else -6.5):
				_crash("water" if over_water else "ground" if gear < 0.95 or n.y < 0.95 else "hard")
				return
			if not was_on_ground and _air_time > 0.7:
				_report_touchdown(-vn)
				_air_time = 0.0
			on_ground = true
			strut[i] = minf(depth, 0.35)
			var spring := (150000.0 if i == 0 else 430000.0) * heavy
			var c := (13000.0 if i == 0 else 46000.0) * heavy
			var load_n := clampf(spring * depth * (1.0 + 4.0 * depth * depth) - c * vn, 0.0, 9.0e5 * heavy)
			var dir := fwd.rotated(basis.y, -steer) if i == 0 else fwd
			dir = (dir - n * dir.dot(n)).normalized()
			var side := dir.cross(n)
			var mu := 0.014 if _paved(pos.x, pos.z) else 0.07
			if i > 0:
				mu += 0.42 * brake
			var f := n * load_n
			f -= side * clampf(vp.dot(side) * 80000.0 * heavy, -0.85 * load_n, 0.85 * load_n)
			f -= dir * clampf(vp.dot(dir) * 250000.0 * heavy, -mu * load_n, mu * load_n)
			force += f
			torque += r.cross(f)
		for p in hull:
			var wp := pos + basis * p
			if wp.y < World.wave_surface_at(wp.x, wp.z):
				_crash("water" if World.water_level_at(wp.x, wp.z) > World.height_at(wp.x, wp.z) else "hull")
				return
	if on_ground:
		_air_time = 0.0
	else:
		if was_on_ground:
			_centred_time = 0.0
		var before := _air_time
		_air_time += dt
		if before < 1.0 and _air_time >= 1.0 and height > 1.0:
			liftoff.emit()
		if assist and not _auto_gear_done and height > 40.0 and speed > 95.0 * k.vs:
			_auto_gear_done = true
			gear_down = false

	# Integrate
	vel += force / k.mass * dt
	pos += vel * dt
	var tb := torque * basis
	w += (ang + Vector3(tb.x / k.inertia.x, tb.y / k.inertia.y, tb.z / k.inertia.z)) * dt
	omega = basis * w
	var turn := omega.length()
	if turn > 1e-6:
		basis = basis.rotated(omega / turn, turn * dt).orthonormalized()

## Simple flying: the jet goes where the nose points, at a speed set by the throttle. No stall.
func _arcade_force(dt: float) -> Vector3:
	var nose := -basis.z
	var landing := smoothstep(k.v_land.x, k.v_land.y, speed) if gear_down and throttle < 0.7 else 0.0
	var want_dir := (nose - Vector3.UP * 0.07 * landing).normalized()
	var top := lerpf(k.v_idle, k.v_cruise, throttle * 2.0) if throttle < 0.5 else lerpf(k.v_cruise, k.v_full, throttle * 2.0 - 1.0)
	top = lerpf(top, k.v_ab, ab) * (1.0 - k.climb_loss * maxf(nose.y, 0.0))
	# Close above the runway with the wheels out and half power or less: the power comes off, the jet slows and settles
	var settle := gear_down and throttle < 0.52 and agl < 70.0 and nose.y < 0.14 and not safe and _paved(pos.x, pos.z)
	if settle:
		top = minf(top, k.v_settle)
	var push := clampf((top - speed) * 0.45, -k.slow_most - 30.0 * brake, k.push_most + k.push_ab * ab)
	var fast := maxf(speed + (push - 6.0 * nose.y) * dt, k.v_min)
	var now := vel / speed if speed > 1.0 else nose
	var dir := now.lerp(want_dir, 1.0 - exp(-dt * k.follow)).normalized()
	g_load = lerpf(g_load, clampf(basis.y.y + (omega * basis).x * speed / G * 0.35, -2.0, 6.0), minf(dt * 6.0, 1.0))
	var out := dir * fast
	# Soft landing: with the wheels out the sink rate eases towards 1.5 m/s at the ground, however steep the approach
	if gear_down and agl < 160.0 and not safe:
		var wheel_h := maxf(agl + wheels[1].y, 0.0)
		out.y = maxf(out.y, -(1.5 + wheel_h * 0.3))
		# Low over the runway with little power the jet settles by itself instead of floating on
		if settle:
			out.y = minf(out.y, -(1.2 + wheel_h * 0.2))
		# The city airport begins at a sea wall: on the way in the jet never sinks lower than it takes to clear it
		var wall := CityField.to_threshold(pos, vel)
		if wall > 0.0:
			var over_wall := pos.y + wheels[1].y - CityField.LEVEL - 5.0
			out.y = maxf(out.y, clampf(-over_wall / maxf(wall / maxf(speed, 30.0), 0.7), -60.0, 6.0))
	return (out - vel) * k.mass / dt

func _arcade_turn(w: Vector3) -> Vector3:
	var nose := -basis.z
	var side := nose.cross(Vector3.UP)
	var steep := side.length() < 0.12
	side = basis.x if steep else side.normalized()
	if not steep:
		bank = atan2(basis.y.dot(side), basis.y.dot(side.cross(nose)))
	stalling = false
	turn_active = turn != 0.0
	var low := agl + wheels[1].y + 1.95          # a tall aircraft stands higher
	var lean := k.lean_low if low < 14.0 else k.lean
	var slow := lerpf(k.heavy_slow, 1.0, smoothstep(k.v_idle, k.v_cruise * 1.15, speed)) if k.heavy_slow < 1.0 and low > 60.0 else 1.0
	var pitch := stick.y * k.pitch_rate * slow
	var want: Vector3
	if edge_turning or (aim_on and not turn_active):
		var t := aim
		if edge_turning:
			t = Vector3(-pos.x, 0.45 * (absf(pos.x) + absf(pos.z)), -pos.z).normalized()      # up and over, never into a hillside
		var off := wrapf(atan2(t.x, -t.z) - atan2(nose.x, -nose.z), -PI, PI)
		var climb := asin(clampf(t.y, -1.0, 1.0)) - asin(clampf(nose.y, -1.0, 1.0))
		want = side * clampf(climb * 3.0, -k.aim_pitch * slow, k.aim_pitch * slow) - Vector3.UP * clampf(off * 2.4, -k.aim_turn * slow, k.aim_turn * slow)
		want += nose * clampf((clampf(off * 2.6, -lean, lean) - bank) * 4.0, -k.level_rate, k.level_rate)
	elif turn_active and not steep and absf(stick.x) < 0.05:
		want = side * pitch * 0.8 - Vector3.UP * turn * k.turn_rate * slow
		want += nose * clampf((turn * minf(lean, 0.95) - bank) * 4.0, -k.level_rate, k.level_rate)
	else:
		want = basis.x * pitch + nose * stick.x * k.roll_rate - basis.y * rudder * 0.4 - Vector3.UP * sin(bank) * 0.3
		# Hands off: the jet turns the right way up by itself
		if absf(stick.x) < 0.05 and absf(stick.y) < 0.2 and not steep:
			want -= nose * clampf(bank * 1.6, -1.1, 1.1)
	# Close to the ground with the wheels out: wings level, nose a little up, so that the wheels touch first
	if gear_down and low < 40.0 * k.flare and not steep:
		var pitch_now := asin(clampf(nose.y, -1.0, 1.0))
		var near := smoothstep(30.0 * k.flare, 9.0 * k.flare, low)
		var up_rate := want.dot(side)
		want += side * (maxf(up_rate, (0.05 - pitch_now) * 4.0) - up_rate) * near
	var local := want * basis
	stick_out = Vector2(clampf(-local.z / k.roll_rate, -1.0, 1.0), clampf(local.x / k.pitch_rate, -1.0, 1.0))
	return (local - w) * k.response

func _systems(dt: float) -> void:
	throttle = clampf(throttle, 0.0, 1.0)
	var power := maxf(throttle, pull_help)      # the ground help also opens the throttle
	rpm = move_toward(rpm, power, dt * clampf(0.12 + absf(power - rpm) * 1.4, 0.12, 0.42))
	if throttle < 0.98:
		afterburner_on = false
	ab = move_toward(ab, 1.0 if afterburner_on and k.thrust_ab > 0.0 and rpm > 0.93 else 0.0, dt * 1.1)
	if arcade:
		_auto_gear(dt)
	gear = move_toward(gear, 1.0 if gear_down else 0.0, dt / (2.2 if arcade else 5.0))
	if flap_auto:
		flap_target = 1.0 if gear_down and speed < 135.0 * k.vs else 0.0
	flaps = move_toward(flaps, flap_target if speed < 190.0 * k.vs else 0.0, dt / 3.5)
	airbrake = move_toward(airbrake, brake, dt * 2.2)

## Simple flying: the wheels come down by themselves on the way to a landing, and go up again when the jet climbs away.
func _auto_gear(dt: float) -> void:
	_gear_wait = maxf(_gear_wait - dt, 0.0)
	if on_ground or _gear_wait > 0.0 or not _auto_gear_done:
		return
	var low := agl < 260.0 and speed < maxf(215.0 * k.vs, k.v_cruise * 1.13) and throttle < 0.6 and vel.y < 1.0
	if not gear_down and low and _runway_ahead():
		gear_down = true
	elif gear_down and _air_time > 4.0 and throttle > 0.7 and vel.y > 3.0 and agl > 60.0:
		gear_down = false

## Flat, dry ground where the jet will be in the next seconds, or a runway below.
func _runway_ahead() -> bool:
	if World.surface_at(pos.x, pos.z) > World.height_at(pos.x, pos.z) + 0.05:
		return _paved(pos.x + vel.x * 5.0, pos.z + vel.z * 5.0)
	for t: float in [0.0, 3.0, 7.0, 12.0]:
		if _paved(pos.x + vel.x * t, pos.z + vel.z * t):
			return true
	return agl < 60.0 and speed < 115.0 * k.vs and World.normal_at(pos.x, pos.z).y > 0.985

func _air_data() -> void:
	speed = vel.length()
	var temp := maxf(288.15 - 0.0065 * pos.y, 216.65)
	q = 0.5 * air_density(pos.y) * speed * speed
	mach = speed / sqrt(401.87 * temp)
	var vb := vel * basis
	alpha = atan2(-vb.y, -vb.z) if speed > 5.0 else 0.0
	beta = asin(clampf(vb.x / speed, -1.0, 1.0)) if speed > 5.0 else 0.0
	gamma = asin(clampf(vel.y / speed, -1.0, 1.0)) if speed > 5.0 else 0.0

static func air_density(h: float) -> float:
	if h < 11000.0:
		return 1.225 * pow(1.0 - 2.2558e-5 * h, 4.2559)
	return 0.3639 * exp(-(h - 11000.0) / 6342.0)

## Lift coefficient: straight up to about 18 degrees, best near 24, then it breaks away gently.
func _lift(a: float) -> float:
	var w := smoothstep(0.314, 0.663, absf(a))
	return lerpf(k.lift_slope * a + k.flap_lift * flaps, 2.0 * sin(a) * cos(a), w) * (1.0 - 0.3 * smoothstep(1.0, 1.7, mach))

func _drag_zero(m: float) -> float:
	return k.drag_zero + 0.043 * smoothstep(0.86, 1.11, m) - 0.015 * smoothstep(1.2, 1.8, m)

func _induced(cl: float) -> float:
	return k.induced * cl * cl * (1.0 + 1.1 * smoothstep(0.7, 1.05, mach))

func _thrust_shape(power: float) -> float:
	return pow(air_density(pos.y) / 1.225, power) * (0.37 + 0.63 * smoothstep(0.08, 0.5, mach))

## Full power without afterburner: a fan loses thrust with speed, a propeller even more.
func _static_thrust() -> float:
	match k.engine:
		&"fan": return k.thrust_dry * pow(air_density(pos.y) / 1.225, 0.8) * maxf(1.0 - 0.75 * mach, 0.2)
		&"prop": return minf(k.thrust_dry, k.power * 0.84 / maxf(speed, 20.0)) * pow(air_density(pos.y) / 1.225, 0.9)
	return k.thrust_dry * _thrust_shape(0.75)

func _thrust() -> float:
	var dry := _static_thrust() * (0.035 + 0.965 * pow(rpm, 1.25))
	if k.thrust_ab <= 0.0:
		return dry
	var full := k.thrust_ab * _thrust_shape(0.7) * (1.0 + 0.3 * maxf(mach - 0.7, 0.0))
	return lerpf(dry, full, ab)

## Angle of attack that gives this lift force, by a few steps of Newton's method.
func _alpha_for(lift: float, thrust: float, a_max: float) -> float:
	var qs := maxf(q * k.wing, 2000.0)
	var slope := qs * k.lift_slope + thrust
	var a := clampf((lift - qs * k.flap_lift * flaps) / slope, -0.3, a_max)
	for i in 3:
		a = clampf(a + (lift - qs * _lift(a) - thrust * sin(a)) / slope, -0.3, a_max)
	return a

func _air_law(dt: float, w: Vector3, limit: Vector3, v_hat: Vector3, accel: Vector3, thrust: float, qs: float) -> Vector3:
	var weight := k.mass * G
	# Bank angle around the flight path
	var right := v_hat.cross(Vector3.UP)
	var flat := right.length()
	if flat > 0.02:
		right /= flat
		bank = atan2(basis.y.dot(right), basis.y.dot(right.cross(v_hat)))
	else:
		right = basis.x
	var wheel_h := maxf(agl + wheels[1].y, 0.0)
	var a_lim := deg_to_rad(20.0 if assist else 29.0)
	if wheel_h < 12.0:
		a_lim = minf(a_lim, deg_to_rad(13.5 + wheel_h * 0.8))
	var a_top := _alpha_for(k.n_max * weight, thrust, a_lim)
	var a_low := maxf(_alpha_for(k.n_min * weight, thrust, a_lim), deg_to_rad(-12.0))
	var p_top := lerpf(1.5, 3.7, clampf((speed - 60.0 * k.vs) / (130.0 * k.vs), 0.0, 1.0)) * k.roll_k * (0.72 if assist else 1.0)
	p_top *= 1.0 - 0.45 * smoothstep(0.2, 0.45, absf(alpha))
	var bank_max := PI
	if assist:
		# Tight for landing; clean and fast it allows steep turns just above the ground
		if gear > 0.5 and speed < 125.0 * k.vs:
			bank_max = lerpf(0.42, 1.2, minf(wheel_h / 220.0, 1.0))
		elif wheel_h < 90.0:
			bank_max = lerpf(0.45, 1.3, clampf(wheel_h / 55.0, 0.0, 1.0))

	# Load factor that keeps the flight path where it is
	var cb := cos(bank)
	var hold := cos(gamma) * cb
	if assist:
		hold = lerpf(cos(gamma) / maxf(cb, 0.3), hold, smoothstep(1.3, 1.5, absf(bank)))
	var n_cmd := hold
	var p_cmd := 0.0
	if absf(stick.x) > 0.05 or edge_turning:
		turn_active = false
	elif turn != 0.0 and not turn_active:
		turn_active = true
		_gamma_ref = gamma
		if assist and not _auto_gear_done and throttle > 0.7:
			_gamma_ref = maxf(gamma, 0.1)
		_turn_height = pos.y if absf(_gamma_ref) < 0.05 else NAN
	elif turn == 0.0 and absf(bank) < 0.03:
		turn_active = false
	if not turn_active:
		_turn_height = NAN
	var aiming := (aim_on or edge_turning) and not turn_active
	if turn_active:
		var cmd := _turn_law(dt, minf(bank_max, lerpf(0.35, PI, minf(wheel_h / 220.0, 1.0))), a_lim, p_top, qs)
		n_cmd = cmd.x
		p_cmd = cmd.y
		_bank_ref = 0.0
		_centred_time = 0.45
		_roll_centred = 0.3
	elif aiming:
		var target := aim
		if edge_turning:
			target = Vector3(-pos.x, 0.0, -pos.z).normalized()
			target.y = 0.12
			target = target.normalized()
		var cmd := _aim_law(target, v_hat, right, bank_max, p_top)
		n_cmd = cmd.x
		p_cmd = cmd.y
		_gamma_ref = gamma
		_bank_ref = bank
		_centred_time = 0.0
		_roll_centred = 0.0
	else:
		# Pitch: a centred stick holds the climb angle
		_centred_time = 0.0 if absf(stick.y) > 0.02 else _centred_time + dt
		if _centred_time < 0.45:
			_gamma_ref = gamma
			if assist and absf(gamma) < 0.035:
				_gamma_ref = 0.0
			if assist and not _auto_gear_done and throttle > 0.7:
				_gamma_ref = maxf(_gamma_ref, 0.1)      # after take-off, letting go means climbing on
		elif absf(gamma) < 1.2:
			n_cmd += clampf((_gamma_ref - gamma) * speed / G, -1.0, 1.5) * clampf(cb * 2.0, -1.0, 1.0)
		# Roll: a centred stick holds the bank angle
		if absf(stick.x) > 0.02:
			_roll_centred = 0.0
			p_cmd = stick.x * p_top
			_bank_ref = bank
		else:
			# During a hard pull the wings follow the flight path, so a loop stays straight
			_roll_centred = 0.0 if absf(stick.y) > 0.25 or absf(gamma) > 1.1 else _roll_centred + dt
			if _roll_centred < 0.3:
				_bank_ref = bank
				if absf(bank) < (0.12 if assist else 0.04):
					_bank_ref = 0.0
			else:
				p_cmd = clampf(wrapf(_bank_ref - bank, -PI, PI) * 2.5, -0.6, 0.6)
		if absf(bank) > bank_max:
			_bank_ref = signf(bank) * bank_max
			if p_cmd * bank >= 0.0:
				p_cmd = -signf(bank) * minf((absf(bank) - bank_max) * 4.0, 1.5)

	# Easier flare: the sink rate is eased towards 1 m/s near the ground
	if assist and gear > 0.5 and speed < 120.0 * k.vs and wheel_h < 45.0:
		var sink_ok := -(1.0 + wheel_h * 0.21)
		if vel.y < sink_ok:
			n_cmd = maxf(n_cmd, 1.0 + clampf((sink_ok - vel.y) * 0.45, 0.0, 1.0))
	if pull_help > 0.0:
		n_cmd = lerpf(n_cmd, lerpf(hold, 7.5, maxf(cb, 0.0)), pull_help)
		_gamma_ref = maxf(gamma, 0.03)       # afterwards hold a safe path, not the old dive
		p_cmd = lerpf(p_cmd, clampf(-bank * 4.0, -p_top, p_top), pull_help)

	# Angle of attack command
	var a_cmd := clampf(_alpha_for(n_cmd * weight, thrust, a_lim), a_low, a_top)
	if not aiming and not turn_active and pull_help < 0.5:
		if stick.y > 0.0:
			# Best lift comes at 85 percent of the travel; the rest is for high angles of attack
			var a_best := minf(a_top, 0.35)
			a_cmd = lerpf(a_cmd, maxf(a_best, a_cmd), minf(stick.y / 0.85, 1.0))
			a_cmd = lerpf(a_cmd, maxf(a_top, a_cmd), clampf(stick.y / 0.15 - 5.667, 0.0, 1.0))
		else:
			a_cmd = lerpf(a_cmd, minf(a_low, a_cmd), -stick.y)
	var follow := minf(dt * 12.0, 1.0)
	var pull := (n_cmd - 1.0) / 8.0 if aiming or turn_active else stick.y
	stick_out.y = lerpf(stick_out.y, clampf(pull + (a_cmd - alpha) * 1.5, -1.0, 1.0), follow)
	stick_out.x = lerpf(stick_out.x, clampf(p_cmd / p_top, -1.0, 1.0), follow)

	# Rates: follow the curving flight path, correct angle of attack and sideslip, roll around the path
	var path := v_hat.cross(accel) / maxf(speed, 30.0)
	var want := (path + v_hat * p_cmd) * basis
	want.x += (a_cmd - alpha) * 3.4
	want.y -= (beta + rudder * 0.11) * 2.5
	stalling = (alpha > 0.29 and qs * 1.5 < weight * 1.25) or alpha > 0.56
	# Past the stall the wings no longer grip evenly: a slow, uneasy rocking
	if alpha > 0.42 and not assist:
		want.z += sin(_air_time * 2.3) * 0.7 * smoothstep(0.42, 0.55, alpha)
	return Vector3(clampf((want.x - w.x) * 11.0, -limit.x, limit.x),
		clampf((want.y - w.y) * 6.0, -limit.y, limit.y),
		clampf((want.z - w.z) * 6.5, -limit.z, limit.z)) - w * 0.15

## Coordinated turn: returns load factor and roll rate. The bank is what the wings can carry with some
## reserve, 60 to 70 degrees at normal speeds. Pitch input changes the climb angle, else height is held.
func _turn_law(dt: float, bank_max: float, a_lim: float, p_top: float, qs: float) -> Vector2:
	var n_have := minf(qs * _lift(minf(a_lim, 0.35) * 0.85) / (k.mass * G) * 0.9, minf(6.0, k.n_max * 0.85))
	var steep := lerpf(1.05, 1.17, smoothstep(110.0 * k.vs, 200.0 * k.vs, speed)) * (1.0 - 0.25 * maxf(stick.y, 0.0))      # a climb needs lift too
	var bank_want := turn * minf(minf(steep, bank_max), acos(1.0 / maxf(n_have, 1.03)))
	if absf(stick.y) > 0.02:
		_gamma_ref = clampf(_gamma_ref + stick.y * 0.3 * dt, maxf(gamma - 0.2, -0.7), minf(gamma + 0.2, 0.7))
		_turn_height = NAN
	elif is_nan(_turn_height) and absf(_gamma_ref) < 0.03 and absf(gamma) < 0.03:
		_turn_height = pos.y
	if not is_nan(_turn_height):
		_gamma_ref = clampf((_turn_height - pos.y) / maxf(speed * 2.5, 100.0), -0.12, 0.12)
	var lift := cos(gamma) + stick.y * 1.2 + clampf((_gamma_ref - gamma) * speed / G * 1.6, -1.2, 2.0)
	return Vector2(clampf(lift / maxf(cos(bank), 0.28), -1.0, maxf(n_have / 0.9, 1.0)),
		clampf(wrapf(bank_want - bank, -PI, PI) * 3.4, -minf(p_top, 1.9), minf(p_top, 1.9)))

## Flies the path towards a direction: returns load factor and roll rate.
## The lift needed is the turn we want plus the weight; the bank points the lift that way.
func _aim_law(target: Vector3, v_hat: Vector3, right: Vector3, bank_max: float, p_top: float) -> Vector2:
	var up := right.cross(v_hat)
	var c := clampf(target.dot(v_hat), -1.0, 1.0)
	var angle := acos(c)
	var side := target - v_hat * c
	if side.length() < 0.02 and c < 0.0:
		side = right
	var n_have := minf(k.n_max, q * k.wing * 1.45 / (k.mass * G))
	var turn := minf(angle * 1.15, n_have * 0.95 * G / maxf(speed, 40.0))
	var need := up * cos(gamma)
	if angle > 1e-4:
		need += side.normalized() * (turn * speed / G)
	var nu := need.dot(up)
	var nr := need.dot(right)
	var bank_want := atan2(nr, maxf(nu, 0.35))
	if nu < -2.0 and angle > 0.4 and (not assist or agl > 700.0):
		bank_want = atan2(nr, nu)      # far below: roll over and pull
	bank_want = clampf(bank_want, -bank_max, bank_max)
	var p := 0.0
	if need.length() > 0.25:
		p = clampf(wrapf(bank_want - bank, -PI, PI) * 3.2, -p_top, p_top)
	return Vector2(clampf(need.dot(basis.y), maxf(-1.8, k.n_min), k.n_max), p)

func _ground_law(dt: float, w: Vector3, limit: Vector3) -> Vector3:
	bank = -asin(clampf(basis.x.y, -1.0, 1.0))
	var theta := asin(clampf(-basis.z.y, -1.0, 1.0))
	var want := 0.0
	var side_cmd := rudder + stick.x * 0.6 + turn
	if aim_on:
		if speed > 62.0 * k.vs:
			want = clampf(asin(clampf(aim.y, -1.0, 1.0)) * 1.3, 0.0, 0.2 * k.rotate_most)
		var side := aim * basis
		if turn == 0.0:
			side_cmd += clampf(atan2(side.x, maxf(-side.z, 0.05)) * 2.5, -1.0, 1.0)
	elif stick.y > 0.0:
		want = sqrt(stick.y) * 0.21 * k.rotate_most
	var most := clampf(1.0 - speed / 40.0, 0.1, 1.0) if arcade else 1.0      # both keys together steer no harder than one
	side_cmd = clampf(side_cmd, -most, most)
	turn_active = false
	# The nose comes down slowly after landing
	_theta_cmd = move_toward(_theta_cmd, want, dt * (0.18 if want > _theta_cmd else 0.07))
	steer = lerpf(steer, side_cmd * minf(0.55, (9.0 if arcade else 14.0) / maxf(speed * speed, 1.0) + (0.002 if arcade else 0.012)), minf(dt * 5.0, 1.0))
	stick_out = stick_out.lerp(Vector2(side_cmd if aim_on or turn != 0.0 else stick.x, clampf(want * 5.0, 0.0, 1.0)), minf(dt * 10.0, 1.0))
	stalling = false
	if strut.x > 0.0:
		limit.x *= 0.35                # the weight on the nose wheel holds it down until about 120 knots
	return Vector3(clampf((_theta_cmd - theta) * 12.0 - w.x * 6.0, -limit.x, limit.x),
		clampf((-side_cmd * 0.10 - w.y) * 3.0, -limit.y, limit.y),
		clampf((bank * 5.0 - w.z) * 4.0, -limit.z, limit.z))

## Looks ahead along the flight path 20 times a second: ground warning, world edge, gear.
func _guard(dt: float) -> void:
	_guard_clock += 1
	if _guard_clock % 6 == 0:
		_need = 0.0
		var landing := gear > 0.5 and speed < 125.0 * k.vs and vel.y > -10.0
		if not on_ground and _air_time > 3.0 and not landing:
			var n_have := clampf(q * k.wing * 1.45 / (k.mass * G) - 1.0, 0.6, 7.5)
			var delay := 0.45 + absf(bank) * 0.35
			for t: float in GUARD_TIMES:
				var p := pos + vel * t
				# Rising ground gets a bigger margin; low flight over flat ground stays allowed
				var top := World.surface_at(p.x, p.z)
				var gap := top + 12.0 + _tree_height(p.x, p.z) + 0.15 * maxf(top - (pos.y - agl), 0.0) - p.y
				if gap > 0.0:
					var te := maxf(t - delay, 0.4)
					_need = maxf(_need, 2.0 * gap / (te * te) / G / n_have)
		# Room needed to turn around before the edge, from the speed towards it
		var x_side := absf(pos.x) > absf(pos.z)
		var edge := absf(pos.x) if x_side else absf(pos.z)
		var out_speed := vel.x * signf(pos.x) if x_side else vel.z * signf(pos.z)
		var reach := edge + maxf(out_speed, 0.0) * (2.2 if arcade else 1.0 + maxf(out_speed, 0.0) / (8.0 * G))
		if reach > EDGE and out_speed > 0.0:
			edge_turning = true
		elif out_speed < -0.35 * speed or edge < 11000.0:
			edge_turning = false
		warning = ""
		if _need > 0.25:
			warning = "PULL UP"
		elif stalling and not on_ground:
			warning = "STALL"
		elif edge_turning or (out_speed > 0.0 and reach + out_speed * 6.0 > EDGE):
			warning = "TURN BACK"
		elif not on_ground and _air_time > 8.0 and ((gear < 0.5 and agl < 150.0 and speed < 105.0 * k.vs and vel.y < -1.0) or (gear > 0.5 and speed > 165.0 * k.vs)):
			warning = "GEAR"
	var help := smoothstep(0.5, 0.8, _need) if assist or edge_turning else 0.0
	if pull_help > 0.3 and _need > 0.12 and help < 0.85 and (assist or edge_turning):
		help = 0.85
	pull_help = move_toward(pull_help, help, dt * (5.0 if help > pull_help else 1.2))

## Room to keep above woods, which the crash check in jet.gd takes seriously.
func _tree_height(x: float, z: float) -> float:
	if World.aux == null or Trees._keep_clear(x, z):
		return 0.0
	var n: int = World.aux.get_width()
	var i := clampi(int((x / World.SIZE + 0.5) * n), 0, n - 1)
	var j := clampi(int((z / World.SIZE + 0.5) * n), 0, n - 1)
	return 16.0 * smoothstep(0.25, 0.62, World.aux.get_pixel(i, j).a)

func _report_touchdown(sink: float) -> void:
	var quality := clampf(1.0 - maxf(sink - 1.0, 0.0) / 4.0, 0.0, 1.0)
	quality *= clampf(1.15 - absf(bank) * 2.5 - absf(beta) * 2.0, 0.2, 1.0)
	touchdown.emit(sink, quality)

func _crash(why := "") -> void:
	if safe:
		return
	crash_reason = why
	crashed = true
	on_ground = false
	crash.emit(pos, speed)

## For hits the model cannot see itself: buildings and trees.
func hit_something(why := "building") -> void:
	if not crashed:
		_crash(why)

## Runway, taxiways and apron roll easily; grass brakes more.
func _paved(x: float, z: float) -> bool:
	if absf(z) < 1560.0 and (absf(x) < 24.0 or (x > 0.0 and x < 1500.0)): return true
	if x > -765.0 and x < 0.0 and absf(z) < 1400.0:      # the west side: runway 2, taxiway B, the links and the apron
		var a := absf(z)
		return absf(x + 330.0) < 24.0 or (a < 1200.0 and absf(x + 480.0) < 15.0) or absf(a - 400.0) < 15.0 or absf(a - 1080.0) < 15.0 \
			or (a > 1170.0 and a < 1200.0 and x < -330.0) or (x < -540.0 and a < 1100.0) or (x < -465.0 and a < 575.0)
	return CityField.paved(x, z)
