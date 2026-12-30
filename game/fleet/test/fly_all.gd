extends SceneTree
## Flies every aircraft headless with simple and realistic steering: tools/gd script res://fleet/test/fly_all.gd [-- --plane=marmalade]
## Take-off, top speed, turn, hands off, and landings like playtest/land/land.gd: too fast, too steep, off the middle, no gear, no flare.
const DT := 1.0 / 120.0
var world: Node
var Model: GDScript
var F: GDScript
var bad := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, text: String) -> void:
	if not ok: bad += 1
	print(("   ok    " if ok else "   FAIL  ") + text)

func make(k: RefCounted, arcade: bool) -> RefCounted:
	var m: RefCounted = Model.new()
	m.set_plane(k); m.assist = true; m.arcade = arcade
	return m

func _run() -> void:
	await process_frame
	world = root.get_node("World"); Model = load("res://flight/flight_model.gd"); F = load("res://fleet/fleet.gd")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plane="): only = a.trim_prefix("--plane=")
	for id: StringName in F.IDS:
		if only != "" and only != String(id): continue
		var k: RefCounted = F.get_plane(id)
		print("%s, %s" % [k.name, k.kind])
		for arcade: bool in [true, false]:
			print("  " + ("simple steering" if arcade else "realistic steering, with help"))
			takeoff(k, arcade); fast(k, arcade); turn(k, arcade); hands_off(k, arcade); climb(k, arcade)
			landings(k, arcade)
	print("FLEET failed=%d" % bad)
	quit(1 if bad else 0)

## Full power from the start point; the nose lifts as pilot.gd does it.
func takeoff(k: RefCounted, arcade: bool) -> void:
	var m := make(k, arcade)
	m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 0, 1350)), 0.0)
	var t := 0.0; var off := -1.0; var run := 0.0; var pitch := 0.0
	while t < 60.0 and not m.crashed:
		t += DT
		m.throttle = 1.0; m.afterburner_on = arcade
		m.stick.y = 0.6 if m.on_ground and m.speed > k.v_rotate else 0.0
		m.step(DT)
		pitch = maxf(pitch, asin(-m.basis.z.y))
		if off < 0.0 and m._air_time > 1.0 and not m.on_ground: off = t; run = 1350 - m.pos.z
		if off > 0.0 and t > off + 14.0: break
	check(off > 0.0 and not m.crashed and run < 1900.0 and m.agl > 60.0 and m.gear < 0.5, "take-off after %.0f m in %.0f s, then %.0f m high at %.0f m/s, gear %.0f %s" % [run, off, m.agl, m.speed, m.gear, m.crash_reason])

func fast(k: RefCounted, arcade: bool) -> void:
	var m := make(k, arcade)
	m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 1500, 9000)), k.v_cruise)
	var t := 0.0; var first := 0.0
	while t < 40.0 and not m.crashed:
		t += DT; m.throttle = 1.0; m.afterburner_on = true; m.step(DT)
		if t < 4.0: first = m.speed
	check(not m.crashed and (absf(m.speed - k.v_ab) < maxf(8.0, k.v_ab * 0.05) if arcade else m.speed > k.v_cruise * 0.95), "top speed %.0f m/s, %.0f km/h (after 4 s %.0f)" % [m.speed, m.speed * 3.6, first])

func turn(k: RefCounted, arcade: bool) -> void:
	for v: float in [k.v_idle * 1.12, k.v_cruise]:
		var m := make(k, arcade)
		m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 1500, 3000)), v)
		var t := 0.0; var from: Vector3 = m.pos; var wide := 0.0; var low := 0.0; var bank := 0.0
		var th: float = clampf((v - k.v_idle) / (k.v_cruise - k.v_idle) * 0.5, 0.0, 0.5)
		while t < 90.0 and not m.crashed and m.vel.normalized().z < 0.99:
			t += DT; m.turn = minf(t * 4.0, 1.0); m.throttle = th if arcade else 1.0; m.step(DT)
			wide = maxf(wide, m.pos.x - from.x); low = minf(low, m.pos.y - from.y); bank = maxf(bank, absf(m.bank))
		check(not m.crashed and t < 89.0 and low > -90.0, "half turn at %.0f m/s: %.0f s, %.0f m wide, bank %.0f, lost %.0f m" % [v, t, wide, rad_to_deg(bank), -low])

func hands_off(k: RefCounted, arcade: bool) -> void:
	var m := make(k, arcade)
	m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 1500, 6000)), k.v_cruise)
	var th: float = m.throttle
	var t := 0.0; var level := -1.0; var path := 0.0; var most := 0.0
	while t < 25.0 and not m.crashed:
		t += DT; m.throttle = 0.5 if arcade else maxf(th, 0.75); m.step(DT)
		if t < 5.0: path = m.gamma
		else: most = maxf(most, absf(m.gamma - path))
	check(not m.crashed and most < 0.02 and m.speed > k.v_idle * 0.9, "hands off for 25 s: the path bends by %.1f degrees, speed %.0f m/s" % [rad_to_deg(most), m.speed])
	if not arcade: return
	for i in 60: m.stick.x = 1.0; m.step(DT)
	m.stick.x = 0.0; t = 0.0
	while t < 12.0 and level < 0.0 and not m.crashed:
		t += DT; m.step(DT)
		if absf(m.bank) < 0.05: level = t
	check(level > 0.0, "let go in a roll: wings level after %.1f s" % level)

func climb(k: RefCounted, arcade: bool) -> void:
	var m := make(k, arcade)
	m.reset(Transform3D(Basis.IDENTITY, Vector3(0, 800, 6000)), k.v_cruise)
	var t := 0.0; var best := 0.0
	while t < 20.0 and not m.crashed:
		t += DT; m.throttle = 1.0; m.afterburner_on = true; m.aim_on = true; m.aim = Vector3(0, 0.45, -0.89).normalized(); m.step(DT)
	var h: float = m.pos.y - world.height_at(0, 6000) - 800.0
	check(not m.crashed and h > 80.0, "climbs %.0f m in 20 s, then %.0f m/s" % [m.pos.y - 800.0, m.speed])

func landings(k: RefCounted, arcade: bool) -> void:
	var s: float = k.v_idle / 85.0
	var why := {}; var good := 0; var all := 0; var long := 0.0; var hard := 0.0
	for speed: float in ([75.0, 95.0, 120.0, 150.0, 190.0] if arcade else [80.0, 90.0]):
		for glide: float in ([3.0, 6.0, 12.0] if arcade else [3.0]):
			for level: float in ([0.0, 6.0, 25.0] if arcade else [0.0, 6.0]):
				for off: float in [0.0, 12.0]:
					for gear: bool in ([true, false] if arcade else [true]):
						for keys: bool in ([false, true] if arcade else [false]):
							var m := make(k, arcade)
							var slope := -deg_to_rad(glide)
							var spot := Vector3(0, world.height_at(0, 900), 900)
							m.reset(Transform3D(Basis(Vector3.RIGHT, slope), Vector3(off, spot.y + 160.0, 900.0 + 160.0 / tan(-slope))), speed * s)
							m._auto_gear_done = true; m.gear_down = gear; m.gear = 1.0 if gear else 0.0
							m.throttle = clampf((speed - 85.0) / 210.0, 0.0, 0.5)
							var t := 0.0; var touched := -1.0; var sink := [0.0]
							m.touchdown.connect(func(v, _q): sink[0] = maxf(sink[0], v))
							while t < 90.0 and not m.crashed:
								t += DT
								var agl: float = m.agl + k.wheels[1].y + 1.95
								var to: Vector3 = (spot - m.pos).normalized()
								var flat := level > 0.0 and agl < level + 2.0
								if keys:
									m.aim_on = false
									m.stick.y = clampf(((0.02 if flat else slope) - asin(-m.basis.z.y)) * 6.0, -1.0, 1.0) if not m.on_ground else 0.0
								else:
									m.aim_on = true
									m.aim = Vector3(to.x, 0.0 if arcade else -0.02, -1.0).normalized() if flat or m.on_ground or m.pos.z < 950.0 else to
								if m.on_ground:
									touched = 1.0
									m.throttle = 0.0; m.brake = 1.0
									if m.speed < 8.0: break
								elif flat or (not arcade and m.pos.z < 950.0): m.throttle = 0.0
								elif not arcade: m.throttle = clampf(0.35 + (speed * s - m.speed) * 0.08, 0.05, 1.0)
								m.step(DT)
							all += 1
							if touched > 0.0 and not m.crashed and m.pos.z > -1500.0:
								good += 1; long = maxf(long, 900.0 - m.pos.z); hard = maxf(hard, sink[0])
							else:
								var w := "%s, %s" % [m.crash_reason if m.crashed else "never down" if touched < 0.0 else "ran off the end", "gear" if gear else "no gear"]
								why[w] = why.get(w, []) + ["%d/%d/%d/%d%s@%d,%d,%d" % [speed, glide, level, off, "k" if keys else "m", m.pos.z, m.agl, m.speed]]
	check(good == all, "landings %d of %d, stopped at most %.0f m after the aiming point, hardest %.1f m/s" % [good, all, long, hard])
	for w: String in why: print("         %3d %s  %s" % [why[w].size(), w, " ".join(why[w].slice(0, 7))])
