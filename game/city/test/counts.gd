extends SceneTree
## What the small models of the city cost: tools/gd script res://city/test/counts.gd
func _initialize() -> void:
	var f := FileAccess.open_compressed("res://city/data/places.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD); var o: Dictionary = bytes_to_var(f.get_buffer(f.get_length())); var lib: Dictionary = load("res://city/data/meshes.res").get_meta("lib"); var n := {}
	for e: Array in o.mm: n[e[0] + " " + e[1]] = n.get(e[0] + " " + e[1], 0) + e[3].size() / 16
	for k: String in n: var m: Mesh = lib.model.get(k.get_slice(" ", 1)); var t := m.get_faces().size() / 3 if m else 2; print("%-18s %6d x %5d = %.2f M" % [k, n[k], t, n[k] * t / 1e6])
	quit()
