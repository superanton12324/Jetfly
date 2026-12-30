extends Node
## What the school costs in its heaviest moment (lesson 8: biplane, six geese, subtitles, keys), against the same view with it hidden.
##   RES=1600x900 tools/gd perf res://school/test/cost.tscn -- --test --mode=free
var vp: RID
func _ready() -> void:
	load("res://school/save.gd").use("user://test_school.cfg")
	load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var mem0 := OS.get_static_memory_usage()
	var main: Node = load("res://main/main.tscn").instantiate(); add_child(main)
	await wait(4.0)
	var g: Node = main.nodes.school
	mem0 = OS.get_static_memory_usage()
	var vid0 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	Game.start_challenge(&"school_8"); await wait(0.5)
	while g.index < 4: g.skip(); await get_tree().process_frame
	await wait(0.5)
	g.turnip.bring_geese()
	await wait(1.0)
	print("COST memory %.1f MB, video %.1f MB" % [(OS.get_static_memory_usage() - mem0) / 1048576.0, (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - vid0) / 1048576.0])
	vp = get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var a := [[], []]
	for i: int in 8:
		var on := i % 2 == 0
		g.turnip.visible = on; g.hud.visible = on
		for q: Dictionary in g.turnip._geese: q.b.visible = on
		await wait(0.4)
		for f: int in 70:
			g.turnip.pos = Game.jet.state.position + Game.jet.state.basis * Vector3(-8, 3, -34)
			await get_tree().process_frame
			a[0 if on else 1].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	for x: Array in a: x.sort()
	print("COST gpu median with %.2f ms, without %.2f ms" % [a[0][a[0].size() / 2], a[1][a[1].size() / 2]])
	var t := Time.get_ticks_usec()
	for i: int in 1000: g.tick(1.0 / 120.0)
	var tick := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for i: int in 1000: g._process(1.0 / 60.0); g.hud._process(1.0 / 60.0)
	var frame := (Time.get_ticks_usec() - t) / 1000.0
	print("COST script per tick %.0f us, per frame %.0f us, at 60 fps %.3f ms per frame" % [tick, frame, (2.0 * tick + frame) / 1000.0])
	get_tree().quit()
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
