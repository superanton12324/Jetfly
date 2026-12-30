extends SceneTree
## Every lesson in the full game: start, R, crash, pause and resume, Restart from the pause page, skip to the end, the card, Again, Menu.
##   tools/gd script res://school/test/life.gd -- --test --mode=menu --only=jet,challenges,hud,menu,audio,explore,school [--lesson=3,c1]
var bad := 0
var g: Node
var game: Node
var menu: Node

func _initialize() -> void: _go.call_deferred()

func check(ok: bool, id: String, what: String) -> void:
	if not ok: bad += 1; print("  BAD %s: %s" % [id, what])

func wait(sec: float) -> void: await create_timer(sec, true, false, true).timeout

func until(f: Callable, sec: float) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > sec * 1000.0: return false
		await process_frame
	return true

func press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = {"restart": KEY_R, "pause": KEY_ESCAPE}[action]; e.pressed = down
		Input.parse_input_event(e)
		await process_frame

func _go() -> void:
	await process_frame
	load("res://school/save.gd").use("user://test_school.cfg")
	load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var main: Node = load("res://main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	game = root.get_node("Game"); g = main.nodes.school; menu = main.nodes.menu
	check(g.turnip.mode == g.Turnip.PARKED, "menu", "Turnip is not parked")
	menu.go("school")
	await wait(0.6)
	check(g.radio.log_.size() > 0, "menu", "no greeting on the page")
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lesson="): only = a.get_slice("=", 1)
	for l: Dictionary in load("res://school/lessons.gd").all():
		var id := String(l.id)
		if only != "" and not id.trim_prefix("school_") in only.split(","): continue
		var jet: Node3D = game.jet
		game.start_challenge(l.id)
		check(await until(func() -> bool: return g.phase == g.FLY and g.index == 0, 3.0), id, "did not start")
		await wait(1.0)
		var info := get_first_node_in_group("challenges")
		check(info.active and info.objective != "" and g.hud.visible and not g.radio.now.is_empty(), id, "no text, no HUD or no voice")
		g.skip()
		await wait(0.3)
		var i: int = g.index
		check(i == 1, id, "skip")
		if g.goal.kind == "above": g.skip(); await wait(0.3); i = g.index; g.tally.skips = 1      # done by itself up there
		await press("restart")
		await wait(0.4)
		check(g.phase == g.FLY and g.index == i and g.tally.skips == 1, id, "R left the step")
		jet.model.hit_something("ground")
		check(await until(func() -> bool: return g.phase == g.DOWN, 2.0), id, "crash was not seen")
		check(await until(func() -> bool: return g.phase == g.FLY and not jet.model.crashed, 5.0), id, "no new try after the crash")
		check(g.index == i and g.tally.crashes == 1, id, "crash lost the step")
		await press("pause")
		await wait(0.3)
		check(paused and not g.hud.visible, id, "pause")
		var before: float = g.tally.time
		await wait(0.4)
		check(g.tally.time == before, id, "the lesson runs on in the pause")
		await press("pause")
		await wait(0.4)
		check(not paused and g.phase == g.FLY and g.index == i, id, "resume")
		await press("pause")
		await wait(0.3)
		await press("restart")
		await wait(1.0)
		check(not paused and g.phase == g.FLY and g.index == 0 and g.tally.skips == 0, id, "Restart on the pause page did not begin the lesson again")
		while g.phase == g.FLY: g.skip(); await process_frame
		check(g.phase == g.OVER, id, "no ending")
		await wait(0.3)
		g.skip()
		check(await until(func() -> bool: return g.phase == g.CARD and menu._shown == menu._screens.get("school_card"), 3.0), id, "no card")
		check(paused and int(g.card.rank) == 0, id, "skipping everything gave a grade")
		await wait(0.8)
		await press("restart")
		await wait(1.0)
		check(not paused and g.phase == g.FLY and g.index == 0, id, "Again on the card")
		game.to_menu()
		await wait(0.3)
		check(g.phase == g.OFF and not info.active and g._marks.is_empty() and g.turnip.mode == g.Turnip.PARKED and not g.hud.visible and g.radio.now.is_empty(), id, "menu did not clear")
		print("LIFE %s done" % id)
	game.start_free_roam(&"runway")
	await wait(0.5)
	check(g.phase == g.OFF and not get_first_node_in_group("challenges").active, "roam", "free roam is not clean")
	game.start_challenge(&"ring_lagoon")
	await wait(0.8)
	var c := get_first_node_in_group("challenges")
	check(g.phase == g.OFF and c.active and c.countdown > 0 and c.show_time, "challenge", "an ordinary challenge is not the same any more")
	print("SCHOOL LIFE problems=%d" % bad)
	quit(1 if bad else 0)
