extends Node
## Packs the raw layers from textures.py into compressed texture arrays. See textures.py.
## Needs a window: without a renderer an array comes back empty.
func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for k: String in ["albedo", "normal"]:
		var a: Array[Image] = []
		for i in 16:
			a.append(_image("%s/%s_%02d.raw" % [dir, k, i], k == "albedo"))
		var t := Texture2DArray.new()
		t.create_from_images(a)
		ResourceSaver.save(t, "res://airbase/buildings/tex/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(_image(dir + "/macro_00.raw", false)), "res://airbase/buildings/tex/macro.res", ResourceSaver.FLAG_COMPRESS)
	get_tree().quit()

func _image(path: String, srgb: bool) -> Image:
	var im := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(path))
	im.generate_mipmaps()
	var err := im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB if srgb else Image.COMPRESS_SOURCE_GENERIC)
	print(path.get_file(), " ", err, " ", im.get_format(), " ", im.get_data_size())
	return im
