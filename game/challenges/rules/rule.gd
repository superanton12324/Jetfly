extends RefCounted
## Base for the rules of one challenge type.
const Course := preload("res://challenges/course.gd")
const Ring := preload("res://challenges/ring.gd")
var g: Node3D                     # the runner, challenges.gd
var c := {}
var start := Transform3D.IDENTITY
var start_speed := 200.0
var with_ghost := false
var with_guide := true

func prepare() -> void: pass
func countdown(_dt: float) -> void: pass
func tick(_dt: float, _s: JetState, _from: Vector3) -> void: pass
func frame(_dt: float) -> void: pass

## Where the flight from a to b goes through a plane. Empty if it does not. ahead = in the direction of the gate.
static func crossing(a: Vector3, b: Vector3, x: Transform3D) -> Dictionary:
	var n := -x.basis.z
	var da := (a - x.origin).dot(n); var db := (b - x.origin).dot(n)
	if (da < 0.0) == (db < 0.0):
		return {}
	var p := a.lerp(b, da / (da - db)) - x.origin
	return {"at": Vector2(p.dot(x.basis.x), p.dot(x.basis.y)), "ahead": da < 0.0, "part": da / (da - db)}

static func number(v: float, digits := 1) -> String:
	return String.num(v, digits)
