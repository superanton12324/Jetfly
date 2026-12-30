extends Node3D
## Pictures of every flock and herd from close by: tools/gd run res://ambient/test/zoo.tscn -- --sheet=shots/ambient_zoo.jpg [--flee]
const SPOTS := {"gull": Vector3(-8300, 8, 3900), "crow": Vector3(3000, 12, 8600), "starling": Vector3(3000, 12, 8600), "geese": Vector3(3000, 70, 8600), "eagle": Vector3(200, 160, -7200),
	"egret": Vector3(-8300, 6, 3900), "flamingo": Vector3(-8300, 6, 3900), "deer": Vector3(2650, 4, 9600), "goat": Vector3(-2500, 5, -7000), "antelope": Vector3(9400, 4, 900)}
func _ready() -> void:
	Shot.active = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Shot.args.only = "sky,terrain,water,vegetation,ambient"
	get_tree().create_timer(100.0, true, false, true).timeout.connect(get_tree().quit)
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()
func _run() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.fov = 28.0; cam.far = 60000.0; cam.near = 0.3
	Settings.set_value("time_of_day", 16.0, false); Settings.set_value("weather", 0, false); Settings.set_value("quality", 2, false)
	var am = get_tree().root.find_child("Ambient", true, false)
	var tiles: Array[Image] = []
	for kind: String in SPOTS:
		var s: Vector3 = SPOTS[kind]
		var g: Dictionary = am.flocks.groups[8 if am.flocks.KINDS[kind].has("ground") else 0]
		var k: Dictionary = am.flocks.KINDS[kind]
		s.y += World.surface_at(s.x, s.z)
		cam.global_position = s; cam.rotation = Vector3.ZERO
		am.flocks.clear(); am.set_process(false)
		g.away = Vector2(0.3, -1).normalized(); g.mat.set_shader_parameter("away", g.away)
		am.flocks.place(g, kind, Vector2(s.x, s.z - float(k.ring) * 1.3 - 6.0), Vector2.RIGHT)
		g.pos.y = World.surface_at(g.pos.x, g.pos.z) + (0.0 if g.beast else s.y - World.surface_at(s.x, s.z) + 3.0)
		am.flocks._pose(g); g.high = g.pos.y - World.surface_at(g.pos.x, g.pos.z)
		if Shot.args.has("flee"): g.scare = 1.0
		for i in (100 if Shot.args.has("flee") else 60):
			cam.look_at(g.pos + Vector3(g.away.x, 0.3 if not g.beast else 0.0, g.away.y) * float(g.run) + Vector3(0, 1.0, 0.01))
			cam.make_current()
			am.flocks._live(g, 1.0 / 60.0, Vector3(1e6, 0, 0), Vector3.ZERO)
			await get_tree().process_frame
			if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		# Middle of the picture at full size.
		im = im.get_region(Rect2i(im.get_width() / 2 - 360, im.get_height() / 2 - 202, 720, 405)); im.resize(480, 270, Image.INTERPOLATE_LANCZOS); tiles.append(im)
	var out := Image.create(480 * 3, 270 * 4, false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, 480, 270), Vector2i(i % 3 * 480, i / 3 * 270))
	out.save_jpg(Shot.args.get("sheet", "shots/ambient_zoo.jpg"), 0.9)
	print("ZOO done"); get_tree().quit()
