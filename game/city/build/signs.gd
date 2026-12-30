extends SceneTree
## Paints the sixteen advertisements of the city (all names invented) into data/signs.res. tools/gd run needs a window: use `godot -s` through tools/gd with a display.
const ADS := [["VOLTRA", "the quiet battery", "0b1d3a", "ffd23c", 0], ["Pimm & Oddly", "BISCUITS", "b3202a", "fff2d8", 1], ["ZEPH", "cola with a breeze", "0a8f8a", "ffffff", 2], ["NORTHWIND", "airlines", "f2f5f8", "123a7a", 3],
	["HALLOWAY", "a new musical", "150a20", "ff4f8b", 4], ["Mudlark", "boots for weather", "5a3a1c", "f4e3b0", 1], ["LUMEN 9", "phones that listen", "101014", "7df9ff", 5], ["Bramble", "tea at four", "2f5d3a", "f7f0d0", 2],
	["KESTREL BANK", "since tomorrow", "0d2b26", "e8c26a", 0], ["OH! NOODLE", "open all night", "d9381e", "ffe14d", 4], ["Tern & Co", "swimwear", "f7c6d0", "1d3557", 3], ["GRAVITAS", "watches", "0a0a0a", "d8d8d8", 5],
	["PAPER MOON", "tonight 8 pm", "1b2a6b", "ffe9a8", 2], ["Fennwick", "paints", "ff8a1f", "ffffff", 1], ["ROOK", "fit for the city", "ececec", "d01f2f", 0], ["SLOW TRAINS", "see the island", "16606e", "ffd9a0", 3]]
const W := 512
const H := 256

class Ad extends Control:
	var i := 0
	func _draw() -> void:
		var a: Array = ADS[i]; var bg := Color(a[2]); var fg := Color(a[3]); var r := Rect2(0, 0, W, H); var f := ThemeDB.fallback_font
		draw_rect(r, bg)
		match int(a[4]):
			0: for k in 7: draw_colored_polygon([Vector2(k * 90 - 60, H), Vector2(k * 90 - 20, H), Vector2(k * 90 + 100, 0), Vector2(k * 90 + 60, 0)], bg.lerp(fg, 0.12 + 0.05 * (k % 3)))
			1: draw_circle(Vector2(W * 0.82, H * 0.35), 110, bg.lerp(fg, 0.3)); draw_circle(Vector2(W * 0.82, H * 0.35), 74, bg.lerp(fg, 0.55)); draw_circle(Vector2(W * 0.82, H * 0.35), 36, bg)
			2: for k in 26: draw_circle(Vector2(fmod(k * 137.0, W), fmod(k * 71.0, H)), 5 + (k * 7) % 22, bg.lerp(fg, 0.10 + 0.02 * (k % 9)))
			3: for k in 5: draw_colored_polygon([Vector2(0, H), Vector2(0, 150 + k * 26), Vector2(W * 0.5, 175 + k * 20 - 30 * (k % 2)), Vector2(W, 130 + k * 28), Vector2(W, H)], bg.lerp(fg, 0.14 * (k + 1)))
			4: for k in 24: var t := TAU * k / 24.0; draw_colored_polygon([Vector2(256, 128), Vector2(256, 128) + Vector2.from_angle(t) * 400, Vector2(256, 128) + Vector2.from_angle(t + 0.13) * 400], bg.lerp(fg, 0.28))
			5: for k in 9: draw_arc(Vector2(420, 128), 20 + k * 22, 0, TAU, 48, bg.lerp(fg, 0.5 - 0.05 * k), 5)
		var s := 86; while f.get_string_size(a[0], 0, -1, s).x > W - 60: s -= 2
		var wd := f.get_string_size(a[0], 0, -1, s).x; var at := Vector2((W - wd) * 0.5, 128 + s * 0.18)
		draw_string_outline(f, at, a[0], 0, -1, s, 14, bg.darkened(0.3)); draw_string(f, at, a[0], 0, -1, s, fg); draw_string_outline(f, at, a[0], 0, -1, s, 3, fg)
		wd = f.get_string_size(a[1], 0, -1, 34).x; draw_string(f, Vector2((W - wd) * 0.5, 212), a[1], 0, -1, 34, fg.lerp(bg, 0.15))

func _initialize() -> void:
	var v := SubViewport.new(); v.size = Vector2i(W * 4, H * 4); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	for i in 16: var c := Ad.new(); c.i = i; c.position = Vector2((i % 4) * W, (i / 4) * H); c.size = Vector2(W, H); c.clip_contents = true; v.add_child(c)
	for i in 6: await process_frame
	var img := v.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8); img.save_png("res://shots/city/signs.png"); img.generate_mipmaps()
	print(error_string(ResourceSaver.save(ImageTexture.create_from_image(img), "res://city/data/signs.res", ResourceSaver.FLAG_COMPRESS))); quit()
