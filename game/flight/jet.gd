extends Node3D
## The player's jet: input, flight model, collisions with buildings, state for other modules.
## Interface: state, reset(xform, speed), hold, controls_enabled, last_touchdown, aim_active,
## aim_dir, strut, wheel_speed, steer, model, pilot, camera_rig.

signal crashed(pos: Vector3, speed: float)
signal touched_down(vertical_speed: float, quality: float)   # quality 0..1, 1 = perfect
signal took_off()
signal aircraft_changed(id: StringName)

const FlightModel := preload("res://flight/flight_model.gd")
const Pilot := preload("res://flight/pilot.gd")
const CameraRig := preload("res://flight/camera_rig.gd")
const Trees := preload("res://vegetation/tree_query.gd")
const STEP := 1.0 / 120.0

var state := JetState.new()
var model: RefCounted = FlightModel.new()
var craft: PlaneSpec              # which aircraft this is, see fleet/
var pilot: Node = Pilot.new()
var camera_rig: Node = CameraRig.new()
var visual: Node3D
var vfx: Node
var hold := false                 # true freezes the jet, for a countdown
var controls_enabled := true
var last_touchdown := {}
var strut := Vector3.ZERO         # metres of compression: nose, left, right
var wheel_speed := 0.0
var steer := 0.0
var aim_active: bool:
	get: return pilot.aim_active
var aim_dir: Vector3:
	get: return pilot.aim_dir

var _slow := 0.0                  # real seconds left of slow motion
var _ray := PhysicsRayQueryParameters3D.new()
var _last_nose := Vector3.ZERO
var _tree_clock := 0

func _ready() -> void:
	pilot.name = "Pilot"
	add_child(pilot)
	camera_rig.name = "CameraRig"
	camera_rig.jet = self
	add_child(camera_rig)
	if ResourceLoader.exists("res://vfx/jet_vfx.tscn"):
		vfx = load("res://vfx/jet_vfx.tscn").instantiate()
		add_child(vfx)
	model.crash.connect(_on_crash)
	model.touchdown.connect(_on_touchdown)
	model.liftoff.connect(func(): took_off.emit())
	camera_rig.mode_changed.connect(_on_camera_mode)
	set_aircraft(Fleet.flown())
	if vfx: vfx.bind(state)
	Settings.changed.connect(func(_k, _v): model.assist = Settings.get_value("assist"); model.arcade = model.assist)
	model.assist = Settings.get_value("assist"); model.arcade = model.assist
	Game.mode_changed.connect(_on_mode)
	Game.pause_changed.connect(_on_pause)
	Game.register_jet(self)
	_on_mode(Game.mode)

## Changes the aircraft on the spot: picture, flight model, cameras, effects. Call reset() or change_to() for a clean start.
func set_aircraft(id: StringName) -> void:
	if craft and craft.id == id:
		return
	craft = Fleet.get_plane(id)
	if visual:
		remove_child(visual)
		visual.queue_free()
	model.set_plane(craft)
	camera_rig.craft = craft
	camera_rig.set_eye(craft.eye)
	_add_visual()
	if vfx:
		vfx.set_plane(craft)
	_on_camera_mode(camera_rig.mode)
	aircraft_changed.emit(id)

## From the pause menu: another aircraft in the same place, going on in the same direction.
func change_to(id: StringName) -> void:
	set_aircraft(id)
	var p: Vector3 = model.pos
	var ground := World.surface_at(p.x, p.z)
	var wet := ground > World.height_at(p.x, p.z) + 0.05
	var way: Vector3 = -model.basis.z
	var flat := Basis(Vector3.UP, atan2(-way.x, -way.z))
	if (model.on_ground or model.crashed) and not wet:
		reset(Transform3D(flat, p), 0.0)
	else:
		p.y = maxf(p.y, ground + 250.0)
		reset(Transform3D(flat, p), 190.0)

func _add_visual() -> void:
	visual = Fleet.make_visual(craft.id)
	add_child(visual)
	if visual.has_method("bind"):
		visual.bind(state)
	var names := ["WheelNose", "WheelL", "WheelR"]
	for i in 3:
		var n := _marker(names[i])
		if n:
			model.wheels[i] = _local(n)
	var eye := _marker("PilotEye")
	if eye:
		camera_rig.set_eye(_local(eye))

## Only markers count: meshes may share their names.
func _marker(n: String) -> Node3D:
	var found := visual.find_children(n, "Marker3D", true, false)
	return found[0] if not found.is_empty() else null

## Position of a marker relative to the jet, whatever it is nested in.
func _local(n: Node3D) -> Vector3:
	var x := n.transform
	var p := n.get_parent()
	while p != self and p is Node3D:
		x = p.transform * x
		p = p.get_parent()
	return x.origin

func reset(xform: Transform3D, speed: float) -> void:
	hold = false
	controls_enabled = true
	_slow = 0.0
	Engine.time_scale = 1.0
	state.crashed = false
	model.assist = Settings.get_value("assist"); model.arcade = model.assist
	# Start speeds are written for the light fighter; the others fly in slower or faster
	model.reset(xform, speed * craft.v_cruise / 190.0 if speed > 40.0 else speed)
	global_transform = Transform3D(model.basis, model.pos)
	reset_physics_interpolation()
	_last_nose = to_global(Vector3(0, 0, -craft.nose))
	pilot.reset(model.vel.normalized() if speed > 20.0 else -model.basis.z)
	_write_state()
	visual.visible = true
	camera_rig.snap()

func _on_mode(mode: int) -> void:
	Engine.time_scale = 1.0
	_slow = 0.0
	var playing := mode != Game.Mode.MENU
	visible = playing
	set_physics_process(playing)
	pilot.set_process_unhandled_input(playing)
	if playing:
		set_aircraft(Fleet.flown())
		if mode == Game.Mode.FREE_ROAM:
			reset(Game.spawn_transform(Game.spawn), Game.SPAWNS[Game.spawn].speed)
		else:
			camera_rig.snap()
		if not (Shot.args.has("cam") and Shot.active):
			camera_rig.camera.make_current()
		_capture_mouse()
	else:
		model.throttle = 0.0
		model.rpm = 0.0
		model.ab = 0.0
		model.vel = Vector3.ZERO
		model.warning = ""
		state.crashed = false
		_write_state()
		_menu_camera.call_deferred()

## The menu has its own camera. Only without one does the slow circle over the base take over.
func _menu_camera() -> void:
	var c := get_viewport().get_camera_3d()
	if Game.mode == Game.Mode.MENU and (c == null or c == camera_rig.camera) and not Shot.args.has("cam"):
		camera_rig.set_mode(&"orbit")
		camera_rig.camera.make_current()

func _on_pause(paused: bool) -> void:
	if paused:
		_slow = 0.0
		Engine.time_scale = 1.0
	else:
		_capture_mouse()

func _capture_mouse() -> void:
	if Game.mode != Game.Mode.MENU and not Shot.active and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if Game.mode == Game.Mode.MENU or e.is_echo():
		return
	if e.is_action_pressed("restart"):
		Game.restart()
		return
	if model.crashed:
		return
	if e.is_action_pressed("camera_next"):
		camera_rig.next()
	if not controls_enabled:
		return
	if e.is_action_pressed("gear"):
		model.set_gear(not model.gear_down)
	elif e.is_action_pressed("flaps"):
		model.toggle_flaps()
	elif e.is_action_pressed("afterburner"):
		if not model.arcade: pilot.toggle_afterburner(model)

func _process(dt: float) -> void:
	if not visible:
		return
	if _slow > 0.0:
		# Slow motion after a crash: time creeps, then runs up to normal again
		_slow -= dt / maxf(Engine.time_scale, 0.05)
		Engine.time_scale = lerpf(1.0, 0.18, smoothstep(0.0, 1.6, _slow)) if _slow > 0.0 else 1.0
	pilot.update_view(dt, model.vel.normalized() if model.speed > 20.0 else -model.basis.z)

func _physics_process(_dt: float) -> void:
	if model.crashed:
		return
	if hold:
		_write_state()
		return
	if controls_enabled:
		pilot.fly(STEP, model)
	else:
		model.stick = Vector2.ZERO
		model.rudder = 0.0
		model.aim_on = false
	model.step(STEP)
	if not model.crashed:
		_check_buildings()
	if not model.crashed:
		_check_trees()
	global_transform = Transform3D(model.basis, model.pos)
	strut = model.strut
	steer = model.steer
	wheel_speed = model.vel.dot(-model.basis.z) if model.on_ground else move_toward(wheel_speed, 0.0, STEP * 12.0)
	_write_state()

## Rays through the fuselage, the wings and the fin find StaticBody3D of the base and landmarks.
func _check_buildings() -> void:
	var b: Basis = model.basis
	var p: Vector3 = model.pos
	var nose := p - b.z * craft.nose
	if not _cast(_last_nose, nose):
		for i in range(0, craft.rays.size(), 2):
			if _cast(p + b * craft.rays[i], p + b * craft.rays[i + 1]):
				break
	_last_nose = nose

## Fuselage and both wings against trees, 40 times a second. A little forgiving at the wing tips.
func _check_trees() -> void:
	_tree_clock = (_tree_clock + 1) % 3
	if _tree_clock != 0 or model.on_ground or model.agl > 50.0:
		return
	var side: Vector3 = model.basis.x * craft.tree_side
	for p: Vector3 in [model.pos, model.pos - side, model.pos + side]:
		if Trees.hit(p, craft.tree_size):
			model.hit_something("tree")
			return

func _cast(a: Vector3, b: Vector3) -> bool:
	_ray.from = a
	_ray.to = b
	_ray.hit_from_inside = false
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return false
	# A flat floor at ground level is the runway or apron: the wheels handle that
	if hit.normal.y > 0.8 and hit.position.y < World.height_at(hit.position.x, hit.position.z) + 0.6:
		return false
	model.hit_something()
	return true

func _on_crash(pos: Vector3, speed: float) -> void:
	_write_state()
	camera_rig.set_mode(&"crash")
	visual.visible = false
	_slow = 3.2
	Engine.time_scale = 0.18
	crashed.emit(pos, speed)

func _on_touchdown(sink: float, quality: float) -> void:
	last_touchdown = {"vertical_speed": sink, "quality": quality, "position": model.pos,
		"bank": rad_to_deg(model.bank), "airspeed": model.speed}
	camera_rig.jolt(clampf(sink * 0.3, 0.1, 1.5))
	touched_down.emit(sink, quality)

func _on_camera_mode(m: StringName) -> void:
	if visual and visual.has_method("set_cockpit_view"):
		visual.set_cockpit_view(m == &"cockpit")

func _write_state() -> void:
	var s := state
	var m := model
	var b: Basis = m.basis
	s.position = m.pos
	s.basis = b
	s.velocity = m.vel
	s.angular_velocity = m.omega
	s.airspeed = m.speed
	s.mach = m.mach
	s.altitude = m.pos.y
	s.agl = m.agl
	s.vertical_speed = m.vel.y
	s.g_load = m.g_load
	s.aoa = rad_to_deg(m.alpha)
	s.sideslip = rad_to_deg(m.beta)
	s.heading = fposmod(rad_to_deg(atan2(-b.z.x, b.z.z)), 360.0)
	s.pitch = rad_to_deg(asin(clampf(-b.z.y, -1.0, 1.0)))
	var level := (-b.z).cross(Vector3.UP)
	if level.length() > 0.02:
		level = level.normalized()
		s.roll = rad_to_deg(atan2(b.y.dot(level), b.y.dot(level.cross(-b.z))))
	s.throttle = m.throttle
	s.engine_rpm = m.rpm
	s.afterburner = m.ab
	s.stick = m.stick_out
	s.rudder = m.rudder
	s.gear = m.gear
	s.flaps = m.flaps
	s.airbrake = m.airbrake
	s.wheel_brake = m.brake if m.on_ground else 0.0
	s.on_ground = m.on_ground
	s.crashed = m.crashed
	s.stalling = m.stalling
	s.warning = m.warning
