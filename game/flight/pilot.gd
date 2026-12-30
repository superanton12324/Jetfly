extends Node
## Reads keyboard, mouse and gamepad and turns them into smooth commands for the flight model.
## Mouse flight: the mouse moves a direction in the world (aim_dir) and the instructor in the
## flight model flies there. Stick keys take over at once; the next mouse movement gives it back.

const Controls := preload("res://flight/controls.gd")
const MOUSE_RATE := 0.0019        # radians per pixel at sensitivity 1
const MAX_AIM_PITCH := 1.48

var aim_active := false
var aim_dir := Vector3.FORWARD
var stick := Vector2.ZERO
var look := Vector2.ZERO          # free look: yaw right, pitch up (radians)
var looking_back := false
var free_looking := false
var zoom := 1.0                   # the camera sets this so aiming slows down when zoomed in
var test_mouse := false           # the play test sends motion events without a captured mouse

var _ramp := Vector2.ZERO         # keyboard position before the response curve
var _turn := 0.0                   # turn keys, eased
var _rudder := 0.0
var _mouse := Vector2.ZERO
var _mouse_total := 0.0
var _full_time := 0.0
var _wheel := 0.0
var _push := 0.0                  # what is left of a turn of the mouse wheel, in seconds

func _ready() -> void:
	Controls.ensure_actions()

func reset(dir: Vector3) -> void:
	aim_active = false
	aim_dir = dir
	stick = Vector2.ZERO
	look = Vector2.ZERO
	_ramp = Vector2.ZERO
	_rudder = 0.0
	_turn = 0.0
	_mouse = Vector2.ZERO
	_mouse_total = 0.0
	_full_time = 0.0
	_wheel = 0.0; _push = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or test_mouse:
			_mouse += e.screen_relative
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel += 0.05
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel -= 0.05
	elif e is InputEventPanGesture:       # two fingers on a trackpad
		_wheel -= e.delta.y * 0.02

func _axis(neg: StringName, pos: StringName) -> Vector2:
	# x = keyboard (-1, 0, 1), y = gamepad with dead zone
	var a := Input.get_action_strength(pos) - Input.get_action_strength(neg)
	return Vector2(signf(a), 0.0) if absf(a) >= 0.999 else Vector2(0.0, a)

## Mouse and look are read every frame so aiming never waits for a physics step.
func update_view(dt: float, path_dir: Vector3) -> void:
	var sens: float = Settings.get_value("sensitivity") * MOUSE_RATE * zoom
	var inv := -1.0 if Settings.get_value("invert_pitch") else 1.0
	var move := _mouse
	_mouse = Vector2.ZERO
	looking_back = Input.is_action_pressed("look_back")
	free_looking = Input.is_action_pressed("free_look")
	var pads := Input.get_connected_joypads()
	var pad_look := Vector2.ZERO
	if not pads.is_empty():
		pad_look = Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X), Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_Y))
		if pad_look.length() < 0.15:
			pad_look = Vector2.ZERO
	if free_looking:
		look += Vector2(move.x, -move.y) * sens * 1.6
		look = Vector2(clampf(look.x, -2.8, 2.8), clampf(look.y, -1.2, 1.35))
	elif pad_look != Vector2.ZERO:
		look = look.lerp(Vector2(pad_look.x * 2.6, -pad_look.y * 1.1), 1.0 - exp(-dt * 7.0))
	else:
		look = look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 8.0))
		if move != Vector2.ZERO and _turn == 0.0 and Settings.get_value("mouse_flight"):
			_mouse_total += move.length()
			if not aim_active and _mouse_total > 8.0 and stick.length() < 0.05:
				aim_active = true
				aim_dir = path_dir
			if aim_active:
				var yaw := atan2(aim_dir.x, -aim_dir.z) + move.x * sens
				var pitch := clampf(asin(clampf(aim_dir.y, -1.0, 1.0)) - move.y * inv * sens, -MAX_AIM_PITCH, MAX_AIM_PITCH)
				aim_dir = Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

## Called once per physics step, before the flight model.
func fly(dt: float, m: RefCounted) -> void:
	var sens: float = Settings.get_value("sensitivity")
	var inv := -1.0 if Settings.get_value("invert_pitch") else 1.0
	var kx := _axis("roll_left", "roll_right")
	var ky := _axis("pitch_down", "pitch_up")
	# Keys push a virtual stick: a tap gives a nudge, holding gives full travel in about half a second
	var keys := Vector2(kx.x, ky.x * inv)
	for i in 2:
		var rate := (6.5 if m.arcade else 3.4) * sens if keys[i] != 0.0 else 5.0
		if keys[i] * _ramp[i] < 0.0:
			rate = 7.0
		_ramp[i] = move_toward(_ramp[i], keys[i], dt * rate)
	var pad := Vector2(kx.y, ky.y * inv)
	var target := Vector2.ZERO
	for i in 2:
		target[i] = signf(_ramp[i]) * pow(absf(_ramp[i]), 1.35) + signf(pad[i]) * pow(absf(pad[i]), 1.7)
		target[i] = clampf(target[i], -1.0, 1.0)
	stick = stick.lerp(target, 1.0 - exp(-dt * 18.0))
	if target == Vector2.ZERO and stick.length() < 0.01:
		stick = Vector2.ZERO
	if stick.length() > 0.05 or not Settings.get_value("mouse_flight"):
		aim_active = false
		_mouse_total = 0.0
	if not aim_active:
		aim_dir = m.vel.normalized() if m.speed > 20.0 else -m.basis.z

	# Turn keys: the jet banks and pulls by itself. The mouse aim follows along, so it goes on from there.
	var kt := _axis("turn_left", "turn_right")
	_turn = move_toward(_turn, clampf(kt.x + kt.y, -1.0, 1.0), dt * 4.0)
	if aim_active and (_turn != 0.0 or m.turn_active):
		var flat: Vector3 = m.vel if m.speed > 20.0 else -m.basis.z
		var up: float = asin(clampf(aim_dir.y, -1.0, 1.0)) if m.on_ground else m.gamma
		var yaw := atan2(flat.x, -flat.z)
		aim_dir = Vector3(sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	m.turn = _turn
	if m.arcade and m.on_ground:
		m.turn *= clampf(1.0 - m.speed / 40.0, 0.1, 1.0)      # no tipping over at speed

	var kr := _axis("yaw_left", "yaw_right")
	_rudder = move_toward(_rudder, clampf(kr.x + kr.y, -1.0, 1.0), dt * 3.0)

	if not m.arcade:
		_throttle(dt, m)
	m.stick = stick
	m.rudder = _rudder * (clampf(1.0 - m.speed / 40.0, 0.1, 1.0) if m.arcade and m.on_ground else 1.0)      # nor with the rudder: Q held at 60 knots rolled the jet over
	m.brake = Input.get_action_strength("brake")
	if m.arcade:
		_easy_throttle(dt, m)
	m.aim_on = aim_active
	m.aim = aim_dir

## Hold to speed up, let go to cruise, hold the other key to slow down. The boost key, or full speed for a moment, lights the afterburner.
func _easy_throttle(dt: float, m: RefCounted) -> void:
	var up := Input.get_action_strength("throttle_up")
	var down := maxf(Input.get_action_strength("throttle_down"), Input.get_action_strength("brake"))
	_push = move_toward(clampf(_push + _wheel * 8.0, -1.5, 1.5), 0.0, dt)      # one notch is 0.4 s of the key
	if _push > 0.0: up = 1.0
	elif _push < 0.0: down = 1.0
	var boost := Input.is_action_pressed("afterburner")
	var goal := 1.0 if boost else 0.5 + 0.5 * up - 0.5 * down
	if m.on_ground and not boost:
		goal = up
	m.throttle = move_toward(m.throttle, goal, dt * 1.6)
	_full_time = _full_time + dt if up > 0.9 else 0.0
	m.afterburner_on = m.throttle > 0.98 and (boost or m.on_ground or _full_time > 1.5)
	m.brake = maxf(m.brake, down)
	_wheel = 0.0
	# The nose lifts by itself on the runway
	if m.on_ground and up > 0.5 and m.speed > m.k.v_rotate:
		m.stick.y = maxf(m.stick.y, 0.6)

func _throttle(dt: float, m: RefCounted) -> void:
	var up := Input.get_action_strength("throttle_up")
	var down := Input.get_action_strength("throttle_down")
	var before: float = m.throttle
	m.throttle = clampf(before + (up - down) * 0.5 * dt + _wheel, 0.0, 1.0)
	# At full throttle, pushing on for half a second lights the afterburner
	if before >= 1.0 and (up > 0.5 or _wheel > 0.0):
		_full_time += dt if _wheel <= 0.0 else 0.2
		if _full_time > 0.55:
			m.afterburner_on = true
	else:
		_full_time = 0.0
	if down > 0.1 or _wheel < 0.0:
		m.afterburner_on = false
	_wheel = 0.0

func toggle_afterburner(m: RefCounted) -> void:
	if m.afterburner_on:
		m.afterburner_on = false
	else:
		m.throttle = 1.0
		m.afterburner_on = true
