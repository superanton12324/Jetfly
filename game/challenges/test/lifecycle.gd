extends SceneTree
## Start, crash, restart and leave every challenge: tools/gd script res://challenges/test/lifecycle.gd
const DT := 1.0 / 120.0
var result := {}
var bad := 0

func _initialize() -> void:
	_go.call_deferred()

func check(ok: bool, id: StringName, what: String) -> void:
	if not ok:
		bad += 1
		print("  BAD %s: %s" % [id, what])

func run(g: Node3D, jet: Node3D, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		t += DT
		jet.step(DT)
		g.tick(DT)

func _go() -> void:
	await process_frame
	var catalog: GDScript = load("res://challenges/catalog.gd")
	var progress: GDScript = load("res://challenges/progress.gd")
	progress.path = "user://test_progress.cfg"
	progress.ghost_dir = "user://test_ghosts/"
	var game := root.get_node("Game")
	game.challenge_finished.connect(func(_id, r): result = r)
	var jet: Node3D = load("res://challenges/test/pilot_jet.gd").new()
	root.add_child(jet)
	game.jet = jet
	var g: Node3D = load("res://challenges/challenges.gd").new()
	g.manual = true
	g.save_results = false
	root.add_child(g)
	for c: Dictionary in catalog.all():
		result = {}
		game.start_challenge(c.id)
		await process_frame
		check(g.phase == g.COUNTDOWN and g.countdown == 3, c.id, "no countdown")
		run(g, jet, 3.2)
		check(g.phase == g.RUN and jet.controls_enabled, c.id, "did not start")
		jet.model._crash("test")
		run(g, jet, 2.0)
		check(g.phase == g.DONE and result.get("success") == false, c.id, "crash did not fail")
		game.restart()
		await process_frame
		check(g.phase == g.COUNTDOWN and g.time == 0.0 and g.progress == 0 and not jet.model.crashed, c.id, "restart")
		run(g, jet, 4.0)
		check(g.phase == g.RUN and g.time > 0.5, c.id, "did not run after restart")
		game.to_menu()
		await process_frame
		check(g.phase == g.IDLE and not g.active and g.get_child_count() == 0, c.id, "menu did not clear")
		print("LIFE %s done" % c.id)
	print("LIFECYCLE challenges=%d problems=%d" % [catalog.all().size(), bad])
	quit(1 if bad else 0)
