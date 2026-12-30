extends SceneTree
## Shows where rings are missed and how much the ground help pulled: tools/gd script res://challenges/test/help_probe.gd -- --only=ring_alps,ring_autumn [--noassist]
const DT := 1.0 / 120.0
var missed := []
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var ids := []; var assist := true
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--only="): ids = Array(s.trim_prefix("--only=").split(","))
		if s == "--noassist": assist = false
	load("res://challenges/progress.gd").path = "user://test_progress.cfg"
	load("res://challenges/progress.gd").ghost_dir = "user://test_ghosts/"
	var Run: GDScript = load("res://challenges/test/validate_run.gd")
	for id: String in ids:
		for skill: Dictionary in [Run.SKILLS[1], Run.SKILLS[2]]:
			_fly(StringName(id), skill, assist)
	quit()

func _fly(id: StringName, skill: Dictionary, assist: bool) -> void:
	var game := root.get_node("Game"); var world := root.get_node("World")
	var jet: Node3D = load("res://challenges/test/pilot_jet.gd").new(); jet.model.assist = assist
	root.add_child(jet); game.jet = jet
	var g: Node3D = load("res://challenges/challenges.gd").new()
	g.manual = true; g.save_results = false; root.add_child(g)
	var res := {}; missed = []
	var done := func(_i: StringName, r: Dictionary): res.merge(r)
	game.challenge_finished.connect(done)
	g.gate_missed.connect(func(i: int): missed.append(i))
	g.begin(id)
	var pilot = load("res://challenges/test/autopilot.gd").new(g, jet, skill)
	var t := 0.0; var helped := 0.0; var recent := 0.0; var notes := []; var n := 0
	while res.is_empty() and t < 240.0:
		t += DT
		if g.phase == g.RUN: pilot.fly(DT)
		jet.step(DT); g.tick(DT)
		var h: float = jet.model.pull_help
		recent = maxf(h, recent - DT * 0.25)
		if h > 0.3: helped += DT
		if missed.size() > n:
			n = missed.size()
			var p: Vector3 = jet.model.pos; var line: PackedVector3Array = g.rule.course.line
			var near := INF; var at := 0
			for i in line.size():
				if line[i].distance_squared_to(p) < near: near = line[i].distance_squared_to(p); at = i
			notes.append("%d(help %.1f off %.0f agl %.0f line agl %.0f v %.0f %s)" % [missed[-1], recent, sqrt(near), jet.model.agl, line[at].y - world.surface_at(line[at].x, line[at].z), jet.model.speed, jet.model.warning])
	print("PROBE %s %s assist=%s %.0f s ok=%s help on %.1f s, missed %d: %s" % [id, skill.name, assist, t, res.get("success", false), helped, n, "  ".join(notes)])
	game.challenge_finished.disconnect(done); game.jet = null; g.free(); jet.free()
