extends Node3D
## Stand-in jet for tests: flies a wide, wavy circle and fills in JetState.
var state := JetState.new()
var t := 0.0
var centre := Vector3(0, 0, 0)
var radius := 3000.0

func _ready() -> void:
	Game.register_jet(self)
	Game.mode_changed.connect(func(_m): reset(Game.spawn_transform(Game.spawn), 200.0))
	var m := MeshInstance3D.new()
	m.mesh = PrismMesh.new()
	m.mesh.size = Vector3(10, 15, 1.5)
	m.rotation_degrees.x = -90
	add_child(m)

func reset(x: Transform3D, _speed: float) -> void:
	centre = x.origin + x.basis.x * radius
	t = 0.0

func _physics_process(d: float) -> void:
	t += d
	var w := 220.0 / radius
	var f := func(s: float) -> Vector3:
		var a := s * w + PI
		return centre + Vector3(cos(a) * radius, 700.0 + 200.0 * sin(s * 0.3), sin(a) * radius)
	var p: Vector3 = f.call(t); var q: Vector3 = f.call(t + 0.05)
	look_at_from_position(p, q, Vector3.UP.rotated((q - p).normalized(), 1.1 * 0.9))
	var s := state
	s.position = p; s.basis = global_basis; s.velocity = (q - p) / 0.05
	s.airspeed = s.velocity.length(); s.mach = s.airspeed / 330.0
	s.altitude = p.y; s.agl = p.y - World.surface_at(p.x, p.z); s.vertical_speed = s.velocity.y
	s.g_load = 2.0 + sin(t); s.aoa = 4.0 + 3.0 * sin(t); s.heading = fposmod(rad_to_deg(atan2(s.velocity.x, -s.velocity.z)), 360.0)
	s.pitch = rad_to_deg(asin(clampf(s.velocity.normalized().y, -1, 1))); s.roll = 50.0
	s.throttle = 0.5 + 0.5 * sin(t * 0.4); s.engine_rpm = s.throttle; s.afterburner = clampf(sin(t * 0.4) * 3.0 - 1.5, 0, 1)
	s.gear = clampf(sin(t * 0.25) * 2.0, 0, 1); s.airbrake = clampf(sin(t * 0.5 + 2.0) * 2.0 - 1.0, 0, 1)
	s.stick = Vector2(sin(t), cos(t * 0.7)); s.on_ground = false
