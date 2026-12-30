extends Node
## Post effects: finds the active WorldEnvironment, adds its own effects behind the sky's, and steers them.
## Settings used: quality, raytracing, motion_blur, bloom, lens_flare, all live.
## Tests: --fx_off=blur,bloom,rays,lens  leaves parts out.
const SHUTTER := 1.0 / 36.0       # open time at full strength of the blur setting
const HEAT_HAZE := false          # never seen working in a picture yet

var post := preload("res://fx/fx_post.gd").new()
var pre := preload("res://fx/fx_pre.gd").new()
var _env: WorldEnvironment
var _glass := ColorRect.new(); var _mat := ShaderMaterial.new(); var _layer := CanvasLayer.new()
var _pull := 0.0; var _push := 0.0; var _mach := 0.0; var _flash := 0.0; var _wait := 0.0; var _want_full := false; var _sun: DirectionalLight3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000         # after the camera, the jet and the sky
	for k in str(Shot.args.get("fx_off", "")).split(",", false): post.skip[k] = true
	pre.post = post
	post.start()
	_mat.shader = preload("res://fx/lens.gdshader")
	_mat.set_shader_parameter("sun_free", post.sun_tex)
	_glass.material = _mat
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.layer = -1
	_layer.add_child(_glass)
	add_child(_layer)
	_glass.visible = not post.skip.has("lens")
	Settings.changed.connect(_on_setting)
	_on_setting("", null)
	_attach()

func _exit_tree() -> void:
	_detach()
	_mat.set_shader_parameter("sun_free", null)
	pre.post = null
	post.free_gpu()

func _on_setting(_k: String, _v: Variant) -> void:
	var q := clampi(int(Settings.get_value("quality")), 0, 3)
	post.shutter = SHUTTER * float(Settings.get_value("motion_blur"))
	post.samples = [8, 10, 14, 20][q]
	post.levels = [4, 5, 6, 6][q]
	post.shafts = q > 0
	post.bloom = float(Settings.get_value("bloom"))
	post.flare = float(Settings.get_value("lens_flare"))
	var rt := clampi(int(Settings.get_value("raytracing")), 0, 2)
	post.rays = [0, 1, 2][rt] + (1 if rt == 2 and q == 3 else 0)
	post.steps = [0, 5, 6][rt]
	post.mirrors = rt > 0
	_want_full = rt == 2 and q >= 2

## Adds the effects to the Compositor of the sky, or to a new one when there is none.
func _attach() -> void:
	var we := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	if we == null:
		var all := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		we = all[0] if not all.is_empty() else null
	if we == _env and (we == null or (we.compositor and we.compositor.compositor_effects.has(post))): return
	_detach()
	_env = we
	if we == null: return
	if we.compositor == null: we.compositor = Compositor.new()
	var list := we.compositor.compositor_effects
	post.sky = null
	for e in list:
		if e and "veil_tex" in e: post.sky = e
	list.append(pre); list.append(post)
	we.compositor.compositor_effects = list

func _detach() -> void:
	if is_instance_valid(_env) and _env.compositor:
		var list := _env.compositor.compositor_effects
		list.erase(pre); list.erase(post)
		_env.compositor.compositor_effects = list
	if is_instance_valid(_env) and _env.environment and post.full_mirrors: _env.environment.ssr_enabled = false
	post.full_mirrors = false
	_env = null
	post.sky = null

func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0 or not is_instance_valid(_env):
		_wait = 1.0
		_attach()
		_rooms()
	post.dt = lerpf(post.dt, clampf(dt, 0.002, 0.1), 0.25)
	post.main_size = Vector2i(get_window().size)
	_light()
	_near_ground()
	_jet(dt)
	var view := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ahead := -cam.global_basis.z.dot(post.sun_dir)
	var at := cam.global_position + post.sun_dir * 20000.0
	var uv := cam.unproject_position(at) / view if ahead > 0.05 else Vector2(-9, -9)
	_mat.set_shader_parameter("sun_uv", uv)
	_mat.set_shader_parameter("flare", post.flare * clampf(post.sun_strength, 0.0, 1.0) if ahead > 0.05 else 0.0)
	_mat.set_shader_parameter("aspect", view.x / maxf(view.y, 1.0))
	_mat.set_shader_parameter("black_out", _pull)
	_mat.set_shader_parameter("red_out", _push)
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("tick", float(int(Time.get_ticks_msec() / 42) % 997))
	_mat.set_shader_parameter("px", maxf(1.0, get_window().size.y / 900.0))

## Wet ground and polished floors need the normal buffer and Godot's screen reflections. Together they cost
## 1.5 to 2.5 ms, so they run only low over the base, where such surfaces are.
func _near_ground() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(_env) or _env.environment == null: return
	var p := cam.global_position; var k := 1.25 if post.full_mirrors else 1.0
	var on := _want_full and not post.skip.has("full") and absf(p.x) < 1500.0 * k and absf(p.z) < 2100.0 * k and p.y < 40.0 + 60.0 * k
	if on == post.full_mirrors: return
	post.full_mirrors = on
	post.needs_normal_roughness = on
	_env.environment.ssr_enabled = on
	_env.environment.ssr_max_steps = 40

func _rooms() -> void:
	post.rooms.clear()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for r: ReflectionProbe in get_tree().root.find_children("*", "ReflectionProbe", true, false):
		if r.global_position.distance_to(cam.global_position) < 700.0:
			post.rooms.append(r.global_transform * AABB(-r.size * 0.5, r.size))

func _light() -> void:
	if not is_instance_valid(_sun):
		var all := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
		_sun = all[0] if not all.is_empty() else null
	if _sun:
		var c := _sun.light_color.srgb_to_linear() * _sun.light_energy
		post.sun_color = Vector3(c.r, c.g, c.b) if _sun.visible else Vector3.ZERO
	if post.sky:
		var k: Vector4 = post.sky.key
		post.sun_dir = Vector3(k.x, k.y, k.z)
		post.sun_strength = clampf(k.w / 8.0, 0.0, 1.0) * smoothstep(-0.03, 0.02, k.y)
		post.night = 1.0 - clampf(k.w / 2.0, 0.0, 1.0)
		post.rain = post.sky.rain
		_mat.set_shader_parameter("sun_tint", Vector3(1.0, 0.72, 0.42).lerp(Vector3(1.0, 0.95, 0.86), smoothstep(0.02, 0.4, k.y)))
		return
	if _sun:
		post.sun_dir = _sun.global_basis.z
		post.sun_strength = clampf(_sun.light_energy, 0.0, 1.0)

func _jet(dt: float) -> void:
	var j := Game.jet
	var s: JetState = j.state if is_instance_valid(j) and "state" in j else null
	var flying := s != null and Game.mode != Game.Mode.MENU and not s.crashed
	var inside: bool = flying and "camera_rig" in j and j.camera_rig.mode == &"cockpit"
	var j3 := j as Node3D
	post.jet_box = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO) if s == null or inside or s.crashed else j3.get_global_transform_interpolated().affine_inverse()
	if not flying:
		_pull = 0.0; _push = 0.0; _flash = 0.0; post.heat = 0.0; post.split = 0.0; post.speed = 0.0; post.grey = 0.0; _mach = 0.0
		if inside: post.rain = 0.0
		return
	# The blood needs a moment to leave the head and comes back faster.
	var pull := smoothstep(6.0, 10.5, s.g_load) * 0.75; var push := smoothstep(-1.2, -3.5, s.g_load) * 0.6
	_pull = lerpf(_pull, pull, 1.0 - exp(-dt * (0.7 if pull > _pull else 1.6)))
	_push = lerpf(_push, push, 1.0 - exp(-dt * (0.9 if push > _push else 2.0)))
	post.grey = _pull * 0.55
	post.speed = s.airspeed
	post.split = 2.4 * smoothstep(0.85, 1.5, s.mach)
	if _mach > 0.5 and _mach < 1.0 and s.mach >= 1.0: _flash = 1.0
	_mach = s.mach
	_flash = maxf(_flash - dt * 2.2, 0.0)
	if inside: post.rain = 0.0
	post.heat = 0.0 if not HEAT_HAZE or inside or post.skip.has("heat") else clampf(0.35 * s.engine_rpm + 0.65 * s.afterburner, 0.0, 1.0)
	var xf := (j as Node3D).get_global_transform_interpolated()
	post.nozzle = xf * Vector3(0, 0, 6.6)
	post.plume_end = post.nozzle + xf.basis.z * 11.0
