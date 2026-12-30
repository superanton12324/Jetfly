extends Node3D
## Sun, moon, weather and exposure. Settings time_of_day and weather steer it; sky_gpu.gd draws it. See README.md.
signal lightning(position: Vector3, strength: float)

const LAT := 42.0; const DECL := 8.0; const NOON := 12.3
const SOUTH_SHIFT := -28.0          # degrees; brings the low evening sun to the south-west
const SUN_TOP := 9.6                # strength of sunlight above the air; gives about 2.5 on white at noon
const MOON_TINT := Vector3(0.72, 0.88, 1.15)
## cover and kind shape the cloud field; shut = how closed the sky is; mist per km.
const WEATHER: Array[Dictionary] = [
	{"base": 1700.0, "top": 2900.0, "cover": 0.30, "kind": 0.0, "ext": 0.034, "shut": 0.0, "cirrus": 0.6, "shower": 0.0, "dust": 0.8, "mist": 0.012, "dark": 0.0, "rain": 0.0, "wind": Vector2(6, 2)},
	{"base": 1450.0, "top": 3500.0, "cover": 0.47, "kind": 0.0, "ext": 0.038, "shut": 0.2, "cirrus": 0.4, "shower": 0.7, "dust": 0.9, "mist": 0.016, "dark": 0.0, "rain": 0.0, "wind": Vector2(9, 3), "seed": 0.31},
	{"base": 1250.0, "top": 2500.0, "cover": 0.88, "kind": 1.0, "ext": 0.026, "shut": 0.85, "cirrus": 0.0, "shower": 0.0, "dust": 1.6, "mist": 0.035, "dark": 0.15, "rain": 0.0, "wind": Vector2(10, 5), "seed": 0.57},
	{"base": 900.0, "top": 4300.0, "cover": 0.96, "kind": 1.0, "ext": 0.022, "shut": 1.0, "cirrus": 0.0, "shower": 0.0, "dust": 1.8, "mist": 0.05, "dark": 0.5, "rain": 1.0, "wind": Vector2(16, 9), "seed": 0.83},
]

var gpu := preload("res://sky/sky_gpu.gd").new()
var meter := preload("res://sky/meter.gd").new()
var tod := 17.0; var cpu_ms := 0.0
## Wind in m/s, x and z. Glides with the weather. Also in the shader global g_wind.
var wind: Vector2:
	get: return _v.get("wind", Vector2(6, 2))
static var _empty3d: ImageTexture3D     # g_veil_far must always hold a 3D texture
var _published := false
var _env := Environment.new(); var _mat := ShaderMaterial.new()
var _weather := -1; var _want := 0; var _v := {}
var _share := 1.0; var _wet := 0.0; var _exposure := 1.0
var _drift := Vector3.ZERO; var _clock := 0.0; var _moving := 0.0; var _round := 0; var _since := 0.0
var _flash := 0.0; var _next_flash := 4.0; var _flash_pos := Vector3.ZERO; var _bolt: OmniLight3D
var _cam_prev := Vector3.ZERO; var _snap := 3; var _terrain_wait := 0.0; var _trans_for := Vector2(-9, 0); var _trans := Vector3.ONE
@onready var _sun: DirectionalLight3D = $Sun

func _init() -> void:
	if _empty3d == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBAH)
		img.fill(Color(0, 0, 0, 1))
		_empty3d = ImageTexture3D.new()
		_empty3d.create(Image.FORMAT_RGBAH, 1, 1, 1, false, [img] as Array[Image])
	RenderingServer.global_shader_parameter_set("g_veil_far", _empty3d)

## Hands the GPU textures to all shaders once they exist.
func _publish() -> void:
	if _published or not gpu._ready_gpu or not gpu.veil_tex.texture_rd_rid.is_valid(): return
	_published = true
	for n in [["g_cloud_shadow", gpu.shadow_tex], ["g_sky_pano", gpu.pano_tex], ["g_veil", gpu.veil_tex], ["g_veil_far", gpu.far_tex]]:
		RenderingServer.global_shader_parameter_set(n[0], n[1])

func _ready() -> void:
	process_priority = 900          # after the camera, before the terrain reads the sun
	process_mode = Node.PROCESS_MODE_ALWAYS
	tod = Settings.get_value("time_of_day")
	_want = clampi(int(Settings.get_value("weather")), 0, 3)
	_mat.shader = preload("res://sky/sky.gdshader")
	_mat.set_shader_parameter("sky_tex", gpu.sky_tex)
	_mat.set_shader_parameter("pano_tex", gpu.pano_tex)
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = _mat
	_env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_agx_contrast = 1.28
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.22
	var we: WorldEnvironment = $WorldEnvironment
	we.environment = _env
	var comp := Compositor.new()
	comp.compositor_effects = [gpu, meter] as Array[CompositorEffect]
	we.compositor = comp
	_sun.shadow_enabled = true
	_sun.light_angular_distance = 0.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_fade_start = 0.85
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.2
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_bolt = OmniLight3D.new()
	_bolt.omni_range = 9000.0; _bolt.omni_attenuation = 0.6; _bolt.light_color = Color(0.78, 0.86, 1.0); _bolt.visible = false
	add_child(_bolt)
	_v = WEATHER[_want].duplicate()
	_weather = _want
	gpu.front = WEATHER[_want]
	gpu.instant = true
	gpu._jobs.append_array([["shape", 0, 0], ["skip", 0, 0], ["light", 0, 0]])
	Settings.changed.connect(_on_setting)
	_quality()
	_process(0.0)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("g_sky_a", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("g_veil_far", _empty3d)
	gpu.free_gpu(); meter.free_gpu()

func _on_setting(key: String, value: Variant) -> void:
	match key:
		"quality": _quality()
		"weather": _want = clampi(int(value), 0, 3)

func _quality() -> void:
	var q := clampi(int(Settings.get_value("quality")), 0, 3)
	gpu.steps = [40, 56, 80, 120][q]
	gpu.divide = [3, 2, 2, 2][q]
	_sun.directional_shadow_max_distance = [350.0, 600.0, 900.0, 1200.0][q]
	var m := _sun.directional_shadow_max_distance
	_sun.directional_shadow_split_1 = 22.0 / m
	_sun.directional_shadow_split_2 = 80.0 / m
	_sun.directional_shadow_split_3 = 280.0 / m
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096, 6144][q], false)
	RenderingServer.directional_soft_shadow_filter_set_quality([1, 2, 3, 4][q])

## Hour on the clock and the hour the sun shows. Mornings and late afternoons get a low, warm sun, and dusk lasts longer.
const CLOCK: Array[Vector2] = [Vector2(0, 0), Vector2(6, 5.9), Vector2(8, 7.2), Vector2(10, 9.6), Vector2(13, 13), Vector2(15, 15.3), Vector2(17, 17.6), Vector2(18.5, 18.75), Vector2(20, 19.5), Vector2(22, 21.6), Vector2(24, 24)]

## Direction towards the sun at an hour of the day.
static func sun_at(h: float) -> Vector3:
	h = fposmod(h, 24.0)
	for i in range(1, CLOCK.size()):
		if h <= CLOCK[i].x:
			h = remap(h, CLOCK[i - 1].x, CLOCK[i].x, CLOCK[i - 1].y, CLOCK[i].y)
			break
	return _turn((h - NOON) * 15.0, DECL)

static func _turn(hour_angle: float, decl: float) -> Vector3:
	var a := deg_to_rad(hour_angle); var d := deg_to_rad(decl); var l := deg_to_rad(LAT)
	var up := sin(l) * sin(d) + cos(l) * cos(d) * cos(a)
	var north := cos(l) * sin(d) - sin(l) * cos(d) * cos(a)
	var east := -cos(d) * sin(a)
	return Vector3(east, up, -north).rotated(Vector3.UP, -deg_to_rad(SOUTH_SHIFT)).normalized()

## Light left after the air, straight from the same numbers as the shaders. Height in metres.
func _through_air(mu: float, height: float) -> Vector3:
	var od := Vector3.ZERO
	var r := 6360.0 + maxf(height, 10.0) * 0.001
	var ray := Vector3(5.802, 13.558, 33.1) * 1e-3; var oz := Vector3(0.65, 1.881, 0.085) * 1e-3
	var len := -r * mu + sqrt(maxf(r * r * (mu * mu - 1.0) + 6460.0 * 6460.0, 0.0))
	const N := 28
	for i in N:
		var a := pow(float(i) / N, 2.0); var b := pow(float(i + 1) / N, 2.0)
		var t := len * 0.5 * (a + b)
		var h := maxf(sqrt(r * r + t * t + 2.0 * r * mu * t) - 6360.0, 0.0)
		od += (ray * exp(-h / 8.0) + oz * maxf(0.0, 1.0 - absf(h - 25.0) / 15.0) + Vector3.ONE * (4.44e-3 * gpu.air.x * exp(-h / 1.2) + gpu.air.y * exp(-h / gpu.air.z))) * len * (b - a)
	return Vector3(exp(-od.x), exp(-od.y), exp(-od.z)) * smoothstep(-0.012, 0.008, mu)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_update(dt)
	cpu_ms = (Time.get_ticks_usec() - t0) * 0.001

func _update(dt: float) -> void:
	var first := _snap > 0
	_snap = maxi(_snap - 1, 0)
	var run := 0.0 if get_tree().paused else dt
	# Hour and weather glide to their settings.
	var target: float = Settings.get_value("time_of_day")
	var diff := fposmod(target - tod + 12.0, 24.0) - 12.0
	if first or absf(diff) < 0.004: tod = target
	else: tod = fposmod(tod + diff * (1.0 - exp(-dt * 2.2)), 24.0)
	if absf(diff) > 0.004: _moving = 1.0
	_change_weather(dt)
	_clock = fposmod(_clock + run, 3600.0)
	_drift += Vector3(wind.x, 0.35, wind.y) * run
	_moving = maxf(_moving - dt, 0.0)

	var sd := sun_at(tod); var el := rad_to_deg(asin(sd.y))
	var md := _turn((tod - 23.6) * 15.0, 6.0)
	var night := smoothstep(-3.0, -10.0, el)
	# The eye gets used to dusk: the strength rises as the sun sinks, then moon and air glow take over.
	var boost := exp(maxf(1.5 - el, 0.0) * 0.46) if el > -9.0 else exp(10.5 * 0.46)
	boost *= lerpf(1.4, 0.8, smoothstep(2.0, 45.0, el))
	var sun_w := SUN_TOP * boost * (1.0 - smoothstep(-11.0, -15.0, el))
	var moon_w := 0.75 * night * smoothstep(-0.03, 0.12, md.y)
	var use_moon := el < -5.5
	var kd := md if use_moon else sd
	var kw := moon_w if use_moon else sun_w

	gpu.sun = Vector4(sd.x, sd.y, sd.z, sun_w)
	gpu.moon = Vector4(md.x, md.y, md.z, moon_w)
	gpu.key = Vector4(kd.x, kd.y, kd.z, kw)
	var early := exp(-pow((tod - 7.3) / 1.6, 2.0)) + 0.35 * exp(-pow((tod - 19.0) / 1.5, 2.0))
	gpu.air = Vector4(snappedf(_v.dust, 0.02), snappedf(_v.mist * (1.0 + 0.5 * early), 0.0005), 0.7, 0.22)
	gpu.valley = _v.mist * 1.5 + 0.35 * early * (1.0 - 0.5 * _v.rain)
	gpu.fog = early * (1.0 - 0.8 * _v.rain); gpu.shower = _v.shower; gpu.wind = wind
	gpu.valley_depth = 70.0 + 60.0 * _v.shut
	var g: Vector3 = Vector3(0.0065, 0.0092, 0.0160) * night * (1.0 - 0.5 * _v.shut)
	gpu.glow = Vector4(g.x, g.y, g.z, 0.0)
	gpu.cirrus = _v.cirrus; gpu.rain = _v.rain; gpu.dark = _v.dark
	gpu.drift = _drift; gpu.clock = _clock

	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3(0, 100, 0)
	_find_terrain(dt)
	var share := _cloud_share(cp, kd)
	_share = share if first or _share <= 0.0 else lerpf(_share, share, 1.0 - exp(-dt * 5.0))
	# Light on the ground.
	var tk := Vector2(kd.y, roundf(minf(cp.y, 4000.0) / 150.0) + gpu.air.x * 100.0 + gpu.air.y * 1e4)
	if tk != _trans_for:
		_trans_for = tk
		_trans = _through_air(kd.y, minf(cp.y, 4000.0))
	var c := _trans * kw / PI
	if use_moon: c *= MOON_TINT
	var top := maxf(maxf(c.x, c.y), maxf(c.z, 1e-5))
	var energy := top * _share
	var col := Color(c.x / top, c.y / top, c.z / top)
	_sun.visible = energy > 0.0005
	_sun.light_color = col.linear_to_srgb()
	_sun.light_energy = energy
	_sun.look_at_from_position(kd, Vector3.ZERO, Vector3.UP if absf(kd.y) < 0.99 else Vector3.RIGHT)
	# A fifth of the fill light comes back from the sunlit ground, which the sky map does not know.
	_env.ambient_light_sky_contribution = 0.8
	_env.ambient_light_color = Color(c.x, c.y * 0.96, c.z * 0.82) * (0.13 * _share * smoothstep(1.0, 16.0, rad_to_deg(asin(kd.y))))
	_env.adjustment_saturation = lerpf(1.22, 1.0, night)
	_env.ambient_light_energy = lerpf(lerpf(8.0, 1.5, smoothstep(2.0, 40.0, el)), 1.2, night) * (1.0 + 1.4 * _v.dark * (1.0 - night)) + 0.9 * night + _flash * 2.0

	_lightning(run, cp)
	_wet = move_toward(_wet, _v.rain, run * (0.08 if _v.rain > _wet else 0.025)) if not first else float(_v.rain)
	_mat.set_shader_parameter("sun_dir", sd)
	_mat.set_shader_parameter("sun_disc", Vector3.ONE * sun_w * 14.0 / maxf(boost, 1.0))
	_mat.set_shader_parameter("moon_dir", md)
	_mat.set_shader_parameter("moon_light", Vector3(1.0, 0.95, 0.85) * night * 1.6)
	_mat.set_shader_parameter("stars", smoothstep(-7.0, -14.0, el))
	_mat.set_shader_parameter("turn", (tod - 12.0) * TAU / 24.0)
	_refresh_reflections(dt)

	var set_ := RenderingServer.global_shader_parameter_set
	var f: Dictionary = gpu.front; var b: Dictionary = gpu.back if gpu.blend > 0.0 else f
	set_.call("g_sun_dir", kd)
	set_.call("g_sun_color", Vector3(col.r, col.g, col.b) * energy)
	_publish()
	var shut := smoothstep(0.35, 0.85, float(_v.shut)) * (1.0 - smoothstep(lerpf(f.base, b.base, gpu.blend) - 200.0, lerpf(f.top, b.top, gpu.blend), cp.y))
	set_.call("g_sky_a", Vector4(1.0 + shut if _published else 0.0, lerpf(f.base, b.base, gpu.blend), lerpf(f.top, b.top, gpu.blend), 1.0 / gpu.TILE))
	set_.call("g_sky_b", Vector4(_drift.x, _drift.z, _share, gpu.reach))
	set_.call("g_haze_a", Vector4(4.44e-6 * gpu.air.x, 1.0 / 1200.0, gpu.air.y * 0.001, 0.001 / gpu.air.z))
	set_.call("g_haze_b", Vector4(5.802e-6, 13.558e-6, 33.1e-6, 1.0 / 8000.0))
	set_.call("g_night", night)
	set_.call("g_rain", _v.rain)
	set_.call("g_wetness", _wet)
	set_.call("g_wind", wind)
	_expose(dt, first, (1.0 + 1.5 * _v.dark * (1.0 - night)) * lerpf(1.55, 1.0, minf(smoothstep(6.0, 34.0, el) + night, 1.0)))
	var vs := get_viewport().get_visible_rect().size
	gpu.main_size = Vector2i(get_window().size); meter.main_size = gpu.main_size
	var vel := (cp - _cam_prev) / dt if dt > 0.0 else Vector3.ZERO
	_cam_prev = cp
	if vel.length() > 900.0: vel = Vector3.ZERO
	var rel := vel - Vector3(wind.x, -9.0, wind.y)
	gpu.fall = Vector4(rel.x, rel.y, rel.z, 0.0) / rel.length()
	gpu.fall.w = 0.7 + rel.length() * 0.025
	if not first: gpu.instant = false

func _change_weather(dt: float) -> void:
	if _want != _weather and gpu._jobs.is_empty() and gpu.blend == 0.0:
		_weather = _want
		gpu.start_back(WEATHER[_want])
	if gpu.back_ready:
		gpu.blend = minf(gpu.blend + dt / 6.0, 1.0)
		_moving = 1.0
		if gpu.blend >= 1.0: gpu.swap_fields()
	var w: Dictionary = WEATHER[_weather]
	for k: String in ["cirrus", "shower", "dust", "mist", "dark", "rain", "shut", "wind"]:
		_v[k] = lerp(_v[k], w[k], 1.0 - exp(-dt * 0.6))

## Share of sunlight that reaches the camera through the clouds, from the shadow map.
func _cloud_share(p: Vector3, d: Vector3) -> float:
	if gpu.shadow_map.is_empty(): return 1.0
	var f: Dictionary = gpu.front
	var q := Vector2(p.x - _drift.x, p.z - _drift.z) + Vector2(d.x, d.z) / maxf(d.y, 0.07) * maxf(f.base - p.y, 0.0)
	q = (q / gpu.TILE).posmod(1.0) * gpu.SHADOW
	var v := gpu.shadow_map[(int(q.y) % gpu.SHADOW) * gpu.SHADOW + int(q.x) % gpu.SHADOW] / 255.0
	return maxf(lerpf(v, 1.0, smoothstep(f.base, f.top, p.y)), 0.06)

func _find_terrain(dt: float) -> void:
	_terrain_wait -= dt
	if gpu.sun_vis != null or _terrain_wait > 0.0: return
	_terrain_wait = 1.0
	var t := get_parent().get_node_or_null("Terrain") if get_parent() else null
	if t and t.get("_light"): gpu.sun_vis = t.get("_light").sun_tex

## Reflections and ambient light follow the sky map: often while something changes, else every few seconds.
func _refresh_reflections(dt: float) -> void:
	_since += dt
	if _moving > 0.0: gpu.quick = 4
	if gpu.pano_round == _round: return
	if _snap == 0 and _moving <= 0.0 and _since < 2.5: return
	_round = gpu.pano_round; _since = 0.0
	_mat.set_shader_parameter("tick", float(_round % 1000))

func _lightning(dt: float, cam: Vector3) -> void:
	_flash = maxf(_flash - dt * 5.0, 0.0)
	if _v.rain > 0.6:
		_next_flash -= dt
		if _next_flash <= 0.0:
			var again := randf() < 0.45
			_next_flash = randf_range(0.08, 0.2) if again else randf_range(4.0, 13.0)
			if not again or _flash_pos == Vector3.ZERO:
				var a := randf() * TAU; var r := randf_range(1500.0, 9000.0)
				_flash_pos = Vector3(cam.x + cos(a) * r, 1500.0, cam.z + sin(a) * r)
			_flash = randf_range(0.6, 1.0)
			_bolt.global_position = _flash_pos
			if not again: lightning.emit(_flash_pos, _flash)
	_bolt.visible = _flash > 0.02
	_bolt.light_energy = _flash * 3.0
	gpu.flash = Vector4(_flash_pos.x, _flash_pos.y + 500.0, _flash_pos.z, _flash * _flash * 7.0)

## Gentle exposure: follows the picture only part of the way, within one stop.
func _expose(dt: float, first: bool, lift: float) -> void:
	var off := clampf((-1.45 - meter.level) * 0.5, -0.9, 1.1)
	var want := pow(2.0, off)
	_exposure = want if first else lerpf(_exposure, want, 1.0 - exp(-dt * (2.2 if want < _exposure else 1.2)))
	_env.tonemap_exposure = _exposure * lift

## Goes to the hour and weather in Settings at once, without gliding.
func snap() -> void:
	_snap = 3
	_want = clampi(int(Settings.get_value("weather")), 0, 3)
	_v = WEATHER[_want].duplicate()
	# Unfinished work on the first field must be asked for again, or the sky stays empty.
	var redo: bool = _want != _weather or not gpu._jobs.is_empty() or gpu.blend > 0.0
	gpu.blend = 0.0; gpu.back_ready = false; gpu._jobs.clear()
	if redo:
		_weather = _want
		gpu.front = WEATHER[_want]
		gpu._jobs.append_array([["shape", 0, 0], ["skip", 0, 0], ["light", 0, 0]])
	gpu.instant = true
	_moving = 0.5
