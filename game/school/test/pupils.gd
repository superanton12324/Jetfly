extends SceneTree
## Flies every lesson with the real flight model: tools/gd script res://school/test/pupils.gd -- [--who=good,clumsy,idle] [--lesson=1..8] [--talk]
## good: does what is asked. clumsy: weaves, crashes, forgets, comes in hard. idle: touches nothing. Prints one line per flight and fails when a lesson cannot be ended.
const DT := 1.0 / 120.0
var g: Node3D
var jet: Node3D
var m: RefCounted
var st: JetState
var who := ""
var t := 0.0
var step_t := 0.0
var trouble := 0                 # what the clumsy one still has to break in this lesson
var broken := {}
var events := []
var bad := 0
var _yaw := 0.0

func _initialize() -> void: _go.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _go() -> void:
	await process_frame
	var Save: GDScript = load("res://school/save.gd")
	Save.use("user://test_school.cfg")
	load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var game := root.get_node("Game")
	jet = load("res://challenges/test/pilot_jet.gd").new(); root.add_child(jet)
	m = jet.model; st = jet.state; game.jet = jet
	g = load("res://school/school.gd").new(); g.manual = true
	root.add_child(g)
	g.step_done.connect(func(i: int, how: String) -> void: events.append("%d%s@%d" % [i + 1, {"done": "", "skip": "s", "given": "g", "skip_free": "f"}[how], roundi(t)]); step_t = 0.0)
	var L: Array = load("res://school/lessons.gd").LIST
	var pick := _arg("lesson", "")
	for w in _arg("who", "good,clumsy,idle").split(","):
		who = w
		for i in L.size():
			if pick != "" and int(pick) != i + 1: continue
			await _lesson(L[i], game)
	print("PUPILS problems=%d" % bad)
	quit(1 if bad else 0)

func _lesson(l: Dictionary, game: Node) -> void:
	seed(7); t = 0.0; step_t = 0.0; events = []; broken = {}; g.radio.log_.clear(); g.coach.hands = 0.0
	game.start_challenge(l.id)
	await process_frame
	var most := 420.0 if who != "idle" else 240.0
	var low := 1e9; var wrong := ""; var was := false
	while t < most and g.phase != g.CARD:
		t += DT; step_t += DT
		if who != "idle": g.coach.hands = 0.0
		if not st.crashed and g.phase == g.FLY: _pilot()
		elif g.phase == g.OVER: _go_to(st.position + Vector3(st.velocity.x, 0, st.velocity.z).normalized() * 2000.0 + Vector3.UP * 100.0)
		jet.step(DT)
		g.tick(DT); g.clock(DT)
		if not st.on_ground: low = minf(low, st.agl)
		if st.crashed and not was: print("        crash %s step %d t=%d pos=%s v=%d vs=%d gear=%.1f thr=%.2f" % [m.crash_reason, g.index + 1, roundi(t), st.position.round(), roundi(st.airspeed), roundi(st.vertical_speed), st.gear, m.throttle])
		if st.crashed and not was: broken["%d" % g.index] = true
		was = st.crashed
		if not st.position.is_finite(): wrong = "position not finite"; break
	var card: Dictionary = g.card
	var said: Array = g.radio.log_
	if who != "idle" and g.phase != g.CARD: wrong = "did not end, step %d %s" % [g.index + 1, g.goal.kind]
	if who == "good" and (g.tally.crashes > 0 or g.tally.given > 0 or card.get("rank", 0) < 3): wrong += " not a gold flight"
	if who == "clumsy" and (g.tally.crashes == 0 or card.get("rank", 3) >= 3): wrong += " clumsy got away with it"
	var twice := 0
	for k in range(1, said.size()): twice += 1 if said[k] == said[k - 1] and not said[k].begins_with("l") else 0
	if twice > 0: wrong += " %d lines twice in a row" % twice
	if wrong != "": bad += 1
	print("%-6s %s  t=%3d phase=%d step=%d/%d crashes=%d given=%d score=%s rank=%s lines=%d low=%d steps[%s] %s" % [who, l.id, roundi(t), g.phase, g.index + 1, l.steps.size(), g.tally.crashes, g.tally.given, card.get("score", "-"), card.get("rank", "-"), said.size(), roundi(low), " ".join(events), "BAD " + wrong if wrong != "" else ""])
	if not card.is_empty(): print("        ", ", ".join(card.lines.map(func(x: Dictionary) -> String: return "%s %s" % [x.label, x.value])))
	if "--talk" in OS.get_cmdline_user_args(): print("        ", " ".join(said))
	game.to_menu()
	await process_frame
	if g.phase != g.OFF or g._marks.size() > 0: bad += 1; print("  BAD menu did not clear")

func _go_to(p: Vector3) -> void:
	m.aim_on = true; m.stick = Vector2.ZERO; m.aim = (p - m.pos).normalized()

func _pace(v: float) -> void:
	var d: float = v - m.speed
	m.throttle = clampf(0.5 + d * 0.05, 0.0, 1.0); m.afterburner_on = v > 290.0 and d > 5.0; m.brake = clampf((-d - 8.0) * 0.06, 0.0, 1.0) if not st.on_ground else 0.0

func _pilot() -> void:
	m.stick = Vector2.ZERO; m.turn = 0.0; m.rudder = 0.0; m.brake = 0.0; m.aim_on = false
	g.shooting.fire_test = false
	if who == "idle": m.throttle = 0.5 if not st.on_ground else 0.0; m.afterburner_on = false; return
	if st.on_ground and g.goal.kind in ["faster", "airborne"]:      # as pilot.gd does with the key held
		m.throttle = 1.0; m.afterburner_on = true
		if m.speed > 78.0: m.stick.y = 0.6
		if who == "clumsy" and step_t < 25.0: m.throttle = 0.35; m.afterburner_on = false; m.stick.y = 0.0; m.rudder = 0.5 * clampf(1.0 - m.speed / 40.0, 0.1, 1.0) if m.speed < 60.0 else 0.0
		return
	var k: String = g.goal.kind; var s: Dictionary = g.goal.s; var clumsy := who == "clumsy"
	var key := "%d" % g.index
	# The clumsy one dives into the ground once in the first two flying steps of each lesson, and dawdles
	if clumsy and not st.on_ground and not broken.has(key) and broken.size() < 2 and step_t > 2.0:
		if step_t > 30.0: broken[key] = true
		m.assist = false; m.arcade = false
		_go_to(m.pos + Vector3(st.velocity.x, -900.0 if st.agl > 60.0 else -200.0, st.velocity.z)); m.throttle = 1.0
		return
	m.assist = true; m.arcade = true
	if clumsy and step_t < 5.0: m.throttle = 0.5; return
	var wob := Vector3(sin(t * 0.9) * 90.0, sin(t * 0.6) * 60.0, cos(t * 0.8) * 90.0) if clumsy else Vector3.ZERO
	var ahead: Vector3 = Vector3(st.velocity.x, 0, st.velocity.z).normalized() * 1500.0
	match k:
		"faster":
			m.throttle = 1.0; m.afterburner_on = s.v > 300.0 and not st.on_ground
			if st.on_ground: m.rudder = clampf(-(0.0 - st.position.x) * 0.05, -1, 1) if clumsy else 0.0
		"airborne": m.throttle = 1.0
		"gear_up", "gear_down":
			_go_to(st.position + ahead + Vector3.UP * (120.0 if k == "gear_up" else -30.0)); _pace(200.0 if k == "gear_up" else 112.0)
			if step_t > 3.0: m.set_gear(k == "gear_down")
		"marks":
			_go_to(g.mark_pos[mini(g.goal.next, g.mark_pos.size() - 1)] + wob)
			var v := 170.0 if s.get("low", false) else 330.0 if g.lesson.id == &"school_3" else 200.0
			_pace(v)
		"slower", "slow_hold": _go_to(st.position + ahead + wob); _pace(s.v - 8.0)
		"under": _go_to(g.mark_pos[0] + Vector3(0, 6, 0)); _pace(150.0)
		"roll":
			if clumsy and step_t < 8.0: return
			m.stick = Vector2(1.0 if s.dir >= 0.0 else -1.0, 0.0); m.throttle = 0.7
		"loop": m.stick = Vector2(0, 1.0); m.throttle = 1.0; m.afterburner_on = true
		"touch": _land(clumsy)
		"stop": m.throttle = 0.0; m.brake = 1.0
		"shoot":
			var to: Vector3 = g.shooting.target - st.position
			var lead: Vector3 = to + Vector3.UP * 4.9 * pow(to.length() / 1030.0, 2.0)
			# the guide ring is brought over the balloon
			var err: Vector3 = (g.shooting.target - g.shooting.aim_at(st)).limit_length(120.0) if to.length() < 1600.0 else Vector3.ZERO
			_go_to(st.position + lead + err * 1.2 + wob * 0.3); _pace(160.0)
			g.shooting.fire_test = to.length() < 900.0 and err.length() < (22.0 if not clumsy else 90.0)
		"flares":
			_go_to(st.position + ahead + wob); _pace(190.0)
			var h: Vector3 = g.shooting.threat(st.position)
			if h != Vector3.INF and h.distance_to(st.position) < (650.0 if not clumsy or g.tally.corks > 0 else 1.0): g.shooting.flare_test = true
		"join":
			var d: float = g.turnip.pos.distance_to(st.position)
			_go_to(g.turnip.pos + g.turnip.vel * minf(d / 150.0, 3.0) + Vector3(0, 25, 0)); _pace(clampf(85.0 + (d - 80.0) * 0.12, 88.0, 210.0))
		"lead": _go_to(g.mark_pos[0]); _pace(118.0 if not clumsy else 190.0)
		"watch": m.throttle = 0.0; m.brake = 1.0

func _land(clumsy: bool) -> void:
	var touch := Vector3(0, 40.0 + 2.0, 1200.0)
	var along := st.position.z - touch.z
	if st.gear < 0.5 and along < 7000.0: m.set_gear(true)
	if along < 0.0 or absf(st.position.x) > along * 0.8 + 60.0 or st.velocity.z > 0.0 and along < 3500.0:
		_go_to(Vector3(0, touch.y + 330.0, 7600.0) if along < 5600.0 else Vector3(0, touch.y + 300.0, 4000.0)); _pace(130.0)
		if along < 0.0 and st.agl < 40.0 and absf(st.position.x) < 25.0: _go_to(st.position + Vector3(0, -30.0, -600.0)); m.throttle = 0.0
		return
	var z := maxf(along - 700.0, -200.0)
	var h := touch.y + z * tan(deg_to_rad(3.0)) if z > 0.0 else touch.y
	_go_to(Vector3(0, maxf(h, touch.y), touch.z + z)); _pace(88.0 if not clumsy else 105.0)
	if st.agl < 22.0:
		_go_to(st.position + Vector3(-st.position.x * 0.6, -5.0 if not clumsy else -26.0, -200.0)); m.throttle = 0.2 if not clumsy else 0.5
