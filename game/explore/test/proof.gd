extends Node3D
## Proof that every secret can be found, and only under its own conditions, and that every event can be completed.
##   tools/gd run res://explore/test/proof.tscn -- --shot=x --wait=100000 --quit=110
## The jet here is a point that flies 200 m/s and turns at most 0.45 rad/s: half of what the real one can do.
const Catalog := preload("res://explore/catalog.gd")
const Save := preload("res://explore/save.gd")
const DT := 1.0 / 60.0
var ex: Node
var sec: Node
var bad := 0
var got: Array[StringName] = []

func check(what: String, ok: bool) -> void:
	print("CHECK ", "ok   " if ok else "FAIL ", what)
	if not ok: bad += 1

func _ready() -> void:
	Save.use("user://test_explore.cfg")
	ex = load("res://explore/explore.tscn").instantiate()
	add_child(ex); ex.set_process(false); ex.set_physics_process(false)
	sec = ex.secrets
	for c in sec.found.get_connections(): sec.found.disconnect(c.callable)
	sec.found.connect(func(id: StringName): got.append(id))
	await get_tree().process_frame
	_secrets()
	_events()
	_cost()
	print("PROOF ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()

func _state(p: Vector3, dir: Vector3, inverted := false) -> JetState:
	var s := JetState.new()
	s.position = p; s.basis = Basis.looking_at(dir) * Basis(Vector3.BACK, PI if inverted else 0.0)
	s.velocity = dir * 200.0; s.airspeed = 200.0; s.on_ground = false; s.agl = p.y - World.surface_at(p.x, p.z)
	return s

## Flies straight through `mid`, 3 km each way. True when the secret was found.
func _pass(id: StringName, mid: Vector3, dir: Vector3, inverted := false) -> bool:
	sec.reset(); got.clear()
	var last := mid - dir * 1500.0
	for i in int(3000.0 / (200.0 * DT)):
		var p := last + dir * 200.0 * DT
		sec._t += DT
		sec.check(_state(p, dir, inverted), last, DT)
		last = p
	return id in got

func _good(s: Dictionary) -> void:
	sec.dark = s.get("night", false); sec.storm = s.get("storm", false)
	sec.hour = (s.hours[0] + s.hours[1]) * 0.5 if s.has("hours") else 12.0

func _free(mid: Vector3, dir: Vector3) -> float:
	var low := 1e9
	for i in range(-15, 16):
		var q := mid + dir * i * 100.0
		low = minf(low, q.y - World.surface_at(q.x, q.z))
	return low

func _secrets() -> void:
	for s in Catalog.SECRETS:
		if s.r <= 0.0: continue
		Save.use("user://test_explore.cfg")
		if s.get("last", false):
			for i in 12: Save.set_found(Catalog.SECRETS[i].id)
		_good(s)
		var o: Vector3 = sec.places[s.id].pos
		# The best straight way over it: the direction with most free air, as high as the rule allows
		var top := float(s.up) - 30.0; var best := -1e9; var way := Vector3.FORWARD
		for k in 24:
			var d := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24.0)
			var f := _free(o + Vector3.UP * top, d)
			if f > best: best = f; way = d
		var mid := o + Vector3.UP * top; var inv: bool = s.get("inverted", false)
		check("%s found at %d m over it, %d m of free air on the way" % [s.name, top, best], _pass(s.id, mid, way, inv) and best > 40.0)
		var wrong := []
		if _pass(s.id, mid + way.cross(Vector3.UP) * (s.r + 60.0), way, inv): wrong.append("too far aside")
		if _pass(s.id, mid + Vector3.UP * 90.0, way, inv): wrong.append("too high")
		if inv and _pass(s.id, mid, way, false): wrong.append("right way up")
		if s.get("night", false): sec.dark = false; if _pass(s.id, mid, way, inv): wrong.append("by day")
		_good(s)
		if s.get("storm", false): sec.storm = false; if _pass(s.id, mid, way): wrong.append("in fine weather")
		if s.has("hours"): sec.hour = 12.0; if _pass(s.id, mid, way): wrong.append("at noon")
		_good(s)
		if s.has("above") and _pass(s.id, o + Vector3.UP * (float(s.above) - 60.0), way): wrong.append("too low")
		if s.get("last", false): Save.use("user://test_explore.cfg"); if _pass(s.id, mid, way): wrong.append("without letters")
		check("   and not otherwise %s" % [wrong], wrong.is_empty())
	# The organ: along the row of pipes, 45 m out over the edge and 25 m up
	Save.use("user://test_explore.cfg"); sec.dark = false; sec.storm = false
	var a: Vector3 = sec.organ[0]; var b: Vector3 = sec.organ[-1]; var along := (b - a).normalized()
	for off in [45.0, -45.0]:
		var side: Vector3 = along.cross(Vector3.UP) * off + Vector3.UP * 25.0
		check("The Rim Organ, %d m beside the pipes" % off, _pass(&"organ", (a + b) * 0.5 + side, along))
	check("   and not across it", not _pass(&"organ", (a + b) * 0.5 + Vector3.UP * 25.0, along.cross(Vector3.UP)))
	sec.animate(DT, sec.places[&"smoke_rings"].pos)
	var tried := 0; var hit := 0
	for r in sec.rings:
		if r.t < 4.0 or r.t > sec.RING_LIFE * 0.8: continue
		tried += 1
		var d: Vector3 = r.up.y; d.y = 0.0; d = d.normalized(); var g: Vector3 = r.up.y
		# Off centre too: the jet is 10 m wide, so 10 m inside the edge must count
		var mid := _pass(&"smoke_rings", r.pos, d); r.gone = false
		var edge := _pass(&"smoke_rings", r.pos + d.cross(Vector3.UP) * (r.r - 10.0), d); r.gone = false
		if mid and edge: hit += 1
		print("      ring %d m wide, %d m over the crater rim height" % [r.r * 2.0, r.pos.y - 1250.0])
	check("The Old Smoker: level flight through %d of %d rings" % [hit, tried], tried > 0 and hit == tried)
	check("   and not beside one", not _pass(&"smoke_rings", sec.rings[1].pos + Vector3.DOWN * (sec.rings[1].r + 25.0), Vector3(sec.rings[1].up.y.x, 0, sec.rings[1].up.y.z).normalized()))

func _events() -> void:
	var ev: Node = ex.events
	for c in ev.done.get_connections(): ev.done.disconnect(c.callable)
	var res := []
	ev.done.connect(func(id: StringName, r: Dictionary): res.append([id, r]))
	for e in Catalog.EVENTS:
		for start: Vector3 in [Vector3(0, 900, 3000), Vector3(3000, 700, 7000), Vector3(-2500, 1500, -3500)]:
			res.clear()
			var st := _state(start, Vector3.FORWARD)
			ev.reset(); ev.begin(e.id, st)
			var t := 0.0; var v := Vector3.FORWARD; var least := 1e9
			while res.is_empty() and t < 330.0 and ev.id != &"":
				var goal: Vector3 = ev.target(); var speed := 200.0
				if e.id == &"liner":
					var side: Vector3 = Vector3(ev._d.v.x, 0, ev._d.v.z).normalized().cross(Vector3.UP) * 90.0
					goal = ev._d.p + side + ev._d.v * 4.0
					speed = clampf(150.0 + ((ev._d.p + side - st.position).dot(v)) * 0.15, 120.0, 260.0)
				elif e.id == &"geese": speed = 130.0
				if goal != Vector3.INF:
					var want := (goal - st.position).normalized()
					var an := v.angle_to(want)
					if an > 0.001: v = v.slerp(want, minf(1.0, 0.45 * DT / an)).normalized()
				var p := st.position + v * speed * DT
				p.y = maxf(p.y, World.surface_at(p.x, p.z) + 60.0)
				st = _state(p, v); st.velocity = v * speed; st.airspeed = speed
				ev.tick(DT, st, false, 0, 9.0)
				least = minf(least, st.agl); t += DT
			var ok: bool = not res.is_empty() and res[0][1].good
			check("%s from %s: %s" % [e.name, start, ("done after %d s" % t) if ok else "not completed %s" % [res]], ok)
			var seen: Vector3 = ev._n.get_child(0).global_position if ev._n else Vector3.ZERO
			for i in 60: ev.tick(DT, st, false, 0, 9.0)
			if ev._n: check("   and it still moves afterwards", ev._n.get_child(0).global_position.distance_to(seen) > 0.5)
			for i in 1600: ev.tick(DT, st, false, 0, 9.0)
			check("   then it is gone, and it paid once", ev._n == null and res.size() == 1)

## Script time per frame, in milliseconds.
func _cost() -> void:
	sec.dark = true; sec.storm = true
	var top := 0.0; var at: StringName
	for s in Catalog.SECRETS:
		var o: Vector3 = sec.places[s.id].pos
		var t0 := Time.get_ticks_usec()
		for i in 200: sec.animate(DT, o)
		var ms := (Time.get_ticks_usec() - t0) / 200000.0
		if ms > top: top = ms; at = s.id
	var st := _state(Vector3(0, 900, 3000), Vector3.FORWARD)
	var t1 := Time.get_ticks_usec()
	for i in 500: ex.stunts.step(st, st.position - Vector3(0, 0, -1.7), 1.0 / 120.0); sec.check(st, st.position, 1.0 / 120.0)
	var phys := (Time.get_ticks_usec() - t1) / 500000.0
	print("COST places %.3f ms at the dearest (%s), stunts and finding %.3f ms per physics step" % [top, at, phys])
	for e in Catalog.EVENTS:
		ex.events.reset(); ex.events.begin(e.id, st)
		var t2 := Time.get_ticks_usec()
		for i in 200: ex.events.tick(DT, st, false, 0, 9.0)
		print("COST event %s %.3f ms" % [e.id, (Time.get_ticks_usec() - t2) / 200000.0])
	ex.events.reset()
