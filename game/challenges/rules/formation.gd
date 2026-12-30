extends "res://challenges/rules/rule.gd"
## Fly in the lit place behind and beside the leader. Every moment counts by how close you are.
const SLOT := Vector3(26, -4, 44)      # right, down, behind
const GOOD := 34.0                      # full marks inside this distance (metres)
const FAR := 220.0                      # nothing beyond this
const WARM_UP := 6.0
var course: RefCounted
var state := JetState.new()
var leader: Node3D
var slot: Node3D
var went := 0.0
var pace := 185.0
var sum := 0.0
var counted := 0.0
var inside := 0.0
var _bank := 0.0

func prepare() -> void:
	with_guide = false
	course = Course.from_hints(c)
	for p in course.check():
		push_warning("challenges: %s: %s" % [c.id, p])
	pace = c.speed
	# Straight behind the lit place, so that the first seconds are calm.
	start = course.start.translated_local(Vector3(SLOT.x, SLOT.y, 0.0))
	start_speed = pace
	leader = Node3D.new()
	leader.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.stage.add_child(leader)
	leader.add_child(_body())
	slot = Ring.new()
	g.stage.add_child(slot)
	slot.setup(Vector3.ZERO, Vector3.FORWARD, 11.0)
	slot.show_next()
	went = 150.0 - pace * g.FLY_IN
	_move(0.0, pace)
	g.show_time = false
	g.total = 100
	g.has_next = true
	g.objective = "Stay in the glowing slot"

func _body() -> Node3D:
	if ResourceLoader.exists("res://jet/jet_visual.tscn"):
		var v: Node3D = load("res://jet/jet_visual.tscn").instantiate()
		if v.has_method("bind"):
			v.bind(state)
		return v
	var m: MeshInstance3D = load("res://challenges/ghost.gd").shape(null)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.49, 0.53); mat.roughness = 0.45; mat.metallic = 0.3
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	return m

func _on_line(s: float) -> Vector3:
	var l: PackedVector3Array = course.line
	if s < 0.0:
		return l[0] + (l[1] - l[0]).normalized() * s
	var i := clampi(int(s / Course.DS), 0, l.size() - 2)
	return l[i].cubic_interpolate(l[i + 1], l[maxi(i - 1, 0)], l[mini(i + 2, l.size() - 1)], clampf(s / Course.DS - i, 0.0, 1.0))

func _move(dt: float, v: float) -> void:
	went += v * dt
	var p := _on_line(went)
	var dir := (_on_line(went + 40.0) - _on_line(went - 20.0)).normalized()
	var bend := (_on_line(went + 160.0) - 2.0 * _on_line(went + 40.0) + _on_line(went - 80.0)) / (120.0 * 120.0)
	var pull := bend * v * v + Vector3.UP * 9.81
	var side := dir.cross(Vector3.UP).normalized()
	_bank = lerpf(_bank, atan2(pull.dot(side), pull.dot(side.cross(dir))), minf(dt * 2.0, 1.0))
	var b := Basis.looking_at(dir).rotated(dir, _bank)
	state.velocity = (p - state.position) / dt if dt > 0.0 else dir * v
	state.position = p
	state.basis = b.rotated(b.x, deg_to_rad(3.0))
	state.airspeed = v; state.mach = v / 335.0; state.altitude = p.y
	state.agl = p.y - World.surface_at(p.x, p.z)
	state.g_load = pull.length() / 9.81; state.aoa = 3.0 + state.g_load
	state.throttle = 0.7; state.engine_rpm = 0.75; state.gear = 0.0; state.on_ground = false
	leader.transform = Transform3D(state.basis, p)
	slot.transform = Transform3D(b, p + b * SLOT)
	g.next_point = slot.position

func countdown(dt: float) -> void:
	_move(dt, pace)

func tick(dt: float, s: JetState, _from: Vector3) -> void:
	var off := s.position.distance_to(slot.position)
	var behind := (leader.position - s.position).dot(state.velocity.normalized())
	# The leader waits a little for someone who has fallen behind.
	var want := pace * (1.0 - 0.28 * smoothstep(250.0, 900.0, behind))
	state.airspeed = move_toward(state.airspeed, want, dt * 9.0)
	_move(dt, state.airspeed)
	if s.position.distance_to(leader.position) < 8.0:
		g.fail("You hit the leader")
		return
	if g.time > WARM_UP or off < GOOD:
		counted += dt
		sum += dt * clampf((FAR - off) / (FAR - GOOD), 0.0, 1.0)
		if off < GOOD * 1.5:
			inside += dt
		g.score = roundi(100.0 * sum / counted)
		g.progress = g.score
	if g.message == "" and g.time > WARM_UP:
		if off > 600.0:
			g.say("Catch up with the leader", 1.0)
		elif off < GOOD:
			g.say("Nice, stay there", 0.4)
	if went > course.length() - 300.0:
		g.finish(100.0 * sum / maxf(counted, 1.0), [{"label": "Time in the slot", "value": "%d s" % roundi(inside)},
			{"label": "Flown with the leader", "value": number(course.length() / 1000.0) + " km"}])

