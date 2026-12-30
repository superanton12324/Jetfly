extends Node
## All game cameras. Runs in _process on the interpolated jet transform. Every spring works on
## directions and offsets relative to the jet, never on world positions, so nothing shakes at speed.

signal mode_changed(mode: StringName)

const CYCLE: Array[StringName] = [&"chase", &"close", &"cockpit", &"wing", &"tower"]
const FAR := 60000.0

var mode: StringName = &"chase"
var camera := Camera3D.new()
var jet: Node3D                   # flight/jet.gd
var craft := PlaneSpec.new()      # distances for the aircraft that flies
var orbit_centre := Vector3(300, 60, 0)
var orbit_radius := 1500.0
var orbit_height := 260.0

var _eye := Vector3(0, 0.98, -4.42)
var _dir := Vector3.FORWARD       # smoothed view direction of the chase cameras
var _cam_bank := 0.0
var _path := Vector3.FORWARD
var _g := 1.0
var _push := 0.0                  # forward acceleration, smoothed
var _last_speed := 0.0
var _head := Vector3.ZERO
var _head_turn := Vector2.ZERO
var _tower := Vector3.ZERO
var _tower_ok := false
var _time := 0.0
var _crash_time := 0.0
var _fov := 60.0
var _jolt := 0.0
var _before_crash: StringName = &"chase"

func _ready() -> void:
	process_priority = 50
	camera.name = "FlightCamera"
	camera.far = FAR
	camera.near = 0.3
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)

func set_eye(local: Vector3) -> void:
	_eye = local

func set_mode(m: StringName) -> void:
	if m == mode:
		return
	if m == &"crash":
		_before_crash = mode if mode in CYCLE else &"chase"
		_crash_time = 0.0
	mode = m
	_tower_ok = false
	camera.near = 0.05 if m == &"cockpit" else 0.3
	mode_changed.emit(m)

func next() -> void:
	if mode in CYCLE:
		set_mode(CYCLE[(CYCLE.find(mode) + 1) % CYCLE.size()])

## Place the camera at once, without springs: after a reset.
func snap() -> void:
	if mode == &"crash" or mode == &"orbit":
		set_mode(_before_crash)
	_path = -jet.global_basis.z
	_dir = _path
	_cam_bank = 0.0
	_g = 1.0; _push = 0.0; _jolt = 0.0
	_last_speed = jet.model.speed
	_head = Vector3.ZERO
	_head_turn = Vector2.ZERO
	_tower_ok = false

## A single knock, for touchdown.
func jolt(amount: float) -> void:
	_jolt = maxf(_jolt, amount)

## Blends two directions. slerp is not used: its axis fails for equal and for opposite directions (crash, restart).
static func _toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	if b.length_squared() < 0.5: return a
	return b if a.dot(b) < -0.99 else a.lerp(b, k).normalized()

func _process(dt: float) -> void:
	if jet == null or not camera.current:
		return
	_time += dt
	var m: RefCounted = jet.model
	var xf := jet.get_global_transform_interpolated()
	if m.speed > 15.0:
		_path = _toward(_path, m.vel.normalized(), 1.0 - exp(-dt * 14.0))
	else:
		_path = _toward(_path, -xf.basis.z.normalized(), 1.0 - exp(-dt * 6.0))
	_g = lerpf(_g, m.g_load, 1.0 - exp(-dt * 5.0))
	if dt > 0.0:
		_push = lerpf(_push, clampf((m.speed - _last_speed) / dt, -25.0, 25.0), 1.0 - exp(-dt * 2.5))
	_last_speed = m.speed
	_jolt *= exp(-dt * 5.0)
	var base: float = Settings.get_value("fov")
	match mode:
		&"cockpit": _cockpit(dt, xf, base)
		&"wing": _wing(dt, xf, base)
		&"tower": _fly_by(dt, xf, base)
		&"orbit": _orbit(dt, base)
		&"crash": _crash(dt, xf, base)
		_: _chase(dt, xf, base, mode == &"close")
	camera.fov = _fov
	jet.pilot.zoom = clampf(_fov / 60.0, 0.2, 1.3)

static func _look(dir: Vector3, bank: float) -> Basis:
	# Level view along dir, then tilted by bank. Works straight up and down as well.
	var right := dir.cross(Vector3.UP)
	right = right.normalized() if right.length() > 0.01 else Vector3.RIGHT
	return Basis(right, right.cross(dir), -dir).rotated(dir.normalized(), bank)

func _shake(amount: float) -> Vector3:
	# Sums of sines: smooth between frames at any frame rate
	var a: float = amount * Settings.get_value("camera_shake")
	return Vector3(sin(_time * 71.0) + 0.6 * sin(_time * 113.0 + 1.0),
		sin(_time * 83.0 + 2.0) + 0.6 * sin(_time * 127.0),
		0.7 * sin(_time * 61.0 + 4.0)) * a

func _buffet() -> float:
	var m: RefCounted = jet.model
	var s := 0.0
	if m.on_ground:
		s += 0.35 * smoothstep(5.0, 70.0, m.speed)
	else:
		s += 1.0 * smoothstep(0.24, 0.42, absf(m.alpha)) * clampf(m.q / 6000.0, 0.25, 1.0)
		s += 0.35 * smoothstep(5.0, 9.0, m.g_load)
		s += 0.5 * maxf(0.0, 1.0 - absf(m.mach - 0.98) / 0.05)
		s += 0.35 * m.airbrake * clampf(m.speed / 200.0, 0.0, 1.0)
	return s + 0.3 * m.ab + _jolt * 4.0

func _chase(dt: float, xf: Transform3D, base: float, close: bool) -> void:
	var m: RefCounted = jet.model
	var pilot: Node = jet.pilot
	var dir: Vector3
	var bank := 0.0
	if pilot.aim_active:
		# Mouse flight: the view points where the mouse points, almost level
		_dir = _dir.slerp(pilot.aim_dir, 1.0 - exp(-dt * 13.0)).normalized()
		bank = clampf(m.bank, -1.2, 1.2) * 0.12
	else:
		var want := (_path * 0.6 - xf.basis.z * 0.4).normalized()
		if _dir.dot(want) < -0.98:
			_dir = want
		_dir = _dir.slerp(want, 1.0 - exp(-dt * 5.5)).normalized()
		# Share of the bank angle that the view follows: a third in turns, all of it upside down
		var b: float = m.bank if m.speed > 30.0 else 0.0
		bank = b * lerpf(0.35, 1.0, smoothstep(1.3, 2.9, absf(b)))
	_cam_bank = lerp_angle(_cam_bank, bank, 1.0 - exp(-dt * 5.0))
	dir = _dir
	if pilot.look != Vector2.ZERO:
		var side := dir.cross(Vector3.UP).normalized()
		dir = dir.rotated(Vector3.UP, -pilot.look.x).normalized()
		side = side.rotated(Vector3.UP, -pilot.look.x).normalized()
		dir = dir.rotated(side, clampf(pilot.look.y, -1.2, 1.2)).normalized()
	if pilot.looking_back:
		dir = (dir * Vector3(-1, -0.4, -1)).normalized()
	var fast := smoothstep(90.0, 480.0, m.speed)
	var back := (craft.close.x if close else craft.chase.x) + clampf(_push * 0.14, -2.0, 3.0) + (1.0 if close else 2.0) * fast
	var up := (craft.close.y if close else craft.chase.y) - clampf((_g - 1.0) * 0.12, -0.4, 0.9)
	var view := _look(dir, _cam_bank * (-1.0 if pilot.looking_back else 1.0))
	var p: Vector3 = xf.origin - dir * back + view.y * up
	p.y = maxf(p.y, World.surface_at(p.x, p.z) + 1.3)
	var s := _shake(0.0016 * _buffet())
	camera.global_transform = Transform3D(view * Basis.from_euler(Vector3(s.x - 0.02, s.y, s.z)), p + view * (s * 6.0))
	_ease_fov(dt, base * 0.82 + 13.0 * fast + 4.0 * m.ab)

func _cockpit(dt: float, xf: Transform3D, base: float) -> void:
	var m: RefCounted = jet.model
	var pilot: Node = jet.pilot
	# The head sinks and leans with the load, a few centimetres at most
	var side_g := clampf(-m.omega.dot(xf.basis.y) * m.speed / 98.0, -1.0, 1.0) if m.on_ground else clampf(-m.stick_out.x, -1.0, 1.0)
	var want := Vector3(side_g * 0.02, -clampf((_g - 1.0) * 0.007, -0.03, 0.055), clampf(_push * 0.0022, -0.03, 0.03))
	_head = _head.lerp(want, 1.0 - exp(-dt * 6.0))
	var turn: Vector2 = pilot.look
	if pilot.aim_active and not pilot.free_looking and turn.length() < 0.02:
		var a: Vector3 = pilot.aim_dir * xf.basis
		turn = Vector2(clampf(atan2(a.x, -a.z) * 0.8, -1.9, 1.9), clampf(asin(clampf(a.y, -1.0, 1.0)) * 0.8, -0.5, 1.2))
	elif not pilot.free_looking and turn.length() < 0.02 and not m.on_ground:
		turn = Vector2(0.0, clampf((_g - 1.0) * 0.012, 0.0, 0.08))
	if pilot.looking_back:
		turn = Vector2(2.65, 0.05)
	_head_turn = _head_turn.lerp(turn, 1.0 - exp(-dt * (16.0 if pilot.free_looking else 8.0)))
	var s := _shake(0.0011 * _buffet())
	var b := Basis(Vector3.UP, -_head_turn.x + s.y) * Basis(Vector3.RIGHT, _head_turn.y + s.x) * Basis(Vector3.BACK, s.z)
	# Turning the head also moves the eyes to the side
	var eye := _eye + _head + Vector3(sin(_head_turn.x) * 0.09, 0.0, (1.0 - cos(_head_turn.x)) * -0.05) + s * 0.6
	camera.global_transform = Transform3D(xf.basis * b, xf * eye)
	_ease_fov(dt, base * 0.92)

func _wing(dt: float, xf: Transform3D, base: float) -> void:
	var pilot: Node = jet.pilot
	var sgn := -1.0 if pilot.looking_back else 1.0
	var from := craft.wing_from * Vector3(sgn, 1, 1)
	var to := craft.wing_to * Vector3(sgn, 1, 1)
	var s := _shake(0.0022 * _buffet())
	var b := Basis.looking_at((to - from).normalized()) * Basis(Vector3.UP, -pilot.look.x + s.y) * Basis(Vector3.RIGHT, pilot.look.y + s.x)
	_head = _head.lerp(Vector3(0, -clampf((_g - 1.0) * 0.03, -0.1, 0.25), clampf(_push * 0.02, -0.3, 0.3)), 1.0 - exp(-dt * 5.0))
	camera.global_transform = Transform3D(xf.basis * b, xf * (from + _head))
	_ease_fov(dt, base * 0.86)

func _fly_by(dt: float, xf: Transform3D, _base: float) -> void:
	var m: RefCounted = jet.model
	var to := xf.origin - _tower
	var dist := to.length()
	if not _tower_ok or (dist > 260.0 + m.speed * 2.2 and to.dot(m.vel) > 0.0) or dist > 6000.0:
		# A new spot a few seconds ahead, beside the path and never inside a hill
		var side := _path.cross(Vector3.UP).normalized() * (1.0 if fmod(_time, 2.0) < 1.0 else -1.0)
		var p: Vector3 = xf.origin + _path * maxf(60.0, m.speed * 2.6) + side * (22.0 * craft.size_k + m.speed * 0.12) + Vector3.UP * (3.0 - m.speed * 0.05)
		p.y = maxf(p.y, World.surface_at(p.x, p.z) + 2.2)
		_tower = p
		_tower_ok = true
		to = xf.origin - _tower
		dist = to.length()
	camera.global_transform = Transform3D(_look(to.normalized(), 0.0) * Basis.from_euler(_shake(0.0008 * clampf(120.0 / dist, 0.0, 2.0))), _tower)
	_fov = clampf(rad_to_deg(2.0 * atan(craft.lens / maxf(dist, 5.0))), 6.0, 66.0)

## Slow circle over the base, for the menu background when nothing else has a camera.
func _orbit(_dt: float, base: float) -> void:
	var a := _time * 0.018 + 0.9
	var p := orbit_centre + Vector3(cos(a) * orbit_radius, orbit_height, sin(a) * orbit_radius)
	p.y = maxf(p.y, World.surface_at(p.x, p.z) + 30.0)
	camera.global_transform = Transform3D(_look((orbit_centre + Vector3(0, 90, 0) - p).normalized(), 0.0), p)
	_fov = base * 0.62

func _crash(dt: float, xf: Transform3D, base: float) -> void:
	_crash_time += dt
	var t := _crash_time
	var a := atan2(-_dir.x, -_dir.z) + 0.5 + t * 0.07
	var r := (34.0 + 46.0 * (1.0 - exp(-t * 0.8))) * maxf(craft.size_k, 1.0)
	var p: Vector3 = xf.origin + Vector3(sin(a) * r, 9.0 + r * 0.22, cos(a) * r)
	p.y = maxf(p.y, World.surface_at(p.x, p.z) + 4.0)
	var dir := (xf.origin + Vector3(0, 5, 0) - p).normalized()
	camera.global_transform = Transform3D(_look(dir, 0.0) * Basis.from_euler(_shake(0.012 * exp(-t * 2.2))), p)
	_ease_fov(dt, base * 0.8)

func _ease_fov(dt: float, want: float) -> void:
	_fov = lerpf(_fov, clampf(want, 10.0, 110.0), 1.0 - exp(-dt * 3.0))
