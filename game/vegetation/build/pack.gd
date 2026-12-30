extends SceneTree
## Packs the output of models.py: tools/gd script res://vegetation/build/pack.gd -- <out dir>
const Layers := preload("res://terrain/src/tex_layers.gd")
var dir := ""

func _init() -> void:
	dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://vegetation/data")
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/models.json"))
	var m := ArrayMesh.new()
	for lod in 2:
		for s: Dictionary in info.species:
			_surface(m, s.name, lod, int(s.size[lod][0]), int(s.size[lod][1]))
	m.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 40, 40))
	print("mesh ", m.get_surface_count(), " ", error_string(ResourceSaver.save(m, "res://vegetation/data/plants.res", ResourceSaver.FLAG_COMPRESS)))
	var f := FileAccess.open("res://vegetation/data/species.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	_textures("leaf_a", info.layers.size(), 512)
	_textures("leaf_n", info.layers.size(), 512)
	if FileAccess.file_exists(dir + "/imp_a_%02d.bin" % (info.species.size() - 1)):
		_textures("imp_a", info.species.size(), 1024)
		_textures("imp_n", info.species.size(), 1024)
	quit()

func _surface(m: ArrayMesh, n: String, lod: int, vn: int, ic: int) -> void:
	var b := FileAccess.get_file_as_bytes("%s/%s_%d.bin" % [dir, n, lod])
	var o := [0]
	var next := func(k: int) -> PackedFloat32Array:
		var r := b.slice(o[0], o[0] + k * 4 * vn).to_float32_array()
		o[0] += k * 4 * vn
		return r
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	var p: PackedFloat32Array = next.call(3); var nn: PackedFloat32Array = next.call(3); var tt: PackedFloat32Array = next.call(3)
	var uv: PackedFloat32Array = next.call(2); var c: PackedFloat32Array = next.call(4); var l: PackedFloat32Array = next.call(1)
	var P := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()
	for i in vn:
		P.append(Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])); N.append(Vector3(nn[i * 3], nn[i * 3 + 1], nn[i * 3 + 2]))
		var t := Vector3(tt[i * 3], tt[i * 3 + 1], tt[i * 3 + 2]); t = (t - N[i] * t.dot(N[i])).normalized()
		if t.length() < 0.5: t = N[i].cross(Vector3(0.3, 0.9, 0.1)).normalized()
		T.append_array([t.x, t.y, t.z, 1.0])
		U.append(Vector2(uv[i * 2], uv[i * 2 + 1])); U2.append(Vector2(l[i], 0)); C.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
	arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TANGENT] = T; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TEX_UV2] = U2; arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = b.slice(o[0], o[0] + ic * 4).to_int32_array()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

func _textures(kind: String, n: int, size: int) -> void:
	var out := Layers.new()
	out.layers.resize(n)
	var one := func(k: int) -> void:
		var im := Image.create_from_data(size, size, true, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes("%s/%s_%02d.bin" % [dir, kind, k]))
		im.set_pixel(0, 0, Color(0.5, 0.6, 0.45, 0.5))   # grey pictures would get a coarser format
		var e := im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)   # ASTC is not read by PC graphics cards
		if e != OK: printerr("compress ", e)
		out.layers[k] = im
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, n, 6))
	print(kind, " ", out.layers[0].get_format(), " ", out.layers[0].get_mipmap_count(), " ", error_string(ResourceSaver.save(out, "res://vegetation/data/%s.res" % kind, ResourceSaver.FLAG_COMPRESS)))
