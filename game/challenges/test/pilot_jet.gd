extends Node3D
## The real flight model behind the same interface as flight/jet.gd, stepped by the tests instead of the engine.
var state := JetState.new()
var model: RefCounted = load("res://flight/flight_model.gd").new()
var hold := false
var controls_enabled := true
var last_touchdown := {}

func _init() -> void:
	model.assist = true; model.arcade = true      # what players get by default
	model.touchdown.connect(func(sink: float, q: float): last_touchdown = {"vertical_speed": sink, "quality": q, "position": model.pos, "airspeed": model.speed})

func reset(x: Transform3D, speed: float) -> void:
	hold = false
	controls_enabled = true
	model.reset(x, speed)
	write()

func step(dt: float) -> void:
	if not hold and not model.crashed:
		if not controls_enabled:
			model.stick = Vector2.ZERO
			model.aim_on = false
		model.step(dt)
	write()

func write() -> void:
	var s := state; var m := model
	transform = Transform3D(m.basis, m.pos)
	s.position = m.pos; s.basis = m.basis; s.velocity = m.vel; s.angular_velocity = m.omega
	s.airspeed = m.speed; s.mach = m.mach; s.altitude = m.pos.y; s.agl = m.pos.y - World.surface_at(m.pos.x, m.pos.z)
	s.vertical_speed = m.vel.y; s.g_load = m.g_load; s.gear = m.gear; s.on_ground = m.on_ground
	s.crashed = m.crashed; s.warning = m.warning; s.throttle = m.throttle
