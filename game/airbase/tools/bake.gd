extends SceneTree
## Turns the raw files from textures.py and layout.py into textures with mipmaps.
## tools/gd script res://airbase/tools/bake.gd
func _init() -> void:
	var d := "res://airbase/data/"
	for t in [["asphalt", 1024, 1024], ["concrete", 1024, 1024], ["macro", 2048, 2048], ["noise", 1024, 1024], ["glyphs", 512, 768]]:
		_bake(d + "raw/%s.rgba" % t[0], d + "%s.res" % t[0], t[1], t[2], Image.FORMAT_RGBA8)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(d + "layout.json")) if FileAccess.file_exists(d + "layout.json") else {}
	if meta.has("map"):
		_bake(d + "raw/paved.rg", d + "paved.res", int(meta.map.w), int(meta.map.h), Image.FORMAT_RG8)
		_bake(d + "raw/zones.rgba", d + "zones.res", int(meta.map.w) / 4, int(meta.map.h) / 4, Image.FORMAT_RGBA8)
		_bake(d + "raw/cells.rf", d + "cells.res", int(meta.map.cw), int(meta.map.ch), Image.FORMAT_RF, false)
		_bake(d + "raw/segs.rf", d + "segs.res", 512, int(meta.map.rows), Image.FORMAT_RGBAF, false)
	quit()

func _bake(src: String, dst: String, w: int, h: int, f: Image.Format, mips := true) -> void:
	if not FileAccess.file_exists(src):
		return
	var b := FileAccess.get_file_as_bytes(src)
	if FileAccess.file_exists(dst) and FileAccess.get_modified_time(dst) > FileAccess.get_modified_time(src):
		return
	var i := Image.create_from_data(w, h, false, f, b)
	if mips:
		i.generate_mipmaps()
	print(dst, " ", error_string(ResourceSaver.save(ImageTexture.create_from_image(i), dst, ResourceSaver.FLAG_COMPRESS)))
