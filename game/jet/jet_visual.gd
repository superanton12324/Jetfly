class_name JetVisual
extends Node3D
## The visible jet. bind() gives it a JetState; everything that moves is read from there each frame.
## Origin = centre of gravity, 1.95 m above the ground on unloaded wheels. -Z nose, +X right wing.

const DOOR_PART := 0.25          # gear below this: doors move; above: legs move
const CANOPY_ANGLE := 0.62       # rad, fully open
const ACT_SPEED := 9.0           # how fast surfaces follow the stick, 1/s

## 0 = day, 1 = night. Negative: worked out from the time of day in Settings.
@export var night_override := -1.0

var state: JetState = null: set = bind
var cockpit_view := false
var night := 0.0

var _p := {}                     # part name -> MeshInstance3D
var _snap := true
var _t := 0.0
var _roll := 0.0; var _pitch := 0.0; var _yaw := 0.0; var _flap := 0.0; var _lef := 0.0
var _brake := 0.0; var _gear := 1.0; var _canopy := 0.0; var _throttle := 0.0; var _nozzle := 0.0; var _heat := 0.0
var _look := Vector2.ZERO
var _spin := 0.0; var _wheel_speed := 0.0; var _steer := 0.0
var _strut := Vector3.ZERO
var _gear_drawn := Vector4(-1, 0, 0, 0)
var _light_timer := 0.0

@onready var _nav_l: OmniLight3D = $NavLeft
@onready var _nav_r: OmniLight3D = $NavRight
@onready var _strobe: OmniLight3D = $Strobe
@onready var _landing: SpotLight3D = $LandingLight
@onready var _displays: Node = $CockpitDisplays
@onready var _flood: OmniLight3D = $CockpitLight

func bind(s: JetState) -> void:
	state = s
	_snap = true

func _ready() -> void:
	JetMaterials.apply($Body)
	for m: MeshInstance3D in $Body.find_children("*", "MeshInstance3D", true, false):
		_p[String(m.name)] = m
	for n: String in ["CanopyGlass", "HudGlass", "Displays", "Legends", "Strips", "TailLight"]:
		_p[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_p.HudGlass.sorting_offset = 1.0
	_displays.setup(_p.Displays, _p.HudGlass)
	_update_night()
	if state == null:
		state = JetState.new()
	_process(0.0)

## Pilot's-eye camera: hides the head that would sit in front of the lens.
func set_cockpit_view(on: bool) -> void:
	cockpit_view = on
	_p.Head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _displays and is_node_ready():
		_displays.set_active(on)

## Symbology on the head-up glass.
func set_hud_visible(on: bool) -> void:
	if _displays and is_node_ready():
		_displays.set_hud_visible(on)

func _process(d: float) -> void:
	var s := state
	var k := 1.0 if _snap else 1.0 - exp(-ACT_SPEED * d)
	var slow := 1.0 if _snap else 1.0 - exp(-2.5 * d)
	_t += d
	_read_wheels(s, d, k)
	_move_surfaces(s, k, slow)
	_move_gear()
	_move_cockpit(s, k, slow)
	_light_timer -= d
	if _light_timer <= 0.0 or _snap:
		_light_timer = 0.5
		_update_night()
	_displays.update(s, d)
	_lights(s)
	_snap = false

# ---------- flight controls, nozzle ----------

func _turn(part: String, axis: Vector3, angle: float) -> void:
	_p[part].basis = Basis(axis, angle)

func _move_surfaces(s: JetState, k: float, slow: float) -> void:
	_roll = lerpf(_roll, s.stick.x, k)
	_pitch = lerpf(_pitch, s.stick.y, k)
	_yaw = lerpf(_yaw, s.rudder, k)
	_flap = lerpf(_flap, s.flaps, slow)
	_brake = lerpf(_brake, s.airbrake, slow)
	var lef := -2.0 if s.on_ground else clampf(s.aoa * 1.35 - 9.0 * s.mach * s.mach, -2.0, 25.0)
	_lef = lerpf(_lef, maxf(lef, s.flaps * 15.0), slow)
	# Hinge lines from the model. Positive angle = trailing edge up, or leading edge down.
	var f := deg_to_rad(-20.0) * _flap
	var r := deg_to_rad(20.0) * _roll
	_turn("Flaperon_L", Vector3(-0.9756, 0, 0.2196), clampf(f - r, -0.40, 0.40))
	_turn("Flaperon_R", Vector3(-0.9756, 0, -0.2196), clampf(f + r, -0.40, 0.40))
	_turn("LEF_L", Vector3(-0.8079, 0, 0.5893), deg_to_rad(_lef))
	_turn("LEF_R", Vector3(-0.8079, 0, -0.5893), deg_to_rad(_lef))
	var p := deg_to_rad(17.0 * _pitch + (0.0 if s.on_ground else -clampf(s.aoa, -5.0, 20.0) * 0.18))
	var q := deg_to_rad(5.0) * _roll
	_turn("Stab_L", Vector3(-0.9867, -0.1626, 0), p - q)
	_turn("Stab_R", Vector3(-0.9867, 0.1626, 0), p + q)
	_turn("Rudder", Vector3(0, 0.9088, 0.4173), deg_to_rad(28.0) * _yaw)
	var b := deg_to_rad(52.0) * _brake
	for side: String in ["L", "R"]:
		_turn("BrakeUpper_" + side, Vector3.RIGHT, -b)
		_turn("BrakeLower_" + side, Vector3.RIGHT, b)
	# Wide open at idle on the ground, tight at full dry power, open again in afterburner.
	var idle := 1.0 - smoothstep(0.35, 0.8, s.engine_rpm)
	_nozzle = lerpf(_nozzle, maxf(s.afterburner, idle * (0.75 if s.on_ground else 0.35)), slow)
	_heat = lerpf(_heat, clampf(0.10 * s.engine_rpm + 0.9 * s.afterburner, 0.0, 1.0), slow)
	_p.Nozzle.set_instance_shader_parameter("open", lerpf(-0.085, 0.045, _nozzle))
	_p.Nozzle.set_instance_shader_parameter("heat", _heat)

# ---------- landing gear ----------

func _read_wheels(s: JetState, d: float, k: float) -> void:
	var speed := 0.0
	var strut := Vector3.ZERO
	var steer := 0.0
	var j: Node = Game.jet
	if j and j.get("state") == s:
		var v: Variant = j.get("strut")
		if v is Vector3: strut = v
		v = j.get("wheel_speed")
		if v != null: speed = v
		elif s.on_ground: speed = s.airspeed
		v = j.get("steer")
		if v != null: steer = v
	_strut = _strut.lerp(strut, 1.0 if _snap else 1.0 - exp(-25.0 * d))
	_steer = lerpf(_steer, steer, k)
	# Wheels keep turning for a while after take-off.
	_wheel_speed = speed if s.on_ground else _wheel_speed * exp(-0.5 * d)
	_spin = fposmod(_spin - _wheel_speed / 0.34 * d, TAU * 23.0)
	_gear = clampf(s.gear, 0.0, 1.0)

static func _ease(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _frame(u: Vector3, a: Vector3) -> Basis:
	var y := (a - u * a.dot(u)).normalized()
	return Basis(u, y, u.cross(y))

## Rotation that turns direction pair (u0, a0) into (u1, a1).
static func _between(u0: Vector3, a0: Vector3, u1: Vector3, a1: Vector3) -> Quaternion:
	return (_frame(u1, a1) * _frame(u0, a0).inverse()).get_rotation_quaternion()

## Rod pinned at p0 whose far end moved from q0 to q.
static func _rod(p0: Vector3, q0: Vector3, q: Vector3) -> Transform3D:
	var a := q0 - p0; var b := q - p0
	var u := a.normalized(); var s := b.length() / a.length() - 1.0
	var st := Basis(Vector3.RIGHT + u * (u.x * s), Vector3.UP + u * (u.y * s), Vector3.BACK + u * (u.z * s))
	return Transform3D(Basis(Quaternion(u, b.normalized())) * st, p0)

const M_T0 := Vector3(-0.42, -0.79, 0.35);  const M_T1 := Vector3(-0.36, -0.80, 0.76)
const M_K0 := Vector3(-0.95, -1.618, 0.35); const M_K1 := Vector3(-0.30, -0.78, 0.05)
const M_WHEEL := Vector3(-0.23, 0, 0)
const N_T := Vector3(0, -1.155, -3.285)
const N_F0 := Vector3(0, -1.575, -3.352); const N_F1 := Vector3(0, -1.182, -2.97)
const N_WHEEL := Vector3(0, -0.151, 0.302)

static func _flip(t: Transform3D) -> Transform3D:
	var b := t.basis
	return Transform3D(Basis(b.x * Vector3(1, -1, -1), b.y * Vector3(-1, 1, 1), b.z * Vector3(-1, 1, 1)), t.origin * Vector3(-1, 1, 1))

func _set_pair(part: String, l: Transform3D, right: bool) -> void:
	_p[part + ("R" if right else "L")].transform = _flip(l) if right else l

func _move_gear() -> void:
	var now := Vector4(_gear, _strut.x + _strut.y * 7.0 + _strut.z * 49.0, _spin, _steer)
	if now.is_equal_approx(_gear_drawn):
		return
	_gear_drawn = now
	var out := _gear > 0.002
	for n: String in ["Bays", "LegL", "LegR", "LowL", "LowR", "AxleL", "AxleR", "DragL", "DragR", "SideL", "SideR", "ActL", "ActR", "WheelL", "WheelR", "LegN", "ForkN", "DragN", "WheelN"]:
		_p[n].visible = out
	var door := _ease(0.0, DOOR_PART, _gear)
	_p.Door_L.basis = Basis(Vector3(0, 0.0755, 0.9971), deg_to_rad(97.0) * door)
	_p.Door_R.basis = Basis(Vector3(0, 0.0755, 0.9971), deg_to_rad(-97.0) * door)
	_p.Door_N.basis = Basis(Vector3(0, -0.0093, 1.0).normalized(), deg_to_rad(96.0) * door)
	if not out:
		return
	var t := clampf((1.0 - _gear) / (1.0 - DOOR_PART), 0.0, 1.0)
	_main_gear(t, _strut.y, false)
	_main_gear(t, _strut.z, true)
	_nose_gear(t, _strut.x)

## Worked out for the left side; the right side is its mirror image.
func _main_gear(t: float, load_: float, right: bool) -> void:
	var u0 := (M_K0 - M_T0).normalized(); var u1 := (M_K1 - M_T1).normalized()
	var e := _ease(0.0, 1.0, t)
	var leg := Basis(Quaternion.IDENTITY.slerp(_between(u0, Vector3.BACK, u1, Vector3.DOWN), e))
	var top := M_T0.lerp(M_T1, _ease(0.35, 1.0, t))
	var length := lerpf(M_K0.distance_to(M_T0), M_K1.distance_to(M_T1), _ease(0.1, 0.8, t)) - load_ / 0.842 * (1.0 - e)
	var k := top + leg * u0 * length
	_set_pair("Leg", Transform3D(leg, top), right)
	_set_pair("Low", Transform3D(leg, k), right)
	var ax := Basis(Vector3.RIGHT, PI * 0.5 * e)
	_set_pair("Axle", Transform3D(ax, k), right)
	_set_pair("Wheel", Transform3D(Basis(Vector3.RIGHT, _spin).scaled(Vector3.ONE * lerpf(1.0, 0.9, _ease(0.5, 1.0, t))), k + M_WHEEL), right)
	var p := Vector3(-0.55, -1.12, 0.35)
	_set_pair("Drag", _rod(Vector3(-0.455, -0.735, -0.13), p, top + leg * (p - M_T0)), right)
	p = Vector3(-0.545, -0.99, 0.435)
	_set_pair("Act", _rod(Vector3(-0.50, -0.705, 0.90), p, top + leg * (p - M_T0)), right)
	p = Vector3(-0.865, -1.606, 0.35)
	_set_pair("Side", _rod(Vector3(-0.282, -0.845, 0.35), p, k + ax * (p - M_K0)), right)

func _nose_gear(t: float, load_: float) -> void:
	var u0 := (N_F0 - N_T).normalized(); var u1 := (N_F1 - N_T).normalized()
	var e := _ease(0.0, 1.0, t)
	var leg := Basis(Quaternion.IDENTITY.slerp(Quaternion(u0, u1), e))
	var f := N_T + leg * u0 * (lerpf(N_F0.distance_to(N_T), N_F1.distance_to(N_T), _ease(0.1, 0.8, t)) - load_ / 0.9875 * (1.0 - e))
	_p.LegN.transform = Transform3D(leg, N_T)
	# The fork turns flat on its way into the shallow bay under the intake duct.
	var q := Quaternion.IDENTITY.slerp(_between(N_WHEEL.normalized(), Vector3.RIGHT, Vector3.BACK, Vector3.UP), _ease(0.0, 0.95, t))
	var sq := _ease(0.55, 1.0, t)
	var fork := Basis(q) * Basis(-u0, _steer * (1.0 - e)) * Basis.from_scale(Vector3(lerpf(1.0, 0.55, sq), lerpf(1.0, 0.85, sq), lerpf(1.0, 0.85, sq)))
	_p.ForkN.transform = Transform3D(fork, f)
	_p.WheelN.transform = Transform3D(fork * Basis(Vector3.RIGHT, _spin * 1.478), f + fork * N_WHEEL)
	var p := Vector3(0, -1.314, -3.243)
	_p.DragN.transform = _rod(Vector3(0, -1.142, -2.64), p, N_T + leg * (p - N_T))
	_landing.position = N_T + leg * Vector3(-0.112, -0.18, -0.15)

# ---------- cockpit ----------

func _move_cockpit(s: JetState, k: float, slow: float) -> void:
	_canopy = lerpf(_canopy, s.canopy, 1.0 if _snap else k * 0.5)
	var open := Basis(Vector3.RIGHT, CANOPY_ANGLE * _canopy)
	_p.Canopy.basis = open
	_p.CanopyGlass.basis = open
	_throttle = lerpf(_throttle, s.throttle, k)
	# The grips move a little; the pilot's hands follow in the shader.
	_p.Stick.basis = Basis(Vector3.BACK, -0.10 * _roll) * Basis(Vector3.RIGHT, 0.10 * _pitch)
	var hand_r := Vector3(0.012 * _roll, 0.0, 0.012 * _pitch)
	var push := Vector3(0, 0, lerpf(0.045, -0.055, _throttle))
	_p.Throttle.position = Vector3(-0.305, 0.455, -4.74) + push
	_p.Pilot.set_instance_shader_parameter("hand_left", push)
	_p.Pilot.set_instance_shader_parameter("hand_right", hand_r)
	# The head leans into turns and sinks under g.
	var g := clampf(s.g_load - 1.0, -2.0, 8.0)
	_look = _look.lerp(Vector2(-0.42 * _roll, 0.10 * _pitch - 0.022 * g), slow)
	_p.Head.basis = Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y) * Basis(Vector3.BACK, 0.12 * _roll)
	_p.Head.position = Vector3(0, 0.80 - 0.003 * g, -4.20)

# ---------- lights ----------

func _update_night() -> void:
	if night_override >= 0.0:
		night = night_override
	else:
		var up := sin((float(Settings.get_value("time_of_day")) - 6.0) / 12.0 * PI)
		night = 1.0 - smoothstep(-0.02, 0.22, up)
	_displays.set_night(night)
	_flood.light_energy = lerpf(0.16, 0.05, night)
	var m := JetMaterials.get_material("jet_strips") as StandardMaterial3D
	m.emission_energy_multiplier = 1.6 * night
	(JetMaterials.get_material("jet_legends") as ShaderMaterial).set_shader_parameter("glow", lerpf(0.10, 0.55, night))

func _lights(s: JetState) -> void:
	var on := night * (0.0 if s.crashed else 1.0)
	for l: OmniLight3D in [_nav_l, _nav_r]:
		l.visible = on > 0.02
		l.light_energy = 0.9 * on
	# Double white flash every 1.3 s.
	var c := fmod(_t, 1.3)
	var flash := (c < 0.05 or (c > 0.14 and c < 0.19)) and s.engine_rpm > 0.05 and not s.crashed
	_strobe.visible = flash and on > 0.02
	_p.TailLight.set_instance_shader_parameter("energy", 60.0 if flash else 0.4)
	var lit := s.gear > 0.6 and s.engine_rpm > 0.05 and not s.crashed
	_landing.visible = lit and on > 0.02
	(_p.LegN as MeshInstance3D).set_instance_shader_parameter("energy", 14.0 if lit else 0.1)
