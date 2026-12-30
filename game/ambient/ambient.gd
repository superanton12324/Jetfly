extends Node3D
## Life and air near the ground: smoke, dust, birds, animals. See NOTES.md. `off` switches all of it off for measuring.
var plumes := preload("res://ambient/plumes.gd").new()
var flocks := preload("res://ambient/flocks.gd").new()
var near_air := preload("res://ambient/near_air.gd").new()
var wash := preload("res://ambient/wash.gd").new()
var traffic := preload("res://ambient/air_traffic.gd").new()
var cpu_ms := 0.0
var off := false:
	set(v):
		off = v
		visible = not v
var _slow := 0.0
var _q := 2

func _ready() -> void:
	name = "Ambient"
	process_priority = 950           # after the camera and the sky
	for n: Node3D in [plumes, flocks, near_air, wash, traffic]:
		add_child(n); n.build()
	Settings.changed.connect(_on_setting)
	Game.mode_changed.connect(func(_m): _reset())
	_quality()

func _on_setting(k: String, _v: Variant) -> void:
	if k == "quality": _quality()

func _quality() -> void:
	_q = clampi(int(Settings.get_value("quality")), 0, 3)
	flocks.active = [2, 4, 5, 7][_q]
	plumes.quality(_q)

func _reset() -> void:
	flocks.clear(); wash.clear(); traffic.clear()
	_slow = 0.0

func _process(dt: float) -> void:
	if off: return
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_slow -= dt
		if _slow <= 0.0:
			_slow = 0.4
			_weather()
			near_air.look(cam.global_position, float(Settings.get_value("time_of_day")), int(Settings.get_value("weather")), _q, _wind())
		var run := 0.0 if get_tree().paused else dt
		var state: JetState = null
		var j := Vector3(1e6, 0, 0); var v := Vector3.ZERO
		if is_instance_valid(Game.jet) and Game.jet.get("state") and Game.mode != Game.Mode.MENU:
			state = Game.jet.state; j = state.position; v = state.velocity
		flocks.tick(run, cam, j, v, _day, _calm)
		near_air.tick(run, cam.global_position)
		wash.tick(run, state)
		traffic.tick(run, cam.global_position, _calm, _day, int(Settings.get_value("weather")) < 2)
	cpu_ms = (Time.get_ticks_usec() - t0) * 0.001

var _day := true
var _calm := true
## What the hour and the weather allow.
func _weather() -> void:
	var h := float(Settings.get_value("time_of_day")); var w := int(Settings.get_value("weather"))
	_day = h > 5.6 and h < 20.6
	_calm = w < 3
	var fires := 1.0 if h < 9.5 or h > 16.0 else 0.55     # stoves burn mornings and evenings
	var heat: float = clampf(minf(h - 9.0, 18.0 - h), 0.0, 1.0) * [1.0, 0.8, 0.15, 0.0][w]
	plumes.gain(Vector4(fires, heat, [0.8, 1.0, 1.0, 0.6][w], [0.8, 1.0, 0.0, 0.0][w]))

var _sky: Node
func _wind() -> Vector2:
	if not is_instance_valid(_sky): _sky = get_tree().root.find_child("Sky", true, false)
	var w: Variant = _sky.get("wind") if _sky else null
	return w if w is Vector2 else Vector2(4, 1)
