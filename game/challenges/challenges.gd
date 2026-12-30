extends Node3D
## Runs the challenge in Game.challenge_id: countdown, rules, splits, medals, best-run ghost.
## The HUD reads the properties below from the node group "challenge_info".
signal countdown_tick(n: int)                        # 3, 2, 1, 0 = go
signal checkpoint(index: int, total: int, delta: float)   # delta against the best run, NAN without one
signal gate_missed(index: int)
signal target_hit(left: int)

enum { IDLE, COUNTDOWN, RUN, DONE }
const Catalog := preload("res://challenges/catalog.gd")
const Progress := preload("res://challenges/progress.gd")
const Ghost := preload("res://challenges/ghost.gd")
const Guide := preload("res://challenges/guide.gd")
const RULES := {"rings": "rings", "gates": "rings", "radar": "radar", "landing": "landing", "targets": "targets",
	"speed": "speed", "formation": "formation", "aerobatics": "aerobatics", "combat": "combat"}
const FLY_IN := 3.0               # seconds of countdown, the jet flies itself up to the start line

# For the HUD
var active := false
var title := ""
var objective := ""
var time := 0.0
var score := 0
var progress := 0
var total := 0
var next_point := Vector3.ZERO
var has_next := false
var message := ""
var message_time := 0.0           # seconds the message still has to live
var exposure := 0.0               # 0..1, radar only
var countdown := 0
var aim_point := Vector3.ZERO     # where the gun hits, targets only
var has_aim := false
var best_value := 0.0             # best result so far, 0 = none
var show_time := true             # false where only the score counts

var phase := IDLE
var c := {}
var rule: RefCounted
var gunner: Object                # flight school: the node with gun and hits, for the sound
var stage: Node3D                 # everything a challenge puts in the world
var guide: Node3D
var ghost: Node3D
var splits := []
var best := {}
var manual := false               # tests call tick() themselves
var save_results := true
var _clock := 0.0
var _last_pos := Vector3.ZERO
var _record := {}
var _next_sample := 0.0
var _old_settings := {}
var _fail_wait := -1.0
var _fail_reason := ""

func _ready() -> void:
	add_to_group("challenge_info")
	add_to_group("challenges")
	process_physics_priority = 100        # after the jet
	Game.mode_changed.connect(func(_m): _on_mode())
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var k := InputEventKey.new(); k.physical_keycode = KEY_ENTER
		var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", k)
		InputMap.action_add_event("fire", m)

func _exit_tree() -> void:
	_restore_settings()

func _on_mode() -> void:
	clear()
	if Game.mode == Game.Mode.CHALLENGE:
		# Other modules react to the mode change first.
		begin.call_deferred(Game.challenge_id)
	else:
		_restore_settings()

func clear() -> void:
	phase = IDLE; active = false; rule = null; gunner = null
	if stage:
		stage.queue_free()
	stage = null; guide = null; ghost = null
	title = ""; objective = ""; time = 0.0; score = 0; progress = 0; total = 0; has_next = false
	message = ""; message_time = 0.0; exposure = 0.0; countdown = 0; has_aim = false; show_time = true
	splits = []; _record = {}; _next_sample = 0.0; _fail_wait = -1.0

func begin(id: StringName) -> void:
	if Game.mode != Game.Mode.CHALLENGE and not manual:
		return
	if String(id).begins_with("school_"): return        # flown by school/school.gd, which may have put its own things on the stage by now
	clear()
	c = Catalog.find(id)
	if c.is_empty():
		push_warning("challenges: unknown id %s" % id)
		return
	_apply_settings()
	active = true
	title = c.title
	best = Progress.best(id)
	best_value = best.get("value", 0.0)
	stage = Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	guide = Guide.new()
	stage.add_child(guide)
	rule = load("res://challenges/rules/%s.gd" % RULES[c.type]).new()
	rule.g = self
	rule.c = c
	rule.prepare()
	if rule.with_ghost:
		var d := Progress.load_ghost(id)
		if d.has("t"):
			ghost = Ghost.new()
			stage.add_child(ghost)
			ghost.setup(d)
	_place_jet()
	phase = COUNTDOWN
	_clock = 0.0
	countdown = 3
	countdown_tick.emit(3)

func _place_jet() -> void:
	var jet := Game.jet
	if jet == null or not jet.has_method("reset"):
		return
	var x: Transform3D = rule.start
	var v: float = rule.start_speed
	var back := x
	back.origin -= -x.basis.z * v * FLY_IN
	# Fly in where the air behind the start is free, else hang still at the start.
	var free := absf(back.origin.x) < 15600.0 and absf(back.origin.z) < 15600.0
	for i in 12:
		var p := back.origin.lerp(x.origin, i / 11.0)
		free = free and p.y - World.surface_at(p.x, p.z) > 45.0
	jet.reset(back if free else x, v)
	if "controls_enabled" in jet:
		jet.controls_enabled = false
	if not free and "hold" in jet:
		jet.hold = true
	_last_pos = jet.state.position if "state" in jet else x.origin

## Weapons, lock and threats for the HUD. Empty when there is no combat.
func weapon_status() -> Dictionary:
	return rule.weapon_status() if active and rule and rule.has_method("weapon_status") else {}

func _physics_process(dt: float) -> void:
	if not manual and phase != IDLE:
		tick(dt)

func tick(dt: float) -> void:
	message_time = maxf(message_time - dt, 0.0)
	if message_time == 0.0:
		message = ""
	var jet := Game.jet
	if jet == null or phase == IDLE:
		return
	var s: JetState = jet.state
	match phase:
		COUNTDOWN:
			_clock += dt
			rule.countdown(dt)
			var n := ceili(FLY_IN - _clock)
			if n != countdown:
				countdown = maxi(n, 0)
				countdown_tick.emit(countdown)
			if _clock >= FLY_IN:
				phase = RUN
				if "controls_enabled" in jet:
					jet.controls_enabled = true
				if "hold" in jet:
					jet.hold = false
				say("Go!", 1.2)
			_last_pos = s.position
		RUN:
			if s.crashed or _fail_wait >= 0.0:
				if _fail_wait < 0.0:
					fail("You crashed")
				_fail_wait -= dt
				if _fail_wait <= 0.0:
					_end(false, {"value": score, "details": rule.details()} if rule.has_method("weapon_status") else {})
				return
			time += dt
			rule.tick(dt, s, _last_pos)
			_last_pos = s.position
			if rule and rule.with_ghost and time >= _next_sample:
				_next_sample += 0.1
				_sample(s)

func _process(dt: float) -> void:
	if phase == IDLE or rule == null:
		return
	rule.frame(dt)
	if ghost:
		ghost.at_time(time if phase == RUN else (0.0 if phase == COUNTDOWN else time + 100.0))
	guide.visible = has_next and rule.with_guide and phase in [COUNTDOWN, RUN]

func say(text: String, seconds := 2.0) -> void:
	message = text
	message_time = seconds

## Time at a gate, compared with the best run. Returns text such as "-0.42".
func split(index: int, of: int) -> String:
	splits.append(time)
	var old: Array = best.get("splits", [])
	var d := NAN
	if old.size() == of and index < old.size():
		d = time - old[index]
	checkpoint.emit(index, of, d)
	return "" if is_nan(d) else ("%+.2f" % d).replace("-", "−")

func _sample(s: JetState) -> void:
	if _record.is_empty():
		_record = {"t": PackedFloat32Array(), "p": PackedVector3Array(), "q": PackedFloat32Array()}
	var q := s.basis.get_rotation_quaternion()
	_record.t.append(time)
	_record.p.append(s.position)
	_record.q.append_array([q.x, q.y, q.z, q.w])

## The run is over without a result. The HUD shows the reason, the result follows shortly after.
func fail(reason: String) -> void:
	_fail_reason = reason
	_fail_wait = 1.6
	has_next = false
	say(reason, 3.0)

func finish(value: float, details: Array) -> void:
	_end(true, {"value": value, "details": details})

func _end(ok: bool, r: Dictionary) -> void:
	phase = DONE
	var jet: Node3D = Game.jet
	if jet and "model" in jet and not jet.model.crashed and not jet.model.on_ground and c.type != "landing":
		jet.model.safe = true
	has_next = false
	has_aim = false
	countdown = 0
	var value: float = r.get("value", 0.0)
	var medal := Catalog.medal_for(c, value) if ok else "none"
	var old: float = best.get("value", 0.0)
	var is_best := false
	if ok and save_results:
		is_best = Progress.record(c.id, value, medal, splits)
		if is_best and rule.with_ghost and not _record.is_empty():
			Progress.save_ghost(c.id, _record)
	var res := {"success": ok, "time": time, "score": value if c.metric == "score" else 0.0, "value": value, "medal": medal,
		"medal_rank": Catalog.MEDAL_RANK[medal], "best": old, "new_best": is_best, "splits": splits, "reason": "" if ok else _fail_reason,
		"next_goal": _next_goal(value, medal) if ok else "", "details": r.get("details", [])}
	if ok:
		say(("New record! " if is_best and old > 0.0 else "") + (Catalog.MEDAL_NAMES[medal] if medal != "none" else "Finished"), 4.0)
	Game.challenge_finished.emit(c.id, res)

func _next_goal(value: float, medal: String) -> String:
	var want := ""
	for m in ["bronze", "silver", "gold"]:
		if Catalog.MEDAL_RANK[m] == Catalog.MEDAL_RANK[medal] + 1:
			want = m
	if want == "":
		return "You have gold. Beat your own time!" if c.metric == "time" else "You have gold. Beat your own record!"
	var gap := absf(value - float(c.medals[want]))
	var text := "%.1f s" % gap if c.metric == "time" else "%d %s" % [ceili(gap), c.unit]
	return "%s at %s. You need %s more." % [Catalog.MEDAL_NAMES[want], Catalog.format_result(c, c.medals[want]), text]

# Weather and time of day belong to some challenges; the player's own choice comes back afterwards.
func _apply_settings() -> void:
	_restore_settings()
	for k in ["weather", "time_of_day"]:
		if c.has(k):
			_old_settings[k] = Settings.get_value(k)
			Settings.set_value(k, c[k], false)

func _restore_settings() -> void:
	for k in _old_settings:
		Settings.set_value(k, _old_settings[k])
	_old_settings = {}
