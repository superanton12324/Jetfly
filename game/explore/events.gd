extends Node3D
## Things that happen now and then in free roam. One at a time, never in the way: nothing is solid.
signal done(id: StringName, result: Dictionary)
signal invited(title: String, text: String)

const Shape := preload("res://explore/shape.gd")
const Catalog := preload("res://explore/catalog.gd")
const FIRST := 100.0              # seconds of flight before the first
const PAUSE := Vector2(150.0, 260.0)

var id: StringName = &""          # running event
var line := ""                    # one line for the HUD
var wait := FIRST
var paint: ShaderMaterial
var secrets: Node3D
var sfx := Callable()
var force: StringName = &""       # tests
var _t := 0.0
var _n: Node3D                    # everything of the running event hangs here
var _d := {}                      # its data
var _last: StringName = &""
var _models := {}
var _me := Vector3.ZERO           # the player

func _ready() -> void: physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func clear() -> void:
	if _n: _n.queue_free(); _n = null
	id = &""; line = ""; _d = {}; _t = 0.0; _after = 0.0

func reset() -> void: clear(); wait = FIRST; _last = &""

func _mesh(m: Mesh, mat: Material, reach := 9000.0) -> MeshInstance3D:
	var g := MeshInstance3D.new(); g.mesh = m; g.material_override = mat; g.visibility_range_end = reach
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_n.add_child(g)
	return g

func _model(path: String) -> Mesh:
	if not _models.has(path):
		var n: Node = load(path).instantiate()
		_models[path] = null
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if not m.name.contains("_detail"): _models[path] = m.mesh
		n.free()
	return _models[path]

var _after := 0.0                 # seconds the last event still moves on after its end
func tick(dt: float, st: JetState, dark: bool, weather: int, hour: float) -> void:
	if id == &"" and _after > 0.0:
		_after -= dt; _t += dt
		if _after <= 0.0: _n.queue_free(); _n = null; _d = {}
		else: call("_run_" + String(_last), dt, st); line = ""
	if id == &"":
		if st.on_ground or st.crashed: return
		wait -= dt
		if wait <= 0.0 or force != &"": _choose(st, dark, weather, hour)
		return
	_t += dt
	_me = st.position
	call("_run_" + String(id), dt, st)

func _choose(st: JetState, dark: bool, weather: int, hour: float) -> void:
	var can: Array[StringName] = []
	var b := _land_at(st.position)
	if weather < 2 and (hour > 5.5 and hour < 10.5 or hour > 15.5 and hour < 20.5): can.append(&"balloons")
	if weather < 3: can.append(&"liner")
	if weather < 2 and not dark: can.append(&"weather_balloon")
	if weather < 3 and not dark and st.agl < 1800.0 and b in [0, 4, 5, 7]: can.append(&"geese")
	can.erase(_last)
	if force != &"": can = [force]
	if can.is_empty(): wait = 30.0; return
	begin(can.pick_random(), st)

func begin(e: StringName, st: JetState) -> void:
	clear()
	id = e; _last = e; force = &""
	_n = Node3D.new(); add_child(_n)
	call("_start_" + String(e), st)
	invited.emit(Catalog.event(e).name, _d.invite)
	if sfx.is_valid(): sfx.call("x_radio", -6.0)

func _finish(result: Dictionary) -> void:
	if _after > 0.0: return
	var e := id
	line = ""; id = &""; wait = randf_range(PAUSE.x, PAUSE.y)
	_after = 25.0
	if not result.is_empty(): done.emit(e, result)

## Where to look: the nearest thing that still matters. INF = nothing.
func target() -> Vector3:
	match id:
		&"balloons":
			var best := Vector3.INF; var near := 1e9
			for b: Dictionary in _d.list:
				var d: float = b.g.position.distance_to(_me)
				if not b.seen and d < near: near = d; best = b.g.position + Vector3(0, 12, 0)
			return best
		&"liner", &"weather_balloon": return _d.p
		&"geese": return _d.birds[0].p if _d.birds[0].p.distance_to(_me) > 60.0 else Vector3.INF
	return Vector3.INF

func _ahead(st: JetState, far: float, side := 0.0) -> Vector3:
	var f := Vector3(-st.basis.z.x, 0, -st.basis.z.z).normalized()
	var p := st.position + f * far + f.cross(Vector3.UP) * side
	return Vector3(clampf(p.x, -14500, 14500), p.y, clampf(p.z, -14500, 14500))

## The strongest kind of land here, as an index.
static func _land_at(p: Vector3) -> int:
	var w: PackedFloat32Array = World.biome_at(p.x, p.z)
	var best := 0
	for i in w.size():
		if w[i] > w[best]: best = i
	return best

static func _name_at(p: Vector3) -> String:
	return ["the green country", "the Alps", "Death Valley", "the Red Canyon", "the lagoon coast", "the fjord", "the volcano", "the autumn hills"][_land_at(p)]

# ---- The Slow Race: twelve balloons drift to a finish line. Pass each once, slowly and not too near.

func _start_balloons(st: JetState) -> void:
	var o := _ahead(st, 4200.0); var f := Vector3(-st.basis.z.x, 0, -st.basis.z.z).normalized()
	var list := []
	for i in 12:
		var p := o + f * (i % 4 - 1.5) * 420.0 + f.cross(Vector3.UP) * (i / 4 - 1) * 520.0 + Vector3(sin(i * 5.1), 0, cos(i * 3.7)) * 120.0
		p.y = World.surface_at(p.x, p.z) + 210.0 + 60.0 * (i * 7 % 6)
		var g := _mesh(_model("res://landmarks/models/balloon_%d.glb" % (i % 3)), secrets.balloon_material(), 11000.0)
		g.position = p; g.rotation.y = i * 1.3
		list.append({"g": g, "p": p, "seen": false, "speed": 2.0 + 0.7 * fposmod(i * 0.618, 1.0)})
	_d = {"list": list, "f": f, "left": 200.0, "invite": "Twelve balloons are racing over %s. Nobody has noticed. Fly past each of them." % _name_at(o)}

func _run_balloons(dt: float, st: JetState) -> void:
	var n := 0; var near := 1e9
	for i in _d.list.size():
		var b: Dictionary = _d.list[i]
		b.p += _d.f * b.speed * dt
		b.g.position = b.p + Vector3(0, 9.0 * sin(_t * 0.11 + i), 0)
		var d: float = b.g.position.distance_to(st.position)
		near = minf(near, d)
		if not b.seen and d < 230.0:
			b.seen = true
			if sfx.is_valid(): sfx.call("x_stunt", -8.0, 0.8 + 0.05 * n)
		if b.seen: n += 1
	line = "THE SLOW RACE   %d / 12 PASSED   %d s" % [n, ceili(_d.left - _t)]
	if n >= 12: _finish({"good": true, "text": "The winner arrived at walking pace. They all waved.", "value": _t, "label": "%d s" % roundi(_t)})
	elif _t > _d.left or near > 14000.0: _finish({"good": n >= 6, "text": "You passed %d of 12." % n, "value": 999.0, "label": "%d of 12" % n} if n > 0 else {})

# ---- Marzipan 12: an airliner without radio and compass. Lead it home by flying beside it.

func _liner_mesh() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.3
	var white := Color(0.80, 0.77, 0.70); var pink := Color(0.62, 0.16, 0.22); var almond := Color(0.45, 0.26, 0.11)
	s.tube([Vector3(0, -0.4, -22), Vector3(0, -0.1, -20.5), Vector3(0, 0, -17), Vector3(0, 0, 8), Vector3(0, 0.8, 16), Vector3(0, 1.6, 22)], [0.2, 1.4, 2.2, 2.2, 1.4, 0.3], [pink, pink, white, white, pink], 18)
	for e: float in [-1.0, 1.0]:
		s.quad(Vector3(1.6 * e, -0.8, -5), Vector3(20 * e, 1.0, 5.6), Vector3(20 * e, 1.0, 7.6), Vector3(1.6 * e, -0.8, 4), white * 0.85)
		s.quad(Vector3(20 * e, 1.0, 5.6), Vector3(20.6 * e, 3.4, 7.4), Vector3(20.6 * e, 3.4, 8.6), Vector3(20 * e, 1.0, 7.6), pink)
		s.quad(Vector3(0.4 * e, 1.4, 16), Vector3(7.6 * e, 1.9, 20.6), Vector3(7.6 * e, 1.9, 22), Vector3(0.4 * e, 1.4, 20.4), white * 0.85)
		s.tube([Vector3(6.6 * e, -1.7, -4.6), Vector3(6.6 * e, -1.7, -2), Vector3(6.6 * e, -1.6, 1)], [1.15, 1.25, 0.7], [pink, almond], 12)
		for i in 22: s.box(Vector3(2.13 * e, 0.5, -15.5 + i * 1.05), Vector3(0.12, 0.42, 0.34), Color(1.0, 0.82, 0.52, 0.22))
		s.ball(Vector3(1.0 * e, 0.62, -19.6), Vector3(0.62, 0.42, 0.8), Color(0.02, 0.03, 0.04), 8)
	s.quad(Vector3(0, 1.6, 13.5), Vector3(0, 8.8, 20), Vector3(0, 8.8, 22.6), Vector3(0, 1.6, 21), pink)
	for e: float in [-0.12, 0.12]: s.ball(Vector3(e, 6.4, 20.2), Vector3(0.1, 0.8, 1.2), almond, 10)
	return s.mesh()

func _start_liner(st: JetState) -> void:
	# From 15 km out towards the base, crossing in front of the player
	var p := _ahead(st, 3200.0, 500.0); p.y = maxf(st.position.y, World.surface_at(p.x, p.z) + 900.0)
	p.y = clampf(p.y, 1200.0, 3600.0)
	var g := _mesh(_liner_mesh(), paint, 14000.0)
	for i in 3:
		var l: MeshInstance3D = secrets.lamp(g, [Vector3(-20.6, 3.4, 8), Vector3(20.6, 3.4, 8), Vector3(0, 2.6, 0)][i], 5.0, [Color(1, 0.1, 0.05), Color(0.1, 1, 0.3), Color(1, 0.95, 0.9)][i], 0.9 if i == 2 else 0.0)
		l.visible = true
	var f := Vector3(-st.basis.z.x, 0, -st.basis.z.z).normalized()
	_d = {"g": g, "p": p, "v": f * 150.0, "with": 0.0, "bank": 0.0, "invite": "An airliner full of cake has lost its compass over %s. Fly beside it for 45 seconds. It will follow you." % _name_at(p)}

func _run_liner(dt: float, st: JetState) -> void:
	var to: Vector3 = st.position - _d.p
	var far := to.length(); var near := far < 260.0
	var v: Vector3 = _d.v
	# Beside you it matches your course and speed within what a cake carrier can do
	var want := v.normalized() * 150.0
	if near: want = Vector3(st.velocity.x, clampf(st.velocity.y, -14.0, 14.0), st.velocity.z).normalized() * clampf(st.airspeed, 120.0, 190.0)
	var top := -1e9
	for r: float in [0.0, 900.0, 2000.0, 3200.0]:
		var q: Vector3 = _d.p + v.normalized() * r; top = maxf(top, World.surface_at(q.x, q.z))
	if _d.p.y < top + 350.0: want.y = 22.0
	elif not near: want.y = 0.0
	if Vector2(_d.p.x, _d.p.z).length() > 13800.0 and not near: want = Vector3(-_d.p.x, 0, -_d.p.z).normalized() * 150.0
	var turn := v.signed_angle_to(want, Vector3.UP)
	_d.v = v.rotated(Vector3.UP, clampf(turn, -0.13 * dt, 0.13 * dt)); _d.v.y = move_toward(v.y, want.y, dt * 6.0)
	var flat := Vector3(_d.v.x, 0, _d.v.z).normalized() * move_toward(Vector2(v.x, v.z).length(), Vector2(want.x, want.z).length(), dt * 9.0)
	_d.v = Vector3(flat.x, _d.v.y, flat.z)
	_d.p += _d.v * dt
	_d.bank = lerpf(_d.bank, clampf(turn * 2.0, -0.45, 0.45), 1.0 - exp(-dt * 0.8))
	_d.g.transform = Transform3D(Basis.looking_at(_d.v.normalized()) * Basis(Vector3.BACK, _d.bank), _d.p)
	if near: _d.with += dt
	line = "MARZIPAN 12   STAY BESIDE IT   %d / 45 s" % floori(_d.with) if near else "MARZIPAN 12   %.1f km AWAY" % (far / 1000.0)
	if _d.with >= 45.0: _finish({"good": true, "text": "Marzipan 12 has found its compass. It was under the cake.", "value": _t, "label": "%d s" % roundi(_t)})
	elif _t > 300.0 or far > 16000.0: _finish({})

# ---- Up, Up and Gone: a weather balloon climbs away. Catch it: fly close past before it leaves for good.

func _start_weather_balloon(st: JetState) -> void:
	var p := _ahead(st, 2600.0); p.y = maxf(st.position.y + 350.0, World.surface_at(p.x, p.z) + 600.0)
	var s := Shape.new(); s.rough = 0.35
	s.lathe(Vector3.ZERO, [[0.3, 0], [2.4, 3.5], [6.0, 9], [7.4, 14.5], [6.6, 19], [3.6, 22], [0, 22.8]], Color(0.82, 0.80, 0.76), 24)
	s.rod(Vector3(0, 0, 0), Vector3(0, -24, 0), 0.07, Color(0.7, 0.7, 0.7), 4)
	s.lathe(Vector3(0, -12, 0), [[2.6, 0], [0, 3.4]], Color(0.80, 0.30, 0.05), 14)
	s.box(Vector3(0, -25.2, 0), Vector3(2.4, 2.4, 2.4), Color(0.80, 0.30, 0.05)); s.ball(Vector3(0, -26.9, 0), Vector3.ONE * 0.4, Color(1, 0.2, 0.1, 0.5), 8)
	var g := _mesh(s.mesh(), paint, 9000.0)
	secrets.lamp(g, Vector3(0, -26.9, 0), 6.0, Color(1.0, 0.15, 0.08), 1.2)
	_d = {"g": g, "p": p, "from": p.y, "best": 1e9, "swell": 0.0, "invite": "The weather office has let go of a string. Fly past its balloon, closer than 60 m, before it reaches 9000 m."}

func _run_weather_balloon(dt: float, st: JetState) -> void:
	_d.p += Vector3(3.0 * sin(_t * 0.2), 11.0 + _t * 0.10 if _after <= 0.0 else -24.0, 3.0 * cos(_t * 0.17)) * dt
	_d.g.transform = Transform3D(Basis(Vector3.UP, _t * 0.2) * Basis(Vector3.BACK, 0.06 * sin(_t)).scaled(Vector3.ONE * (1.0 + clampf((_d.p.y - 2000.0) / 9000.0, 0.0, 0.8))), _d.p)
	var d: float = (_d.p + Vector3(0, 5, 0)).distance_to(st.position)
	line = "THE BALLOON   %d m HIGH   %s" % [roundi(_d.p.y / 10.0) * 10, "%.1f km AWAY" % (d / 1000.0) if d > 1000.0 else "%d m AWAY" % roundi(d)]
	if d < 60.0: _finish({"good": true, "text": "Caught at %d m. Tomorrow's weather: string." % roundi(_d.p.y), "value": _t, "label": "%d m high" % roundi(_d.p.y)})
	elif _d.p.y > 9000.0 or d > 15000.0: _finish({"good": false, "text": "It is a small moon now."} if d < 15000.0 else {})

# ---- The Fast Geese: they have been training. Fly in front, and they form a V on you.

func _goose() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.8
	var grey := Color(0.30, 0.26, 0.21); var pale := Color(0.62, 0.58, 0.50)
	s.tube([Vector3(0, 0, 0.75), Vector3(0, 0, 0.2), Vector3(0, 0, -0.35), Vector3(0, 0.03, -0.6), Vector3(0, 0.05, -1.15)], [0.04, 0.24, 0.2, 0.07, 0.06], [pale, grey, grey, Color(0.04, 0.04, 0.04)], 8)
	s.ball(Vector3(0, 0.06, -1.2), Vector3(0.085, 0.085, 0.13), Color(0.04, 0.04, 0.04), 8)
	s.tube([Vector3(0, 0.05, -1.3), Vector3(0, 0.03, -1.46)], [0.045, 0.01], Color(0.75, 0.33, 0.04), 6)
	s.tube([Vector3(0, 0.12, -1.22), Vector3(0, 0.12, -1.16)], [0.092, 0.092], Color(0.75, 0.45, 0.10), 8)      # racing goggles
	return s.mesh()

func _wing(e: float) -> ArrayMesh:
	var s := Shape.new(); var grey := Color(0.24, 0.21, 0.17)
	s.quad(Vector3(0, 0, -0.28), Vector3(0.8 * e, 0.0, -0.36), Vector3(0.8 * e, 0.0, 0.12), Vector3(0, 0, 0.24), grey)
	s.quad(Vector3(0.8 * e, 0, -0.36), Vector3(1.55 * e, -0.04, -0.02), Vector3(1.5 * e, -0.04, 0.16), Vector3(0.8 * e, 0, 0.12), Color(0.07, 0.06, 0.05))
	return s.mesh()

func _start_geese(st: JetState) -> void:
	var p := _ahead(st, 1700.0); p.y = clampf(st.position.y, World.surface_at(p.x, p.z) + 110.0, World.surface_at(p.x, p.z) + 900.0)
	var body := _goose(); var l := _wing(-1.0); var r := _wing(1.0); var birds := []
	for i in 11:
		var g := _mesh(body, paint, 2500.0)
		var a := MeshInstance3D.new(); a.mesh = l; var b := MeshInstance3D.new(); b.mesh = r
		for w: MeshInstance3D in [a, b]: w.material_override = paint; w.visibility_range_end = 2500.0; w.position.y = 0.12; g.add_child(w)
		var q := p + Vector3(sin(i * 4.0) * 26.0, cos(i * 2.6) * 9.0, cos(i * 5.3) * 26.0)
		birds.append({"g": g, "a": a, "b": b, "p": q, "v": Vector3(-st.basis.z.x, 0, -st.basis.z.z).normalized() * 85.0})
	_d = {"birds": birds, "with": 0.0, "honk": 0.0, "scared": 0.0, "invite": "Eleven geese ahead, and they are overtaking the traffic. Fly slowly in front of them for 30 seconds."}

## Toy: four geese at the wings. They turn a little later than the jet does.
var _escort: Array[Dictionary] = []
var _turn := Basis()
var _near := 0.0
var _beat := 0.0
func escort(dt: float, st: JetState, jet: Node3D, wanted: bool) -> void:
	_near = move_toward(_near, 1.0 if wanted and id != &"geese" and st.agl > 40.0 and not st.crashed else 0.0, dt * 0.35)
	for b in _escort: b.g.visible = _near > 0.0
	if _near <= 0.0: return
	_beat += dt
	if _escort.is_empty():
		var body := _goose(); var l := _wing(-1.0); var r := _wing(1.0)
		for i in 4:
			var g := MeshInstance3D.new(); g.mesh = body; g.material_override = paint; add_child(g)
			var a := MeshInstance3D.new(); a.mesh = l; var b := MeshInstance3D.new(); b.mesh = r
			for w: MeshInstance3D in [a, b]: w.material_override = paint; w.position.y = 0.12; g.add_child(w)
			_escort.append({"g": g, "a": a, "b": b})
	var x := jet.get_global_transform_interpolated().orthonormalized()
	_turn = _turn.orthonormalized().slerp(x.basis, 1.0 - exp(-dt * 5.0))
	for i in 4:
		var e := 1.0 if i % 2 == 0 else -1.0; var row := i / 2
		var o := Vector3(e * (9.5 + row * 4.0), 1.0 + 0.4 * sin(_beat * 1.3 + i) + 70.0 * pow(1.0 - _near, 2.0), row * 3.5 - 5.0)
		_escort[i].g.global_transform = Transform3D(_turn, x.origin + _turn * o)
		var beat := sin(_beat * 13.0 + i * 1.9) * 0.62 + 0.12
		_escort[i].a.rotation.z = -beat; _escort[i].b.rotation.z = beat

func scare() -> void:
	if id == &"geese": _d.scared = 6.0

func _run_geese(dt: float, st: JetState) -> void:
	var lead: Vector3 = _d.birds[0].p; var far := lead.distance_to(st.position)
	_d.scared = maxf(_d.scared - dt, 0.0) if _after <= 0.0 or _after > 14.0 else 1.0      # at the end they go their own way
	var fwd := -st.basis.z; var right := st.basis.x; var joined := 0
	var follow: bool = far < 420.0 and _d.scared <= 0.0
	for i in 11:
		var b: Dictionary = _d.birds[i]
		var row := i / 2 + 1; var e := 1.0 if i % 2 == 0 else -1.0
		var want: Vector3
		if follow:
			# A V behind the wings, far enough out to be seen from the cockpit
			var slot := st.position + right * e * (9.0 + row * 4.2) - fwd * (row * 5.0 - 13.0) + Vector3.UP * (1.4 + sin(_t * 1.3 + i) * 0.5)
			want = st.velocity + (slot - b.p) * 1.1
			if slot.distance_to(b.p) < 16.0: joined += 1
		else:
			var c: Vector3 = _d.birds[0].p
			want = Vector3(b.v.x, 0, b.v.z).normalized() * 85.0 + (c - b.p) * 0.05 * float(i > 0) + Vector3(sin(_t + i * 2.0), cos(_t * 0.8 + i), cos(_t * 1.2 + i)) * 7.0
			if _d.scared > 0.0: want += (b.p - st.position).normalized() * 70.0 + Vector3(sin(i * 9.0), 0.6, cos(i * 7.0)) * 40.0
		var low := World.surface_at(b.p.x, b.p.z) + 14.0
		if b.p.y < low + 25.0: want.y = maxf(want.y, 20.0)
		b.v = b.v.lerp(want, 1.0 - exp(-dt * 3.0)).limit_length(215.0)
		b.p += b.v * dt; b.p.y = maxf(b.p.y, low)
		var dir: Vector3 = b.v.normalized()
		b.g.transform = Transform3D(Basis.looking_at(dir) * Basis(Vector3.BACK, -clampf(b.v.dot(right) * 0.0, -0.5, 0.5)), b.p)
		var beat := sin(_t * (13.0 + 0.5 * sin(i * 3.0)) + i * 1.9) * 0.62 + 0.12
		b.a.rotation.z = -beat; b.b.rotation.z = beat
	_d.honk -= dt
	if _d.honk <= 0.0 and far < 500.0:
		_d.honk = randf_range(1.6, 3.8)
		if sfx.is_valid(): sfx.call("x_geese", -9.0 - far * 0.03, randf_range(0.92, 1.1))
	if joined >= 7: _d.with += dt
	line = "THE FAST GEESE   IN FORMATION   %d / 30 s" % floori(_d.with) if joined >= 7 else ("THE FAST GEESE   THEY ARE COMING, HOLD STILL" if follow else "THE FAST GEESE   %d m AWAY, FLY NEAR THEM" % roundi(far))
	if _d.with >= 30.0: _finish({"good": true, "text": "They have voted. You may stay in front.", "value": _t, "label": "%d s" % roundi(_t)})
	elif _t > 240.0 or far > 9000.0: _finish({})
