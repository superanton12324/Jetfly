extends SceneTree
## Compares a new settlements bake with the one from before the city: only things at the site may differ.
##   tools/gd script res://city/test/same_bake.gd
func _initialize() -> void:
	var a: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://world/base/city_before/settlements_baked.bin"))
	var b: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://settlements/baked.bin"))
	for k in a:
		if not a[k] is Dictionary: print(k, " same: ", a[k] == b[k]); continue
		var diff := []
		for c in a[k]:
			if not b[k].has(c) or a[k][c] != b[k][c]: diff.append(c)
		for c in b[k]: if not a[k].has(c): diff.append(c)
		print(k, " cells ", a[k].size(), " different ", diff.size(), " ", diff.slice(0, 14))
	quit()
