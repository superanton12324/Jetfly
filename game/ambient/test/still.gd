extends Node3D
## Still camera at everything that moves: tools/gd run res://ambient/test/still.tscn -- [--pick=liner,leaves] [--sheet=..]
## name: [camera, look, hour, weather, fov]; heights above the ground.
const VIEWS := {
	"meadow": [Vector3(1700, 2.5, 7900), Vector3(1600, 5, 7880), 16.8, 0, 60.0],
	"autumn": [Vector3(8700, 3, -7900), Vector3(8760, 7, -7930), 14.0, 0, 60.0],
	"sand": [Vector3(9400, 7, 900), Vector3(9560, 2, 930), 15.0, 1, 60.0],
	"chimney": [Vector3(1000, 30, -4420), Vector3(1072, 12, -4528), 8.5, 0, 45.0],
}
func _ready() -> void:
	Shot.active = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Shot.args.only = "sky,terrain,water,vegetation,settlements,ambient,fx"
	get_tree().create_timer(170.0, true, false, true).timeout.connect(get_tree().quit)
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()
func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
## Way to the nearest place with no tree within 20 m.
func _open(a: Vector3) -> Vector3:
	var T := preload("res://vegetation/tree_query.gd")
	for i in 4000:
		var o := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(i) * 8.0; var free := true
		for x in range(-2, 3):
			for z in range(-2, 3):
				if not T.tree_in_cell(floori((a.x + o.x) / 8.0) + x, floori((a.z + o.z) / 8.0) + z).is_empty(): free = false
		if free: return o
	return Vector3.ZERO
func _run() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.far = 90000.0; cam.near = 0.3
	Settings.set_value("quality", 2, false)
	var am = get_tree().root.find_child("Ambient", true, false)
	var tiles: Array[Image] = []; var names := []
	var fires: Array = am.plumes.fires
	print("fires ", fires)
	for n: String in VIEWS.keys() + ["fire", "firefar", "liner", "linerfar", "glider"]:
		if Shot.args.has("pick") and not n in Shot.args.pick.split(","): continue
		var v: Array = VIEWS.get(n, [Vector3.ZERO, Vector3.ZERO, 12.0, 0, 60.0])
		if n.begins_with("fire"): v[2] = 17.0
		Settings.set_value("time_of_day", v[2], false); Settings.set_value("weather", v[3], false)
		cam.fov = v[4]; cam.make_current()
		var a: Vector3 = v[0]; var b: Vector3 = v[1]
		if n in ["autumn", "meadow"]: var o := _open(a); b += o; a += o
		a.y += World.surface_at(a.x, a.z); b.y += World.surface_at(b.x, b.z)
		if n.begins_with("fire"):
			b = fires[0]; a = b + (Vector3(70, 25, 90) if n == "fire" else Vector3(700, 160, 900)); b.y += 12.0
		if n == "glider": a = Vector3(-900, World.surface_at(-900, -7900) + 150, -7780); b = a + Vector3(0, 20, -100)
		cam.global_position = a; cam.look_at(b)
		await _wait(150)
		if n.begins_with("liner"):
			am.traffic.clear(); am.traffic._start(Vector3(0, 0, 0)); var l: Node3D = am.traffic._liner
			if n == "liner": cam.global_position = l.position + l.basis * Vector3(70, 25, -130); cam.look_at(l.position + l.basis * Vector3(0, 0, -30.0))
			else: cam.global_position = Vector3(1500, World.surface_at(1500, 2600) + 300, 2600); cam.look_at(l.position + l.basis.z * 3000.0)
			await _wait(30)
		if n == "glider":
			var g: Node3D = am.traffic._wings[0]; cam.global_position = g.position + Vector3(25, 3, 25); cam.look_at(g.position + Vector3.UP * 3.0); await _wait(20)
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		if n == "meadow": im = im.get_region(Rect2i(im.get_width() / 4, im.get_height() / 4, im.get_width() / 2, im.get_height() / 2))      # pollen is tiny
		im.resize(800, 450, Image.INTERPOLATE_LANCZOS); tiles.append(im); names.append(n); print(n, " mix ", am.near_air._mix, " flow ", am.near_air._flow)
	var out := Image.create(1600, 450 * ((tiles.size() + 1) / 2), false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
	out.save_jpg(Shot.args.get("sheet", "shots/ambient_still.jpg"), 0.9)
	print("STILL done ", names); get_tree().quit()
