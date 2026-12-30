extends SceneTree
## Headless flight checks: tools/gd script res://flight/test_flight.gd [-- --only=takeoff,climb]
## Flies the flight model with scripted controls and prints one line per check.
const DT := 1.0 / 120.0
const KT := 1.94384
var Model: GDScript
var world: Node
var failed := 0
var events := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	Model = load("res://flight/flight_model.gd")
	world = root.get_node("World")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var t0 := Time.get_ticks_msec()
	for n: String in ["takeoff", "climb", "cruise", "topspeed", "turn", "stall", "landing", "crash", "aim", "loop", "guard", "edge", "bankhold", "park", "turnkeys", "cost"]:
		if only == "" or only.split(",").has(n):
			call("_test_" + n)
	print("FLIGHT failed=%d in %d ms" % [failed, Time.get_ticks_msec() - t0])
	quit(1 if failed else 0)

func check(name: String, ok: bool, info: String) -> void:
	if not ok:
		failed += 1
	print(("ok    " if ok else "FAIL  ") + name + ": " + info)

func jet(assist := true) -> RefCounted:
	var m: RefCounted = Model.new()
	m.assist = assist
	events = {}
	m.crash.connect(func(p, s): events.crash = [p, s])
	m.touchdown.connect(func(v, ql): if not events.has("touch"): events.touch = [v, ql, m.pos, m.speed])
	m.liftoff.connect(func(): events.liftoff = true)
	return m

func on_runway(m: RefCounted) -> void:
	m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 40, 1350)), 0.0)

func in_air(m: RefCounted, p: Vector3, v: float, heading := 0.0) -> void:
	m.reset(Transform3D(Basis(Vector3.UP, -deg_to_rad(heading)), p), v)

func _test_takeoff() -> void:
	for assist: bool in [true, false]:
		var m := jet(assist)
		on_runway(m)
		m.throttle = 1.0
		m.afterburner_on = true
		var lift_t := 0.0; var lift_speed := 0.0; var dist := 0.0; var t := 0.0; var top_pitch := 0.0
		while t < 40.0 and not m.crashed:
			if m.throttle == 1.0:
				m.afterburner_on = true
			m.stick.y = 0.8 if m.speed > 40.0 and m.gamma < 0.15 else 0.0
			m.step(DT); t += DT
			top_pitch = maxf(top_pitch, asin(-m.basis.z.y)) if m.on_ground else top_pitch
			if lift_speed == 0.0 and not m.on_ground and m.agl > 2.6:
				lift_speed = m.speed; dist = 1350.0 - m.pos.z; lift_t = t
				t = maxf(t, 22.0)
		check("takeoff assist=%s" % assist, not m.crashed and dist > 500.0 and dist < 850.0 and lift_speed * KT > 130.0 and lift_speed * KT < 152.0,
			"%.0f kt after %.0f m in %.0f s, ground pitch %.1f, later agl %.0f m, gear %.1f" % [lift_speed * KT, dist, lift_t, rad_to_deg(top_pitch), m.agl, m.gear])

func _test_climb() -> void:
	var m := jet()
	in_air(m, Vector3(0, 600, 14000), 250.0)
	m.throttle = 1.0; m.afterburner_on = true
	var best := 0.0
	m.aim_on = true
	m.aim = Vector3(0, sin(0.7), -cos(0.7))
	for i in 120 * 30:
		m.step(DT)
		if i > 600:
			best = maxf(best, m.vel.y)
	check("climb", best > 120.0 and best < 330.0, "best %.0f m/s, now %.0f m at Mach %.2f" % [best, m.pos.y, m.mach])

func _test_cruise() -> void:
	for assist: bool in [true, false]:
		var m := jet(assist)
		in_air(m, Vector3(0, 900, 6000), 200.0)
		var lo := INF; var hi := -INF; var roll := 0.0; var wmax := 0.0
		for i in 120 * 60:
			m.step(DT)
			lo = minf(lo, m.pos.y); hi = maxf(hi, m.pos.y)
			roll = maxf(roll, absf(rad_to_deg(m.bank)))
			if i > 240:
				wmax = maxf(wmax, m.omega.length())
		check("cruise 60 s assist=%s" % assist, not m.crashed and hi - lo < 40.0 and roll < 1.0 and wmax < 0.02,
			"height band %.1f m, speed %.0f m/s, roll %.2f, max rate %.4f rad/s, x drift %.1f" % [hi - lo, m.speed, roll, wmax, m.pos.x])

func _top_speed(h: float, ab: bool) -> float:
	var m := jet(false)
	in_air(m, Vector3(0, h, 0), 300.0)
	for i in 120 * 240:
		m.throttle = 1.0
		m.afterburner_on = ab
		m.step(DT)
		m.pos = Vector3(0, h, 0)       # an endless straight line at one height
		m.edge_turning = false
		if i > 1200 and i % 1200 == 0 and events.get("last", 0.0) == snappedf(m.mach, 0.001):
			break
		if i % 1200 == 0:
			events.last = snappedf(m.mach, 0.001)
	return m.mach

func _test_topspeed() -> void:
	var low := _top_speed(400.0, true); var high := _top_speed(11000.0, true)
	var dry := _top_speed(400.0, false); var mid := _top_speed(5000.0, true)
	check("top speed", absf(low - 1.1) < 0.06 and absf(high - 1.8) < 0.1, "low M%.2f, 5 km M%.2f, 11 km M%.2f, low without afterburner M%.2f" % [low, mid, high, dry])

func _test_turn() -> void:
	# Best sustained load factor in afterburner near the ground, then what a hard turn costs.
	var best := 0.0; var best_v := 0.0
	var m := jet(false)
	for v in range(120, 320, 10):
		in_air(m, Vector3(0, 1000, 0), v)
		m.rpm = 1.0; m.ab = 1.0; m._air_data()
		var th: float = m._thrust()
		var n := 1.0
		while n < 9.0:
			var a: float = m._alpha_for((n + 0.05) * 12000.0 * 9.81, th, 0.5)
			var cl: float = m._lift(a)
			var drag: float = m.q * 27.9 * (m._drag_zero(m.mach) + m._induced(cl) + smoothstep(0.314, 0.663, a) * 1.7 * pow(sin(a), 2.0))
			if drag > th * cos(a) or m.q * 27.9 * cl + th * sin(a) < (n + 0.04) * 12000.0 * 9.81:
				break
			n += 0.05
		if n > best:
			best = n; best_v = v
	in_air(m, Vector3(0, 2500, 0), 260.0)
	var g_top := 0.0; var t := 0.0; var turned := 0.0; var h0: Vector3 = m.vel
	while t < 8.0:
		m.throttle = 1.0; m.afterburner_on = true
		m.stick.x = clampf((1.45 - m.bank) * 3.0, -1, 1)
		m.stick.y = 1.0 if t > 0.5 else 0.0
		m.step(DT); t += DT
		g_top = maxf(g_top, m.g_load)
		turned += rad_to_deg(Vector2(h0.x, h0.z).angle_to(Vector2(m.vel.x, m.vel.z)) if t > 0 else 0.0); h0 = m.vel
	check("turn", best > 5.5 and best < 8.5 and g_top > 8.0 and g_top < 9.7 and m.speed < 215.0,
		"sustained %.1f g at %.0f m/s; full pull from 260 m/s: peak %.1f g, %.0f deg in 7.5 s, speed left %.0f m/s" % [best, best_v, g_top, absf(turned), m.speed])

func _test_stall() -> void:
	for assist: bool in [true, false]:
		var m := jet(assist)
		in_air(m, Vector3(0, 3000, 0), 120.0)
		m.throttle = 0.0
		var stalled := false; var amax := 0.0; var t := 0.0
		while t < 18.0:
			m.stick.y = 1.0
			m.throttle = 0.0
			m.step(DT); t += DT
			stalled = stalled or m.stalling
			amax = maxf(amax, m.alpha)
		var low: float = m.speed
		m.stick.y = 0.0
		var h0: float = m.pos.y
		t = 0.0
		while t < 25.0 and (m.stalling or m.vel.y < -2.0 or t < 3.0):
			m.throttle = 1.0; m.afterburner_on = true
			m.stick.y = -0.4 if m.alpha > 0.2 and m.speed < 80.0 else (0.5 if m.speed > 110.0 and m.gamma < 0.0 else 0.0)
			m.step(DT); t += DT
		check("stall assist=%s" % assist, stalled and not m.stalling and not m.crashed and t < 24.0,
			"max alpha %.0f, slowest end %.0f m/s, recovered in %.1f s with %.0f m lost" % [rad_to_deg(amax), low, t, h0 - m.pos.y])

func _test_landing() -> void:
	# A careful beginner: 3 degree glide path, 145 knots, a small pull near the ground, then brakes.
	for assist: bool in [true, false]:
		var m := jet(assist)
		var start := 5200.0
		in_air(m, Vector3(60, 40 + (start - 1100.0) * tan(deg_to_rad(3.0)), start), 80.0)
		var t := 0.0; var bounce := 0.0; var thr := 0.0; var v_touch := 0.0
		while t < 160.0 and not m.crashed:
			var h: float = m.agl - 1.95
			if not m.on_ground and not events.has("touch"):
				var path := 40.0 + maxf(m.pos.z - 1100.0, 0.0) * tan(deg_to_rad(3.0)) + 1.95
				var want: float = -deg_to_rad(3.0) + clampf((path - m.pos.y) * 0.004, -0.05, 0.05)
				if h < 14.0:
					want = -clampf(0.8 + h * 0.2, 0.0, 4.0) / m.speed
				m.stick.y = clampf((want - m.gamma) * 5.0, -0.4, 0.6)
				var head := clampf(-m.pos.x * 0.004, -0.2, 0.2)
				var hdg := atan2(m.vel.x, -m.vel.z)
				m.stick.x = clampf(clampf((head - hdg) * 3.0, -0.5, 0.5) - m.bank, -0.6, 0.6)
				thr = clampf(thr + (74.6 - m.speed) * 0.02 * DT * 6.0, 0.0, 1.0)
				m.throttle = clampf(thr + (74.6 - m.speed) * 0.08 + 0.12, 0.0, 1.0) if h > 8.0 else 0.0
			else:
				if v_touch == 0.0:
					v_touch = m.speed
				m.throttle = 0.0
				m.stick = Vector2.ZERO
				m.brake = 1.0 if m.on_ground and m.speed < 65.0 else 0.0
				bounce = maxf(bounce, h)
				if m.speed < 0.5:
					break
			m.step(DT); t += DT
		var ev: Array = events.get("touch", [99.0, 0.0, Vector3.ZERO, 0.0])
		check("landing assist=%s" % assist, not m.crashed and ev[0] < 3.0 and m.speed < 1.0 and m.pos.z > -1450.0,
			"touch %.1f m/s sink, quality %.2f, %.0f kt at z %.0f, bounce %.2f m, stopped at x %.1f z %.0f, roll-out %.0f m" % [ev[0], ev[1], ev[3] * KT, ev[2].z, bounce, m.pos.x, m.pos.z, ev[2].z - m.pos.z])

func _test_crash() -> void:
	var out := []
	var m := jet(false)
	in_air(m, Vector3(0, 700, 3000), 200.0)              # dive into the ground
	m.aim_on = true; m.aim = Vector3(0, -0.7, -0.7).normalized()
	for i in 120 * 20: m.step(DT)
	out.append(m.crashed)
	m = jet(false)
	in_air(m, Vector3(0, 60, 1200), 75.0)                # drop hard on the runway
	for i in 120 * 20:
		m.stick.y = -0.3 if m.agl > 6.0 else 0.0; m.throttle = 0.0; m.step(DT)
	out.append(m.crashed)
	m = jet(false)
	in_air(m, Vector3(-9500, 80, 2500), 120.0, 270.0)    # into the sea
	m.set_gear(true)
	for i in 120 * 40:
		m.aim_on = true; m.aim = Vector3(-1, -0.1, 0).normalized(); m.step(DT)
	out.append(m.crashed)
	m = jet(false)
	in_air(m, Vector3(-500, 1300, -7000), 250.0)         # level flight into the mountains
	for i in 120 * 40: m.step(DT)
	out.append(m.crashed)
	m = jet(false)
	on_runway(m)                                         # standing still must not crash
	for i in 120 * 20: m.step(DT)
	out.append(not m.crashed and m.speed < 0.3)
	check("crash rules", out == [true, true, true, true, true], "dive, hard landing, water, mountain, parked: %s" % [out])

func _test_aim() -> void:
	# Turn to new directions and measure time, overshoot and swings.
	for c: Array in [[90.0, 0.0, 200.0], [20.0, 0.0, 150.0], [170.0, 5.0, 250.0], [0.0, 40.0, 250.0], [5.0, -3.0, 200.0], [60.0, -35.0, 220.0], [3.0, 0.0, 78.0], [45.0, 10.0, 350.0]]:
		for assist: bool in [true, false]:
			var m := jet(assist)
			in_air(m, Vector3(0, 4500, 3000), c[2])
			m.throttle = 0.9
			var az := deg_to_rad(c[0]); var el := deg_to_rad(c[1])
			m.aim = Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
			m.aim_on = true
			var t := 0.0; var reached := -1.0; var worst_after := 0.0; var flips := 0; var last_sign := 0.0; var bank_end := 0.0; var low_err := 180.0
			while t < 30.0 and m.pos.y > 1200.0:
				m.step(DT); t += DT
				var err: float = rad_to_deg(m.vel.normalized().angle_to(m.aim))
				# Overshoot: how much the error grows again after its smallest value
				low_err = minf(low_err, err)
				if reached < 0.0 and err < 1.0:
					reached = t
				if reached >= 0.0:
					worst_after = maxf(worst_after, err - low_err)
				if reached >= 0.0 and absf(m.bank) > 0.05 and t > reached + 1.0 and signf(m.bank) != last_sign:
					flips += 1; last_sign = signf(m.bank)
				if t > 28.0: bank_end = maxf(bank_end, absf(rad_to_deg(m.bank)))
			check("aim az %d el %d v %d assist=%s" % [c[0], c[1], c[2], assist], reached > 0.0 and worst_after < 1.0 and flips < 3 and bank_end < 3.0,
				"%.1f s, overshoot %.2f deg, bank swings %d, end bank %.1f, speed %.0f" % [reached, worst_after, flips, bank_end, m.speed])

func _test_loop() -> void:
	for c: Array in [[210.0, true, 1.0], [210.0, false, 0.8], [260.0, false, 1.0]]:
		var v: float = c[0]
		var m := jet(c[1])
		in_air(m, Vector3(0, 1500, 0), v)
		var t := 0.0; var turned := 0.0; var last: Vector3 = m.vel.normalized(); var top := 0.0; var amax := 0.0; var slow := INF
		while t < 40.0 and turned < TAU:
			m.throttle = 1.0; m.afterburner_on = true
			m.stick.y = c[2]
			m.step(DT); t += DT
			if OS.get_cmdline_user_args().has("--trace") and int(t / DT + 0.5) % 180 == 0:
				print("  %.1f h %.0f v %.0f gam %.0f a %.0f n %.1f bank %.0f turned %.0f thr %.0f" % [t, m.pos.y, m.speed, rad_to_deg(m.gamma), rad_to_deg(m.alpha), m.g_load, rad_to_deg(m.bank), rad_to_deg(turned), m._thrust() / 1000.0])
			var now: Vector3 = m.vel.normalized()
			turned += last.angle_to(now); last = now
			top = maxf(top, m.pos.y); amax = maxf(amax, absf(m.beta)); slow = minf(slow, m.speed)
		check("loop from %d" % v, turned >= TAU and not m.crashed and absf(m.pos.x) < 200.0, "%.1f s, %.0f m high, slowest %.0f m/s, off line %.0f m, sideslip %.1f" % [t, top - 1500.0, slow, m.pos.x, rad_to_deg(amax)])

func _test_guard() -> void:
	# With assist on and hands off, dives at the ground and flight at mountains must be saved.
	var saved := 0; var total := 0; var lowest := INF; var bad := []
	for c: Array in [[Vector3(0, 900, 5000), 0.0, 200.0, -30.0], [Vector3(0, 700, 5000), 0.0, 250.0, -20.0], [Vector3(-500, 1300, -6500), 0.0, 220.0, 0.0],
			[Vector3(6000, 500, 0), 90.0, 250.0, -5.0], [Vector3(-7000, 500, -7000), 310.0, 200.0, -5.0], [Vector3(-8000, 350, 2200), 270.0, 200.0, -10.0], [Vector3(6800, 800, 8200), 130.0, 230.0, -15.0]]:
		var m := jet(true)
		var b := Basis(Vector3.UP, -deg_to_rad(c[1])) * Basis(Vector3.RIGHT, deg_to_rad(c[3]))
		var p: Vector3 = c[0]
		p.y = maxf(p.y, world.surface_at(p.x, p.z) + 400.0)
		m.reset(Transform3D(b, p), c[2])
		total += 1
		for i in 120 * 35:
			m.throttle = 0.8
			m.step(DT)
			if OS.get_cmdline_user_args().has("--trace") and i % 120 == 0:
				print("  %2d agl %.0f v %.0f gam %.0f need %.2f help %.2f bank %.0f a %.0f n %.1f" % [i / 120, m.agl, m.speed, rad_to_deg(m.gamma), m._need, m.pull_help, rad_to_deg(m.bank), rad_to_deg(m.alpha), m.g_load])
			lowest = minf(lowest, m.agl)
		if m.crashed: bad.append(c[0])
		else: saved += 1
	check("ground warning", saved == total, "%d of %d saved, lowest %.0f m, lost %s" % [saved, total, lowest, bad])

func _test_edge() -> void:
	var m := jet(false)
	in_air(m, Vector3(13500, 2500, 3000), 300.0, 90.0)
	m.throttle = 0.7
	var far := 0.0; var warned := false; var back := -1.0; var t := 0.0
	while t < 70.0 and back < 0.0:
		m.step(DT); t += DT
		far = maxf(far, m.pos.x); warned = warned or m.warning == "TURN BACK"
		if t > 10.0 and m.pos.x < 14000.0: back = t
	check("world edge", warned and back > 0.0 and far < 16384.0 and not m.crashed, "farthest %.0f m, back after %.0f s" % [far, back])

func _test_bankhold() -> void:
	var m := jet(true)
	in_air(m, Vector3(0, 2000, 0), 200.0)
	var h0: float = m.pos.y
	for i in 120 * 21:
		m.throttle = 0.6
		m.stick.x = 0.5 if i < 80 else 0.0
		m.step(DT)
	check("banked turn, stick released", absf(m.pos.y - h0) < 60.0 and absf(m.bank) > 0.6, "bank %.0f, height change %.1f m, turned to %.0f deg, sideslip %.2f" % [rad_to_deg(m.bank), m.pos.y - h0, fposmod(rad_to_deg(atan2(m.vel.x, -m.vel.z)), 360.0), rad_to_deg(m.beta)])

func _test_park() -> void:
	# Taxi: a little power, a turn, then brakes.
	var m := jet(true)
	on_runway(m)
	var top := 0.0
	for i in 120 * 40:
		var t := i * DT
		m.throttle = 0.3 if t < 12.0 else 0.0
		m.rudder = 0.6 if t > 8.0 and t < 14.0 else 0.0
		m.brake = 1.0 if t > 20.0 else 0.0
		m.step(DT)
		top = maxf(top, m.speed)
	check("taxi", not m.crashed and top > 3.0 and m.speed < 0.1, "top %.1f m/s, heading %.0f deg, end speed %.3f, struts %s" % [top, rad_to_deg(atan2(-m.basis.z.x, m.basis.z.z * 1.0)), m.speed, m.strut])

func _test_cost() -> void:
	var m := jet(true)
	in_air(m, Vector3(0, 900, 4000), 200.0)
	m.aim_on = true; m.aim = Vector3(1, 0, 0)
	var t0 := Time.get_ticks_usec()
	for i in 6000: m.step(DT)
	print("cost: %.1f microseconds a step" % ((Time.get_ticks_usec() - t0) / 6000.0))

func _test_turnkeys() -> void:
	for assist: bool in [true, false]:
		for kt: float in [250.0, 400.0, 600.0]:
			for dir: float in [-1.0, 1.0]:
				for angle: float in [90.0, 180.0]:
					var m := jet(assist)
					in_air(m, Vector3(0, 1500, 0), kt / KT)
					var turned := 0.0; var t := 0.0; var low := 1e9; var high := -1e9; var steep := 0.0; var a_top := 0.0
					var v := kt / KT; var last := atan2(m.vel.x, -m.vel.z); var out := 0.0; var level := -1.0
					while t < 90.0 and out < 4.0 and not m.crashed:
						m.turn = move_toward(m.turn, dir if turned < angle else 0.0, DT * 4.0)
						m.throttle = clampf(m.throttle + (v - m.speed) * DT * 0.05, 0.0, 1.0)
						m.afterburner_on = m.throttle >= 1.0 and m.speed < v - 3.0
						m.step(DT); t += DT
						var h := atan2(m.vel.x, -m.vel.z)
						turned += rad_to_deg(wrapf(h - last, -PI, PI)) * dir; last = h
						low = minf(low, m.pos.y); high = maxf(high, m.pos.y)
						steep = maxf(steep, absf(rad_to_deg(m.bank))); a_top = maxf(a_top, m.alpha)
						if turned >= angle or out > 0.0:
							out += DT
							if absf(m.bank) < 0.06:
								if level < 0.0: level = out
							else: level = -1.0
					check("turn key %s %3.0f kt %+4.0f" % ["assist" if assist else "free  ", kt, angle * dir], not m.crashed and high - low < 60.0 and level > 0.0 and level < 2.0 and steep < 75.0 and not m.stalling,
						"%.0f s, height %.0f m, bank %.0f, level after %.1f s, ended %.0f, %.0f kt, alpha %.0f" % [t - out, high - low, steep, level, turned, m.speed * KT, rad_to_deg(a_top)])
	# Climbing during a turn, slow turn near the ground, and roll wins at once and goes all the way round
	var c := jet(); in_air(c, Vector3(0, 1500, 0), 200.0); c.throttle = 1.0; c.turn = 1.0
	for i in 480: c.stick.y = 1.0 if i > 120 else 0.0; c.step(DT)
	check("climb in a turn", c.pos.y > 1540.0 and c.gamma > 0.1, "%.0f m, climb %.0f, bank %.0f" % [c.pos.y - 1500, rad_to_deg(c.gamma), rad_to_deg(c.bank)])
	var s := jet(); in_air(s, Vector3(0, world.surface_at(0, 3000) + 70.0, 3000), 82.0); s.turn = -1.0; var least := 1e9; var wide := 0.0
	for i in 1200:
		s.throttle = clampf(s.throttle + (82.0 - s.speed) * DT * 0.2, 0.0, 1.0); s.step(DT); least = minf(least, s.agl); wide = maxf(wide, absf(s.bank))
	check("slow turn low down", not s.crashed and least > 45.0 and not s.stalling, "lowest %.0f m, bank %.0f, %.0f m/s" % [least, rad_to_deg(wide), s.speed])
	var r := jet(); in_air(r, Vector3(0, 2500, 0), 200.0); r.turn = 1.0
	for i in 240: r.step(DT)
	r.stick.x = -1.0
	var sum := 0.0; var was: float = r.bank; var time := 0.0
	while absf(sum) < TAU and time < 6.0:
		r.step(DT); time += DT; sum += wrapf(r.bank - was, -PI, PI); was = r.bank
	check("roll overrides, full circle", sum <= -TAU, "%.0f degrees in %.1f s" % [rad_to_deg(sum), time])
