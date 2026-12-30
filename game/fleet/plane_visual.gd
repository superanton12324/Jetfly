class_name PlaneVisual
extends Node3D
## The visible aircraft for everything except the light fighter. The build scripts write a glb with one node for each moving
## part and a json that says how each node moves; this script reads the JetState and moves them.
## Same use as JetVisual: bind(state), set_cockpit_view(on), set_hud_visible(on).

const Mats := preload("res://fleet/plane_materials.gd")
const DOOR_PART := 0.25

@export var id := ""
@export var night_override := -1.0
var state: JetState = null: set = bind
var cockpit_view := false
var night := 0.0
var info := {}                    # the json
var prop_speed := 0.0             # 0..1, for the sound

var plain := false                # for the warm-up: the same materials without the large pictures

var _p := {}                      # node name -> MeshInstance3D
var _rest := {}                   # node name -> rest position
var _moves: Array = []
var _detail: ShaderMaterial
var _blur: ShaderMaterial
var _snap := true
var _t := 0.0
var _roll := 0.0; var _pitch := 0.0; var _yaw := 0.0; var _flap := 0.0; var _brake := 0.0; var _gear := 1.0; var _heat := 0.0; var _slat := 0.0
var _look := Vector2.ZERO
var _roll_way := 0.0; var _wheel_speed := 0.0; var _steer := 0.0
var _strut := Vector3.ZERO
var _prop_turn := 0.0
var _fan_turn := 0.0
var _light_timer := 0.0
var _nav: Array[OmniLight3D] = []
var _strobe: OmniLight3D
var _landing: SpotLight3D

func bind(s: JetState) -> void:
	state = s
	_snap = true

static func read_info(plane: String) -> Dictionary:
	return (load("res://fleet/data/%s.json" % plane) as JSON).data

static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func mark(n: String, d := Vector3.ZERO) -> Vector3:
	return vec(info.marks[n]) if info.marks.has(n) else d

func _ready() -> void:
	info = read_info(id)
	_detail = Mats.detail()
	var root: Node3D = (load("res://fleet/models/%s.glb" % id) as PackedScene).instantiate()
	root.name = "Body"
	add_child(root)
	var skin := Mats.skin(id) if not plain else Mats.blank()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		_p[String(m.name)] = m
		_rest[String(m.name)] = m.position
		for i in m.mesh.get_surface_count():
			var mat: Material = _detail
			match m.mesh.surface_get_material(i).resource_name:
				"fl_skin": mat = skin
				"fl_glass": mat = Mats.glass(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"fl_prop":
					_blur = ShaderMaterial.new(); _blur.shader = preload("res://fleet/prop_blur.gdshader"); mat = _blur
					_blur.set_shader_parameter("blades", float(info.get("blades", 3)))
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"fl_pfd":
					mat = ShaderMaterial.new(); (mat as ShaderMaterial).shader = preload("res://fleet/panel.gdshader"); _pfd.append(mat)
					(mat as ShaderMaterial).set_shader_parameter("mode", _page(String(m.name), float(info.get("panel", 1)))); (mat as ShaderMaterial).set_shader_parameter("top_speed", float(info.get("top_speed", 500)))
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_surface_override_material(i, mat)
	for m: Dictionary in info.moves:
		if not _p.has(m.node): push_error("%s: no node %s" % [id, m.node]); continue
		var n: MeshInstance3D = _p[m.node]
		if m.has("parent"):
			n.reparent(_p[m.parent], false)
			_rest[m.node] = _rest[m.node] - _abs(m.parent)
			n.position = _rest[m.node]
		_moves.append({node = n, kind = m.kind, axis = vec(m.axis), angle = deg_to_rad(m.angle), rest = _rest[m.node], side = float(m.get("side", 1)), wheel = int(m.get("wheel", 0)), radius = float(m.get("radius", 0.4)), extra = m})
	for n: String in ["WheelNose", "WheelL", "WheelR", "TipL", "TipR"]: _marker(n, mark(n))
	_marker("PilotEye", mark("Eye"))
	_marker("Nozzle", mark("Nozzle", mark("NozzleL") * Vector3(0, 1, 1)))
	for e: int in [-1, 1]:
		var l := OmniLight3D.new(); l.position = mark("TipL" if e < 0 else "TipR") + Vector3(0.1 * e, 0.05, -0.3); l.omni_range = 5.0
		l.light_color = Color(1, 0.06, 0.03) if e < 0 else Color(0.04, 1, 0.25); l.visible = false; add_child(l); _nav.append(l)
	_strobe = OmniLight3D.new(); _strobe.position = mark("Strobe", Vector3(0, 1, 5)); _strobe.light_color = Color(1, 0.96, 0.9); _strobe.light_energy = 6.0; _strobe.omni_range = 14.0; _strobe.visible = false; add_child(_strobe)
	_landing = SpotLight3D.new(); _landing.position = mark("Lamp", mark("WheelNose") + Vector3(0, 1.0, -0.4)); _landing.rotation_degrees.x = -7.0; _landing.spot_range = 220.0; _landing.spot_angle = 17.0
	_landing.light_energy = 40.0; _landing.light_color = Color(1, 0.95, 0.86); _landing.visible = false; add_child(_landing)
	_update_night()
	if state == null: state = JetState.new()
	set_cockpit_view(cockpit_view)
	_process(0.0)

var _pfd: Array[ShaderMaterial] = []

func _abs(n: String) -> Vector3:
	for m: Dictionary in info.moves:
		if m.node == n and m.has("parent"): return _rest[n] + _abs(m.parent)
	return _rest[n]

func _marker(n: String, at: Vector3) -> void:
	var k := Marker3D.new(); k.name = n; k.position = at; add_child(k)

## Pilot's-eye camera: hides what would sit in front of the lens.
func set_cockpit_view(on: bool) -> void:
	cockpit_view = on
	for n: String in ["Head", "Pilot"]:
		if _p.has(n): _p[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _p.has("HideInside"):          # a closed flight deck: from inside the hull lets the sun in, the inner shell gives the shade
		_p.HideInside.visible = not on
		_p.Body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for n: String in info.get("inside", []):
		_p[n].visible = on
		_p[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

func set_hud_visible(_on: bool) -> void:
	pass

func _process(d: float) -> void:
	var s := state
	var k := 1.0 if _snap else 1.0 - exp(-9.0 * d)
	var slow := 1.0 if _snap else 1.0 - exp(-2.5 * d)
	_t += d
	_read_wheels(s, d, k)
	_roll = lerpf(_roll, s.stick.x, k); _pitch = lerpf(_pitch, s.stick.y, k); _yaw = lerpf(_yaw, s.rudder, k)
	_flap = lerpf(_flap, s.flaps, slow); _brake = lerpf(_brake, s.airbrake, slow)
	_slat = lerpf(_slat, maxf(s.flaps, clampf((s.aoa - 6.0) / 8.0, 0.0, 1.0)), slow)
	_heat = lerpf(_heat, clampf(0.12 * s.engine_rpm + 0.88 * s.afterburner, 0.0, 1.0), slow)
	_gear = clampf(s.gear, 0.0, 1.0)
	_prop(s, d)
	_move()
	_head(s, slow)
	_light_timer -= d
	if _light_timer <= 0.0 or _snap:
		_light_timer = 0.5
		_update_night()
	_lights(s)
	if cockpit_view or _snap:
		for q in _pfd:
			q.set_shader_parameter("att", Vector2(deg_to_rad(s.roll), deg_to_rad(s.pitch)))
			q.set_shader_parameter("air", Vector4(s.airspeed * 3.6, s.altitude, s.heading, s.vertical_speed))
			q.set_shader_parameter("eng", Vector4(s.engine_rpm, s.throttle, s.g_load, s.gear))
			q.set_shader_parameter("night", night)
	_snap = false

func _move() -> void:
	var door := smoothstep(0.0, DOOR_PART, _gear)
	var up := smoothstep(0.0, 1.0, clampf((1.0 - _gear) / (1.0 - DOOR_PART), 0.0, 1.0))
	for m in _moves:
		var n: Node3D = m.node
		var a := 0.0
		match m.kind:
			"flap": a = _flap
			"aileron": a = clampf(-_roll * m.side + float(m.extra.get("droop", 0.0)) * _flap, -1.0, 1.0)
			"flaperon": a = clampf(-_roll * m.side + _flap, -1.0, 1.0)
			"elevator": a = -_pitch
			"stab": a = clampf(-_pitch - 0.3 * _roll * m.side + (0.0 if state.on_ground else clampf(state.aoa, -5.0, 20.0) * 0.01), -1.2, 1.2)
			"rudder": a = _yaw
			"airbrake": a = -_brake
			"slat": a = _slat
			"spoiler": a = -maxf(_brake, maxf(_roll * m.side, 0.0) * 0.5) if m.extra.get("roll", true) else -_brake
			"door": a = door
			"shut": a = door * (1.0 - smoothstep(0.75, 1.0, _gear)) # doors that close again behind the leg
			"leg":
				if m.extra.has("stay"): n.basis = Basis(m.axis, m.angle * up); continue
				a = up; n.visible = _gear > 0.002
				if m.extra.has("twist"):
					n.basis = Basis(m.axis, m.angle * a) * Basis(Vector3.UP, deg_to_rad(m.extra.twist) * up); continue
			"fork", "low":
				var c: float = _strut[m.wheel] * (1.0 - up)
				n.position = m.rest + Vector3(0, c, 0)
				if m.kind == "fork": n.basis = Basis(m.axis, _steer * (1.0 - up))
				continue
			"wheel": n.basis = Basis(Vector3.RIGHT, -fposmod(_roll_way / m.radius, TAU)); continue
			"bogie": a = up
			"prop": n.basis = Basis(Vector3.BACK, _prop_turn); n.visible = prop_speed < 0.55; continue
			"spinner": n.basis = Basis(Vector3.BACK, _prop_turn); continue
			"fan": n.basis = Basis(Vector3.BACK, _fan_turn * m.side); continue
		n.basis = Basis(m.axis, m.angle * a)
	if _p.has("Well"): _p.Well.visible = _gear > 0.002
	if _p.has("BrakeWell"): _p.BrakeWell.visible = _brake > 0.01

func _prop(s: JetState, d: float) -> void:
	var want := s.engine_rpm * (0.0 if s.crashed else 1.0)
	prop_speed = want if _snap else move_toward(prop_speed, want, d * 0.6)
	_prop_turn = fposmod(_prop_turn + d * 130.0 * prop_speed, TAU)
	_fan_turn = fposmod(_fan_turn + d * 8.0 * prop_speed, TAU)
	if _blur:
		_blur.set_shader_parameter("speed", prop_speed)
		_blur.set_shader_parameter("phase", fposmod(_t * (0.35 + prop_speed), 1.0))

func _read_wheels(s: JetState, d: float, k: float) -> void:
	var speed := 0.0
	var strut := Vector3.ZERO
	var steer := 0.0
	var j: Node = Game.jet
	if j and j.get("state") == s:
		var v: Variant = j.get("strut")
		if v is Vector3: strut = v
		v = j.get("wheel_speed")
		if v != null: speed = v
		v = j.get("steer")
		if v != null: steer = v
	_strut = _strut.lerp(strut, 1.0 if _snap else 1.0 - exp(-25.0 * d))
	_steer = lerpf(_steer, steer, k)
	_wheel_speed = speed if s.on_ground else _wheel_speed * exp(-0.5 * d)
	_roll_way = fposmod(_roll_way + _wheel_speed * d, 10000.0)

func _head(s: JetState, slow: float) -> void:
	if not _p.has("Head"): return
	var g := clampf(s.g_load - 1.0, -2.0, 8.0)
	_look = _look.lerp(Vector2(-0.42 * _roll, 0.10 * _pitch - 0.022 * g), slow)
	_p.Head.basis = Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y) * Basis(Vector3.BACK, 0.12 * _roll)

## The airliner has five screens: flight, map, engines, map, flight.
static func _page(node: String, usual: float) -> float:
	return float({"Screen1": 2, "Screen2": 3, "Screen3": 2}.get(node, usual))

func _update_night() -> void:
	if night_override >= 0.0: night = night_override
	else: night = 1.0 - smoothstep(-0.02, 0.22, sin((float(Settings.get_value("time_of_day")) - 6.0) / 12.0 * PI))
	_detail.set_shader_parameter("night", night)

func _lights(s: JetState) -> void:
	var live := 0.0 if s.crashed else 1.0
	for l in _nav: l.visible = night * live > 0.02; l.light_energy = 0.9 * night
	var c := fmod(_t, 1.3)
	var flash := (c < 0.05 or (c > 0.14 and c < 0.19)) and s.engine_rpm > 0.05 and not s.crashed
	var lit := s.gear > 0.6 and s.engine_rpm > 0.05 and not s.crashed
	_strobe.visible = flash and night > 0.02
	_landing.visible = lit and night > 0.02
	_detail.set_shader_parameter("strobe", 1.0 if flash else 0.0)
	_detail.set_shader_parameter("landing", 1.0 if lit else 0.0)
	_detail.set_shader_parameter("heat", _heat)
	_detail.set_shader_parameter("power", live)
