extends RefCounted
## One enemy. Plain numbers plus a node; combat.gd moves it.
const Ghost := preload("res://challenges/ghost.gd")
const KINDS := {
	"drone": {"name": "Drone", "air": true, "life": 2, "points": 150, "speed": 135.0, "g": 3.0, "size": 9.0},
	"interceptor": {"name": "Interceptor", "air": true, "life": 3, "points": 300, "speed": 200.0, "g": 5.0, "size": 10.0},
	"truck": {"name": "Truck", "air": false, "life": 2, "points": 100, "size": 9.0},
	"radar": {"name": "Radar site", "air": false, "life": 4, "points": 200, "size": 12.0},
	"bunker": {"name": "Bunker", "air": false, "life": 12, "points": 200, "size": 13.0},
	"launcher": {"name": "Missile site", "air": false, "life": 4, "points": 250, "size": 12.0},
}
var kind := ""
var name := ""
var air := false
var life := 1
var points := 0
var speed := 0.0
var pull := 3.0                    # hardest turn in g
var size := 9.0
var pos := Vector3.ZERO            # middle of the body
var vel := Vector3.ZERO
var home := Vector3.ZERO
var bank := 0.0
var wait := 6.0                    # seconds until it may fire
var phase := 0.0
var chased := false                # a missile is on its tail
var node: Node3D
var turning: Node3D

func setup(k: String, at: Vector3, parent: Node3D) -> void:
	kind = k
	var d: Dictionary = KINDS[k]
	name = d.name; air = d.air; life = d.life; points = d.points; size = d.size
	speed = d.get("speed", 0.0); pull = d.get("g", 3.0)
	pos = at; home = at
	node = Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)
	if air:
		var m := Ghost.shape(null)
		m.material_override = paint(Color(0.17, 0.18, 0.21) if k == "interceptor" else Color(0.62, 0.30, 0.12), 0.4)
		m.scale = Vector3.ONE * (1.05 if k == "interceptor" else 0.8)
		node.add_child(m)
		vel = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * speed
	else:
		_ground_model()
	place()

func place() -> void:
	if air:
		var f := vel.normalized()
		node.transform = Transform3D(Basis.looking_at(f).rotated(f, bank), pos)
	else:
		node.position = pos - Vector3.UP * 2.5

static var _paints := {}
static func paint(c: Color, metal := 0.1) -> StandardMaterial3D:
	if not _paints.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c; m.roughness = 0.62; m.metallic = metal
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paints[c] = m
	return _paints[c]

func _box(parent: Node3D, dims: Vector3, at: Vector3, c: Color, tilt := 0.0) -> Node3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = dims
	m.mesh = b; m.position = at; m.rotation.x = tilt; m.material_override = paint(c)
	parent.add_child(m)
	return m

func _tube(parent: Node3D, r: float, long: float, at: Vector3, turn: Vector3, c: Color) -> Node3D:
	var m := MeshInstance3D.new()
	var b := CylinderMesh.new(); b.top_radius = r; b.bottom_radius = r; b.height = long; b.radial_segments = 20
	m.mesh = b; m.position = at; m.rotation = turn; m.material_override = paint(c)
	parent.add_child(m)
	return m

func _wheels(n: int, step: float) -> void:
	for i in n:
		for x: float in [-1.3, 1.3]:
			_tube(node, 0.62, 0.5, Vector3(x, 0.62, (i - (n - 1) * 0.5) * step), Vector3(0, 0, PI * 0.5), Color(0.07, 0.07, 0.07))

func _ground_model() -> void:
	const OLIVE := Color(0.27, 0.28, 0.19); const DARK := Color(0.18, 0.19, 0.15); const PALE := Color(0.55, 0.52, 0.45)
	node.rotation.y = randf() * TAU
	match kind:
		"truck":
			_wheels(3, 2.3)
			_box(node, Vector3(2.5, 0.4, 7.6), Vector3(0, 1.2, 0), DARK)
			_box(node, Vector3(2.5, 1.9, 1.9), Vector3(0, 2.2, -2.8), OLIVE)
			_box(node, Vector3(2.6, 2.3, 5.0), Vector3(0, 2.6, 1.2), OLIVE)
			_box(node, Vector3(2.2, 0.7, 0.05), Vector3(0, 2.6, -3.77), Color(0.05, 0.07, 0.09))
		"radar":
			_box(node, Vector3(5, 3, 7), Vector3(0, 1.5, 0), OLIVE)
			_tube(node, 0.45, 5.0, Vector3(0, 5.2, 0), Vector3.ZERO, DARK)
			turning = Node3D.new(); turning.position = Vector3(0, 7.8, 0)
			node.add_child(turning)
			_box(turning, Vector3(9.0, 3.2, 0.35), Vector3(0, 0.6, -0.7), PALE, -0.18)
			_box(turning, Vector3(0.5, 0.5, 2.2), Vector3(0, 0.0, 0.5), DARK)
		"bunker":
			_box(node, Vector3(17, 3.6, 13), Vector3(0, 1.6, 0), PALE)
			_box(node, Vector3(12, 1.8, 9), Vector3(0, 4.2, 0), PALE)
			_box(node, Vector3(4.5, 2.6, 0.4), Vector3(0, 1.4, -6.5), DARK)
		"launcher":
			_wheels(4, 2.1)
			_box(node, Vector3(2.8, 0.6, 9.0), Vector3(0, 1.4, 0), DARK)
			_box(node, Vector3(2.7, 1.8, 1.9), Vector3(0, 2.4, -3.5), OLIVE)
			for x: float in [-0.75, 0.75]:
				for y: float in [0.0, 1.3]:
					_tube(node, 0.55, 6.2, Vector3(x, 3.4 + y, 1.3), Vector3(PI * 0.5 + 0.55, 0, 0), OLIVE)
