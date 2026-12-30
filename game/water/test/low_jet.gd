extends Node3D
## Flies straight and low over the lagoon to show wake and spray.
var state := JetState.new()
var from := Vector3(-14000, 11, -2500)
var dir := Vector3(0.2, 0, -1).normalized()
var t := 0.0

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = PrismMesh.new(); m.mesh.size = Vector3(10, 15, 1.5); m.rotation_degrees.x = -90
	add_child(m)

func reset(_x: Transform3D, _s: float) -> void: pass

func _process(d: float) -> void:
	t += d
	position = from + dir * 210.0 * t
	look_at(position + dir)
	state.position = position; state.basis = basis; state.velocity = dir * 210.0
	state.airspeed = 210.0; state.agl = 11.0; state.on_ground = false
