extends Node
## What Krogh says, when, and what has to wait. Each line has an id and maybe a group (lines.json).
## Priority 3 danger: cuts in at once. 2 instruction: waits its turn, comes back when it was cut off. 1 reaction: only if it is still fresh. 0 small talk: only into silence.
signal spoke(id: String)

const Save := preload("res://school/save.gd")
enum { TALK, REACT, TEACH, DANGER }
const FRESH := {TALK: 0.1, REACT: 2.6, TEACH: 1e9, DANGER: 0.6}
const GAP := 0.35

static var _lines := {}
static var _groups := {}

var now := {}                     # the line on the air: id, text, prio, left, long
var quiet := 0.0                  # seconds of silence so far
var log_ := []                    # ids in the order they were spoken, for tests
var _queue: Array[Dictionary] = []
var _voice := AudioStreamPlayer.new()
var _cool := {}

static func lines() -> Dictionary:
	if _lines.is_empty():
		for l: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://school/lines.json")):
			_lines[l.id] = l
			if l.g != "":
				if not _groups.has(l.g): _groups[l.g] = []
				_groups[l.g].append(l.id)
	return _lines

func _ready() -> void:
	lines()
	add_child(_voice)
	_make_bus.call_deferred()

## Own bus. The engine, the music and the effects step back by themselves while he talks.
func _make_bus() -> void:
	if AudioServer.get_bus_index("Radio") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Radio")
	for b: Array in [["Engine", -34.0, 5.0], ["Music", -38.0, 8.0], ["Effects", -34.0, 3.0]]:
		var i := AudioServer.get_bus_index(b[0])
		if i < 0: continue
		var have := false
		for e in AudioServer.get_bus_effect_count(i): have = have or AudioServer.get_bus_effect(i, e) is AudioEffectCompressor
		if have: continue
		var c := AudioEffectCompressor.new()
		c.sidechain = "Radio"; c.threshold = b[1]; c.ratio = b[2]; c.attack_us = 15000.0; c.release_ms = 420.0
		AudioServer.add_bus_effect(i, c)
	_shift.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
	_shift.oversampling = 8
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Radio"), _shift)
	_voice.bus = "Radio"
	volume()
	pace()

func volume() -> void:
	var v: float = Save.option("voice")
	var i := AudioServer.get_bus_index("Radio")
	if i >= 0:
		AudioServer.set_bus_mute(i, v < 0.01)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(v, 1.7), 0.0001)) + 3.0)

static func file(id: String) -> String: return "res://school/ogg/%s.ogg" % id

## How fast he speaks. Playing a recording faster also lifts the voice, so the bus takes it down again.
var _shift := AudioEffectPitchShift.new()
func pace() -> void:
	var p := clampf(Save.option("pace"), 0.5, 2.0)
	if not now.is_empty(): now.left *= _voice.pitch_scale / p; now.long *= _voice.pitch_scale / p
	_voice.pitch_scale = p
	_shift.pitch_scale = 1.0 / p
	var i := AudioServer.get_bus_index("Radio")
	for e in AudioServer.get_bus_effect_count(i):
		if AudioServer.get_bus_effect(i, e) == _shift: AudioServer.set_bus_effect_enabled(i, e, not is_equal_approx(p, 1.0))

## Seconds a line takes. Without a sound file, the time it takes to read.
static func length(id: String) -> float:
	if ResourceLoader.exists(file(id)): return (load(file(id)) as AudioStream).get_length()
	return 0.9 + String(lines()[id].t).length() / 15.0

## A line of a group that has not been heard for the longest time.
func pick(group: String) -> String:
	lines()
	var all: Array = _groups.get(group, [])
	if all.is_empty(): return group
	var used := Save.used(group).filter(func(x: String) -> bool: return x in all)
	if used.size() >= all.size(): used = [used[-1]] if all.size() > 1 else []
	var left := all.filter(func(x: String) -> bool: return not x in used)
	var id: String = left.pick_random()
	used.append(id)
	Save.set_used(group, used)
	return id

## what: id of a line or name of a group. cool: this group stays silent that many seconds afterwards.
func say(what: String, prio := TEACH, cool := 0.0, tag := "") -> void:
	if _cool.get(what, 0.0) > 0.0: return
	if prio == TALK and (not now.is_empty() or not _queue.is_empty()): return
	if prio == REACT:
		for q in _queue:
			if q.prio == REACT: return
	if prio == DANGER and not now.is_empty() and now.prio == DANGER: return
	if cool > 0.0: _cool[what] = cool
	var q := {"id": what if lines().has(what) else pick(what), "prio": prio, "age": 0.0, "tag": tag}
	if prio == DANGER:
		if not now.is_empty() and now.prio == TEACH and now.left > now.long * 0.4:
			_queue.push_front({"id": now.id, "prio": TEACH, "age": 0.0, "tag": now.tag})
		_start(q)
	else: _queue.append(q)

## Instructions of a step that is over are not wanted any more, unless they have begun.
func drop(tag: String) -> void:
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.tag != tag)

func hush() -> void:
	_queue.clear(); now = {}; quiet = 0.0; _cool.clear()
	_voice.stop()

func busy() -> bool: return not now.is_empty() or not _queue.is_empty()
func pause(on: bool) -> void: _voice.stream_paused = on

## dt in real seconds: he does not slow down when time does.
func tick(dt: float) -> void:
	for k: String in _cool: _cool[k] = maxf(_cool[k] - dt, 0.0)
	for q in _queue: q.age += dt
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.age <= FRESH[q.prio] + (0.0 if now.is_empty() else minf(now.left, 1.5)))
	if not now.is_empty():
		now.left -= dt
		if now.left <= 0.0: now = {}; quiet = 0.0
		return
	quiet += dt
	if quiet < GAP or _queue.is_empty(): return
	var best := 0
	for i in _queue.size():
		if _queue[i].prio == REACT and _queue[best].prio != REACT: best = i      # a reaction is short and belongs to this moment
	if _queue[best].tag == "story":                                                  # stories wait until everything needed has been said
		for i in _queue.size():
			if _queue[i].tag != "story": best = i; break
	_start(_queue.pop_at(best))

func _start(q: Dictionary) -> void:
	var sec := length(q.id) / _voice.pitch_scale
	now = {"id": q.id, "text": lines()[q.id].t, "prio": q.prio, "left": sec, "long": sec, "tag": q.tag, "mood": lines()[q.id].m}
	log_.append(q.id)
	if ResourceLoader.exists(file(q.id)):
		_voice.stream = load(file(q.id))
		_voice.play()
	spoke.emit(q.id)

## Is he saying, or about to say, something that belongs to this step?
func speaking(tag: String) -> bool:
	return not now.is_empty() and now.tag == tag or _queue.any(func(q: Dictionary) -> bool: return q.tag == tag)

## Stops in the middle of the word when the line belongs to this step: it has been skipped.
func cut(tag: String) -> void:
	drop(tag)
	if not now.is_empty() and now.tag == tag: now = {}; quiet = GAP; _voice.stop()
