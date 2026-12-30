extends SceneTree
## Ground along the viaduct's axis and beside it. Deck at 1133 m.
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World")
	var a := Vector3(968.6, 0, -9009.0); var b := Vector3(1254.4, 0, -9174.0)
	var d := (b - a).normalized(); var n := d.cross(Vector3.UP)
	print("metres from a (deck is 0..330), columns: 40 m left, middle, 40 m right")
	for r in range(-800, 1201, 50):
		var t := ""
		for q: float in [-80.0, -40.0, 0.0, 40.0, 80.0]: t += "%6d" % W.surface_at(a.x + d.x * r + n.x * q, a.z + d.z * r + n.z * q)
		print("%6d %s" % [r, t])
	quit()
