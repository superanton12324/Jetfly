extends Node
## Runs the whole game through roam, storm, restart, pause, menu and roam again. tools/gd run res://water/test/cycle.tscn
func _ready() -> void:
	add_child((load("res://main/main.tscn") as PackedScene).instantiate())
	await _wait(120)
	Game.start_free_roam(); await _wait(90); _say("roam")
	var water := find_child("Water", true, false)
	var jet: Node3D = Game.jet
	if water and jet and "state" in jet:
		jet.state.position = Vector3(-15000, 18, -3000); jet.state.velocity = -jet.state.basis.z * 200.0
		await _wait(60); _say("low over sea, wave %.2f" % water.wave_height(-15000.0, -3000.0))
	Game.restart(); await _wait(60); _say("restart")
	Game.set_paused(true); await _wait(20); Game.set_paused(false); await _wait(20); _say("pause")
	Game.to_menu(); await _wait(60); _say("menu")
	Game.start_free_roam(); await _wait(60); _say("roam again")
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _say(t: String) -> void:
	print("CYCLE %s, nodes %d, video MB %d" % [t, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
