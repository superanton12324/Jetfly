extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var w := root.get_node("World")
	for x in range(-3110, -2960, 6): print(x, "  ", snappedf(w.height_at(x, 14600), .1), "  ", snappedf(w.height_at(x, 14612), .1), "  ", snappedf(w.height_at(x, 14640), .1), " water ", w.water_level_at(x, 14600))
	quit()
