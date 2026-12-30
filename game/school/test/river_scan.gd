extends SceneTree
## Middle of the Green River for each row: tools/gd script res://school/test/river_scan.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World")
	var line := []
	for z in range(-2600, 6000, 150):
		var a := 1e9; var b := -1e9
		for x in range(-3700, -2200, 5):
			if W.surface_at(x, z) > W.height_at(x, z) + 0.6: a = minf(a, x); b = maxf(b, x)
		if b > a: line.append("%d:%d(%d)" % [z, (a + b) * 0.5, b - a])
	print(" ".join(line))
	quit(0)
