extends Node3D
## The practice range of lesson 7: turnip balloons that keep turning up ahead, the jet's gun, corked rockets and flares.
const Gun := preload("res://challenges/gun.gd")
const Missiles := preload("res://challenges/combat/missiles.gd")
const Props := preload("res://school/props.gd")
const SIZE := 15.0
var g: Node3D
var hits := 0
var fooled := 0
var corks := 0
var want := 0
var mode := ""                      # "", shoot, flares
var target := Vector3.ZERO
var fire_test := false              # tests press these
var flare_test := false
var gun := Gun.new()
var missiles := Missiles.new()
var _ball: MeshInstance3D
var _lights: Array[Dictionary] = []
var _wait := 0.0
var _live := false
var _shots0 := 0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n: Node in [gun, missiles]: add_child(n)
	_ball = Props.put(self, "balloon"); _ball.scale = Vector3.ONE * SIZE; _ball.visible = false
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 12; ball.rings = 6
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.85, 0.6); hot.emission_enabled = true; hot.emission = Color(1.0, 0.7, 0.4); hot.emission_energy_multiplier = 14.0
	for i in 8:
		var m := MeshInstance3D.new(); m.mesh = ball; m.material_override = hot; m.visible = false; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m); _lights.append({"m": m, "age": 9.0, "v": Vector3.ZERO})

func begin(kind: String, n: int, st: JetState) -> void:
	mode = kind; want = n; hits = 0; fooled = 0; _live = false; _wait = 4.0
	if kind == "shoot": _place(st, 1500.0)
	else: _ball.visible = false

func end() -> void:
	mode = ""; _ball.visible = false
	gun.firing = false

## The next balloon hangs ahead, a little to one side, so nobody has to search for it.
func _place(st: JetState, far: float) -> void:
	var d := Vector3(st.velocity.x, 0, st.velocity.z).normalized()
	var turn := randf_range(-0.16, 0.16)
	if maxf(absf(st.position.x), absf(st.position.z)) > 9000.0: turn = clampf(d.signed_angle_to(Vector3(-st.position.x, 0, -st.position.z), Vector3.UP), -0.6, 0.6)
	target = st.position + d.rotated(Vector3.UP, turn) * far
	target.y = clampf(st.position.y + randf_range(-40.0, 40.0), World.surface_at(target.x, target.z) + 220.0, World.surface_at(target.x, target.z) + 900.0)
	_ball.position = target; _ball.visible = true

func tick(dt: float, st: JetState) -> void:
	if mode == "": return
	var shoot: bool = mode == "shoot" and (fire_test or (not g.manual and Input.is_action_pressed("fire")))
	gun.step(dt, st, shoot, _hit, func(_p: Vector3) -> void: pass)
	g.tally.shots += gun.shots - _shots0; _shots0 = gun.shots
	if mode == "shoot":
		var to := target - st.position
		if to.length() < 60.0 or to.dot(st.velocity) < -120.0 * st.airspeed or to.length() > 3200.0: _place(st, 1500.0)
	else: _rockets(dt, st)
	for l in _lights:
		if l.age > 3.0: continue
		l.age += dt
		l.v = (l.v as Vector3) * (1.0 - 0.7 * dt) + Vector3(0, -9.81 * dt, 0)
		l.m.position += l.v * dt
		l.m.visible = l.age < 3.0

## Where the rounds would be at the distance of the balloon: what the ring on the screen shows.
func aim_at(st: JetState) -> Vector3:
	var d := st.position.distance_to(target)
	var t := d / Gun.MUZZLE
	return Gun.muzzle(st) + (st.velocity - st.basis.z * Gun.MUZZLE) * t + Vector3(0, -4.9 * t * t, 0)

func _hit(a: Vector3, b: Vector3) -> bool:
	if not _ball.visible or mode != "shoot": return false
	if Geometry3D.get_closest_point_to_segment(target, a, b).distance_to(target) > SIZE * 1.15: return false
	hits += 1
	g.pop(target, SIZE)
	_ball.visible = false
	if hits < want:
		g.shot_one(hits)
		_place(Game.jet.state, 1500.0)
	return true

func _rockets(dt: float, st: JetState) -> void:
	missiles.step(dt, st.position, st.velocity, _corked, _lost)
	var drop: bool = flare_test or (not g.manual and (Input.is_action_just_pressed("flare") or _pad_flare()))
	if drop: _flare(st)
	flare_test = false
	if _live or fooled >= want: return
	_wait -= dt
	if _wait > 0.0 or g.radio.busy() and g.goal.time < 40.0: return
	var d := st.velocity.normalized()
	var side := Vector3(-d.z, 0, d.x).normalized() * (1.0 if fooled % 2 == 0 else -1.0)
	missiles.launch(st.position - d * 1500.0 + side * 900.0 + Vector3.UP * 120.0, (d * 1.0 - side * 0.4).normalized() * 260.0, null, false)
	_live = true
	g.tell(["l7_launch", "l7_launch2", "l7_launch3"][mini(fooled, 2)], 3)
	g.sound("lock_tick", -4.0)

## Pads without paddles have no flare button, so on the range the trigger does it too.
func _pad_flare() -> bool: return not Input.get_connected_joypads().is_empty() and Input.is_action_just_pressed("fire") and g.pad()

func _flare(st: JetState) -> void:
	var n := 0
	for l in _lights:
		if l.age > 3.0 and n < 4:
			l.age = 0.0; l.m.position = st.position + st.basis * Vector3(0, -0.8, 5.0)
			l.v = st.velocity * 0.75 + st.basis * Vector3((n - 1.5) * 16.0, -12.0, 6.0)
			n += 1
	g.sound("hydraulics", -8.0, 1.6)
	if missiles.flare(st.position - st.velocity.normalized() * 60.0) > 0: _off()

func _off() -> void:
	_live = false; fooled += 1; _wait = 3.5
	if fooled < want: g.tell(["l7_fooled", "l7_fooled2", "l7_fooled3"][mini(fooled - 1, 2)], 1)

func _corked(_m: RefCounted) -> void:
	_live = false; corks += 1; g.tally.corks += 1; _wait = 4.0
	g.sound("clunk_down", 2.0, 1.5)
	g.tell("l7_cork", 1)

func _lost(m: RefCounted) -> void:
	if not m.fooled and _live: _off()        # shaken off by turning hard: that counts too

func threat(at: Vector3) -> Vector3:
	var m: RefCounted = missiles.threat(at) if mode == "flares" else null
	return m.pos if m else Vector3.INF

func draw(_cam: Camera3D, _st: JetState) -> void:
	gun.draw()
