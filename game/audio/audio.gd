extends Node
## All sound. Loops get a target volume and pitch every frame from JetState and the camera.
## A camera that does not fly along hears the jet as it was when the sound left it: that one rule
## gives delay, Doppler shift and the sonic boom. Menu and others call play_ui(name) through group "ui_sound".

const WAV := "res://audio/wav/%s.wav"
const C := 340.0
const CAB := 0.32                     # how much outside sound gets into the cockpit
const SCALE: Array[int] = [0, 3, 5, 7, 10, 12, 15, 17, 19]   # minor pentatonic, the key of the challenge music
const LOOPS := {                      # file: bus
	"eng_rumble": "JetOut", "eng_roar": "JetOut", "eng_burner": "JetOut", "eng_crackle": "JetOut", "eng_whine": "JetOut",
	"eng_intake": "JetOut", "prop_engine": "JetOut", "prop_wash": "JetOut", "fan_buzz": "JetOut", "cp_hum": "Engine", "wind_rush": "Air", "wind_aoa": "Air", "buffet": "Air", "airbrake": "Air",
	"roll": "Air", "hydraulics": "Effects", "canopy_motor": "Effects", "gun": "Effects", "lock": "Effects", "fire": "World",
	"amb_base": "World", "amb_wind": "World", "amb_waves": "World", "amb_birds": "World", "amb_crickets": "World",
	"amb_rain": "World", "amb_fall": "World", "amb_city": "World"}
const WARN := {"PULL UP": "warn_pullup", "STALL": "warn_stall", "GEAR": "warn_gear", "TURN BACK": "warn_turn"}
const MUSIC := {"menu": 5.0, "roam": 1.0, "challenge": 2.5}  # trim in dB
const UI_GAIN := {"hover": -9.0, "click": -4.0, "back": -4.0, "start": -1.0, "medal": 0.0}
const HIST := 1024

class Loop:
	var p: AudioStreamPlayer
	var want := 0.0
	var gain := 0.0
	var pitch := 1.0
	var quick := 9.0                  # how fast the volume follows, per second

var loops := {}
var music := {}
var cost_us := 0.0                    # mean script time per frame, for tests
var mute_music := false               # tests

var _shots: Array[AudioStreamPlayer] = []
var _next := 0
var _wav := {}
var _queue: Array[Dictionary] = []
var _warn: AudioStreamPlayer
var _warn_now := ""
var _track := ""
var _duck := 0.0
var _lpf := {}                        # bus: low-pass effect
var _pan: AudioEffectPanner
var _rev: AudioEffectReverb
var _last_us := 0
var _hover_at := 0

# What the jet was like a moment ago
var _now := 0.0
var _n := 0
var _ht := PackedFloat64Array()
var _hp := PackedVector3Array()
var _hv := PackedVector3Array()
var _hf := PackedVector3Array()
var _he := PackedVector3Array()       # rpm, afterburner, mach
var _heard := -1.0
var _cam_last := Vector3.INF
var _pos_last := Vector3.INF

var _gear := 1.0
var _flaps := 0.0
var _canopy := 0.0
var _hyd := 0.0
var _ab := 0.0
var _mach := 0.0
var _breath_in := true
var _breath_at := 2.0
var _breath_n := 0
var _streak := 0
var _info: Node
var _rounds := false
var _hits := 0
var _tick := 0.0
var _sky: Node
var _env_wait := 0.0
var _amb := {}
var _falls := []
var _inside := 0.0
var _fire := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200            # after the camera
	add_to_group("ui_sound")
	_make_buses()
	_ht.resize(HIST); _hp.resize(HIST); _hv.resize(HIST); _hf.resize(HIST); _he.resize(HIST)
	for n: String in LOOPS:
		var s := _stream(n)
		if s == null:
			continue
		var l := Loop.new()
		l.p = _player(LOOPS[n])
		l.p.stream = s
		loops[n] = l
	for n in ["gun", "lock"]:
		if loops.has(n): loops[n].quick = 45.0
	for i in 14:
		_shots.append(_player("Effects"))
	_warn = _player("Effects")
	for n: String in MUSIC:
		var path := "res://audio/music/%s.ogg" % n
		if ResourceLoader.exists(path):
			var l := Loop.new()
			l.p = _player("Music")
			l.p.stream = load(path)
			l.p.stream.loop = true
			l.quick = 0.9
			music[n] = l
	_find_falls()
	_volumes()
	Settings.changed.connect(func(k: String, _v): if k.begins_with("vol_"): _volumes())
	Game.mode_changed.connect(_on_mode)
	Game.jet_spawned.connect(_bind_jet)
	Game.challenge_finished.connect(_on_finished)
	if Game.jet:
		_bind_jet(Game.jet)
	_on_mode(Game.mode)
	_find_others.call_deferred()
	_last_us = Time.get_ticks_usec()

func _find_others() -> void:
	_info = get_tree().get_first_node_in_group("challenge_info")
	if _info:
		_info.countdown_tick.connect(_on_count)
		_info.checkpoint.connect(_on_checkpoint)
		_info.gate_missed.connect(_on_missed)
		_info.target_hit.connect(func(_left): sfx("target_down", -3.0, randf_range(0.95, 1.05)))
	for n in get_parent().get_children():
		if n.has_signal("lightning"):
			_sky = n
			n.lightning.connect(_on_lightning)

## The water module lists its falls as [x, z, width]; steep rivers come from synth/falls.py.
func _find_falls() -> void:
	for path in ["res://water/falls.json", "res://audio/falls.json"]:
		var a: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if not a is Array:
			continue
		for f: Array in a:
			if f.size() == 4:
				_falls.append([Vector3(f[0], f[1], f[2]), f[1], f[3]])
			elif f.size() == 3:
				var top := World.surface_at(f[0], f[1])
				var foot := top
				for i in 8:
					var q := Vector2(f[0], f[1]) + Vector2.from_angle(i * TAU / 8.0) * 90.0
					foot = minf(foot, World.surface_at(q.x, q.y))
				_falls.append([Vector3(f[0], top, f[1]), foot, clampf(f[2] / 12.0, 0.5, 1.0)])

# --- set-up ---

func _make_buses() -> void:
	for b: Array in [["Engine", "Master"], ["Effects", "Master"], ["Music", "Master"], ["UI", "Master"],
			["JetOut", "Engine"], ["Air", "Effects"], ["World", "Effects"]]:
		if AudioServer.get_bus_index(b[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b[0])
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_send(i, b[1])
		while AudioServer.get_bus_effect_count(i) > 0:
			AudioServer.remove_bus_effect(i, 0)
		if b[0] != "UI":
			var f := AudioEffectLowPassFilter.new()
			f.cutoff_hz = 20000.0
			f.resonance = 0.5
			f.db = AudioEffectFilter.FILTER_12DB
			_lpf[b[0]] = f
			AudioServer.add_bus_effect(i, f)
	var j := AudioServer.get_bus_index("JetOut")
	_rev = AudioEffectReverb.new()
	_rev.room_size = 0.85; _rev.damping = 0.65; _rev.predelay_msec = 90.0; _rev.predelay_feedback = 0.25
	_rev.hipass = 0.05; _rev.dry = 1.0; _rev.wet = 0.0
	AudioServer.add_bus_effect(j, _rev)
	_pan = AudioEffectPanner.new()
	AudioServer.add_bus_effect(j, _pan)
	for e in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, e) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	lim.release = 0.12
	AudioServer.add_bus_effect(0, lim)

func _volumes() -> void:
	for b: Array in [["Master", "vol_master", 0.0], ["Engine", "vol_engine", 2.5], ["Effects", "vol_effects", 4.0], ["Music", "vol_music", 0.0], ["UI", "vol_ui", 0.0]]:
		var v: float = clampf(Settings.get_value(b[1]), 0.0, 1.0)
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_mute(i, v < 0.005)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(v, 1.7), 0.0001)) + b[2])

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func _stream(n: String) -> AudioStream:
	if not _wav.has(n):
		_wav[n] = load(WAV % n) if ResourceLoader.exists(WAV % n) else null
	return _wav[n]

# --- one-shots ---

## Plays a sound once. delay is in real seconds.
func sfx(n: String, db := 0.0, pitch := 1.0, delay := 0.0, bus := "Effects") -> void:
	if delay > 0.0:
		_queue.append({"n": n, "db": db, "pitch": pitch, "bus": bus, "t": delay})
		return
	var s := _stream(n)
	if s == null:
		return
	# Take a free voice, or the one that started longest ago
	var p := _shots[_next]
	for i in _shots.size():
		var q := _shots[(_next + i) % _shots.size()]
		if not q.playing:
			p = q
			break
	_next = (_shots.find(p) + 1) % _shots.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = bus
	p.play()

func play_ui(n: String) -> void:
	if n == "hover":
		var t := Time.get_ticks_msec()
		if t - _hover_at < 45:
			return
		_hover_at = t
	sfx("ui_" + n, UI_GAIN.get(n, -3.0), 1.0, 0.0, "UI")

# --- events ---

func _bind_jet(j: Node) -> void:
	_forget()
	if j.has_signal("crashed") and not j.crashed.is_connected(_on_crash):
		j.crashed.connect(_on_crash)
	if j.has_signal("touched_down") and not j.touched_down.is_connected(_on_touch):
		j.touched_down.connect(_on_touch)

func _forget() -> void:
	_n = 0
	_heard = -1.0
	_pos_last = Vector3.INF
	_fire = 0.0

func _on_mode(m: int) -> void:
	_forget()
	_queue.clear()
	for p in _shots:
		if p.bus != "UI":
			p.stop()              # no old explosion after a restart
	_streak = 0
	_rounds = false
	_duck = 0.0
	_breath_at = 2.0
	if Game.jet:
		var s: JetState = Game.jet.state
		_gear = s.gear; _flaps = s.flaps; _canopy = s.canopy; _ab = s.afterburner; _mach = s.mach
	_track = ["menu", "roam", "challenge"][m]

func _on_crash(pos: Vector3, speed: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var rig: Variant = _rig()
	# The crash camera takes over in the next frame, close by
	var d := cam.global_position.distance_to(pos) if cam and (rig == null or rig.mode != &"crash") else 45.0
	var wait := minf(d / C, 3.0)
	var hard := clampf(speed / 150.0, 0.0, 1.0)
	var wet := World.water_level_at(pos.x, pos.z) != World.NO_WATER
	if wet:
		sfx("splash", 1.0, 1.0, wait)
		sfx("explosion_far", -3.0, 1.1, wait + 0.05)
	else:
		sfx("explosion_near" if d < 600.0 else "explosion_far", lerpf(-5.0, 1.0, hard), randf_range(0.94, 1.04), wait)
		sfx("explosion_far", -4.0, 0.8, wait + 0.4)
	_fire = 0.0 if wet else 1.0

func _on_touch(sink: float, _quality: float) -> void:
	var s: JetState = Game.jet.state
	var v := smoothstep(15.0, 75.0, s.airspeed)
	var hard := clampf(sink / 4.0, 0.0, 1.0)
	var out := 0.0 if _inside < 0.5 else -8.0
	sfx("tyre_1", lerpf(-14.0, -4.0, v) + out + hard * 2.0, randf_range(0.95, 1.05))
	sfx("tyre_2", lerpf(-16.0, -6.0, v) + out, randf_range(0.92, 1.0), 0.07)
	sfx("clunk_down", lerpf(-14.0, 0.0, hard), 0.8)

func _on_count(n: int) -> void:
	_streak = 0
	if n > 0:
		sfx("beep", -5.0)
	else:
		sfx("beep_go", -3.0)

func _on_checkpoint(_index: int, _total: int, _delta: float) -> void:
	sfx("ring", -2.0, pow(2.0, SCALE[mini(_streak, SCALE.size() - 1)] / 12.0))
	_streak += 1

func _on_missed(_index: int) -> void:
	_streak = 0
	sfx("ring_miss", -2.0)

func _on_finished(_id: StringName, r: Dictionary) -> void:
	_duck = 1.0
	sfx("finish" if r.get("success", false) else "fail", -2.0, 1.0, 0.25)

func _on_lightning(pos: Vector3, strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(pos)
	var near := d < 2600.0
	sfx("thunder_near" if near else "thunder_far", linear_to_db(strength * clampf(1500.0 / d, 0.16, 1.0)) + 2.0,
		randf_range(0.85, 1.1), d / C, "World")

# --- every frame ---

func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var dt := clampf((t0 - _last_us) * 1e-6, 0.0, 0.1)      # real time, also in slow motion
	_last_us = t0
	for n: String in loops:
		loops[n].want = 0.0
	var paused := get_tree().paused
	if not paused:
		_run_queue(dt)
	var cam := get_viewport().get_camera_3d()
	var s: JetState = Game.jet.state if is_instance_valid(Game.jet) else null
	var flying := s != null and Game.mode != Game.Mode.MENU and not paused
	var rig: Variant = _rig()
	var view: StringName = rig.mode if rig else &"chase"
	var along: bool = cam == null or (rig != null and cam == rig.camera and view in [&"chase", &"close", &"cockpit", &"wing"])
	var inside: bool = flying and along and rig != null and view == &"cockpit"
	_inside = move_toward(_inside, 1.0 if inside else 0.0, dt * 9.0)
	if flying and not s.crashed:
		_now += minf(_dt, 0.1)
		_remember(s)
		_engine(s, cam, view, along)
		_air(s, view, along, dt)
		_parts(s, dt)
		_cockpit(s, dt)
	elif s and s.crashed and flying:
		_want("fire", 0.7 * _fire)
	if not paused:
		_world(cam, s if flying else null, along, dt)
	_challenge(flying, dt)
	_warning(s.warning if flying and not s.crashed else "")
	for n: String in loops:
		_drive(loops[n], dt)
	for n: String in music:
		music[n].want = 0.0 if mute_music or n != _track else db_to_linear(MUSIC[n] - (4.0 if _duck > 0.0 else 0.0) - (5.0 if paused else 0.0))
		_drive(music[n], dt, true)
	# Pause closes the top of everything but the menu sounds
	var top := 900.0 if paused else 20000.0
	for b in ["Music", "Engine", "Effects"]:
		var f: AudioEffectLowPassFilter = _lpf[b]
		f.cutoff_hz = lerpf(f.cutoff_hz, top, 1.0 - exp(-dt * 7.0))
	cost_us = lerpf(cost_us, float(Time.get_ticks_usec() - t0), 0.02)

func _rig() -> Variant:
	var r := get_tree().get_first_node_in_group("camera_rig")
	if r == null and is_instance_valid(Game.jet) and "camera_rig" in Game.jet:
		r = Game.jet.camera_rig
	return r if r != null and "mode" in r and "camera" in r else null

func _run_queue(dt: float) -> void:
	var i := 0
	while i < _queue.size():
		var q := _queue[i]
		q.t -= dt
		if q.t <= 0.0:
			_queue.remove_at(i)
			sfx(q.n, q.db, q.pitch, 0.0, q.bus)
		else:
			i += 1

func _want(n: String, gain: float, pitch := 1.0) -> void:
	var l: Loop = loops.get(n)
	if l:
		l.want = gain
		l.pitch = clampf(pitch, 0.25, 3.0)

func _drive(l: Loop, dt: float, from_start := false) -> void:
	l.gain = lerpf(l.gain, l.want, 1.0 - exp(-dt * l.quick))
	if l.gain < 0.0012 and l.want < 0.0012:
		if l.p.playing:
			l.p.stop()
		return
	l.p.volume_db = linear_to_db(maxf(l.gain, 0.0001))
	if not from_start:
		l.p.pitch_scale = l.pitch
	if not l.p.playing:
		l.p.play(0.0 if from_start else randf() * l.p.stream.get_length() * 0.9)

func _remember(s: JetState) -> void:
	if _pos_last != Vector3.INF and s.position.distance_to(_pos_last) > 60.0 + s.airspeed * 0.4:
		_forget()                     # moved to a new start point
	_pos_last = s.position
	if _n > 0 and _now - _ht[(_n - 1) % HIST] < 0.012:
		return
	if _n == 0:
		# A new start: pretend the jet came flying in, or a distant camera would hear nothing at first
		for j in 240:
			var back := (240 - j) / 60.0
			_ht[j] = _now - back; _hp[j] = s.position - s.velocity * back; _hv[j] = s.velocity; _hf[j] = -s.basis.z
			_he[j] = Vector3(s.engine_rpm, s.afterburner, s.mach)
		_n = 240
	var i := _n % HIST
	_ht[i] = _now; _hp[i] = s.position; _hv[i] = s.velocity; _hf[i] = -s.basis.z
	_he[i] = Vector3(s.engine_rpm, s.afterburner, s.mach)
	_n += 1

## Index of the newest moment whose sound has reached the camera, or -1.
func _arrived(at: Vector3) -> int:
	var i := _n - 1
	var last := maxi(_n - HIST + 1, 0)
	# Coarse steps back in time, then the exact moment
	while i >= last and _ht[i % HIST] + at.distance_to(_hp[i % HIST]) / C > _now:
		i -= 6
	if i < last:
		return -1
	while i + 1 < _n and _ht[(i + 1) % HIST] + at.distance_to(_hp[(i + 1) % HIST]) / C <= _now:
		i += 1
	return i

func _engine(s: JetState, cam: Camera3D, view: StringName, along: bool) -> void:
	var rpm := s.engine_rpm
	var ab := s.afterburner
	var dist := 17.0
	var dopp := 1.0
	var behind := 0.9                 # 1 = camera straight behind, -1 = in front
	var side := 0.0
	var on := 1.0
	if cam and along:
		var to := cam.global_position - s.position
		dist = maxf(to.length(), 8.0)
		behind = to.dot(s.basis.z) / dist if view != &"cockpit" else 0.0
		_heard = -1.0
		if view != &"cockpit":
			side = clampf(cam.global_basis.x.dot(-to) / dist, -1.0, 1.0)
			if _mach < 1.0 and s.mach >= 1.0:
				sfx("boom", -5.0)
		elif _mach < 1.0 and s.mach >= 1.0:
			sfx("clunk_down", -7.0, 0.6)
	elif cam:
		var at := cam.global_position
		var moved := _cam_last == Vector3.INF or at.distance_to(_cam_last) > 12.0
		var k := _arrived(at)
		if k < 0:
			on = 0.0
			_heard = -2.0 if moved or _heard < -1.5 else _heard
		else:
			k = k % HIST
			var t := _ht[k]
			var e := _he[k]
			# Many moments arriving at once are the shock wave
			if not moved and _heard != -1.0 and t - _heard > 0.15 and e.z > 0.99:
				sfx("boom", linear_to_db(clampf(260.0 / maxf(at.distance_to(_hp[k]), 60.0), 0.1, 1.0)) + 3.0)
			_heard = t
			var to := at - _hp[k]
			dist = maxf(to.length(), 8.0)
			var dir := to / dist
			dopp = clampf(1.0 / maxf(1.0 - _hv[k].dot(dir) / C, 0.4), 0.45, 2.0)
			behind = -dir.dot(_hf[k])
			side = clampf(-dir.dot(cam.global_basis.x), -1.0, 1.0)
			rpm = e.x; ab = e.y
	_mach = s.mach
	_cam_last = cam.global_position if cam else Vector3.INF
	var air := exp(-maxf(s.altitude, 0.0) / 14000.0)
	# Fly-by views zoom in, so the sound comes closer as well
	var g := on * air * (pow(17.0 * maxf(Fleet.current().size_k, 1.0) / maxf(dist, 12.0), 0.82) if along else 1.1 * pow(40.0 / maxf(dist, 30.0), 0.9))
	var power := pow(clampf(rpm, 0.0, 1.0), 1.6)
	var back := smoothstep(-0.5, 0.9, behind)
	var front := smoothstep(0.1, -0.9, behind)
	# Behind loud and deep, in front the whine and the intake. rpm 0 is idle.
	var craft := Fleet.current()
	g *= craft.sound_gain
	dopp *= craft.sound_pitch
	if craft.sound == &"prop":
		# Blades and exhaust; the propeller turns at nearly the same speed all the time, so the power is heard more than the pitch
		_want("prop_engine", g * (0.34 + 0.72 * power) * lerpf(0.75, 1.0, back), dopp * (0.62 + 0.40 * pow(rpm, 0.6)))
		_want("prop_wash", g * (0.14 + 0.5 * power) * lerpf(1.0, 0.7, back), dopp * (0.7 + 0.35 * rpm))
		_want("eng_rumble", g * 0.16 * power * back, dopp * 1.1)
	elif craft.sound == &"fan":
		# Big fans: a deep rush behind, and the buzz of the fan in front at high power
		_want("eng_rumble", g * (0.20 + 0.62 * power) * lerpf(0.5, 1.0, back), dopp * (0.66 + 0.26 * rpm))
		_want("eng_roar", g * (0.16 + 0.55 * power) * lerpf(0.4, 1.0, back), dopp * (0.66 + 0.26 * rpm))
		_want("fan_buzz", g * (0.10 + 0.62 * smoothstep(0.35, 1.0, rpm)) * lerpf(0.45, 1.2, front), dopp * (0.60 + 0.42 * rpm))
		_want("eng_whine", g * (0.20 + 0.10 * rpm) * lerpf(0.3, 1.1, front), dopp * (0.40 + 0.42 * rpm))
		_want("eng_intake", g * (0.12 + 0.45 * power) * lerpf(0.1, 1.0, front), dopp * (0.6 + 0.3 * rpm))
	else:
		_jet_mix(g, dopp, rpm, ab, power, back, front, view == &"cockpit" and along)
	# The air takes the high notes away with distance; so do glass and seals
	var far := clampf(20000.0 * exp(-(dist - 17.0) / 420.0), 500.0, 20000.0)
	var f: AudioEffectLowPassFilter = _lpf["JetOut"]
	f.cutoff_hz = lerpf(far, 950.0, _inside)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("JetOut"), linear_to_db(lerpf(1.0, CAB * 1.35, _inside)))
	_pan.pan = lerpf(side * 0.75, 0.0, _inside)
	_rev.wet = 0.22 * (1.0 - _inside) * (0.25 + 0.75 * exp(-maxf(s.agl, 0.0) / 350.0))
	if s.afterburner > 0.05 and _ab <= 0.05:
		sfx("ab_ignite", -4.0 + linear_to_db(clampf(g, 0.05, 1.0)), 1.0, 0.0, "JetOut")
	_ab = s.afterburner

func _jet_mix(g: float, dopp: float, rpm: float, ab: float, power: float, back: float, front: float, inside: bool) -> void:
	const IDLE := 0.24
	_want("eng_rumble", g * (IDLE + 0.75 * power + 0.25 * ab) * lerpf(0.35, 1.0, back), dopp * (0.72 + 0.32 * rpm))
	_want("eng_roar", g * (IDLE * 0.8 + 0.85 * power) * lerpf(0.45, 1.0, back), dopp * (0.74 + 0.34 * rpm))
	_want("eng_burner", g * 0.95 * ab * lerpf(0.4, 1.0, back), dopp * (0.94 + 0.08 * ab))
	_want("eng_crackle", g * (0.85 * ab + 0.18 * smoothstep(0.85, 1.0, rpm)) * lerpf(0.15, 1.0, back), dopp)
	var whine := (0.24 + 0.30 * rpm - 0.12 * ab) * lerpf(0.35, 1.25, front)
	_want("eng_whine", g * whine * (0.8 if inside else 1.0), dopp * (0.52 + 0.55 * rpm))
	_want("eng_intake", g * (0.12 + 0.5 * power) * lerpf(0.06, 1.0, front), dopp * (0.7 + 0.35 * rpm))

func _air(s: JetState, view: StringName, along: bool, _dt: float) -> void:
	var near := 1.0 if along else 0.0
	var v := s.airspeed / 340.0
	var dens := exp(-maxf(s.altitude, 0.0) / 11000.0)
	var rush := pow(clampf(v, 0.0, 1.6), 1.7) * dens
	var stress := smoothstep(9.0, 24.0, absf(s.aoa)) * smoothstep(35.0, 120.0, s.airspeed) if not s.on_ground else 0.0
	var wing := 1.2 if view == &"wing" else 1.0
	_want("wind_rush", near * wing * (0.62 * rush + 0.1 * smoothstep(0.03, 0.2, v)), 0.72 + 0.4 * minf(v, 1.4))
	_want("wind_aoa", near * dens * (0.75 * stress + 0.12 * smoothstep(3.0, 8.0, absf(s.g_load))) * smoothstep(0.1, 0.5, v), 0.85 + 0.3 * v)
	var trans := maxf(0.0, 1.0 - absf(s.mach - 0.98) / 0.05)
	_want("buffet", near * (0.85 * smoothstep(13.0, 26.0, absf(s.aoa)) * smoothstep(40.0, 130.0, s.airspeed) * float(not s.on_ground)
		+ 0.3 * trans + 0.25 * smoothstep(6.0, 9.0, s.g_load)), 0.9 + 0.2 * v)
	_want("airbrake", near * 0.75 * s.airbrake * smoothstep(0.1, 0.8, v), 0.85 + 0.25 * v)
	_want("roll", near * (float(s.on_ground) * 0.8 * smoothstep(1.0, 60.0, s.airspeed)), 0.45 + 0.75 * clampf(s.airspeed / 80.0, 0.0, 1.0))
	var f: AudioEffectLowPassFilter = _lpf["Air"]
	f.cutoff_hz = lerpf(20000.0, 2400.0, _inside)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Air"), linear_to_db(lerpf(1.0, 0.62, _inside)))

func _parts(s: JetState, dt: float) -> void:
	var near := lerpf(0.55, 1.0, _inside)
	# Gear and flaps share the pump; a clunk marks both ends of the gear's way
	var moving := absf(s.gear - _gear) > 0.0001 and s.gear > 0.0 and s.gear < 1.0
	if s.gear != _gear and absf(s.gear - _gear) < 0.2 and (s.gear == 0.0 or s.gear == 1.0):
		sfx("clunk_down" if s.gear == 1.0 else "clunk_up", linear_to_db(near) - 6.0, randf_range(0.97, 1.03))
	var pump := 1.0 if moving else (0.4 if absf(s.flaps - _flaps) > 0.02 * dt else 0.0)
	_hyd = lerpf(_hyd, pump, 1.0 - exp(-dt * 7.0))
	_want("hydraulics", 0.34 * _hyd * near, 0.8 + 0.22 * _hyd)
	_want("canopy_motor", 0.7 if absf(s.canopy - _canopy) > 0.0001 else 0.0)
	if s.canopy == 0.0 and _canopy > 0.0:
		sfx("canopy_lock", -3.0)
	_gear = s.gear; _flaps = s.flaps; _canopy = s.canopy

func _cockpit(s: JetState, dt: float) -> void:
	_want("cp_hum", 0.42 * _inside, 0.96 + 0.07 * s.engine_rpm)
	if _inside < 0.5 or not Fleet.current().mask:
		return
	_breath_at -= dt
	if _breath_at > 0.0:
		return
	# Calm breath every four seconds, short and hard under load
	var load_ := smoothstep(2.5, 7.0, s.g_load)
	var n := "breath_in_%d" if _breath_in else "breath_out_%d"
	sfx(n % (1 + _breath_n % 2), lerpf(-19.0, -7.0, load_), lerpf(0.92, 1.12, load_) * randf_range(0.97, 1.03))
	_breath_at = lerpf(1.7 if _breath_in else 2.6, 1.0 if _breath_in else 0.75, load_) * randf_range(0.92, 1.1)
	_breath_in = not _breath_in
	_breath_n += int(_breath_in)

func _challenge(flying: bool, dt: float) -> void:
	if not is_instance_valid(_info) or not flying or not _info.active:
		_rounds = false
		return
	# The gun lives in the rules of the target challenge
	var gun: Variant = null
	var src: Object = _info.rule if _info.rule else _info.gunner      # gunner: the balloon range of the flight school
	if is_instance_valid(src) and "gun" in src and is_instance_valid(src.gun):
		gun = src.gun
	var fire: bool = gun != null and gun.firing and _info.phase in [0, 2]      # 0: the school flies, the challenge rests
	if fire:
		_want("gun", 0.9, Fleet.current().gun_pitch)
	elif _rounds:
		sfx("gun_tail", -1.5, Fleet.current().gun_pitch)
	_rounds = fire
	if gun and "hits" in src:
		if src.hits > _hits:
			sfx("hit", -5.0, randf_range(0.9, 1.12), 0.05)
		_hits = src.hits
	# Radar: ticks that come faster, then a steady tone
	var x: float = _info.exposure
	if x > 0.05:
		_tick -= dt
		if x < 0.75 and _tick <= 0.0:
			sfx("lock_tick", lerpf(-12.0, -6.0, x))
			_tick = lerpf(0.85, 0.12, x / 0.75)
		elif x >= 0.75:
			_want("lock", 0.45)

func _warning(w: String) -> void:
	var n: String = WARN.get(w, "")
	if n == _warn_now:
		return
	_warn_now = n
	var s := _stream(n) if n != "" else null
	if s == null:
		_warn.stop()
		return
	_warn.stream = s
	_warn.volume_db = -6.0
	_warn.play()

# --- the world around the camera ---

func _world(cam: Camera3D, s: JetState, along: bool, dt: float) -> void:
	if cam == null:
		return
	_env_wait -= dt
	if _env_wait <= 0.0:
		_env_wait = 0.25
		_look_around(cam.global_position)
	# Own speed and engine hide the quiet sounds
	var hide_ := 1.0
	if s and along:
		hide_ = 1.0 - 0.93 * smoothstep(25.0, 130.0, s.airspeed)
	if Game.mode == Game.Mode.MENU:
		hide_ = 0.45
	for n: String in _amb:
		_want(n, _amb[n] * (hide_ if n != "amb_rain" and n != "amb_city" else maxf(hide_, 0.5)))
	var f: AudioEffectLowPassFilter = _lpf["World"]
	f.cutoff_hz = lerpf(20000.0, 1500.0, _inside)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("World"), linear_to_db(lerpf(1.4, 0.6, _inside)))

func _look_around(p: Vector3) -> void:
	var h := maxf(p.y - World.surface_at(p.x, p.z), 0.0)
	var b := World.biome_at(p.x, p.z)     # grass, alpine, desert, canyon, coast, fjord, volcanic, autumn
	var sea := 0.0
	var fresh := 0.0
	for r: float in [30.0, 110.0, 280.0]:
		for i in 6:
			var a := i * TAU / 6.0 + r
			var x := p.x + cos(a) * r; var z := p.z + sin(a) * r
			var l := World.water_level_at(x, z)
			if l != World.NO_WATER:
				if l < 1.5: sea += 1.0 / 18.0
				else: fresh += 1.0 / 18.0
	var hour: float = _sky.tod if _sky and "tod" in _sky else Settings.get_value("time_of_day")
	var storm := 1.0 if int(Settings.get_value("weather")) == 3 else 0.0
	var day := smoothstep(5.0, 7.0, hour) * (1.0 - smoothstep(18.8, 20.3, hour))
	var night := 1.0 - smoothstep(4.5, 6.0, hour) * (1.0 - smoothstep(19.0, 21.0, hour))
	var low := exp(-h / 90.0)
	var warm := 1.0 - smoothstep(1000.0, 1700.0, p.y)
	var on_base := smoothstep(2600.0, 900.0, maxf(absf(p.x), absf(p.z) * 0.7))
	var green: float = b[0] + b[4] * 0.8 + b[7] + b[5] * 0.6 + b[6] * 0.5 + b[1] * 0.35 * warm
	var shore := sea * (1.0 - sea) * 4.0
	_amb["amb_birds"] = 0.42 * low * day * minf(green, 1.0) * (1.0 - 0.85 * storm) * (1.0 - 0.8 * sea) * (1.0 - 0.6 * on_base)
	_amb["amb_crickets"] = 0.34 * low * night * warm * minf(b[0] + b[4] + b[7] + 0.4 * b[2] + 0.4 * b[3], 1.0) * (1.0 - storm) * (1.0 - 0.8 * sea)
	_amb["amb_waves"] = exp(-h / 160.0) * (0.7 * shore + 0.3 * sea + 0.12 * fresh)
	_amb["amb_wind"] = 0.12 + 0.5 * minf(b[1] + 0.6 * b[5] + 0.35 * b[2] + 0.35 * b[3], 1.0) + 0.3 * smoothstep(200.0, 1500.0, h) + 0.35 * storm
	_amb["amb_base"] = 0.4 * on_base * exp(-h / 220.0)
	# The city is heard from a few kilometres away; close to the streets it fills everything
	var town := CityField.inside(p.x, p.z)
	var away := maxf(Vector2(maxf(absf(p.x + 4000.0) - 1700.0, 0.0), maxf(absf(p.z - 12450.0) - 1900.0, 0.0)).length(), maxf(h - 60.0, 0.0) * 1.6)
	_amb["amb_city"] = (0.16 * exp(-away / 900.0) + 0.55 * town * exp(-h / 170.0)) * lerpf(1.0, 0.7, night)
	if town > 0.0:
		_amb["amb_birds"] *= 1.0 - 0.8 * town; _amb["amb_crickets"] *= 1.0 - 0.9 * town
	_amb["amb_rain"] = 0.75 * storm * (1.0 - smoothstep(1500.0, 2400.0, p.y))
	var best := 0.0
	for w: Array in _falls:
		var d := Vector3(w[0].x, clampf(p.y, w[1], w[0].y), w[0].z).distance_to(p)
		if d < 1500.0:
			best = maxf(best, w[2] * pow(60.0 / maxf(d, 60.0), 1.1))
	_amb["amb_fall"] = 0.9 * best

func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
