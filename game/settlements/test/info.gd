extends Node
## Looks for bad normals, layers and sizes in all models, and lists what stands near a point.
func _ready() -> void:
	var K = load("res://settlements/kit.gd").new()
	for f in DirAccess.get_files_at("res://settlements/models/meta"):
		var id := f.get_basename()
		for m: Mesh in K.meshes(id):
			if m == null: continue
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s); var zero := 0; var bad := 0; var nan_ := 0; var ls := {}
				for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
					if n.length() < 0.5: zero += 1
				for v: Vector3 in a[Mesh.ARRAY_VERTEX]: if not v.is_finite(): nan_ += 1
				if a[Mesh.ARRAY_TEX_UV2] == null: print(id, " no uv2"); continue
				for u: Vector2 in a[Mesh.ARRAY_TEX_UV2]:
					var l := int(floorf(u.x + 0.5)); ls[l] = 1
					if l < 0 or l > 255 or not u.is_finite(): bad += 1
				if zero + bad + nan_ > 0 or m.get_surface_count() > 1: print(id, " surf ", s, " zero ", zero, " bad ", bad, " nan ", nan_, " ", ls.keys())
	var o: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://settlements/baked.bin"))
	var cam := Vector2(-2200, 6060); var dir := (Vector2(-2120, 5900) - cam).normalized()
	for part in ["inst", "far"]:
		for c in o[part]:
			for id in o[part][c]:
				var d: PackedFloat32Array = o[part][c][id]
				for i in range(0, d.size(), 16):
					var p := Vector2(d[i + 3], d[i + 11]) - cam
					var ok := true
					for k in 16: ok = ok and is_finite(d[i + k])
					if not ok: print("NOT FINITE ", part, " ", id)
					if part == "inst" and K.meta(str(id)).has("far") and p.length() < 260 and p.length() > 60 and absf(dir.angle_to(p)) < 0.13: print(id, " dist ", int(p.length()), " ang %.3f" % dir.angle_to(p), " cust ", d.slice(i + 12, i + 16))
	get_tree().quit()
