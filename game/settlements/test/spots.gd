extends Node
## Which models cost the most triangles around a point: count within reach x triangles (main and detail mesh).
func _ready() -> void:
	var K = load("res://settlements/kit.gd").new(); var S = load("res://settlements/settlements.gd")
	var o: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://settlements/baked.bin")); var p := Vector2(-2350, 6100); var rows := []
	var by := {}
	for c in o.inst:
		for id: String in o.inst[c]:
			var d: PackedFloat32Array = o.inst[c][id]; var e: Array = by.get_or_add(id, [0, 0]); var end: float = S.REACH.get(id, 420.0)
			if K.meta(id).has("far") and not S.REACH.has(id): end = S.NEAR
			for i in range(0, d.size(), 16):
				var q := Vector2(d[i + 3], d[i + 11]).distance_to(p)
				if q < end + 200: e[0] += 1
				if q < S.DETAIL + 200: e[1] += 1
	var sum := 0
	for id in by:
		var m: Array = K.meshes(id); var a: int = m[0].surface_get_array_index_len(0) / 3; var b: int = m[1].surface_get_array_index_len(0) / 3 if m[1] else 0
		rows.append([a * by[id][0] + b * by[id][1], id, by[id][0], a, by[id][1], b]); sum += rows[-1][0]
	rows.sort_custom(func(x, y): return x[0] > y[0])
	print("SUM ", sum)
	for r in rows.slice(0, 22): print(r)
	get_tree().quit()
