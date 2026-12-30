extends Node3D
## Many pictures in one run: tools/gd run res://water/test/tour.tscn -- --tour=a,b --tag=x --only=sky,terrain,water
## --views="name|cam|look;..." adds own views, --ab repeats each view without ray tracing, --cost prints GPU ms with and without water.
const VIEWS := {
	"lagoon": ["-12500,+60,2500", "-14500,+0,3500"], "lagoon_hi": ["-9000,+1200,1500", "-13500,+0,3500"],
	"sea2": ["-15000,+2,-3000", "-16000,+1,-3300"], "sea50": ["-15000,+50,-3000", "-17000,+0,-6000"], "sea10k": ["-6000,10000,0", "-15000,0,3000"],
	"sun": ["-13000,+300,-500", "-20000,+0,6000"],
	"fjord": ["-9100,+120,-6000", "-10300,+80,-9000"], "fjord_hi": ["-9000,+900,-4500", "-10500,+100,-9000"],
	"alp": ["-1200,+25,-8250", "-2600,+60,-9800"], "tarn": ["2300,+80,-10000", "2300,+30,-11200"], "alp_hi": ["-1000,+900,-7000", "-1900,+0,-8700"],
	"mirror": ["9800,+12,-9000", "9600,+40,-12000"], "mirror_hi": ["9000,+700,-7800", "9900,+0,-9900"],
	"river": ["-2950,+25,-300", "-2960,+0,-900"], "river_hi": ["-2900,+700,1500", "-3000,+0,4500"], "rapids": ["2650,+60,-8900", "2560,+0,-9350"],
	"beachside": ["-9874,+3,1370", "-9820,+0,1430"], "falls": ["-9500,+60,-7150", "-10503,+300,-7500"], "foot": ["-9830,+25,-10120", "-9874,+20,-10200"],
	"canyon": ["9500,+90,10300", "8700,+0,11000"], "crater": ["-11000,+260,11500", "-11000,+0,10950"], "beach": ["-12500,+4,2500", "-12700,+0,2600"],
}
var a: Dictionary
var frame_ms := 0.0

func _ready() -> void:
	a = Shot.args
	Shot.active = true     # keeps the window and settings of the test
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _run() -> void:
	var cam := Camera3D.new()
	cam.near = 0.3; cam.far = 60000.0; cam.fov = 65.0
	add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var list := []
	for n in (a.tour.split(",") if a.has("tour") else ([] if a.has("views") else VIEWS.keys())):
		if VIEWS.has(n): list.append([n] + VIEWS[n])
	if a.has("views"):
		for v: String in a.views.split(";"): list.append(Array(v.split("|")))
	var tag: String = a.get("tag", "t")
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for v in list:
		cam.global_position = Shot.vec(v[1]); cam.look_at(Shot.vec(v[2])); cam.make_current()
		await _wait(int(a.get("wait", "40")))
		await _save("shots/water_%s_%s.jpg" % [tag, v[0]])
		if a.has("ab"):
			var q: Variant = Settings.get_value("raytracing")
			Settings.set_value("raytracing", 0, false)
			await _wait(25)
			await _save("shots/water_%s_%s_nort.jpg" % [tag, v[0]])
			Settings.set_value("raytracing", q, false)
		if a.has("cost"):
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			var w: Node = get_tree().root.find_child("Water", true, false)
			var on := await _gpu(vp); var f1 := frame_ms; w.show_water(false)
			var off := await _gpu(vp); w.show_water(true)
			w.set_process(false)
			var still := await _gpu(vp); var f2 := frame_ms; w.set_process(true)
			Settings.set_value("raytracing", 0, false)
			var plain := await _gpu(vp); Settings.set_value("raytracing", 2, false)
			Settings.set_value("quality", 0, false)
			var low := await _gpu(vp); Settings.set_value("quality", 2, false)
			print("COST %s water=%.2f (waves by frame time %.2f, rays %.2f), all at q2 %.2f, all at q0 %.2f" % [v[0], on - off, f1 - f2, on - plain, on, low])
	if a.has("wake"):
		var j: Node3D = load("res://water/test/low_jet.gd").new()
		add_child(j)
		Game.register_jet(j)
		for shot in 2:
			var t0: float = j.t
			while j.t < t0 + 2.5:
				await get_tree().process_frame
				cam.global_position = j.position - j.dir * (60.0 if shot == 0 else 260.0) + Vector3(35, 14 if shot == 0 else 70, 0)
				cam.look_at(j.position - j.dir * 25.0)
			await _save("shots/water_%s_wake%d.jpg" % [tag, shot])
	print("TOUR done")
	get_tree().quit()

func _gpu(vp: RID) -> float:
	await _wait(12)
	var s := []; var t0 := Time.get_ticks_usec()
	for i in 40:
		await get_tree().process_frame
		s.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	s.sort()
	frame_ms = (Time.get_ticks_usec() - t0) / 40000.0
	return s[20]

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _save(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(p, 0.9)
