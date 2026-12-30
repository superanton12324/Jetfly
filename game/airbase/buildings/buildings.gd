extends Node3D
## Places the buildings from plan.json, adds collision, lights and the turning radar.
const DIR := "res://airbase/buildings/"
const OPEN := ["hangar_open", "hangar_half", "hangar_hero", "shelter_open"]
const TURN := TAU / 5.0          # radar: one turn in five seconds
const LAMP_LAYER := 1 << 18      # lamps the reflection probes do not see: with them the picture came out far too bright

var _mat: ShaderMaterial
var _glass: ShaderMaterial
var _dish: Node3D
var _details: Array[MeshInstance3D] = []
var _night_lights: Array[Light3D] = []
var _probes: Array[ReflectionProbe] = []
var _refresh := 0            # probes still to be taken again, one per frame
var _refresh_in := 0.0
var _night := -1.0
var _hour := -10.0
var _sky: GDScript           # for the height of the sun; the clock decides without it

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load(DIR + "building.gdshader")
	_mat.set_shader_parameter("tex_albedo", load(DIR + "tex/albedo.res"))
	_mat.set_shader_parameter("tex_normal", load(DIR + "tex/normal.res"))
	_mat.set_shader_parameter("tex_macro", load(DIR + "tex/macro.res"))
	_glass = ShaderMaterial.new()
	_glass.shader = load(DIR + "cab_glass.gdshader")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "plan.json"))
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "models/meta.json"))
	var shapes := {}
	for b: Dictionary in plan.buildings:
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(b.yaw)), Vector3(b.center[0], plan.ground_y, b.center[1]))
		var n := _model(b.model, at)
		if n == null:
			continue
		n.name = String(b.name).validate_node_name()
		var info: Dictionary = meta.get(b.model, {})
		if not shapes.has(b.model):
			shapes[b.model] = _shapes(info.get("solids", []))
		_collision(n, shapes[b.model])
		if info.has("spin"):
			_dish = _model("radar_dish", at * Transform3D(Basis(), Vector3(info.spin[0], info.spin[1], info.spin[2])))
		_lights(b, at)
	_model("signs", Transform3D(Basis(), Vector3(0, plan.ground_y, 0)), 1600.0)
	if ResourceLoader.exists("res://sky/sky.gd"):
		_sky = load("res://sky/sky.gd")
	Settings.changed.connect(_on_setting)
	_apply_quality()

func _model(id: String, at: Transform3D, reach := 0.0) -> Node3D:
	var path := DIR + "models/%s.glb" % id
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	n.transform = at
	add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var glass := m.name.contains("_glass")
		m.material_override = _glass if glass else _mat
		if glass:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif m.name.contains("_detail"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_meta("reach", reach if reach > 0.0 else 700.0 + 2.0 * m.get_aabb().size.length())
			_details.append(m)
	return n

func _shapes(boxes: Array) -> Array:
	var out := []
	for b: Array in boxes:
		var s := BoxShape3D.new()
		s.size = Vector3(b[1][0], b[1][1], b[1][2])
		out.append([s, Transform3D(Basis(Vector3.UP, deg_to_rad(b[2])), Vector3(b[0][0], b[0][1], b[0][2]))])
	return out

func _collision(parent: Node3D, list: Array) -> void:
	if list.is_empty():
		return
	var body := StaticBody3D.new()
	body.add_to_group("solid")
	for s: Array in list:
		var c := CollisionShape3D.new()
		c.shape = s[0]
		c.transform = s[1]
		body.add_child(c)
	parent.add_child(body)

## The buildings carry their own baked lamp light. These few lights are for jets, vehicles and the ground.
func _lights(b: Dictionary, at: Transform3D) -> void:
	var kind: String = b.model
	if kind.begins_with("hangar") and kind != "hangar_big" or kind == "shelter_open":
		if kind in OPEN:
			var hero := kind == "hangar_hero"
			var small := kind == "shelter_open"
			for x: float in ([-14.0, 8.0] if hero else [-4.0]):
				var s := SpotLight3D.new()
				s.transform = at * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(x, 8.0 if small else 13.0, 0))
				s.spot_angle = 70.0
				s.spot_angle_attenuation = 0.6
				s.spot_range = 16.0 if small else 26.0
				s.spot_attenuation = 0.7
				s.light_energy = 2.2 if hero else 3.0
				s.light_color = Color(1.0, 0.96, 0.88)
				s.light_size = 1.5
				s.shadow_enabled = hero
				_fade(s, 260.0)
				s.layers = LAMP_LAYER
				add_child(s)
			_probe(at, small, hero)
	if kind.begins_with("hangar") or kind == "fire":
		var f := SpotLight3D.new()
		var x := -48.0 if kind == "hangar_big" else (-20.0 if kind == "fire" else -33.0)
		f.transform = at * Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, deg_to_rad(-58.0)), Vector3(x, 13.0, 0))
		f.spot_angle = 68.0
		f.spot_range = 58.0
		f.spot_attenuation = 0.8
		f.light_color = Color(1.0, 0.87, 0.7)
		f.set_meta("energy", 9.0)
		_fade(f, 900.0)
		f.layers = LAMP_LAYER
		f.visible = false
		add_child(f)
		_night_lights.append(f)

func _fade(l: Light3D, d: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = d
	l.distance_fade_length = d * 0.25
	l.distance_fade_shadow = 150.0

## Reflections and dim ambient light inside the open hangars.
func _probe(at: Transform3D, small: bool, hero: bool) -> void:
	var p := ReflectionProbe.new()
	# the influence fades out at the faces of the box, so it reaches a little into floor and walls
	p.size = Vector3(31, 9.4, 24.6) if small else Vector3(58, 17.6, 50)
	p.transform = at * Transform3D(Basis(), Vector3(0.5, 4.3, 0) if small else Vector3(-0.1, 8.3, 0))
	p.origin_offset = Vector3(-6, -2, 0) if small else Vector3(-8, -5, 0)
	p.box_projection = true
	p.interior = true
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = Color(0.75, 0.76, 0.74)
	p.ambient_color_energy = 0.22
	p.blend_distance = 0.4
	p.max_distance = 400.0 if hero else 150.0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.cull_mask = 0xfffff & ~LAMP_LAYER
	_probes.append(p)
	add_child(p)

func _on_setting(key: String, _v: Variant) -> void:
	if key == "quality":
		_apply_quality()
	elif key == "weather":
		_refresh_in = 3.0

func _apply_quality() -> void:
	var k: float = [0.45, 0.7, 1.0, 1.6][clampi(Settings.get_value("quality"), 0, 3)]
	for m in _details:
		m.visibility_range_end = float(m.get_meta("reach")) * k
		m.visibility_range_end_margin = 20.0

func _process(d: float) -> void:
	if _dish:
		_dish.rotate_y(TURN * d)
	var night := _night_now()
	var hour: float = Settings.get_value("time_of_day")
	if absf(night - _night) > 0.02 or absf(hour - _hour) > 0.4:
		_night = night
		_hour = hour
		for l in _night_lights:
			l.visible = night > 0.05
			l.light_energy = float(l.get_meta("energy")) * night
		_refresh_in = 1.0        # the sky needs a moment to follow
	if _refresh_in > 0.0:
		_refresh_in -= d
		if _refresh_in <= 0.0:
			_refresh = _probes.size()
	if _refresh > 0 and Engine.get_process_frames() % 8 == 0:
		_refresh -= 1
		_retake(_probes[_refresh])

func _night_now() -> float:
	var h: float = Settings.get_value("time_of_day")
	if _sky:
		var d: Vector3 = _sky.call("sun_at", h)
		return smoothstep(-3.0, -10.0, rad_to_deg(asin(d.y)))
	return clampf(1.0 - minf(h - 5.0, 20.8 - h) / 1.6, 0.0, 1.0)

## A probe that updates once is only drawn again when it moves, so it steps a millimetre back and forth.
func _retake(p: ReflectionProbe) -> void:
	var up: bool = p.get_meta("up", false)
	p.position.y += -0.001 if up else 0.001
	p.set_meta("up", not up)
