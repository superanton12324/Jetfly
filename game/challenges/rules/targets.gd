extends "res://challenges/rules/rule.gd"
## Hit all practice boards with the cannon.
const Gun := preload("res://challenges/gun.gd")
const HITS := 2
const REACH := 10.0                # metres from the middle of a board that count as a hit
var gun: Node3D
var boards: Array[Dictionary] = []
var left := 0
var hits := 0
var fire := false                  # the test pilot sets this
var _dust: Array[Node] = []
var _next_dust := 0
var _tick := 0
var _owed := 0.0
var _pip: MeshInstance3D

func prepare() -> void:
	with_ghost = true
	with_guide = false
	var h: Dictionary = c.course
	var y: float = World.surface_at(h.start[0], h.start[1]) + h.start[2]
	start = Transform3D(Basis(Vector3.UP, -deg_to_rad(h.heading)), Vector3(h.start[0], y, h.start[1]))
	start_speed = c.speed
	gun = Gun.new()
	g.stage.add_child(gun)
	for t: Array in h.targets:
		_board(place(Vector2(t[0], t[1])))
	left = boards.size()
	g.total = left
	if ResourceLoader.exists("res://vfx/target_hit.tscn"):
		for i in 8:
			var d: Node3D = load("res://vfx/target_hit.tscn").instantiate()
			d.auto_free = false
			g.stage.add_child(d)
			_dust.append(d)
	_pip = Gun.pip()
	g.stage.add_child(_pip)
	_words()

func _words() -> void:
	g.objective = "Hit the targets with the cannon: %d left" % left
	g.progress = g.total - left

## Flattest dry spot near the wish, clear of landmarks.
static func place(w: Vector2) -> Vector3:
	var best := Vector3(w.x, World.surface_at(w.x, w.y), w.y); var low := 1e9
	for k in 60:
		var p := w + Vector2.from_angle(k * 2.4) * 130.0 * sqrt(k / 60.0)
		var free := World.water_level_at(p.x, p.y) == World.NO_WATER
		for o: Dictionary in Course.obstacles():
			free = free and p.distance_to(o.pos) > o.radius + 25.0
		var bump := (1.0 - World.normal_at(p.x, p.y, 16.0).y) * 400.0 + k * 0.02
		if free and bump < low:
			low = bump; best = Vector3(p.x, World.height_at(p.x, p.y), p.y)
	return best

static func _part(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = size
	m.mesh = b; m.position = pos; m.material_override = mat
	root.add_child(m)
	return m

func _board(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = p
	g.stage.add_child(root)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.31, 0.30); steel.roughness = 0.7; steel.metallic = 0.4
	var face := ShaderMaterial.new()
	face.shader = load("res://challenges/board.gdshader")
	var swing := Node3D.new()              # tips over when it is shot down
	swing.position.y = 1.2
	root.add_child(swing)
	_part(swing, Vector3(11, 11, 0.25), Vector3(0, 5.5, 0), face)
	for x: float in [-4.2, 4.2]:
		_part(swing, Vector3(0.3, 10.6, 0.3), Vector3(x, 5.2, -0.35), steel)
		var leg := _part(root, Vector3(0.25, 9.0, 0.25), Vector3(x, 3.6, -3.2), steel)
		leg.rotation.x = 0.75
	_part(root, Vector3(10.5, 0.5, 7.0), Vector3(0, 0.1, -2.0), steel)
	swing.rotation.x = -0.22               # leans back, facing up towards the jet
	var ring := Ring.new()
	g.stage.add_child(ring)
	ring.setup(p + Vector3.UP * 0.6, Vector3.DOWN, 15.0)
	ring.show_after()
	boards.append({"pos": p + Vector3(0, 6.6, -1.0), "root": root, "swing": swing, "ring": ring, "life": HITS})

## Flash, sparks and dust of the effects module: size 1 for a strike, 3 when a board falls.
func _puff(p: Vector3, size := 1.0) -> void:
	if _dust.is_empty() or not g.stage.is_inside_tree():
		return
	var d: Node3D = _dust[_next_dust]
	_next_dust = (_next_dust + 1) % _dust.size()
	d.global_position = p
	d.play(size)

func _hit(a: Vector3, b: Vector3) -> bool:
	for t in boards:
		if t.life <= 0 or absf(a.x - t.pos.x) > 80.0 or absf(a.z - t.pos.z) > 80.0:
			continue
		if Geometry3D.get_closest_point_to_segment(t.pos, a, b).distance_to(t.pos) < REACH:
			hits += 1
			t.life -= 1
			_puff(t.pos)
			if t.life == 0:
				_down(t)
			return true
	return false

func _down(t: Dictionary) -> void:
	left -= 1
	t.ring.passed()
	_puff(t.pos - Vector3.UP * 3.0, 3.0)
	if g.stage.is_inside_tree():
		var tw: Tween = t.root.create_tween()
		tw.tween_property(t.swing, "rotation:x", -1.5, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var d: String = g.split(g.total - left - 1, g.total)
	g.target_hit.emit(left)
	g.say("Hit   %d left%s" % [left, "" if d == "" else "   " + d], 1.6)
	_words()

func tick(dt: float, s: JetState, _from: Vector3) -> void:
	var want: bool = fire or (not g.manual and Input.is_action_pressed("fire"))
	_owed += dt
	_tick += 1
	if _tick % 2 == 0:
		var near := 0
		gun.step(_owed, s, want, _hit, func(p: Vector3):
			near += 1
			if gun.shots % 4 == 0: _puff(p, 0.7))
		_owed = 0.0
	if _tick % 4 == 0:
		gun.predict(s)
		g.has_aim = gun.has_aim and gun.aim_point.distance_to(s.position) < 4500.0
		g.aim_point = gun.aim_point
		var best := 1e9
		g.has_next = left > 0
		for t in boards:
			if t.life <= 0:
				continue
			var to: Vector3 = t.pos - s.position
			# Prefer what lies ahead.
			var cost := to.length() * (1.6 - to.normalized().dot(s.velocity.normalized()))
			if cost < best:
				best = cost
				g.next_point = t.pos
	if left == 0:
		g.finish(g.time, [{"label": "Targets hit", "value": "%d of %d" % [g.total, g.total]}, {"label": "Shots fired", "value": str(gun.shots)},
			{"label": "Accuracy", "value": "%d %%" % roundi(100.0 * hits / maxf(gun.shots, 1.0))}])

func frame(_dt: float) -> void:
	gun.draw()
	_pip.visible = g.has_aim and g.phase == g.RUN
	if _pip.visible:
		_pip.position = g.aim_point
