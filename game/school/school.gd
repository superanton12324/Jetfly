extends Node3D
## Flight school. Runs the lessons of lessons.gd in the challenge mode under the ids school_1 .. school_12, and the combat school, school_c1 .. school_c7.
## Writes title, objective and next point onto the resting challenges node, so the HUD arrow and map work as in any challenge.
signal lesson_done(id: StringName, card: Dictionary)
signal step_done(index: int, how: String)            # how: done, skip, given

const Lessons := preload("res://school/lessons.gd")
const Goals := preload("res://school/goals.gd")
const Coach := preload("res://school/coach.gd")
const Radio := preload("res://school/radio.gd")
const Hud := preload("res://school/hud.gd")
const Turnip := preload("res://school/turnip.gd")
const Shooting := preload("res://school/shooting.gd")
const Arms := preload("res://school/range.gd")
const Tricks := preload("res://school/tricks.gd")
const Props := preload("res://school/props.gd")
const Save := preload("res://school/save.gd")
const Widget := preload("res://ui/menu/widget.gd")
enum { OFF, FLY, DOWN, OVER, CARD }
const REACH := 110.0
const BALLOON := 22.0
const SKIP_HOLD := 0.8
const REWARD := &"livery_turnip"

var phase := OFF
var lesson := {}
var index := 0
var goal := Goals.new()
var coach := Coach.new()
var radio := Radio.new()
var turnip := Turnip.new()
var shooting := Shooting.new()
var hud := Hud.new()
var tricks := Tricks.new()
var range_: RefCounted            # weapons and targets, only in combat lessons
var pressed := {}                 # tests hold keys here
var look_test := 0.0
var _sky := {}                    # the player's own time and weather while a lesson has another
var _rig: Node
var _show := 0.0
var mark_pos := PackedVector3Array()
var tally := {}
var card := {}                    # the last result, for the card page
var skip_hold := 0.0
var help := 0.0                   # 1 = the skip hint is shown large
var blink := 0.0                  # dark blink when the jet is put somewhere
var manual := false               # tests step everything themselves
var save_results := true
var fails := 0
var _done_t := -1.0               # seconds since the goal of this step was reached
var _notes := {}
var _marks: Array[MeshInstance3D] = []
var _wait := 0.0
var _last := Vector3.ZERO
var _paused_run := false
var _from_pause := -1

func _ready() -> void:
	add_to_group("school")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 110
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	goal.g = self; coach.g = self; shooting.g = self; hud.g = self; tricks.g = self
	turnip.process_mode = Node.PROCESS_MODE_PAUSABLE
	for n: Node in [radio, turnip, shooting, hud, tricks]: add_child(n)
	Game.mode_changed.connect(_on_mode)
	Game.pause_changed.connect(_on_pause)

func info() -> Node: return get_tree().get_first_node_in_group("challenges")
func menu() -> Node: return get_parent().nodes.get("menu") if "nodes" in get_parent() else null
func pad() -> bool: return Widget.pad_live
func running() -> bool: return phase == FLY or phase == DOWN or phase == OVER

# --- coming and going

func _on_pause(on: bool) -> void:
	if on: _paused_run = true
	elif _paused_run: _paused_run = false; _from_pause = Engine.get_process_frames()
	if phase != CARD: radio.pause(on)

func _on_mode(_m: int) -> void:
	var mine := Game.mode == Game.Mode.CHALLENGE and String(Game.challenge_id).begins_with("school_")
	if not mine:
		if phase != OFF: _leave()
		return
	# R in the air means this step again. Restart on the pause page and Again on the card mean the whole lesson.
	var again: bool = running() and phase != OVER and lesson.get("id", &"") == Game.challenge_id and _from_pause != Engine.get_process_frames()
	if again: _again.call_deferred()
	else: begin.call_deferred(Game.challenge_id)

func _leave() -> void:
	phase = OFF; lesson = {}
	radio.hush(); radio.pause(false)
	_clear_step(); _disarm(); _own_sky(); tricks.reset()
	turnip.park()
	if save_results: Save.flush()

func begin(id: StringName) -> void:
	if Game.mode != Game.Mode.CHALLENGE or Game.challenge_id != id: return
	radio.hush(); radio.pause(false)
	turnip.park(); tricks.reset(); _own_sky()
	lesson = Lessons.find(id); index = 0; fails = 0; card = {}; _notes = {}
	tally = {"grass": 0.0, "line_sum": 0.0, "line_t": 0.0, "low_t": 0.0, "low_ok": 0.0, "slow_bad": 0.0, "lead_bad": 0.0, "shots": 0, "hits": 0, "missiles": 0, "bombs": 0, "kills": 0, "corks": 0, "crashes": 0, "skips": 0, "given": 0, "time": 0.0, "brisk": 0.0}
	if save_results: Save.set_started()
	phase = FLY
	if lesson.has("arms") or Lessons.is_combat(id): _arm()
	else: _disarm()
	if lesson.has("sky"): _set_sky(lesson.sky)
	var tries := int(Save.lesson(id).get("tries", 0))
	if tries > 0: radio.say("rusty")
	_step(true)
	_track()

## The music of the free flight fits a lesson better than the one of a race.
func _track() -> void:
	var a: Node = get_parent().nodes.get("audio") if "nodes" in get_parent() else null
	if a: a._track = "roam"

func _again() -> void:
	if range_ and info().rule != range_: _arm()              # a restart clears the stage
	if phase == FLY and goal.kind == "again":
		_place(); goal.did("again")
	elif phase == DOWN or phase == FLY: _retry(phase == DOWN)
	_track()

## The weapons live on the challenges node, so that the HUD and the sound find them as in Combat.
func _arm() -> void:
	_disarm()
	var c := info()
	if c == null: return
	if c.stage: c.stage.queue_free()
	c.stage = Node3D.new(); c.stage.name = "Stage"; c.add_child(c.stage)
	range_ = Arms.new()
	range_.g = c; range_.c = {"speed": 200}; range_.school = self
	range_.prepare()
	c.rule = range_

func _disarm() -> void:
	var c := info()
	if range_ and c and c.rule == range_:
		c.rule = null; c.message = ""
		if c.stage: c.stage.queue_free()
		c.stage = null
	range_ = null

func _set_sky(sky: Dictionary) -> void:
	for k: String in sky:
		if not _sky.has(k): _sky[k] = Settings.get_value(k)
		Settings.set_value(k, sky[k], false)

func _own_sky() -> void:
	for k: String in _sky: Settings.set_value(k, _sky[k], false)
	_sky.clear()

func held(action: StringName) -> bool: return pressed.has(action) or not manual and Input.is_action_pressed(action)
func looking() -> float: return look_test if manual else float(Game.jet.pilot.look.x)

# --- steps

func step() -> Dictionary: return lesson.steps[index]

func _step(place: bool) -> void:
	_clear_step()
	var s := step()
	fails = 0; help = 0.0
	if place: _place()
	if s.has("sky"): _set_sky(s.sky)
	_begin_goal()
	var tag := "step%d" % index
	var words: Array = s.get("say_manual", s.say) if s.has("say_manual") and not Settings.get_value("assist") else s.say
	for w: String in words:
		if w.begins_with("*"): radio.say(w.substr(1), 2, 0.0, "story")
		else: radio.say(w, 2, 0.0, tag)

func _begin_goal() -> void:
	var st: JetState = Game.jet.state
	_done_t = -1.0
	goal = Goals.new(); goal.g = self; goal.s = step()
	goal.begin(st)
	coach.new_step()
	_make_marks(st)
	tricks.allowed = goal.kind in ["smoke", "horn"]
	if range_: range_.begin_step(goal.s, lesson, st)
	if goal.kind == "views" and "camera_rig" in Game.jet and Game.jet.camera_rig and _rig != Game.jet.camera_rig:
		_rig = Game.jet.camera_rig
		_rig.mode_changed.connect(func(_m: StringName) -> void: goal.did("views"))
	if goal.kind == "shoot" or goal.kind == "flares": shooting.begin(goal.kind, goal.s.n, st)
	if goal.kind == "join":
		var p := Vector3(4300, 0, 10300); p.y = World.surface_at(p.x, p.z) + 430.0
		turnip.fly(Turnip.CIRCLE, p, Vector3(0, 0, 72))
	elif goal.kind == "lead":
		var back := st.velocity.normalized() if st.airspeed > 20.0 else -st.basis.z
		if turnip.mode != Turnip.CIRCLE or turnip.pos.distance_to(st.position) > 600.0: turnip.pos = st.position - back * 120.0
		turnip.fly(Turnip.FOLLOW, turnip.pos, st.velocity)
	elif goal.kind == "watch":
		var p := Vector3(-14.0, World.height_at(0, 1500) + 60.0, 1950.0)
		turnip.fly(Turnip.LANDING, p, Vector3(0, -2, -48))
		turnip.bring_geese()
	elif turnip.mode != Turnip.PARKED and goal.kind == "touch": turnip.fly(Turnip.FOLLOW, turnip.pos, turnip.vel)
	_last = st.position

## Puts the jet at the start of this step.
func _place() -> void:
	var s := step(); var from: Dictionary = s if s.has("at") else lesson
	var jet := Game.jet
	jet.reset(Lessons.place(from.at, from.heading), from.speed)
	if s.get("gear", false) and from.speed > 40.0: jet.model.set_gear(true); jet.model.gear = 1.0
	_last = jet.state.position
	blink = 1.0

func _make_marks(st: JetState) -> void:
	mark_pos.clear()
	var s := step()
	if s.has("point"): mark_pos.append(Lessons.mark(s.point))
	if s.has("to"): mark_pos.append(Lessons.mark(s.to))
	for m: Variant in s.get("marks", []):
		var p: Vector3
		if m is Dictionary:
			var d := Vector3(st.velocity.x, 0, st.velocity.z)
			d = d.normalized() if d.length() > 10.0 else Vector3.BACK
			p = st.position + d.cross(Vector3.UP) * m.rel[0] + Vector3.UP * m.rel[1] + d * m.rel[2]
		else: p = Lessons.mark(m)
		mark_pos.append(p)
		var b := Props.put(self, "balloon", 12000.0)
		var size := 13.0 if s.get("low", false) else BALLOON
		b.scale = Vector3.ONE * size; b.position = p; b.rotation.y = randf() * TAU
		_marks.append(b)

func _clear_step() -> void:
	for b in _marks: if is_instance_valid(b): b.queue_free()
	_marks.clear(); mark_pos.clear()
	shooting.end()
	if range_: range_.clear_step()
	var c := info()
	if c and phase == OFF or c and lesson.is_empty(): c.active = false; c.has_next = false; c.title = ""; c.objective = ""; c.show_time = true; c.has_aim = false; c.total = 0; c.progress = 0

func _finish_step(how: String) -> void:
	radio.drop("step%d" % index)
	step_done.emit(index, how)
	index += 1
	if index >= lesson.steps.size(): _over(); return
	_step(how != "done" or step().get("fresh", false))          # fresh: this step needs its own room

## Same step from its start. counted: it went wrong, so he may have something to say about it.
func _retry(counted: bool) -> void:
	radio.drop("step%d" % index)
	_clear_step()
	if _done_t >= 0.0: phase = FLY; _finish_step("skip_free"); return      # it had been done already
	if counted: fails += 1
	if fails >= 4 and coach.hands < 20.0:
		tally.given += 1
		radio.say("for_you", 2)
		_finish_step("given")
		return
	phase = FLY
	_place(); _begin_goal()
	if not counted: return
	if fails == 2: radio.say("hint_skip", 2); help = 1.0
	elif fails == 3 and coach.hands < 20.0: radio.say("stubborn", 2)
	elif fails == 1: radio.say("again", 1)

func _crashed(st: JetState) -> void:
	phase = DOWN; _wait = 2.6; tally.crashes += 1
	radio.drop("step%d" % index)
	var why: String = Game.jet.model.crash_reason
	radio.say({"ground": "crash_ground", "water": "crash_water", "tree": "crash_tree", "building": "crash_building", "hard": "crash_hard", "hull": "crash_hard", "missile": "crash_hard"}.get(why, "crash_ground"), 3)
	if st == null: return

func skip() -> void:
	if phase == OVER: _wait = 0.0; _show = 0.0; radio.hush(); return
	if phase != FLY and phase != DOWN: return
	tally.skips += 1; skip_hold = 0.0
	phase = FLY
	radio.cut("step%d" % index)
	radio.say("skip", 2)
	_finish_step("skip")

# --- called by goals, coach and the range

func remark(group: String, cool: float, prio := 1) -> void: radio.say(group, prio, cool)
func foe_down(_u: RefCounted, _down: int, _need: int) -> void: tally.kills += 1
func dodged(n: int, of: int) -> void: if n < of: radio.say("praise", 1, 12.0)
func launched(_n: int) -> void: remark("c_incoming", 0.0, 3)
func corked() -> void:
	tally.corks += 1
	radio.say("l7_cork", 1, 6.0)

func tell(what: String, prio := 2) -> void: radio.say(what, prio, 0.0, "step%d" % index if prio == 2 else "")
func note(key: String, v: float) -> void:
	if not _notes.has(key): _notes[key] = []
	_notes[key].append(v)

func took_mark(i: int, d: float) -> void:
	note("centre", clampf(1.0 - (d - 25.0) / 85.0, 0.0, 1.0))
	pop(mark_pos[i], BALLOON)
	if i < _marks.size(): _marks[i].visible = false
	if d > 62.0: radio.say("edge", 1, 8.0)
	elif not radio.busy() or i == mark_pos.size() - 1: radio.say("pop", 1, 5.0)

func shot_one(n: int) -> void:
	if goal.s.n > 1: tell("l7_last" if n == goal.s.n - 1 else "pop", 1)

func half_way(_st: JetState) -> void:
	turnip.bring_geese()
	for w: String in goal.s.half: tell(w)

func sound(n: String, db := 0.0, pitch := 1.0, delay := 0.0) -> void:
	var a: Node = get_parent().nodes.get("audio") if "nodes" in get_parent() else null
	if a: a.sfx(n, db, pitch, delay)

## A turnip bursts: a puff of its own paint, and a sound.
func pop(at: Vector3, size: float) -> void:
	sound("target_down", -3.0, 1.35); sound("ring", -5.0)
	if manual or DisplayServer.get_name() == "headless": return
	var fx: Node3D = load("res://vfx/target_hit.tscn").instantiate()
	fx.auto_free = true; add_child(fx); fx.global_position = at; fx.play(clampf(size / 8.0, 1.0, 3.0))

# --- every step of the clock

func _physics_process(dt: float) -> void:
	if not manual and not get_tree().paused and running(): tick(dt)

func tick(dt: float) -> void:
	var st: JetState = Game.jet.state
	if turnip.mode != Turnip.PARKED: turnip.tick(dt, st)
	tricks.tick(dt, st)
	if range_ and (phase == FLY and not st.crashed or phase == OVER): range_.step_all(dt, st)
	if phase == FLY:
		tally.time += dt
		if st.crashed: _crashed(st)
		else:
			shooting.tick(dt, st)
			if not goal.done: goal.tick(dt, st, _last)
			coach.tick(dt, st)
			_facts(st)
			if maxf(absf(st.position.x), absf(st.position.z)) > 15200.0 or st.position.y > 7500.0 or _strayed(st): _fetch()
			elif goal.kind in ["touch", "stop"] and _overshot(st): _missed()
			elif goal.done and _done_t < 0.0: _praise(); _done_t = 0.0
			if _done_t >= 0.0:                # done: the next wish comes when he has finished his sentence, at most 7 s later
				_done_t += dt
				if goal.kind in ["touch", "stop", "airborne", "lead"] or _done_t > (14.0 if goal.kind == "join" else 7.0) or not radio.speaking("step%d" % index): _finish_step("done")
	_last = st.position
	_inform(st)

## Too far from everything this step is about.
func _strayed(st: JetState) -> bool:
	if range_ and goal.kind == "hunt" and range_.near and range_.near.flat: return st.position.distance_to(range_.near.pos) > 8000.0
	if mark_pos.is_empty(): return false
	return st.position.distance_to(mark_pos[mini(goal.next, mark_pos.size() - 1)]) > 9500.0

func _fetch() -> void:
	radio.say("fetch", 3); _retry(true)

func _overshot(st: JetState) -> bool:
	if goal.kind == "stop": return absf(st.position.z) > 1900.0 or not st.on_ground and goal.time > 6.0
	return st.position.z < -1500.0 and st.position.z > -6000.0 and absf(st.position.x) < 3000.0

func _missed() -> void:
	radio.say("l6_missed", 3); _retry(true)

func _praise() -> void:
	var mark: String = {"slow_hold": "held", "shoot": "shot", "flares": "fooled", "lead": "led", "dodge": "fooled"}.get(goal.kind, "")
	if mark != "": note(mark, 1.0)
	if goal.kind == "hunt" and range_.units.any(func(u: RefCounted) -> bool: return u.shoots): note("fooled", 1.0)
	match goal.kind:
		"touch":
			var t: Dictionary = Game.jet.last_touchdown
			var soft := clampf(1.0 - (absf(t.get("vertical_speed", 5.0)) - 2.0) / 9.0, 0.0, 1.0)
			note("soft", soft); note("middle", clampf(1.0 - (absf(Game.jet.state.position.x) - 4.0) / 18.0, 0.0, 1.0))
			radio.say("l6_soft" if soft > 0.65 else "l6_firm", 1)
		"airborne": if tally.brisk == 0.0: tally.brisk = tally.time
		"slower", "roll", "faster", "under", "slow_hold", "gear_down": if index % 2 == 1: radio.say("praise", 1, 25.0)

func _facts(st: JetState) -> void:
	if goal.kind == "marks" and not lesson.steps[index].get("low", false):
		if not _notes.has("steady"): _notes.steady = [0.0, 0.0]
		_notes.steady[0] += absf(st.vertical_speed); _notes.steady[1] += 1.0
	if lesson.id == &"school_3" and index == 2: _notes.climb = [goal.time]

func _inform(st: JetState) -> void:
	var c := info()
	if c == null or not running(): return
	c.active = true; c.title = lesson.title; c.show_time = false
	c.objective = lesson.title if phase == OVER else goal.s.text
	c.has_next = false; c.has_aim = false; c.total = 0; c.progress = 0; c.score = 0
	c.gunner = shooting if goal.kind == "shoot" else range_ if range_ else null      # so that the gun can be heard
	if phase == OVER: return
	if range_:
		if range_.near: c.next_point = range_.near.pos; c.has_next = true
		c.aim_point = range_.aim_at; c.has_aim = range_.aim_ok
		c.total = range_.need; c.progress = range_.down
	match goal.kind:
		"marks", "lead", "under":
			if goal.next < mark_pos.size(): c.next_point = mark_pos[goal.next]; c.has_next = true
			if goal.kind == "marks": c.total = mark_pos.size(); c.progress = goal.next
		"join": c.next_point = turnip.pos; c.has_next = true
		"touch": c.next_point = Vector3(0, World.height_at(0, 1200), 1200); c.has_next = st.position.z > 1500.0
		"shoot":
			c.next_point = shooting.target; c.has_next = true; c.total = goal.s.n; c.progress = shooting.hits
			c.aim_point = shooting.aim_at(st); c.has_aim = st.position.distance_to(shooting.target) < 1900.0
		"flares": c.total = goal.s.n; c.progress = shooting.fooled

func _process(dt: float) -> void:
	if manual: return
	var real := minf(dt / maxf(Engine.time_scale, 0.01), 0.1)
	if not get_tree().paused or phase == CARD: clock(real)
	if goal.kind == "logbook" and phase == FLY and menu() and menu().stack.has("logbook"): goal.did("logbook")
	if running() and not get_tree().paused:
		shooting.draw(get_viewport().get_camera_3d(), Game.jet.state)
		if range_: range_.frame(dt)

## Real seconds: the radio, the wait after a crash, holding the skip key. They do not slow down with the crash.
func clock(dt: float) -> void:
	radio.tick(dt)
	blink = move_toward(blink, 0.0, dt * 2.6)
	if not running(): return
	if not manual and coach.hands > 80.0 and phase == FLY and menu() and not Shot.active:      # nobody there: wait properly instead of crashing on
		coach.hands = 0.0; Game.set_paused(true); menu().go("pause"); return
	if not manual:
		if Input.is_physical_key_pressed(KEY_T) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK): skip_hold += dt
		else: skip_hold = 0.0
		if skip_hold > SKIP_HOLD: skip_hold = -1e6; skip()
	_wait -= dt; _show -= dt
	if phase == DOWN and _wait <= 0.0: _retry(true)
	elif phase == OVER and (_wait <= 0.0 or not radio.busy() and _show <= 0.0): _show_card()

func _input(e: InputEvent) -> void:
	if not running(): return
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton or (e is InputEventMouseMotion and e.relative.length() > 3.0) or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.3):
		coach.hands = 0.0

# --- the end

func _over() -> void:
	index = lesson.steps.size() - 1
	if range_: range_.alive = false; range_.aim_ok = false; range_.gun.firing = false      # what burns and sinks goes on
	else: _clear_step()
	phase = OVER; _wait = 26.0; _show = lesson.get("show", 0.0); tricks.allowed = false
	card = grade()
	radio.drop("story")
	for w: String in lesson.end: radio.say(w, 2)
	sound("finish", -4.0)
	if card.rank > 0 and lesson.id == &"school_8" and save_results and not manual: ExploreSave.give(REWARD)
	if save_results: card.better = Save.record(lesson.id, card.rank, card.score)

func _show_card() -> void:
	phase = CARD
	lesson_done.emit(lesson.id, card)
	radio.say("attended" if card.rank == 0 else ["", "bronze", "silver", "gold"][card.rank], 2)
	var c := info()
	if c: c.active = false; c.has_next = false; c.has_aim = false; c.show_time = true
	if menu():
		menu().result = {"id": lesson.id, "r": card}
		menu()._guard = Time.get_ticks_msec() + 500
		Game.set_paused(true)
		menu().go("school_card")

static func _mean(a: Array) -> float: return 0.0 if a.is_empty() else a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / a.size()

const WORDS := {"line": "Down the middle", "brisk": "No dawdling", "centre": "Through the middle of the turnips", "steady": "Level turns", "climb": "Quick climb", "slow": "Soup on the wing",
	"low": "Below the line", "roll": "Tidy rolls", "loop": "Round loops", "soft": "Soft landing", "middle": "Middle of the runway", "rounds": "Short squirts", "corks": "No corks", "calm": "Kind to an old lady",
	"aim": "Rounds that hit", "quick": "No dawdling", "rockets": "One rocket each", "bombs": "Bombs in the ring", "curious": "Tried everything", "nerves": "Still in one piece", "own": "All by yourself"}

## 0..1 for one thing that counts.
func measure(key: String) -> float:
	match key:
		"line": return 0.0 if tally.line_t <= 0.0 else clampf(1.0 - (tally.line_sum / tally.line_t - 3.0) / 17.0, 0.0, 1.0) * clampf(1.0 - tally.grass / 3.0, 0.0, 1.0)
		"brisk": return 0.0 if tally.brisk <= 0.0 else clampf(1.0 - (tally.brisk - 30.0) / 60.0, 0.0, 1.0)
		"steady": return 0.0 if not _notes.has("steady") else clampf(1.0 - (_notes.steady[0] / maxf(_notes.steady[1], 1.0) - 7.0) / 28.0, 0.0, 1.0)
		"climb": return 0.0 if not _notes.has("climb") else clampf(1.0 - (_notes.climb[0] - 28.0) / 40.0, 0.0, 1.0)
		"slow": return 0.0 if not _notes.has("held") else clampf(1.0 - tally.slow_bad / 14.0, 0.0, 1.0)
		"low": return clampf(tally.low_ok / maxf(tally.low_t, 20.0) * 1.15, 0.0, 1.0)
		"rounds": return 0.0 if not _notes.has("shot") else clampf(1.0 - (float(tally.shots) - 150.0) / 550.0, 0.0, 1.0)
		"corks": return 0.0 if not _notes.has("fooled") else clampf(1.0 - tally.corks / 3.0, 0.0, 1.0)
		"calm": return 0.0 if not _notes.has("led") else clampf(1.0 - tally.lead_bad / 25.0, 0.0, 1.0)
		"aim": return clampf(float(tally.hits) / maxf(tally.shots, 1.0) / 0.15, 0.0, 1.0)
		"quick": return clampf(1.0 - (tally.time - lesson.par) / lesson.par, 0.0, 1.0)
		"rockets": return 0.0 if tally.missiles == 0 else clampf(1.0 - (tally.missiles - tally.kills) / 4.0, 0.0, 1.0)
		"bombs": return _mean(_notes.get("bomb", []))
		"curious": return clampf(1.0 - float(tally.skips + tally.given) / lesson.steps.size(), 0.0, 1.0)
		"nerves": return clampf(1.0 - tally.crashes * 0.3, 0.0, 1.0)
		"own": return clampf(1.0 - (tally.skips + tally.given) * 0.5, 0.0, 1.0)
	return _mean(_notes.get(key, []))

func grade() -> Dictionary:
	var lines := []; var sum := 0.0
	var w: Dictionary = lesson.weights.duplicate(); w.nerves = 25; w.own = 15
	for k: String in w:
		var v := measure(k); sum += v * w[k]
		lines.append({"label": WORDS[k], "value": "%d of %d" % [roundi(v * w[k]), w[k]]})
	var score := roundi(sum)
	var rank := 3 if score >= 85 and tally.crashes == 0 else 2 if score >= 65 else 1
	if (tally.skips + tally.given) * 2 >= lesson.steps.size(): rank = 0
	return {"rank": rank, "score": score, "lines": lines, "better": false, "time": tally.time}
