extends SceneTree
## Turns the raw output of fluid.cpp into compressed textures in vfx/tex.
##   tools/gd script vfx/bake/pack.gd -- <raw dir> [names]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var names := a[1].split(",") if a.size() > 1 else PackedStringArray(["explosion", "puff", "column", "spray", "noise3", "scorch"])
	for n in names:
		if n == "noise3":
			_noise(a[0]); continue
		for part in (["_a", "_b", "_m"] if n != "scorch" else [""]):
			if part == "_m" and (n == "column" or n == "spray"):
				continue
			var i := _read(a[0].path_join(n + part + ".raw"))
			if part != "_m":
				i.generate_mipmaps()
				print(n, part, " ", error_string(i.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)), " ", i.get_format())
			print(error_string(ResourceSaver.save(ImageTexture.create_from_image(i), "res://vfx/tex/%s%s.res" % [n, part], ResourceSaver.FLAG_COMPRESS)))
	quit()

func _read(p: String) -> Image:
	var b := FileAccess.get_file_as_bytes(p)
	return Image.create_from_data(b.decode_s32(0), b.decode_s32(4), false, Image.FORMAT_RGBA8, b.slice(8))

## The slices go under each other in one image; the 3D texture is built from it at start (a headless Godot cannot save one).
func _noise(dir: String) -> void:
	var b := FileAccess.get_file_as_bytes(dir.path_join("noise3.raw")).slice(8)
	print("noise3 ", error_string(ResourceSaver.save(Image.create_from_data(64, 64 * 64, false, Image.FORMAT_RGBA8, b), "res://vfx/tex/noise3.res", ResourceSaver.FLAG_COMPRESS)))
