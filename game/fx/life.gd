extends Node
## Life cycle check: menu, flight, restart, menu, resize, every quality and ray level, module out and in again. Prints any leak at exit.
##   tools/gd run res://fx/life.tscn
func _ready() -> void:
	Shot.active = true
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)

func _mb() -> int: return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)

func _run() -> void:
	await _wait(40)
	for step in ["menu", "air", "restart", "menu", "runway"]:
		match step:
			"menu": Game.to_menu()
			"restart": Game.restart()
			_: Game.start_free_roam(StringName(step))
		await _wait(30)
		print("LIFE ", step, " MB ", _mb())
	for s: Vector2i in [Vector2i(960, 540), Vector2i(1300, 700), Vector2i(701, 433), Vector2i(1600, 900)]:
		get_window().size = s
		await _wait(12)
		print("LIFE size ", s, " MB ", _mb())
	for q in [0, 1, 3, 2]:
		Settings.set_value("quality", q, false); Settings.set_value("raytracing", mini(q, 2), false)
		await _wait(15)
		print("LIFE quality ", q, " MB ", _mb())
	var main := get_child(0); var fx: Node = main.nodes.fx
	fx.free()
	await _wait(10)
	print("LIFE without fx MB ", _mb())
	main.add_child(load("res://fx/postfx.tscn").instantiate())
	await _wait(20)
	print("LIFE fx again MB ", _mb())
	get_tree().quit()
