extends "res://challenges/combat/unit.gd"
## One target of the combat school. Same numbers as an enemy in Combat, but made of plywood; ways of flying in range.gd.
const Junk := preload("res://school/junk.gd")
## mid: height of the middle above the ground. flat: stands or floats. bomb: only bombs and missiles do real damage.
const SORTS := {
	"shed": {"name": "Garden Shed", "life": 3, "size": 9.0, "mid": 2.6, "flat": true},
	"beetle": {"name": "Plywood Beetle", "life": 3, "size": 9.0, "mid": 3.4, "flat": true},
	"silo": {"name": "Silo", "life": 14, "size": 13.0, "mid": 8.0, "flat": true},
	"barn": {"name": "Compost Barn", "life": 40, "size": 15.0, "mid": 5.0, "flat": true},
	"tank": {"name": "Target Tank", "life": 6, "size": 8.0, "mid": 1.8, "flat": true},
	"thrower": {"name": "Rocket Pipes", "life": 6, "size": 9.0, "mid": 3.0, "flat": true},
	"dish": {"name": "Colander Radar", "life": 6, "size": 11.0, "mid": 8.0, "flat": true},
	"hulk": {"name": "Old Coaster", "life": 24, "size": 26.0, "mid": 6.0, "flat": true},
	"tub": {"name": "Bathtub", "life": 3, "size": 9.0, "mid": 3.5, "flat": true},
	"drone": {"name": "Beetle Drone", "life": 3, "size": 10.0, "speed": 120.0, "g": 2.2},
	"ace": {"name": "The Colonel", "life": 9, "size": 11.0, "speed": 150.0, "g": 3.4, "scale": 1.25},
	"queen": {"name": "Beetle Queen", "life": 14, "size": 13.0, "speed": 165.0, "g": 3.6, "scale": 1.7},
	"flyer": {"name": "Flying Shed", "life": 6, "size": 12.0, "speed": 95.0, "g": 1.6},
	"bertha": {"name": "Big Bertha", "life": 26, "size": 24.0, "speed": 0.0, "g": 1.0},
}
var course := "circle"             # circle, line, cross, dodge, hunt, still
var mid := 0.0
var flat := false
var way := Vector3.FORWARD         # where a drone on a line is going
var side := 1.0
var next_shot := 5.0
var shoots := false

func setup(k: String, at: Vector3, parent: Node3D) -> void:
	kind = k
	var d: Dictionary = SORTS[k]
	name = d.name; life = d.life; points = 100; size = d.size; mid = d.get("mid", 0.0); flat = d.get("flat", false)
	air = not flat; speed = d.get("speed", 0.0); pull = d.get("g", 2.0)
	pos = at; home = at
	node = Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)
	if k == "dish":
		Junk.put(node, "dish_foot")
		turning = Node3D.new(); turning.position = Vector3(0, 9.6, 0); node.add_child(turning)
		Junk.put(turning, "dish")
	else:
		var m := Junk.put(node, {"ace": "queen"}.get(k, k), 14000.0 if not k in ["hulk", "bertha"] else 20000.0)
		m.scale = Vector3.ONE * float(d.get("scale", 1.0))
	if flat: node.rotation.y = randf() * TAU
	place()

func place() -> void:
	if flat: node.position = pos - Vector3.UP * mid
	elif speed < 1.0: node.position = pos
	else:
		var f := vel.normalized() if vel.length() > 1.0 else way
		node.transform = Transform3D(Basis.looking_at(f).rotated(f, bank), pos)
