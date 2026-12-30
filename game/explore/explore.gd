extends Node3D
## Director of explore/: secrets, stunts, events and rewards. Works in free roam only; see NOTES.md.
const Catalog := preload("res://explore/catalog.gd")
const Save := preload("res://explore/save.gd")
const Secrets := preload("res://explore/secrets.gd")
const Stunts := preload("res://explore/stunts.gd")
const Events := preload("res://explore/events.gd")
const Rewards := preload("res://explore/rewards.gd")
const Hud := preload("res://explore/hud.gd")
const SOUNDS := ["x_find", "x_stunt", "x_chain", "x_pipe", "x_horn", "x_tick", "x_whoosh", "x_geese", "x_radio"]

var secrets := Secrets.new()
var stunts := Stunts.new()
var events := Events.new()
var rewards := Rewards.new()
var hud := Hud.new()
var radio := 0.0                  # beacon strength for the HUD
var _audio: Node
var _sky: Node
var _on := false
var _last := Vector3.ZERO
var _slow := 0.0
var _tick := 0.0
var _painted: Node3D
var _painted_id: StringName
var _wing: Dictionary = {}        # the Dandelion in the air
var _engine := AudioStreamPlayer3D.new()

func _ready() -> void:
	add_to_group("explore")
	for n: Node in [secrets, events, rewards, hud]: add_child(n)
	hud.runner = self
	if String(Shot.args.get("explore", "")).contains("fill"): _fill_test()
	secrets.build()
	rewards.ring_mesh = secrets._ring_mesh; rewards.ring_mat = secrets._ring_mat
	secrets.found.connect(_on_found)
	secrets.sfx = sound
	events.paint = secrets.paint; events.secrets = secrets; events.sfx = sound
	events.invited.connect(hud.show_note)
	events.done.connect(_on_event)
	stunts.setup(JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/places.json")), JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/placement.json")))
	stunts.done.connect(_on_stunt)
	stunts.chain_over.connect(_on_chain)
	var s: AudioStream = load("res://explore/wav/x_dandelion.wav") if ResourceLoader.exists("res://explore/wav/x_dandelion.wav") else null
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = 88200
	_engine.stream = s; _engine.unit_size = 45.0; _engine.max_distance = 900.0
	add_child(_engine)
	Game.mode_changed.connect(_on_mode)
	_on_mode(Game.mode)
	if Shot.args.has("explore"): _test(String(Shot.args.explore))

func _on_mode(m: int) -> void:
	_on = m == Game.Mode.FREE_ROAM
	secrets.reset(); stunts.reset(); events.reset(); rewards.reset(); hud.clear()
	_end_wing()
	radio = 0.0
	_last = Vector3.INF
	secrets.visible = m != Game.Mode.CHALLENGE      # the courses keep their own world

func sound(n: String, db := 0.0, pitch := 1.0, delay := 0.0) -> void:
	if not is_instance_valid(_audio):
		_audio = get_tree().get_first_node_in_group("ui_sound")
		if _audio == null: return
		for k: String in SOUNDS:
			var p := "res://explore/wav/%s.wav" % k
			if ResourceLoader.exists(p): _audio._wav[k] = load(p)
	_audio.sfx(n, db, pitch, delay)

func event_line() -> String: return events.line if _on else ""

func _process(dt: float) -> void:
	if get_tree().paused: return
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.4
		_look_at_sky()
		_paint_jet()
	var cam := get_viewport().get_camera_3d()
	if cam and secrets.visible: secrets.animate(dt, cam.global_position)
	if not _on or not is_instance_valid(Game.jet): return
	var st: JetState = Game.jet.state
	events.tick(dt, st, secrets.dark, int(Settings.get_value("weather")), secrets.hour)
	_fly_wing(dt, st)
	events.escort(dt, st, Game.jet, Save.toy(&"geese_wing"))
	radio = secrets.signal_level
	if radio > 0.0:
		_tick -= dt
		if _tick <= 0.0:
			_tick = lerpf(1.3, 0.11, pow(radio, 1.5))
			sound("x_tick", lerpf(-22.0, -9.0, radio))

func _look_at_sky() -> void:
	if not is_instance_valid(_sky): _sky = get_tree().get_first_node_in_group("sky")
	secrets.hour = float(_sky.get("tod")) if _sky else float(Settings.get_value("time_of_day"))
	secrets.dark = load("res://sky/sky.gd").sun_at(secrets.hour).y < -0.05
	secrets.storm = int(Settings.get_value("weather")) == 3

## The player's jet, and the jet in the menu's hangar, wear the chosen paint.
func _paint_jet() -> void:
	var v: Node3D = null
	if Game.mode == Game.Mode.MENU:
		if is_instance_valid(_painted) and _painted.is_visible_in_tree() and _painted_id == Save.choice("livery"): return
		for n in get_tree().root.find_children("*", "JetVisual", true, false):
			if n.is_visible_in_tree(): v = n
	elif is_instance_valid(Game.jet): v = Game.jet.get("visual")
	var id := Save.choice("livery")
	if not v is JetVisual or (v == _painted and id == _painted_id) or (_painted_id == &"" and id == &"livery_standard"): return
	Rewards.paint(v, id)
	_painted = v; _painted_id = id

func repaint() -> void: _slow = 0.0

func _physics_process(dt: float) -> void:
	if not _on or not is_instance_valid(Game.jet): return
	var st: JetState = Game.jet.state
	if _last == Vector3.INF: _last = st.position
	stunts.step(st, _last, dt)
	if not st.crashed and not st.on_ground: secrets.check(st, _last, dt)
	_last = st.position

func _unhandled_input(e: InputEvent) -> void:
	if not _on or e.is_echo(): return
	# Weapons do nothing in free roam, so a gamepad without paddles can use their buttons
	var pad := e is InputEventJoypadButton
	if e.is_action_pressed("flare") or pad and e.is_action_pressed("fire"):
		if not Save.owns(Save.choice("smoke")): return
		var on := rewards.toggle_smoke()
		hud.show_note("Smoke On" if on else "Smoke Off", Catalog.reward(Save.choice("smoke")).name)
	elif (e.is_action_pressed("weapon_next") or pad and e.is_action_pressed("missile")) and Save.toy(&"horn"):
		sound("x_horn", -2.0)
		events.scare()

# ---- what happens when

func _give(id: StringName) -> String:
	if id == &"" or Save.owns(id): return ""
	Save.give(id)
	var r := Catalog.reward(id)
	return {"livery": "NEW PAINT: ", "smoke": "NEW SMOKE: ", "toy": "NEW TOY: "}[r.kind] + String(r.name).to_upper()

func _on_found(id: StringName) -> void:
	if Save.found(id): return
	Save.set_found(id)
	var s := Catalog.secret(id)
	hud.show_letter({"name": s.name, "text": s.letter, "number": Save.found_count(), "gift": _give(s.gives)})
	sound("x_find", -3.0)
	if id == &"last_stop": _start_wing()
	elif Save.letters() == Catalog.LETTERS_FOR_LAST: hud.show_note("Twelve Letters Delivered", "Somebody has lit the lamps at the last stop. Look for them at night.")

func _on_stunt(id: StringName, r: Dictionary) -> void:
	var s := Catalog.stunt(id); var b := Save.stunt(id)
	var fresh := ""
	if b.is_empty(): fresh = "FIRST TIME"
	elif r.points > int(b.points): fresh = "NEW BEST"
	if fresh != "": Save.set_stunt(id, {"points": r.points, "tier": maxi(r.tier, int(b.get("tier", 0))), "note": r.note})
	hud.show_stunt({"name": s.name, "word": Stunts.TIERS[r.tier], "tier": r.tier, "points": r.points, "note": r.note, "fresh": fresh})
	sound("x_stunt", -4.0, pow(2.0, mini(r.chain - 1, 7) * 2.0 / 12.0))
	if r.chain == 5:
		var g := _give(&"party_canopy")
		if g != "": hud.show_note("Five in a Row", g + ". Every stunt now throws confetti.")
	rewards.confetti()

func _on_chain(total: int, count: int) -> void:
	var best: bool = total > int(Save.best_chain().get("total", 0))
	if best: Save.set_best_chain({"total": total, "count": count})
	if count > 1:
		hud.show_over(total, count, best)
		sound("x_chain", -6.0)

func _on_event(id: StringName, r: Dictionary) -> void:
	hud.show_note(Catalog.event(id).name if r.good else "Not This Time", r.text)
	if not r.good: return
	sound("x_chain", -4.0)
	var b := Save.event(id)
	Save.set_event(id, {"times": int(b.get("times", 0)) + 1, "value": minf(r.value, float(b.get("value", 1e9))), "label": r.label if r.value < float(b.get("value", 1e9)) else b.label})
	if id == &"geese" and _give(&"geese_wing") != "": hud.show_note("The Fast Geese", "New toy: Goose Escort. Invite them from the Hangar page of the logbook.")

# ---- the Dandelion flies with you

func _start_wing() -> void:
	var home: Node3D = secrets.places[&"last_stop"].node.get_node("Dandelion")
	home.set_meta("away", true)
	var g := MeshInstance3D.new(); g.mesh = Secrets.dandelion(); g.material_override = secrets.paint; g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(g)
	g.global_transform = home.global_transform
	var l: MeshInstance3D = secrets.lamp(g, Vector3(0, -0.9, -3.2), 5.0, Color(1.0, 0.72, 0.3))
	l.visible = true
	_wing = {"g": g, "p": g.global_position, "v": Vector3(0, 0, -20), "t": 0.0}
	if _engine.stream: _engine.play()

func _end_wing() -> void:
	if _wing.is_empty(): return
	_wing.g.queue_free(); _wing = {}
	_engine.stop()
	secrets.places[&"last_stop"].node.get_node("Dandelion").remove_meta("away")

func _fly_wing(dt: float, st: JetState) -> void:
	if _wing.is_empty(): return
	var w := _wing
	w.t += dt
	var slot := st.position + st.basis.x * 19.0 - st.basis.z * 9.0 + Vector3.UP * (1.5 + sin(w.t * 0.9))
	var want: Vector3
	if w.t < 5.0: want = Vector3(0, 0, -30.0 - 16.0 * w.t) + Vector3.UP * maxf(w.t - 2.5, 0.0) * 14.0      # her take-off run
	elif w.t < 110.0: want = st.velocity + (slot - w.p) * 0.9
	else: want = Vector3(-60, 26, 60)
	w.v = (w.v as Vector3).lerp(want, 1.0 - exp(-dt * 2.2)).limit_length(maxf(420.0, st.airspeed + 320.0))      # nobody asks how she keeps up
	w.p += w.v * dt
	w.p.y = maxf(w.p.y, World.surface_at(w.p.x, w.p.z) + 2.1)
	var side: float = (w.v as Vector3).normalized().dot(st.basis.x)
	w.g.global_transform = Transform3D(Basis.looking_at((w.v as Vector3).normalized()) * Basis(Vector3.BACK, clampf(-side, -0.5, 0.5) + 0.05 * sin(w.t * 1.7)), w.p)
	_engine.global_position = w.p
	if w.t > 150.0 or st.crashed: _end_wing()

# ---- pictures and tests: --explore=letter|stunt|event:<id>|smoke:<id>|livery:<id>|wing

## Half a logbook for pictures. Only ever in the test file.
func _fill_test() -> void:
	if not Shot.active: return
	Save.use("user://test_explore.cfg")
	for i in 12:
		var s: Dictionary = Catalog.SECRETS[i]
		Save.set_found(s.id)
		if s.gives != &"": Save.give(s.gives)
	for i in 9: Save.set_stunt(Catalog.STUNTS[i].id, {"points": 200 + i * 65, "tier": i % 3, "note": ""})
	Save.set_event(&"geese", {"times": 2, "value": 71.0, "label": "71 s"}); Save.give(&"geese_wing")
	Save.set_best_chain({"total": 2340, "count": 5})

func _test(what: String) -> void:
	await get_tree().create_timer(1.0).timeout
	for part in what.split("+"):
		var a := part.get_slice(":", 0); var b := StringName(part.get_slice(":", 1))
		match a:
			"letter": hud.show_letter({"name": Catalog.secret(b).name, "text": Catalog.secret(b).letter, "number": 7, "gift": "NEW PAINT: AIR MAIL"})
			"stunt": stunts.chain = 3; stunts.chain_left = 11.0; stunts.chain_total = 1340; hud.show_stunt({"name": Catalog.stunt(b).name, "word": "ABSURD", "tier": 2, "points": 610, "note": "UPSIDE DOWN", "fresh": "FIRST TIME"})
			"event": events.begin(b, Game.jet.state)
			"smoke": Save.give(b); Save.choose("smoke", b); rewards.smoking = true
			"livery": Save.give(b); Save.choose("livery", b); repaint()
			"wing": _start_wing()
