extends Node3D
## Krogh's crop duster: parked by the runway, lost on graduation day, following you home and landing behind you. Margaret's geese belong to it.
const Props := preload("res://school/props.gd")
enum { PARKED, CIRCLE, FOLLOW, LANDING }
const HOME := Vector3(62.0, 0.0, -1290.0)
const WHEELS := 1.76
var mode := PARKED
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var landed := false
var _prop: MeshInstance3D
var _t := 0.0
var _mid := Vector3.ZERO
var _bank := 0.0
var _geese: Array[Dictionary] = []
var _flock := false
var _engine := AudioStreamPlayer3D.new()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Props.put(self, "plane", 6000.0)
	_prop = Props.put(self, "prop", 1500.0); _prop.position = Vector3(0, 0, -3.75)
	for i in 6:
		var b := Props.put(self, "goose", 1200.0)
		b.top_level = true; b.visible = false
		_geese.append({"b": b, "l": Props.put(b, "wing_l", 1200.0), "r": Props.put(b, "wing_r", 1200.0), "p": Vector3.ZERO})
	var path := "res://explore/wav/x_dandelion.wav"
	if ResourceLoader.exists(path):
		var a: AudioStreamWAV = load(path).duplicate()
		a.loop_mode = AudioStreamWAV.LOOP_FORWARD; a.loop_end = 88200
		_engine.stream = a; _engine.unit_size = 40.0; _engine.max_distance = 900.0; _engine.pitch_scale = 0.84
	add_child(_engine)
	park()

func park() -> void:
	mode = PARKED; landed = false; vel = Vector3.ZERO; _bank = 0.0; _t = 0.0; _flock = false
	pos = Vector3(HOME.x, World.height_at(HOME.x, HOME.z) + WHEELS, HOME.z)
	for q in _geese: q.b.visible = false
	_engine.stop()
	global_transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.12), pos)

func fly(m: int, at: Vector3, v: Vector3) -> void:
	mode = m; pos = at; vel = v; _t = 0.0; landed = false; _mid = at
	if _engine.stream and not _engine.playing: _engine.play()

func bring_geese() -> void:
	_flock = true
	for i in _geese.size():
		_geese[i].p = pos - vel.normalized() * 200.0 + Vector3.UP * (30.0 + i * 6.0) + global_basis.x * (i * 14.0 - 40.0)
		_geese[i].b.visible = true

func tick(dt: float, st: JetState) -> void:
	if mode == PARKED: return
	_t += dt
	var want := vel
	match mode:
		CIRCLE:
			var a := _t * 0.17
			var p := _mid + Vector3(cos(a), 0, sin(a)) * 420.0
			want = Vector3(-sin(a), 0, cos(a)) * 72.0 + (p - pos) * 0.4
		FOLLOW:                       # behind the left wing, no faster than a snowplough engine allows
			var back := st.velocity.normalized()
			var right := Vector3(-back.z, 0, back.x).normalized()
			want = (st.velocity + (st.position - right * 34.0 - back * 30.0 - pos) * 0.5).limit_length(135.0)
		LANDING:                      # down the runway behind the player and to a stop
			var high := pos.y - World.height_at(pos.x, pos.z) - WHEELS
			var way := signf(vel.z) if absf(vel.z) > 0.01 else -1.0
			if high > 0.05: want = Vector3((-14.0 - pos.x) * 0.25, -clampf(high * 0.32, 0.9, 7.0), way * 40.0)
			else:
				want = Vector3(0, 0, way * maxf(absf(vel.z) - 3.0, 0.0))
				landed = absf(vel.z) < 1.5
	vel = vel.lerp(want, 1.0 - exp(-dt * 2.4))
	pos += vel * dt
	pos.y = maxf(pos.y, World.surface_at(pos.x, pos.z) + (WHEELS if mode == LANDING else 9.0))
	var f := vel.normalized() if vel.length() > 3.0 else -global_basis.z
	if absf(f.y) > 0.95: f = -global_basis.z
	var side := Vector3(-f.z, 0, f.x).normalized()
	var lean := 0.35 if mode == CIRCLE else 0.0 if mode == LANDING else clampf((want - vel).dot(side) * 0.05, -0.6, 0.6)
	_bank = lerpf(_bank, lean, minf(dt * 3.0, 1.0))
	global_transform = Transform3D(Basis.looking_at(f).rotated(f, _bank + 0.03 * sin(_t * 1.9)), pos)
	_prop.rotation.z += dt * (47.0 if not landed else 0.0)
	if landed and _engine.playing: _engine.stop()
	if _flock: _fly_geese(dt)

func _fly_geese(dt: float) -> void:
	var b := global_basis
	var f := vel.normalized() if vel.length() > 4.0 else -b.z
	for i in _geese.size():
		var q := _geese[i]
		var row := i / 2 + 1; var e := 1.0 if i % 2 == 0 else -1.0
		var slot := pos + b.x * e * (5.5 + row * 2.4) + b.z * (row * 2.6 - 3.0) + Vector3.UP * (1.2 + 0.5 * sin(_t * 1.3 + i) + (4.0 if mode == LANDING else 0.0))
		q.p = ((q.p as Vector3) + vel * dt).lerp(slot, 1.0 - exp(-dt * 0.9))
		q.b.global_transform = Transform3D(Basis.looking_at(f), q.p)
		var a := sin(_t * 9.0 + i * 1.7) * 0.6
		q.l.rotation.z = -a; q.r.rotation.z = a
