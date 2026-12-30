extends Node3D
## Base with terrain and a plain sun. Many pictures in one run:
##   tools/gd run res://airbase/test/test.tscn -- --views=eye,final@21.5,pass@17@1 --tag=b     view[@hour[@wetness]] -> shots/baseground_<tag>_<view>.png
##   --cost=eye,pass   GPU time of each view with and without the base.   --noterrain  --nobase
const VIEWS := {
	"eye": [0, 42, 1380, 0, 41, 1200], "run": [5, 42, 1330, 0, 40, 1250], "final": [0, 157, 4500, 0, 40, 1200], "short": [0, 75, 2200, 0, 40, 1300],
	"pass": [-150, 80, 900, 250, 40, 200], "high": [0, 3000, 1800, 300, 40, 0], "apron": [330, 43, 60, 420, 41, -60], "over": [250, 130, 420, 560, 40, -60],
	"plan": [480, 900, 1, 480, 40, 0], "road": [905, 42.5, -60, 980, 41, -20], "hold": [95, 42, 1470, 40, 40, 1490], "trans": [345, 46, 350, 400, 44, 375],
	"jet": [388, 42.2, -246, 405, 41.5, -234], "heli": [345, 43, -565, 365, 41.5, -545], "veh": [575, 42.6, -490, 592, 41, -474], "gate": [1515, 44, 40, 1470, 41, 65],
	"taxi": [204, 42.2, 560, 195, 40, 480], "mast": [560, 60, 150, 760, 45, 0], "crew": [394, 41.7, -236, 402, 41, -229], "sock": [-85, 43, 1140, -75, 46, 1130],
	"cars": [940, 45, 5, 990, 40, -25], "low": [0, 46, 1720, 0, 40, 1450], "cargo": [530, 46, -590, 600, 41, -530], "papi": [-30, 85, 1960, -49, 41, 1170], "papilow": [-30, 60, 1960, -49, 41, 1170], "num": [0, 55, 1500, 0, 40, 1440], "spots": [430, 49, -262, 400, 40, -220], "far": [-3500, 700, 4500, 0, 40, 0],
	"west": [-250, 330, 760, -640, 40, 0], "wfull": [900, 1500, 2300, 0, 40, 0], "wplan": [-480, 1500, 1, -480, 40, 0], "wapron": [-598, 45, 250, -700, 42, 110], "wfleet": [-630, 43.5, 280, -660, 42, 380], "wheavy": [-590, 52, -190, -690, 44, -360], "wsite": [-845, 60, -1605, -795, 42, -1660],
	"wshelter": [-590, 70, 700, -720, 42, 900], "wnum": [-330, 60, 1240, -330, 40, 1140], "wfinal": [-330, 110, 2100, -330, 40, 1100], "march": [1405, 44.5, -466, 1330, 41, -510], "track": [1240, 75, -440, 1310, 40, -600], "wprop": [-640, 43.5, -140, -660, 42, -110], "wjets": [-625, 46, 30, -660, 42, 75], "whogs": [-630, 45, 400, -655, 42, 440], "mclose": [1390, 42, -470, 1372, 41.2, -480], "wtop": [-330, 75, 1200, -330, 40, 1140], "wnight": [-520, 75, 420, -690, 40, 60], "wmar": [-625, 47, -420, -664, 43, -390]}
var sun := DirectionalLight3D.new()
var sky := ProceduralSkyMaterial.new()
var cam := Camera3D.new()
var base: Node3D
var with_sky := false   # --sky uses the real sky

func _ready() -> void:
	var a: Dictionary = Shot.args
	with_sky = a.has("sky")
	if with_sky:
		add_child(load("res://sky/sky.tscn").instantiate())
	sun.visible = not with_sky
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 1200.0
	add_child(sun)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_SKY
	e.environment.sky = Sky.new()
	e.environment.sky.sky_material = sky
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.environment.tonemap_exposure = 1.3
	e.environment.ssr_enabled = true
	e.environment.glow_enabled = true
	if not with_sky:
		add_child(e)
	get_viewport().scaling_3d_scale = 0.67
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	RenderingServer.global_shader_parameter_set("g_rt_quality", 1.0)
	if not a.has("noterrain"):
		add_child(load("res://terrain/terrain.tscn").instantiate())
	if not a.has("nobase"):
		base = load("res://airbase/airbase.tscn").instantiate()
		add_child(base)
	cam.near = 0.3
	cam.far = 60000.0
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()
	_light(Settings.get_value("time_of_day"), 0.0)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run.call_deferred(a)

func _light(h: float, wet: float) -> void:
	Settings.set_value("time_of_day", h, false)
	if with_sky:
		Settings.set_value("weather", int(wet), false)
		return
	var el := sin((h - 6.0) / 12.0 * PI) * 0.95
	var night := clampf(maxf(smoothstep(17.4, 18.8, h), 1.0 - smoothstep(5.2, 6.6, h)), 0.0, 1.0)
	var dir := Vector3(-cos((h - 6.0) / 12.0 * PI), maxf(el, 0.05) if night < 0.9 else 0.6, 0.45).normalized()
	sun.light_color = Color(0.6, 0.7, 1.0) if night > 0.9 else Color(1, 0.62, 0.35).lerp(Color(1, 0.95, 0.88), clampf(el * 2.0, 0, 1))
	sun.light_energy = 0.12 if night > 0.9 else lerpf(1.2, 2.5, clampf(el * 2.0, 0, 1))
	sun.look_at_from_position(dir, Vector3.ZERO)
	sky.sky_energy_multiplier = lerpf(1.0, 0.04, night)
	sky.ground_energy_multiplier = sky.sky_energy_multiplier
	RenderingServer.global_shader_parameter_set("g_sun_dir", dir)
	RenderingServer.global_shader_parameter_set("g_night", night)
	RenderingServer.global_shader_parameter_set("g_wetness", wet)

func _view(s: String) -> String:
	var p := s.split("@")
	var v: Array = VIEWS[p[0]]
	_light(float(p[1]) if p.size() > 1 else 16.0, float(p[2]) if p.size() > 2 else 0.0)
	cam.fov = 8.0 if p[0].begins_with("papi") else 70.0
	cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]) + Vector3(0.001, 0, 0.001))
	return s.replace("@", "_").replace(".", "")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _run(a: Dictionary) -> void:
	await _frames(20)
	if a.has("views"):
		for s: String in a.views.split(","):
			var n := _view(s)
			await _frames(260 if with_sky else 45)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/baseground_%s_%s.png" % [a.get("tag", "x"), n])
		get_tree().quit()
	elif a.has("cost"):
		var rid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		for s: String in a.cost.split(","):
			_view(s)
			var t := [0.0, 0.0, 0.0, 0.0]
			for round_ in 4:
				for on in 2:
					base.visible = on == 1
					await _frames(25)
					for i in 40:
						await get_tree().process_frame
						t[on] += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 160.0
						t[2 + on] += RenderingServer.viewport_get_measured_render_time_cpu(rid) / 160.0
			print("COST %s gpu without %.2f with %.2f = %.2f ms, render cpu +%.2f, draws %d, tris %dk" % [s, t[0], t[1], t[1] - t[0], t[3] - t[2],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		get_tree().quit()
