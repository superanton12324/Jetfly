extends SceneTree
## Combat without a window: tools/gd script res://challenges/test/combat_test.gd
const DT := 1.0 / 120.0
var g: Node3D
var jet: Node3D
var game: Node
var result := {}
var bad := 0

func _initialize() -> void:
	_go.call_deferred()

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print("  %s %s" % ["ok " if ok else "BAD", what])

func run(seconds: float, until := Callable()) -> float:
	var t := 0.0
	while t < seconds:
		t += DT
		jet.step(DT)
		g.tick(DT)
		if until.is_valid() and until.call():
			break
	return t

func begin() -> void:
	result = {}
	game.start_challenge(&"combat")
	await process_frame
	run(3.1)

## Puts the jet behind a target, flying level towards it.
func behind(u: RefCounted, far: float) -> void:
	var d: Vector3 = Vector3(u.vel.x, 0, u.vel.z).normalized() if u.air else Vector3.FORWARD
	var p: Vector3 = u.pos - d * far
	p.y = maxf(p.y, root.get_node("World").surface_at(p.x, p.z) + 250.0)
	jet.reset(Transform3D(Basis.looking_at(u.pos - p), p), 230.0)

func _go() -> void:
	await process_frame
	load("res://challenges/progress.gd").path = "user://test_progress.cfg"
	seed(7)
	game = root.get_node("Game")
	game.challenge_finished.connect(func(_id, r): result = r)
	jet = load("res://challenges/test/pilot_jet.gd").new()
	root.add_child(jet); game.jet = jet
	g = load("res://challenges/challenges.gd").new()
	g.manual = true; g.save_results = false
	root.add_child(g)
	var catalog: GDScript = load("res://challenges/catalog.gd")
	check(not catalog.all().any(func(c): return c.id == &"combat") and not catalog.find(&"combat").is_empty(), "hidden in the list, found by id")
	check(g.weapon_status().is_empty(), "no weapons outside combat")
	await begin()
	var r: RefCounted = g.rule
	run(3.0)
	check(r.wave == 1 and r.left == 3, "first wave of 3")
	# A missile against a drone that flies and breaks away
	var u: RefCounted = r.units[0]
	behind(u, 1600.0)
	var t := run(3.0, func(): return r.locked)
	check(r.locked and g.weapon_status().target_name == "Drone", "lock after %.1f s" % t)
	var n := 0
	while u.life > 0 and n < 3:
		behind(u, 1600.0); run(2.0, func(): return r.locked and r.target == u)
		if r.shoot(): n += 1
		run(10.0, func(): return u.life <= 0 or not r.missiles.chasing(u))
	check(u.life <= 0 and r.left == 2 and g.score == 150, "drone down with %d missile(s), score %d" % [n, g.score])
	# Every enemy, wave by wave
	var seen := {}
	for w in 5:
		run(8.0, func(): return r.left > 0 and r.wave == w + 1)
		seen[r.wave] = r.left
		if w == 2:
			# A site fires at us: a flare fools it. Without one it hits.
			var site: RefCounted = r.units.filter(func(q): return q.kind == "launcher")[0]
			r.hull = 3
			var arrive := func(with_flare: bool) -> void:
				for s in r.missiles.shots: r.missiles._end(s)
				behind(site, 2500.0)
				r._me = jet.state
				r.missiles.launch(site.pos + Vector3.UP * 5.0, Vector3.UP * 60.0 + Vector3.BACK * 80.0, site, false)
				run(1.0)
				check(g.weapon_status().threat, "threat is shown")
				if with_flare: check(r.drop_flares() == 1 and r.missiles.threat(jet.state.position) == null, "flare breaks the lock")
			arrive.call(true)
			run(9.0, func(): return not r.missiles.shots.any(func(s): return s.live))
			check(r.hull == 3, "no damage after the flare")
			arrive.call(false)
			run(12.0, func(): return r.hull < 3 or jet.model.crashed)
			check(r.hull == 2, "hit without a flare, hull %d" % r.hull)
			# A bomb on the bunker
			var bunker: RefCounted = r.units[0]
			jet.reset(Transform3D(Basis(), bunker.pos + Vector3(0, 300, 1500)), 200.0)
			r.weapon = 1
			run(8.0, func(): return g.has_aim and g.aim_point.z < bunker.pos.z + 6.0)
			r.shoot()
			run(12.0, func(): return bunker.life <= 0)
			check(bunker.life <= 0, "bomb on the bunker")
			r.weapon = 0
		for q in r.units:
			r.hurt(q, 99)
	check(seen == {1: 2, 2: 5, 3: 4, 4: 5, 5: 6}, "waves %s" % seen)
	run(8.0, func(): return not result.is_empty())
	check(result.get("success") == true and result.value > 3000, "finish: %s points, %s, %s" % [result.get("value"), result.get("medal"), result.get("details")])
	game.restart()
	await process_frame
	check(g.phase == g.COUNTDOWN and g.score == 0 and g.rule.wave == 0 and g.rule.hull == 3, "restart")
	run(9.0)
	result = {}
	g.rule.hull = 1
	g.rule.missiles.launch(jet.state.position - jet.state.velocity.normalized() * 300.0, jet.state.velocity * 1.5, g.rule.units[0], false)
	run(6.0, func(): return not result.is_empty())
	check(result.get("success") == false and result.reason == "You were shot down", "shot down: %s" % result.get("reason"))
	await begin()
	jet.model._crash("test")
	run(2.0)
	check(result.get("success") == false and result.reason == "You crashed", "crash: %s" % result.get("reason"))
	await begin()
	var t0 := Time.get_ticks_usec()
	g.rule.wave = 4; g.rule._next_wave()
	for i in 1200: g.tick(DT)
	print("  cost %.0f us per step" % ((Time.get_ticks_usec() - t0) / 1200.0))
	game.to_menu()
	await process_frame
	check(g.phase == g.IDLE and g.get_child_count() == 0 and g.weapon_status().is_empty(), "back to the menu")
	await begin()
	check(g.phase == g.RUN, "starts again from the menu")
	print("COMBAT problems=%d" % bad)
	quit(1 if bad else 0)
