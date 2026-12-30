extends RefCounted
## The whole map as one picture. Rendered once per version of the world maps and saved in user://.
const RES := 2048
const VERSION := 5
static var _tex: Texture2D

static func get_map(host: Node) -> Texture2D:
	if _tex:
		return _tex
	var path := "user://map_%d.jpg" % _key()
	var img: Image
	if FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null or img.is_empty():
		var vp := SubViewport.new()
		vp.size = Vector2i(RES, RES)
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var r := ColorRect.new()
		r.size = vp.size
		r.material = ShaderMaterial.new()
		r.material.shader = load("res://ui/menu/map.gdshader")
		if ResourceLoader.exists("res://city/data/map.res"): r.material.set_shader_parameter("city", load("res://city/data/map.res"))
		vp.add_child(r)
		host.add_child(vp)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		img = vp.get_texture().get_image()
		vp.queue_free()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path, 0.94)
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex

## Changes when the height map changes: a sparse sample is enough and takes about a millisecond.
static func _key() -> int:
	var h: PackedFloat32Array = World._h
	var s := PackedFloat32Array()
	for i in range(0, h.size(), 8209):
		s.append(h[i])
	return hash([VERSION, h.size(), s])
