extends RefCounted
## Sees stunts in the jet's state. No nodes, so the tests can step it. Call step() every physics step in free roam.
## Gates: the jet's path crosses a plane inside an opening. Passes: a distance flown inside rules.
signal done(id: StringName, result: Dictionary)      # points, tier 0..2, note, chain, total
signal chain_over(total: int, count: int)

const Catalog := preload("res://explore/catalog.gd")
const TIERS := ["CLEAN", "DARING", "ABSURD"]
const WINDOW := 15.0            # seconds to the next stunt
const MOST := 8
const LOW := 40.0               # the chain clock stands still below this

var gates: Array[Dictionary] = []      # id, c, n (through), side, half (Vector2), round
var river := PackedVector2Array()      # the canyon's floor
var chain := 0
var chain_total := 0
var chain_left := 0.0
var _seen := {}                 # stunts in this chain: repeats give less
var _rest := {}                 # id -> seconds before it can count again
var _run := {}                  # id -> metres flown inside the rules
var _best := {}                 # id -> closest / lowest while running
var _mach := 0.0
var _turn := 0.0
var _angle := INF
var _knife := INF
var _dam := {"t": 99.0, "agl": 0.0}
var _canyon_out := 0.0

func setup(places: Dictionary, placement: Dictionary) -> void:
	var name_of := {"fjord_bridge": &"long_span", "canyon_bridge": &"red_span", "arch_river": &"gate_river", "arch_gorge": &"gate_gorge", "arch_mesa": &"gate_mesa"}
	for p: Dictionary in places.places:
		if p.has("gap") and name_of.has(p.id):
			var g: Dictionary = p.gap
			_gate(name_of[p.id], Vector3(g.center[0], g.center[1], g.center[2]), Vector3(g.dir[0], 0, g.dir[2]), Vector2(g.width, g.height) * 0.5)
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/routes.json")).get("canyon", {})
	for q: Array in route.get("points", []): river.append(Vector2(q[0], q[-1]))
	for i in 12:
		var q: Variant = placement.get("turbine_%d" % i, placement.get("sites", {}).get("turbine_%d" % i))
		if q == null: continue
		var pos := vec(q)
		_gate(&"mixer", pos + Vector3(0, 93.5, -7.2), Vector3(0, 0, 1), Vector2(46.0, 46.0), true)

	# Brasswick: a tower with a passage, the ring in the harbour, two bridges
	_gate(&"gate_house", Vector3(-4684, 56, 13340), Vector3(0, 0, 1), Vector2(21, 50))
	_gate(&"promise", Vector3(-5790, 68, 14080), Vector3(0, 0, 1), Vector2(37, 37), true)
	_gate(&"ash_strait", Vector3(-6200, 25, 11520), Vector3(0, 0, 1), Vector2(390, 19))
	_gate(&"toll", Vector3(-3305, 22, 13520), Vector3(0, 0, 1), Vector2(215, 16))

static func vec(q: Variant) -> Vector3:
	if q is Dictionary: q = q.get("pos", q.get("position"))
	return Vector3(q[0], q[1], q[2]) if q.size() > 2 else Vector3(q[0], World.height_at(q[0], q[1]), q[1])

func _gate(id: StringName, c: Vector3, n: Vector3, half: Vector2, round_ := false) -> void:
	n = n.normalized()
	gates.append({"id": id, "c": c, "n": n, "side": n.cross(Vector3.UP), "half": half, "round": round_})

func reset() -> void:
	chain = 0; chain_total = 0; chain_left = 0.0
	_seen.clear(); _rest.clear(); _run.clear(); _best.clear()
	_turn = 0.0; _angle = INF; _knife = INF; _mach = 0.0; _canyon_out = 0.0; _dam = {"t": 99.0, "agl": 0.0}

func step(st: JetState, last: Vector3, dt: float) -> void:
	if st.crashed:
		if chain > 0: _end()
		reset()
		return
	if chain > 0:
		if st.agl > LOW: chain_left -= dt
		if chain_left <= 0.0 or st.on_ground: _end()
	for k in _rest.keys():
		_rest[k] -= dt
		if _rest[k] <= 0.0: _rest.erase(k)
	var p := st.position
	var moved := p.distance_to(last)
	if moved > 60.0 or st.on_ground:       # a new start, not a flight
		_run.clear(); _turn = 0.0; _angle = INF; _knife = INF; _mach = st.mach
		return
	var up := st.basis.y.y
	for g in gates:
		if absf(p.x - g.c.x) > 800.0 or absf(p.z - g.c.z) > 800.0: continue
		var a: float = (last - g.c).dot(g.n); var b: float = (p - g.c).dot(g.n)
		if a * b > 0.0 or is_equal_approx(a, b): continue
		var o: Vector3 = last.lerp(p, a / (a - b)) - g.c
		var q := Vector2(o.dot(g.side), o.y)
		if g.round:
			if q.length() > g.half.x: continue
		elif absf(q.x) > g.half.x or absf(q.y) > g.half.y: continue
		var close := 0.0
		if g.round: close = 1.0 - q.length() / g.half.x
		else: close = maxf(absf(q.x) / g.half.x, absf(q.y) / g.half.y)
		_finish(g.id, st, close, "UPSIDE DOWN" if up < -0.5 else "ON ONE WING" if absf(up) < 0.35 else "")
	_passes(st, p, last, moved, up)
	_mach = st.mach

## Adds up a pass. Leaving the rules starts it again.
func _pass(id: StringName, ok: bool, moved: float, need: float, value: float, st: JetState, scale: float) -> void:
	if not ok:
		_run.erase(id); _best.erase(id)
		return
	_run[id] = float(_run.get(id, 0.0)) + moved
	_best[id] = float(_best.get(id, 0.0)) + value * moved      # mean value along the way
	if _run[id] >= need:
		_finish(id, st, clampf(1.0 - _best[id] / _run[id] / scale, 0.0, 1.0), "%d M AVERAGE" % roundi(_best[id] / _run[id]))
		_run.erase(id); _best.erase(id)

func _passes(st: JetState, p: Vector3, last: Vector3, moved: float, up: float) -> void:
	var runway := absf(p.x) < 60.0 and absf(p.z) < 1560.0
	var beside := absf(p.x) < 170.0 and absf(p.z) < 1700.0
	var over := p.y - 40.0
	_pass(&"tower_note", runway and over < 20.0 and st.airspeed > 236.0, moved, 2300.0, over, st, 20.0)
	_pass(&"ceiling", beside and over < 80.0 and up < -0.5, moved, 600.0, over, st, 80.0)
	var lagoon := p.x < -5200.0 and absf(p.z) < 6500.0 and World.water_level_at(p.x, p.z) > -900.0
	_pass(&"skipping", lagoon and st.agl < 12.0, moved, 1500.0, st.agl, st, 12.0)
	var town := Vector2(p.x + 2128.0, p.z - 5872.0).length() < 480.0
	_pass(&"chimneys", town and st.agl < 60.0, moved, 480.0, st.agl, st, 60.0)
	if p.x > -5400.0 and p.x < -2000.0 and p.z > 11300.0 and p.z < 13300.0:
		var here := Vector2(p.x, p.z); var street := p.y - 6.0
		_pass(&"signal", here.distance_to(Vector2(-4900, 12970)) < 95.0 and street < 90.0, moved, 90.0, street, st, 90.0)
		var way := Geometry2D.get_closest_point_to_segment(here, Vector2(-4880, 13034), Vector2(-5148, 12560))
		_pass(&"lantern", here.distance_to(way) < 32.0 and street < 90.0, moved, 400.0, street, st, 90.0)
		var bowl := (here - Vector2(-2200, 11560)) / Vector2(94, 73)
		_pass(&"stadium", bowl.length() < 1.0 and p.y < 54.0, moved, 90.0, street, st, 48.0)
	# The carrier's deck: 20 m over the water, bow at 25 degrees
	var d := p - Vector3(-13531.0, 0.0, -1207.0)
	var fwd := Vector3(sin(deg_to_rad(25.0)), 0, -cos(deg_to_rad(25.0)))
	var on_deck := absf(d.dot(fwd)) < 150.0 and absf(d.dot(fwd.cross(Vector3.UP))) < 45.0
	_pass(&"deck", on_deck and p.y < 62.0, moved, 170.0, p.y - 20.0, st, 42.0)
	# Sound barrier, low over the salt
	if st.mach >= 1.0 and _mach < 1.0 and st.agl < 60.0 and absf(p.x - 10640.0) < 1500.0 and absf(p.z) < 2700.0:
		_finish(&"shaker", st, 1.0 - st.agl / 60.0, "%d M HIGH" % roundi(st.agl))
	# Round the solar tower
	var t := Vector2(p.x - 9911.0, p.z - 1630.0)
	if t.length() < 300.0 and p.y > 40.0 and p.y < 330.0:
		var a := t.angle()
		if _angle != INF: _turn += wrapf(a - _angle, -PI, PI)
		_angle = a
		_best[&"moth"] = maxf(float(_best.get(&"moth", 0.0)), t.length())
		if absf(_turn) >= TAU:
			_finish(&"moth", st, clampf(1.6 - _best[&"moth"] / 260.0, 0.0, 1.0), "WITHIN %d M" % roundi(_best[&"moth"]))
			_turn = 0.0; _best.erase(&"moth")
	else:
		_turn = 0.0; _angle = INF; _best.erase(&"moth")
	# Low along the canyon's river. A short hop over a rock is forgiven.
	if p.x > 6000.0 and p.z > 5500.0:
		var ok := st.agl < 90.0 and _river_distance(Vector2(p.x, p.z)) < 260.0
		_canyon_out = 0.0 if ok else _canyon_out + moved
		_pass(&"drain", _canyon_out < 200.0, moved, 4000.0, st.agl, st, 90.0)
	else: _run.erase(&"drain"); _best.erase(&"drain")
	# Along the top of the viaduct, deck at 1133 m
	var va := Vector2(968.6, -9009.0); var vd := (Vector2(1254.4, -9174.0) - va)
	var vq := Vector2(p.x, p.z) - va; var vs := vq.dot(vd.normalized())
	_pass(&"express", vs > -10.0 and vs < vd.length() + 10.0 and absf(vq.dot(vd.normalized().orthogonal())) < 32.0 and p.y > 1133.0 and p.y < 1175.0, moved, 230.0, p.y - 1133.0, st, 42.0)
	# Past the lighthouse on one wing. Counts when the distance starts to grow.
	var l := Vector2(p.x + 14003.0, p.z - 3101.0).length()
	if l < 90.0 and p.y < 125.0 and absf(up) < 0.42:
		_knife = minf(_knife, l)
	if _knife < INF and l > _knife + 3.0:
		_finish(&"knife", st, 1.0 - _knife / 90.0, "%d M FROM THE LAMP" % roundi(_knife))
		_knife = INF
	# Over the dam from the lake, then down
	_dam.t += moved / maxf(st.airspeed, 1.0)
	var m := Vector2(-1806.5, -7922.0); var along := Vector2(-209.0, -55.5).normalized(); var across := along.orthogonal()
	var a0 := (Vector2(last.x, last.z) - m).dot(across); var a1 := (Vector2(p.x, p.z) - m).dot(across)
	if a0 * a1 <= 0.0 and a0 != a1 and absf((Vector2(p.x, p.z) - m).dot(along)) < 108.0 and p.y > 434.0 and p.y < 480.0:
		var lake := m + across * signf(a0) * 150.0
		if World.water_level_at(lake.x, lake.y) > 380.0: _dam = {"t": 0.0, "agl": p.y - 434.6}
	if _dam.t < 9.0 and p.y < 392.0:
		_finish(&"overflow", st, 1.0 - _dam.agl / 46.0, "%d M OVER THE CREST" % roundi(_dam.agl)); _dam.t = 99.0

func _river_distance(p: Vector2) -> float:
	var d := INF
	for i in river.size() - 1:
		if absf(river[i].x - p.x) > 1500.0 or absf(river[i].y - p.y) > 1500.0: continue
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, river[i], river[i + 1]).distance_to(p))
	return d

## close 0..1: how tight. Speed and attitude do the rest.
func _finish(id: StringName, st: JetState, close: float, note: String) -> void:
	if _rest.has(id): return
	_rest[id] = 6.0
	var s := Catalog.stunt(id)
	var odd := id != &"ceiling" and st.basis.y.y < -0.5
	var skill := clampf(close, 0.0, 1.0) * 0.55 + clampf((st.airspeed - 120.0) / 220.0, 0.0, 1.0) * 0.45 + (0.45 if odd else 0.0)
	var tier := 2 if skill > 0.78 else 1 if skill > 0.45 else 0
	var points := roundi(float(s.points) * (1.0 + skill) / 10.0) * 10
	var again: int = _seen.get(id, 0)
	points = roundi(points / float(1 + again) / 10.0) * 10
	_seen[id] = again + 1
	chain = mini(chain + 1, 99)
	chain_left = WINDOW
	var total := points * mini(chain, MOST)
	chain_total += total
	done.emit(id, {"points": points, "total": total, "tier": tier, "note": note, "chain": chain, "speed": st.airspeed})

func _end() -> void:
	var t := chain_total; var n := chain
	chain = 0; chain_total = 0; _seen.clear(); chain_left = 0.0
	chain_over.emit(t, n)
