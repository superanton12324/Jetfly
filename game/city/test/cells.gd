extends SceneTree
## The merged house meshes: kind, place, box, triangles.
func _initialize() -> void:
	var lib: Dictionary = load("res://city/data/meshes.res").get_meta("lib")
	for c: Array in lib.city: if c[0] in ["f", "g"]: print(c[0], " ", c[1], " ", c[2].get_aabb(), " surfaces ", c[2].get_surface_count(), " tris ", c[2].surface_get_array_index_len(0) / 3, " v ", c[2].surface_get_array_len(0))
	quit()
