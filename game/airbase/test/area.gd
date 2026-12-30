extends SceneTree
## Map of the ground west of the base: . flat, # ditch or hill. One sign is 40 x 80 m, the worst point counts. tools/gd script res://airbase/test/area.gd
func _init() -> void:
	await process_frame
	var w: Node = root.get_node("World")
	await process_frame
	print("x from -1880 to 0, step 40")
	for z in range(-2560, 2561, 80):
		var s := "%5d " % z
		for x in range(-1880, 1, 40):
			var bad := 0.0
			for i in 5: for j in 8: bad = maxf(bad, absf(w.height_at(x + i * 8, z + j * 10) - 40.0))
			s += "." if bad < 0.12 else ("+" if bad < 0.6 else "#")
		print(s)
	quit()
