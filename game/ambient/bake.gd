extends Node
## Finds chimneys, snowy ridges, high peaks and dusty flats and saves them: tools/gd run res://ambient/bake.tscn
## Run it again after settlements/bake.tscn or a change of height.bin.
const HOUSES := ["angle_house", "bungalow", "chalet_a", "chalet_b", "cottage", "farmhouse", "fjord_house", "gable_house", "inn", "ranch", "villa",
	"row_1", "row_2", "row_3", "row_4", "row_5", "shop_1", "shop_2", "cabin", "aframe", "factory"]
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7
	var o := {"chimneys": _chimneys(), "ridges": _heights(1650.0, 45.0, 420.0, 48), "caps": _heights(1900.0, 60.0, 1700.0, 9), "devils": _flats(14)}
	var f := FileAccess.open("res://ambient/spots.bin", FileAccess.WRITE)
	f.store_buffer(var_to_bytes(o))
	for k in o: print("AMBIENT ", k, " ", o[k].size(), " ", o[k].slice(0, 5))
	get_tree().quit()

## x, y, z of the smoke and its size.
func _chimneys() -> PackedVector4Array:
	var out := PackedVector4Array()
	var path := "res://settlements/baked.bin"
	if not FileAccess.file_exists(path): return out
	var b: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(path))
	var tops := {}
	for cell in b.inst:
		for id: String in b.inst[cell]:
			if not HOUSES.has(id): continue
			if not tops.has(id): tops[id] = _top(id)
			var d: PackedFloat32Array = b.inst[cell][id]
			for i in range(0, d.size(), 16):
				if id != "factory" and rng.randf() > 0.28: continue
				var t := Transform3D(Basis(Vector3(d[i], d[i + 4], d[i + 8]), Vector3(d[i + 1], d[i + 5], d[i + 9]), Vector3(d[i + 2], d[i + 6], d[i + 10])), Vector3(d[i + 3], d[i + 7], d[i + 11]))
				var p: Vector3 = t * (tops[id] as Vector3)
				out.append(Vector4(p.x, p.y, p.z, 3.2 if id == "factory" else 1.0))
	return out

## Middle of the highest part of a model: its chimney.
func _top(id: String) -> Vector3:
	var s: Node = load("res://settlements/models/%s.glb" % id).instantiate()
	var v := PackedVector3Array()
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count(): v.append_array(m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	var hi := -1e9
	for p in v: hi = maxf(hi, p.y)
	var sum := Vector3.ZERO; var n := 0
	for p in v:
		if p.y > hi - 0.3: sum += p; n += 1
	s.free()
	return Vector3(sum.x / n, hi, sum.z / n)

## High points that stand out from what lies around them, highest first, at least `gap` apart.
func _heights(low: float, out_by: float, gap: float, most: int) -> PackedVector3Array:
	var all := []
	for z in range(-16000, -4000, 40):
		for x in range(-9000, 9000, 40):
			var h: float = World.height_at(x, z)
			if h < low: continue
			var m := 0.0
			for k in 8: m += World.height_at(x + cos(k * TAU / 8.0) * 130.0, z + sin(k * TAU / 8.0) * 130.0)
			if h - m / 8.0 > out_by: all.append(Vector3(x, h, z))
	all.sort_custom(func(a, b): return a.y > b.y)
	var out := PackedVector3Array()
	for p: Vector3 in all:
		if out.size() >= most: break
		var free := true
		for q in out:
			if Vector2(p.x - q.x, p.z - q.z).length() < gap: free = false; break
		if free: out.append(p)
	return out

func _flats(most: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 4000:
		if out.size() >= most: break
		var p := Vector3(rng.randf_range(7000, 14500), 0, rng.randf_range(-4000, 13500))
		var b := World.biome_at(p.x, p.z)
		p.y = World.height_at(p.x, p.z)
		if b[2] + b[3] < 0.8 or World.normal_at(p.x, p.z, 200.0).y < 0.985 or World.water_level_at(p.x, p.z) > -900.0: continue
		if out.is_empty() or Array(out).all(func(q): return q.distance_to(p) > 1300.0): out.append(p)
	return out
