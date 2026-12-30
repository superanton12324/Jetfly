extends Node3D
## Plays a list of scenes through the real mixer and records what leaves Master, without a loudspeaker:
##   tools/gd run res://audio/test/mix_test.tscn --headless -- [--part=0..2] [--case=a,b] [--out=folder]
## Then: python audio/analyse.py folder/*.wav

class Rig extends Node:
	var mode: StringName = &"chase"
	var camera := Camera3D.new()
	func _ready() -> void:
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(camera)

class Jet extends Node3D:
	signal crashed(pos: Vector3, speed: float)
	signal touched_down(v: float, q: float)
	var state := JetState.new()
	var camera_rig := Rig.new()
	func _ready() -> void: add_child(camera_rig)

class Info extends Node:
	signal countdown_tick(n: int)
	signal checkpoint(i: int, n: int, d: float)
	signal gate_missed(i: int)
	signal target_hit(left: int)
	var active := false
	var exposure := 0.0
	var phase := 2
	var rule = null

var jet := Jet.new()
var info := Info.new()
var audio: Node
var rec := AudioEffectRecord.new()
var t := 0.0
var dur := 0.0
var step := Callable()
var out := "/private/tmp/claude-501/s/606012889289/scratchpad/agents/audio/mix"
var _at := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(Shot.args.get("out", out))
	out = Shot.args.get("out", out)
	add_child(jet)
	Game.register_jet(jet)
	info.add_to_group("challenge_info")
	add_child(info)
	audio = load("res://audio/audio.tscn").instantiate()
	add_child(audio)
	AudioServer.add_bus_effect(0, rec)
	_run.call_deferred()

func _process(dt: float) -> void:
	t += dt
	var s := jet.state
	if step.is_valid():
		step.call(t / maxf(dur, 0.01), dt)
	s.velocity = -s.basis.z * s.airspeed
	s.position += s.velocity * dt
	s.mach = s.airspeed / 335.0
	s.altitude = s.position.y
	s.agl = s.position.y - World.surface_at(s.position.x, s.position.z)
	var c: Camera3D = jet.camera_rig.camera
	if not c.current: c.make_current()
	match jet.camera_rig.mode:
		&"chase": c.global_transform = Transform3D(s.basis, s.position + s.basis * Vector3(0, 3.4, 17.5))
		&"front": c.global_transform = Transform3D(s.basis.rotated(Vector3.UP, PI), s.position + s.basis * Vector3(0, 2, -20))
		&"cockpit": c.global_transform = Transform3D(s.basis, s.position)

func rec_case(n: String, mode: Game.Mode, seconds: float, setup: Callable, f: Callable) -> void:
	_at += 1
	if Shot.args.has("part") and _at % 3 != int(Shot.args.part) or Shot.args.has("case") and not Shot.args.case.split(",").has(n):
		return
	var s := jet.state
	s.position = Vector3(0, 600, 4000); s.basis = Basis.IDENTITY; s.airspeed = 200.0
	s.engine_rpm = 0.7; s.afterburner = 0.0; s.g_load = 1.0; s.aoa = 3.0; s.gear = 0.0; s.on_ground = false
	s.airbrake = 0.0; s.warning = ""; s.crashed = false; s.canopy = 0.0
	jet.camera_rig.mode = &"chase"
	info.active = mode == Game.Mode.CHALLENGE; info.exposure = 0.0
	setup.call(s)
	Game._set_mode(mode)
	audio.mute_music = not n.begins_with("music") and not n.begins_with("all")
	step = f; t = 0.0; dur = seconds
	await get_tree().create_timer(0.4 if not n.begins_with("music") else 3.0).timeout
	t = 0.0
	rec.set_recording_active(true)
	await get_tree().create_timer(seconds).timeout
	rec.set_recording_active(false)
	var w := rec.get_recording()
	if w == null:
		print("no recording for ", n)
		return
	w.save_to_wav(out + "/%s.wav" % n)
	print("REC %-14s cost %.0f us  voices %d" % [n, audio.cost_us, audio.loops.values().filter(func(l): return l.p.playing).size()])

func _run() -> void:
	var none := func(_u, _dt): pass
	var s := jet.state
	await get_tree().create_timer(0.5).timeout
	await rec_case("idle", Game.Mode.FREE_ROAM, 4, func(j): j.position = Vector3(0, 42, 1350); j.airspeed = 0.0; j.engine_rpm = 0.02; j.on_ground = true; j.gear = 1.0, none)
	await rec_case("sweep", Game.Mode.FREE_ROAM, 12, func(_j): pass, func(u, _d):
		s.engine_rpm = clampf(u * 1.4, 0, 1); s.afterburner = clampf((u - 0.75) * 8.0, 0, 1); s.airspeed = 120 + 180 * u)
	await rec_case("burner", Game.Mode.FREE_ROAM, 5, func(j): j.engine_rpm = 1.0; j.afterburner = 1.0; j.airspeed = 300.0, none)
	await rec_case("front", Game.Mode.FREE_ROAM, 4, func(j): j.engine_rpm = 0.8; jet.camera_rig.mode = &"front"; j.airspeed = 0.0; j.on_ground = true; j.position = Vector3(0, 42, 1350), none)
	await rec_case("cockpit", Game.Mode.FREE_ROAM, 14, func(j): jet.camera_rig.mode = &"cockpit"; j.engine_rpm = 0.85, func(u, _d):
		s.g_load = 1.0 + 7.0 * smoothstep(0.4, 0.6, u); s.aoa = 3.0 + 16.0 * smoothstep(0.4, 0.6, u); s.gear = clampf(u * 6.0 - 0.6, 0, 1); s.warning = "STALL" if u > 0.8 else "")
	var flyby := func(v: float) -> Callable: return func(j):
		j.position = Vector3(0, 300, 3000); j.airspeed = v; j.engine_rpm = 1.0; j.afterburner = 1.0; jet.camera_rig.mode = &"tower"
		jet.camera_rig.camera.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(45, 295, 3000 - v * 5.0))
	await rec_case("flyby_250", Game.Mode.FREE_ROAM, 10, flyby.call(250.0), none)
	await rec_case("flyby_450", Game.Mode.FREE_ROAM, 10, flyby.call(450.0), none)
	await rec_case("mach_chase", Game.Mode.FREE_ROAM, 6, func(j): j.airspeed = 310.0; j.engine_rpm = 1.0; j.afterburner = 1.0, func(u, _d): s.airspeed = 310.0 + 60.0 * u)
	await rec_case("landing", Game.Mode.FREE_ROAM, 8, func(j): j.airspeed = 75.0; j.engine_rpm = 0.3; j.gear = 1.0; j.position = Vector3(0, 60, 1350), func(u, _d):
		if u > 0.25 and not s.on_ground: s.on_ground = true; jet.touched_down.emit(1.5, 0.8)
		s.airspeed = 75.0 - 50.0 * maxf(u - 0.25, 0.0); s.airbrake = 1.0 if u > 0.3 else 0.0)
	await rec_case("rings", Game.Mode.CHALLENGE, 12, func(j): j.engine_rpm = 0.6, _events.bind([]))
	await rec_case("radar", Game.Mode.CHALLENGE, 6, func(_j): pass, func(u, _d): info.exposure = u)
	await rec_case("crash", Game.Mode.FREE_ROAM, 7, func(j): j.position = Vector3(6000, 300, 8000), func(u, _d):
		if u > 0.1 and not s.crashed: s.crashed = true; s.airspeed = 0.0; jet.crashed.emit(s.position, 180.0))
	for w: String in ["PULL UP", "STALL", "GEAR", "TURN BACK"]:
		await rec_case("warn_" + w.left(4).strip_edges().to_lower(), Game.Mode.FREE_ROAM, 3, func(j): j.engine_rpm = 0.5, func(_u, _d): s.warning = w)
	await rec_case("ui", Game.Mode.MENU, 8, func(_j): pass, _clicks.bind([]))
	var places := {"base": Vector3(300, 45, 200), "sea": Vector3(-8000, 6, 2200), "alps": Vector3(-500, 2200, -11500), "grass": Vector3(0, 80, 7500)}
	for hour: float in [17.0, 23.0]:
		for p: String in places:
			await rec_case("amb_%s_%d" % [p, int(hour)], Game.Mode.FREE_ROAM, 4, func(j):
				Settings.set_value("time_of_day", hour, false)
				j.position = Vector3(0, 9000, 15000); j.engine_rpm = 0.0; jet.camera_rig.mode = &"tower"
				var q: Vector3 = places[p]
				jet.camera_rig.camera.global_transform = Transform3D(Basis.IDENTITY, Vector3(q.x, maxf(q.y, World.surface_at(q.x, q.z) + 4.0), q.z)), none)
	for m: String in ["menu", "roam", "challenge"]:
		await rec_case("music_" + m, [Game.Mode.MENU, Game.Mode.FREE_ROAM, Game.Mode.CHALLENGE][["menu", "roam", "challenge"].find(m)], 8, func(j): j.engine_rpm = 0.5, none)
	await rec_case("all", Game.Mode.CHALLENGE, 10, func(j): j.engine_rpm = 1.0; j.afterburner = 1.0; j.airspeed = 330.0, func(u, d):
		s.g_load = 8.0; s.aoa = 20.0; s.airbrake = 1.0; s.warning = "PULL UP"; s.gear = u; info.exposure = u; _events(u, d, _all))
	get_tree().quit()

var _all := []

## Countdown, seven rings, a miss, two more rings, the finish.
func _events(_u: float, _dt: float, done: Array) -> void:
	var plan := [[0.0, "n3"], [1.0, "n2"], [2.0, "n1"], [3.0, "n0"]]
	for i in 7: plan.append([4.0 + i * 0.6, "ring"])
	plan.append_array([[8.4, "miss"], [9.0, "ring"], [9.5, "ring"], [10.2, "end"]])
	while done.size() < plan.size() and t >= plan[done.size()][0]:
		var e: String = plan[done.size()][1]
		done.append(1)
		if e[0] == "n" : info.countdown_tick.emit(int(e[1]))
		elif e == "ring": info.checkpoint.emit(1, 9, NAN)
		elif e == "miss": info.gate_missed.emit(1)
		else: Game.challenge_finished.emit(&"x", {"success": true})

func _clicks(_u: float, _dt: float, done: Array) -> void:
	var names := ["hover", "hover", "click", "back", "start", "medal"]
	if done.size() < names.size() and t >= done.size() * 1.0:
		audio.play_ui(names[done.size()])
		done.append(1)
