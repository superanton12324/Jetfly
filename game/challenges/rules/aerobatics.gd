extends "res://challenges/rules/rule.gd"
## Four figures in order, each worth up to 250 points. A lit line with a small jet shows the next one.
const Figures := preload("res://challenges/figures.gd")
const Ghost := preload("res://challenges/ghost.gd")
var watch := Figures.new()
var list: Array = []
var at := 0
var marks := []
var _line: MeshInstance3D
var _demo: Node3D
var _poses: Array[Transform3D] = []
var _mat := ShaderMaterial.new()
var _t := 0.0
var _best := -1.0
var _wait := 0.0
var _on := false

func prepare() -> void:
	with_guide = false
	var h: Dictionary = c.course
	list = h.figures
	start = Transform3D(Basis(Vector3.UP, -deg_to_rad(h.heading)), Vector3(h.start[0], World.surface_at(h.start[0], h.start[1]) + h.start[2], h.start[1]))
	start_speed = c.speed
	_line = MeshInstance3D.new()
	_mat.shader = load("res://challenges/ring.gdshader")
	_mat.set_shader_parameter("tint", Ring.NEXT)
	_line.material_override = _mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.stage.add_child(_line)
	_demo = Node3D.new()
	_demo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var body := Ghost.shape(load("res://challenges/ghost.gdshader"))
	body.scale = Vector3.ONE * 2.5
	_demo.add_child(body)
	g.stage.add_child(_demo)
	g.total = list.size()
	g.show_time = false
	watch.reset(start.basis)
	_words()
	_show(start)

func _words() -> void:
	g.progress = at
	g.objective = "%s: %s" % [Figures.NAMES[list[at]], Figures.HOW[list[at]]]

## Draws the figure in front of the jet, level and along its heading.
func _show(x: Transform3D) -> void:
	_poses = Figures.poses(list[at])
	var f := -x.basis.z
	f = Vector3(f.x, 0, f.z).normalized() if Vector2(f.x, f.z).length() > 0.1 else Vector3.FORWARD
	var p := PackedVector3Array()
	for q in _poses:
		p.append(q.origin)
	_line.mesh = Ring.tube_mesh(p, 0.55, false)
	_line.transform = Transform3D(Basis.looking_at(f), x.origin + f * 250.0 + f.cross(Vector3.UP) * 110.0 + Vector3.UP * 30.0)
	_t = 0.0
	_on = true
	g.has_next = true
	g.next_point = _line.transform * p[5]

func tick(dt: float, s: JetState, _from: Vector3) -> void:
	if s.agl < 120.0 and g.message == "":
		g.say("Too low, pull up", 1.0)
	if not _on:
		# Show the next figure once the jet is level again.
		_wait -= dt
		if _wait <= 0.0 and absf(s.velocity.normalized().y) < 0.3 and s.basis.y.y > 0.85:
			_show(Transform3D(s.basis, s.position))
			watch.reset(s.basis)
		return
	var ahead := (s.position - _line.transform * _poses[-1].origin).length()
	if ahead > 5500.0 and _best < 0.0:
		_show(Transform3D(s.basis, s.position))     # it has been left far behind: draw it again
	if watch.add(dt, s):
		var q := watch.judge(list[at])
		if q > _best:
			_best = q
			if _wait <= 0.0:
				_wait = 0.9                              # a moment to level out nicely
	if _best >= 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_done()

func _done() -> void:
	var pts := roundi(_best * 250.0)
	marks.append(pts)
	g.score += pts
	g.split(at, list.size())
	g.say("%s: %d of 250 points" % [Figures.NAMES[list[at]], pts], 2.6)
	at += 1
	_best = -1.0
	_on = false
	_wait = 1.2
	g.has_next = false
	g.progress = at
	if at >= list.size():
		var d := []
		for i in list.size():
			d.append({"label": Figures.NAMES[list[i]], "value": "%d of 250" % marks[i]})
		g.finish(g.score, d)
	else:
		_words()

func frame(dt: float) -> void:
	_mat.set_shader_parameter("glow", move_toward(_mat.get_shader_parameter("glow") if _mat.get_shader_parameter("glow") != null else 0.0, 0.8 if _on and g.phase != g.DONE else 0.0, dt * 1.6))
	_demo.visible = _on
	if _on and not _poses.is_empty():
		_t = fmod(_t + dt * 9.0, _poses.size() + 12.0)
		var i := clampf(_t, 0.0, _poses.size() - 1.001)
		_demo.transform = _line.transform * _poses[int(i)].interpolate_with(_poses[int(i) + 1], fmod(i, 1.0))
