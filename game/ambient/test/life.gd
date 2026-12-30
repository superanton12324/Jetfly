extends Node
## The real game flown through weathers, qualities, night, pause, restart and menu, with the script time of sky and ambient.
## tools/gd run res://ambient/test/life.tscn
const STEPS := [
	["noon farm", Vector3(2600, 90, 9800), Vector3(-1, 0, -0.3), 13.0, 0, 2], ["storm live", Vector3(2600, 90, 9800), Vector3(-1, 0, -0.3), 13.0, 3, 2],
	["clear live", Vector3(1500, 200, 2600), Vector3(0, 0, -1), 13.0, 0, 2], ["low sea q3", Vector3(-8300, 40, 4500), Vector3(0, 0, -1), 16.0, 1, 3],
	["desert q1", Vector3(9300, 35, 1500), Vector3(1, 0, -0.4), 15.0, 1, 1], ["town q0", Vector3(-2500, 160, 7400), Vector3(0.2, 0, -1), 8.5, 0, 0],
	["night", Vector3(-2500, 200, 7400), Vector3(0.2, 0, -1), 23.0, 0, 2], ["autumn low", Vector3(8700, 45, -7900), Vector3(1, 0, -0.5), 17.0, 0, 2]]
var am: Node; var sky: Node
var all := {"am": PackedFloat32Array(), "sky": PackedFloat32Array()}
var tiles: Array[Image] = []
func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_tree().create_timer(150.0, true, false, true).timeout.connect(get_tree().quit)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()
func _go(sec: float) -> void:
	var n := int(sec * 60.0)
	for i in n:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
		all.am.append(am.cpu_ms); all.sky.append(sky.cpu_ms)
func _stat(k: String) -> String:
	var a: PackedFloat32Array = all[k].duplicate(); all[k].clear()
	var sum := 0.0
	for x in a: sum += x
	a.sort()
	return "%s avg %.3f p99 %.3f max %.3f" % [k, sum / a.size(), a[int(a.size() * 0.99)], a[-1]]
func _shoot(name_: String) -> void:
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(560, 315, Image.INTERPOLATE_LANCZOS); tiles.append(im)
	var on := 0
	for g in am.flocks.groups: on += int(g.on)
	print("LIFE %-12s %s | %s | groups %d liner %s fps %d" % [name_, _stat("am"), _stat("sky"), on, am.traffic._liner.visible, Engine.get_frames_per_second()])
func _run() -> void:
	am = get_tree().root.find_child("Ambient", true, false); sky = get_tree().root.find_child("Sky", true, false)
	Settings.set_value("time_of_day", 13.0, false); Settings.set_value("weather", 0, false)
	Game.start_free_roam()
	for i in 200:
		await get_tree().process_frame
		if Game.jet: break
	await _go(2.0); all.am.clear(); all.sky.clear()
	for s in STEPS:
		var p: Vector3 = s[1]; p.y += World.surface_at(p.x, p.z)
		Settings.set_value("quality", s[5], false); Settings.set_value("time_of_day", s[3], false); Settings.set_value("weather", s[4], false)
		Game.jet.reset(Transform3D(Basis.looking_at((s[2] as Vector3).normalized()), p), 180.0)
		await _go(3.0); 
		if s[0] == "storm live": await _go(3.0)
		_shoot(s[0])
	Game.set_paused(true); await _go(0.5)
	var c: float = am.flocks.groups[0].clock; var t: float = am.near_air._time
	await _go(1.0); print("LIFE pause holds still ", is_equal_approx(c, am.flocks.groups[0].clock), " ", is_equal_approx(t, am.near_air._time)); _shoot("paused")
	Game.set_paused(false); Game.restart(); await _go(3.0); _shoot("restart")
	Game.to_menu(); await _go(3.0); _shoot("menu")
	Game.start_free_roam(); await _go(3.0); _shoot("again")
	var out := Image.create(560 * 3, 315 * 4, false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, 560, 315), Vector2i(i % 3 * 560, i / 3 * 315))
	out.save_jpg("shots/ambient_life.jpg", 0.88)
	print("LIFE done"); get_tree().quit()
