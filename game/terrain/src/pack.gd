extends SceneTree
## Packs the raw png layers into compressed texture arrays: tools/gd script res://terrain/src/pack.gd -- <raw dir>
const Layers := preload("res://terrain/src/tex_layers.gd")
const COUNT := 20
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for kind in ["a", "b"]:
		var out := Layers.new()
		out.layers.resize(COUNT)
		var one := func(k: int) -> void:
			var im := Image.load_from_file("%s/%02d_%s.png" % [dir, k, kind])
			im.convert(Image.FORMAT_RGBA8)
			im.set_pixel(0, 0, Color(0.5, 0.6, 0.45, 0.5))   # grey pictures would get a coarser format
			im.generate_mipmaps()
			var e := im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)   # ASTC is not read by PC graphics cards
			if e != OK: printerr("compress ", e)
			out.layers[k] = im
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, COUNT, 6))
		print(out.layers.map(func(i: Image): return [i.get_format(), i.get_size(), i.get_mipmap_count()]))
		print(kind, " ", error_string(ResourceSaver.save(out, "res://terrain/tex/detail_%s.res" % kind, ResourceSaver.FLAG_COMPRESS)))
	var n := Image.load_from_file(dir + "/noise.png")
	n.convert(Image.FORMAT_RGBA8)
	n.generate_mipmaps()
	print("noise ", error_string(ResourceSaver.save(ImageTexture.create_from_image(n), "res://terrain/tex/noise.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
