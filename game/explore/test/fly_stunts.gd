extends SceneTree
## Proof that every stunt can be flown: the real flight model in the player's default (arcade) mode follows a line,
## the stunt rules watch, and a box of the jet's real size is swept through the landmarks' collision shapes.
##   tools/gd script res://explore/test/fly_stunts.gd -- --test [--only=moth]
const DT := 1.0 / 120.0
const HALF := Vector3(4.9, 1.6, 7.5)        # wings 9.6 m, nose to tail 14.9 m; the fin is a second box
var W: Node
var S: RefCounted
var J: Node3D
var got := {}

func _initialize() -> void: _go.call_deferred()

func at(x: float, z: float, h: float) -> Vector3: return Vector3(x, W.surface_at(x, z) + h, z)

## A line through an opening, from the side with the lower ground, never inside a hill. above: extra height after it.
func through(c: Vector3, d: Vector3, far := 1500.0, above := 0.0) -> Array:
	d = d.normalized()
	var best := []; var least := 1e9
	for e: Vector3 in [d, -d]:
		var out := []; var sum := 0.0
		for r in range(-int(far), 1601, 100):
			var p := c + e * r
			if absf(r) > 150:
				var top := -1e9
				for k in range(-2, 3): top = maxf(top, W.surface_at(p.x + e.x * k * 60.0, p.z + e.z * k * 60.0))
				p.y = maxf(p.y + (above if r > 150 else 0.0), top + 60.0)
				sum += maxf(p.y - c.y, 0.0) / absf(r)
			out.append(p)
		if sum < least: least = sum; best = out
	return best

func _go() -> void:
	await process_frame
	W = root.get_node("World")
	var land: Node3D = load("res://landmarks/landmarks.tscn").instantiate()
	root.add_child(land)
	root.add_child((load("res://city/city.tscn") as PackedScene).instantiate())
	for i in 4: await physics_frame
	S = load("res://explore/stunts.gd").new()
	S.setup(JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/places.json")), JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/placement.json")))
	S.done.connect(func(id: StringName, r: Dictionary): got[id] = r)
	J = load("res://challenges/test/pilot_jet.gd").new()
	root.add_child(J)
	print("gates ", S.gates.size())
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = a.trim_prefix("--only=")
	var plans := {}
	for g in S.gates:
		if not plans.has(g.id): plans[g.id] = {"path": through(g.c + (g.side * 21.0 if g.round else Vector3.ZERO), g.n, 1500.0, 170.0 if g.round else 0.0), "v": 190.0}
	plans[&"tower_note"] = {"path": [Vector3(0, 150, 4000), Vector3(0, 56, 2000), Vector3(0, 52, 1500), Vector3(0, 52, -1700), Vector3(0, 300, -3000)], "v": 290.0}
	plans[&"ceiling"] = {"path": [Vector3(0, 120, 3500), Vector3(0, 95, 1900), Vector3(0, 95, -1800)], "v": 260.0, "flip": 1500.0}
	var f := Vector3(sin(deg_to_rad(25.0)), 0, -cos(deg_to_rad(25.0)))
	var deck := Vector3(-13531, 46, -1207)
	plans[&"deck"] = {"path": [deck - f * 1500.0 + Vector3.UP * 60.0, deck - f * 300.0, deck + f * 300.0, deck + f * 1400.0 + Vector3.UP * 200.0], "v": 170.0}
	plans[&"skipping"] = {"path": [Vector3(-13800, 60, -4000), Vector3(-12900, 8, -4000), Vector3(-10400, 8, -4000), Vector3(-9300, 200, -4000)], "v": 220.0}
	plans[&"chimneys"] = {"path": [at(-3500, 5872, 130), at(-2700, 5872, 50), at(-2400, 5872, 46), at(-2128, 5872, 46), at(-1850, 5872, 46), at(-1500, 5872, 60), at(-600, 5872, 250)], "v": 200.0}
	plans[&"shaker"] = {"path": [Vector3(10640, 60, 4000), Vector3(10640, 45, 2600), Vector3(10640, 45, -2700), Vector3(10640, 300, -4500)], "v": 430.0, "from": 280.0, "burn": 2300.0}
	var ring := []
	for i in 26: ring.append(Vector3(9911, 150, 1630) + Vector3(cos(i * TAU / 16.0 + PI), 0, sin(i * TAU / 16.0 + PI)) * 200.0)
	plans[&"moth"] = {"path": [Vector3(9711, 170, 3200)] + ring, "v": 130.0}
	plans[&"knife"] = {"path": [Vector3(-14003 + 62, 95, 4600), Vector3(-14003 + 62, 88, 3300), Vector3(-14003 + 62, 88, 2700), Vector3(-14003 + 62, 200, 1600)], "v": 190.0, "bank": 3101.0}
	var m := Vector3(-1806.5, 0, -7922.0); var al := Vector3(-209.0, 0, -55.5).normalized(); var ac := al.cross(Vector3.UP)
	if W.water_level_at((m + ac * 150).x, (m + ac * 150).z) < 380.0: ac = -ac
	plans[&"overflow"] = {"path": [m + ac * 1300.0 + Vector3.UP * 520, m + ac * 300.0 + Vector3.UP * 452, m + Vector3.UP * 450, m - ac * 330.0 + Vector3.UP * 385, m - ac * 700.0 + Vector3.UP * 370, m - ac * 1800.0 + Vector3.UP * 600], "v": 170.0}
	var va := Vector3(968.6, 1149, -9009); var vb := Vector3(1254.4, 1149, -9174); var vd := (vb - va).normalized()
	var vn := vd.cross(Vector3.UP); var line := []
	for q: Array in [[1300, 200, 230], [800, 130, 110], [550, 85, 45], [440, 68, 44], [345, 24, 36], [250, 4, 26], [60, 0, 16], [10, 14, 30], [-60, 50, 48], [-150, 90, 60], [-500, 160, 60], [-1300, 200, 200]]:
		line.append(va + vd * q[0] + vn * q[1] + Vector3.UP * (q[2] - 16))
	plans[&"express"] = {"path": line, "v": 130.0}
	plans[&"drain"] = {"path": _canyon(), "v": 150.0}
	plans[&"gate_house"] = {"path": [Vector3(-4684, 60, 15000), Vector3(-4684, 40, 14500), Vector3(-4684, 42, 13320), Vector3(-4684, 48, 12600), Vector3(-4684, 90, 11600)], "v": 195.0}
	plans[&"promise"] = {"path": [Vector3(-5790, 68, 15300), Vector3(-5790, 68, 14080), Vector3(-5790, 80, 13700), Vector3(-5900, 200, 13000)], "v": 150.0}
	plans[&"ash_strait"] = {"path": [Vector3(-6200, 40, 13300), Vector3(-6200, 25, 12500), Vector3(-6200, 25, 11000), Vector3(-6200, 120, 10000)], "v": 200.0}
	plans[&"toll"] = {"path": [Vector3(-3190, 60, 14900), Vector3(-3190, 24, 14100), Vector3(-3190, 22, 13000), Vector3(-3190, 120, 12600)], "v": 190.0}
	var way := [Vector3(-5600, 200, 11800), Vector3(-5290, 110, 12310), Vector3(-5148, 62, 12560), Vector3(-4900, 66, 12998), Vector3(-4916, 90, 13120), Vector3(-4916, 150, 13500), Vector3(-4916, 260, 14100)]
	plans[&"signal"] = {"path": way, "v": 170.0}; plans[&"lantern"] = {"path": way, "v": 170.0}
	plans[&"stadium"] = {"path": [Vector3(-2200, 160, 12460), Vector3(-2200, 78, 11860), Vector3(-2200, 56, 11690), Vector3(-2200, 40, 11560), Vector3(-2200, 60, 11430), Vector3(-2200, 100, 11260), Vector3(-2200, 200, 10560)], "v": 140.0}
	var bad := 0
	for id: StringName in plans:
		if only != "" and only != String(id): continue
		if not fly(id, plans[id]): bad += 1
	print("STUNTS ", "ALL FLOWN" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

func _hit(o: Vector3, d: Vector3) -> bool:
	return not root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o - d * 60.0, o + d * 60.0)).is_empty()

## The canyon's river, 60 m over the highest ground just ahead.
func _canyon() -> Array:
	var out := []
	var l: PackedVector2Array = S.river
	var p := l[0]; var i := 0
	while i < l.size() - 1:
		var step_ := minf(120.0, p.distance_to(l[i + 1]))
		p = p.move_toward(l[i + 1], 120.0)
		if p.distance_to(l[i + 1]) < 1.0: i += 1
		if p.x < 6000.0 or p.y < 5500.0 or step_ < 20.0: continue
		var top := 0.0
		for k in 8: top = maxf(top, W.surface_at(p.x + cos(k * 0.785) * 45.0, p.y + sin(k * 0.785) * 45.0))
		out.append(Vector3(p.x, top + 38.0, p.y))
	return out

func fly(id: StringName, plan: Dictionary) -> bool:
	var path: Array = plan.path
	got.clear(); S.reset()
	var m: RefCounted = J.model
	m.assist = true; m.arcade = true
	var dir: Vector3 = (path[1] - path[0]).normalized()
	J.reset(Transform3D(Basis.looking_at(dir), path[0]), plan.get("from", plan.v))
	m.gear_down = false; m.gear = 0.0
	var last: Vector3 = J.state.position
	var i := 0; var t := 0.0; var touched := ""; var low := 1e9; var closest := 1e9
	var box := BoxShape3D.new(); box.size = HALF * 2.0
	var fin := BoxShape3D.new(); fin.size = Vector3(0.6, 3.2, 4.0)
	var space := root.world_3d.direct_space_state
	while t < 110.0:
		t += DT
		while i < path.size() - 2 and (path[i + 1] - m.pos).dot(path[i + 1] - path[i]) < 0.0: i += 1
		if i == path.size() - 2 and (path[-1] - m.pos).dot(path[-1] - path[-2]) < 0.0: break
		var a: Vector3 = path[i]; var b: Vector3 = path[i + 1]
		var l: float = (b - a).length(); var s: float = clampf((m.pos - a).dot((b - a) / l), 0.0, l) + m.speed * 0.8
		var k := i
		while s > l and k < path.size() - 2: s -= l; k += 1; a = path[k]; b = path[k + 1]; l = (b - a).length()
		var aim: Vector3 = a + (b - a) / l * s
		m.stick = Vector2.ZERO; m.aim_on = true; m.aim = (aim - m.pos).normalized()
		var v: float = plan.v
		if plan.has("burn") and m.pos.z > plan.burn: v = 290.0
		m.throttle = clampf((v - 85.0) / 210.0 if v < 190.0 else 0.5 + (v - 190.0) / 220.0, 0.0, 1.0); m.afterburner_on = v > 300.0
		if m.afterburner_on: m.throttle = 1.0
		# By hand: roll over and hold, as a player does with the stick
		if plan.has("flip") and m.pos.z < plan.flip and m.pos.z > -900.0:
			m.aim_on = false
			var over := wrapf(PI - m.bank, -PI, PI)
			m.stick.x = clampf(over * 1.2, -1.0, 1.0) if absf(over) > 0.05 else 0.06
			m.stick.y = clampf((m.pos.y - 100.0) * 0.004 + m.vel.y * 0.006, -0.3, 0.3)
		if plan.has("bank") and absf(m.pos.z - plan.bank) < 110.0:
			m.aim_on = false
			m.stick.x = clampf((PI * 0.5 - absf(m.bank)) * 2.0, -1.0, 1.0)
			if absf(m.stick.x) < 0.06: m.stick.x = 0.06
		J.step(DT)
		S.step(J.state, last, DT)
		last = J.state.position
		low = minf(low, J.state.agl)
		if plan.has("trace") and int(t / DT) % 120 == 0: print("   t %.0f pos %s bank %.2f up %.2f run %s below %s" % [t, m.pos.round(), m.bank, m.basis.y.y, S._run, S._below_rim(m.pos)])
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = box; q.transform = Transform3D(m.basis, m.pos + m.basis * Vector3(0, 0, -1))
		var f := PhysicsShapeQueryParameters3D.new(); f.shape = fin; f.transform = Transform3D(m.basis, m.pos + m.basis * Vector3(0, 2.6, 3.8))
		for e in space.intersect_shape(q, 1) + space.intersect_shape(f, 1): touched = "HITS %s at %s" % [e.collider.get_parent().name, m.pos.round()]
		if m.crashed: touched = "CRASH %s at %s" % [m.crash_reason, m.pos.round()]
		if touched != "": break
	if not got.has(id): print("   turned %.2f  runs %s  best %s  end %s" % [S._turn, S._run, S._best, m.pos.round()])
	var ok: bool = got.has(id) and touched == ""
	print("%-11s %s  %5.1f s  lowest %5.1f m  %s %s" % [id, "ok  " if ok else "FAIL", t, low, "" if not got.has(id) else "%d points, %s %s" % [got[id].points, S.TIERS[got[id].tier], got[id].note], touched])
	return ok
