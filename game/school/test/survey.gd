extends SceneTree
## Heights (W = water) on a grid: tools/gd script res://school/test/survey.gd -- x0 x1 z0 z1 step
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var W := root.get_node("World")
	var all := OS.get_cmdline_user_args()
	for k in range(0, all.size(), 5):
		var a := []
		for i in 5: a.append(float(all[k + i]))
		var head := "z\\x   "
		var x: float = a[0]
		while x <= a[1]: head += "%6d" % x; x += a[4]
		print(head)
		var z: float = a[2]
		while z <= a[3]:
			var line := "%6d" % z
			x = a[0]
			while x <= a[1]:
				var w: float = W.water_level_at(x, z); var h: float = W.height_at(x, z)
				line += ("W%5d" % roundi(w - h)) if w > h else "%6d" % roundi(h)
				x += a[4]
			print(line); z += a[4]
	quit(0)
