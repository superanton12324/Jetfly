extends RefCounted
## Watches the pupil for typical mistakes and picks the word that helps. Also knows when somebody has gone away.
var g: Node3D
var hands := 0.0                  # seconds since the last key, mouse or stick
var stuck := 0.0                  # seconds without progress in this step
var _best := 0.0
var _hold := {}
var _low := false
var _far_from := 0.0
var _rung := 0

func new_step() -> void:
	stuck = 0.0; _best = 0.0; _hold.clear(); _far_from = 1e9; _rung = 0

## True once when cond has been true for sec; needs to be false before it can fire again.
func _for(key: String, cond: bool, sec: float, dt: float) -> bool:
	if not cond: _hold[key] = 0.0; return false
	var was: float = _hold.get(key, 0.0)
	_hold[key] = was + dt
	return was < sec and was + dt >= sec

func tick(dt: float, st: JetState) -> void:
	var s: Dictionary = g.goal.s; var kind: String = s.kind; var r: Node = g.radio
	hands += dt
	var figure := kind == "roll" or kind == "loop"
	# --- danger
	# Along the river the warning is on most of the time: there only a real dive counts
	var dive: bool = st.warning == "PULL UP" and kind != "touch" and (not s.get("low", false) or st.vertical_speed < -22.0 or st.agl < 12.0 and st.vertical_speed < -5.0)
	if dive and _for("pull", true, 0.12, dt): r.say("pull_up", 3, 9.0)
	elif not dive: _hold["pull"] = 0.0
	if _for("stall", st.stalling and not st.on_ground and not figure, 0.5, dt): r.say("stall", 3, 9.0)
	# --- habits
	if not st.on_ground and st.airspeed > 105.0 and st.agl < (11.0 if s.get("low", false) else 16.0) and st.gear < 0.5: _low = true
	elif _low and st.agl > 26.0: _low = false; r.say("near", 1, 14.0)
	if _for("inv", st.basis.y.y < -0.35 and not figure, 3.0, dt): r.say("inverted", 1, 20.0)
	if _for("gear", st.gear > 0.5 and st.airspeed > 165.0 and st.agl > 90.0 and kind != "gear_up" and not s.get("gear", false), 2.5, dt): r.say("gear_fast", 1, 25.0)
	if s.get("runway", false):
		var grass := st.on_ground and absf(st.position.x) > 23.5
		if grass: g.tally.grass += dt
		if st.on_ground and st.airspeed > 15.0: g.tally.line_sum += absf(st.position.x) * dt; g.tally.line_t += dt
		if _for("grass", grass, 0.4, dt): r.say("off_runway", 1, 9.0)
	if s.get("low", false) and kind == "marks":
		g.tally.low_t += dt
		if st.agl < 72.0 and st.agl > 12.0: g.tally.low_ok += dt
		if _for("high", st.agl > 85.0, 2.0, dt): r.say("l4_high", 1, 11.0)
		if _for("wet", st.agl < 16.0, 0.4, dt): r.say("l4_low", 1, 11.0)
	if kind in ["slower", "slow_hold"] and _for("fast", st.airspeed > s.v + 6.0 and st.throttle > 0.42, 6.0, dt): r.say("too_fast", 1, 14.0)
	if kind == "touch" and _for("hot", st.airspeed > 135.0 and st.position.z < 5200.0 and st.position.z > 1500.0, 1.5, dt): r.say("too_fast", 1, 14.0)
	if kind == "touch" and st.agl < 32.0 and absf(st.position.z) < 1900.0 and not st.on_ground and _for("flare", true, 0.05, dt) and not g.lesson.get("exam", false): r.say("l6_flare", 1, 30.0)
	if kind == "lead":
		var bad := st.airspeed > 138.0 or st.position.distance_to(g.turnip.pos) > 420.0
		if bad: g.tally.lead_bad += dt
		if _for("lead", bad, 3.0, dt): r.say("l8_wait", 1, 16.0)
	if kind == "join" and _for("beside", st.position.distance_to(g.turnip.pos) < 300.0, 0.5, dt): r.say("l8_beside", 1, 99.0)
	if kind == "marks" or kind == "join":
		var to: Vector3 = (g.turnip.pos if kind == "join" else g.mark_pos[mini(g.goal.next, g.mark_pos.size() - 1)]) - st.position
		if _for("away", to.normalized().dot(st.velocity.normalized()) < -0.2, 3.5, dt): r.say("wrong_way", 1, 12.0)
	# --- no progress: a friendly word, then more help, then the way out
	if g.goal.progress > _best + 0.02: _best = g.goal.progress; stuck = 0.0; _rung = 0
	elif r.busy() and hands < 20.0: pass            # he is still explaining
	else: stuck += dt
	if stuck > [13.0, 28.0, 45.0, 75.0, 110.0][mini(_rung, 4)]:
		if _rung == 1 and hands > 20.0 or _rung == 3 and hands > 40.0: r.say("ignored", 1, 20.0)
		elif _rung == 2 or _rung == 4: r.say("hint_skip", 1, 30.0); g.help = 1.0
		elif kind in ["marks", "touch", "join", "lead", "watch"]: r.say("idle_talk", 0, 40.0)       # nothing is wrong, it is only a long way
		else: r.say("wait", 1, 12.0)
		_rung += 1
		if _rung > 4: _rung = 3; stuck = 46.0
