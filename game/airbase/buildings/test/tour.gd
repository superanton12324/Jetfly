extends Node3D
## Takes several pictures in one start. Arguments: --views=name,name  --hours=16.5,22  --sheet=shots/base  --mods=sky,terrain,airbase  --perf1=1
const VIEWS := {
	"taxi": [205, 3.2, -90, 900, 8, 40], "row": [600, 4, 320, 900, 10, -120], "front": [700, 3, 0, 800, 8, 0],
	"tower": [640, 4, -440, 830, 22, -350], "cab": [788, 38, -385, 800, 35, -335], "from_tower": [806, 36.0, -330, 760, 8, 60],
	"air": [350, 160, 750, 900, 0, 0], "air2": [1500, 140, -500, 950, 0, -50], "low": [560, 100, -900, 900, 0, 0], "far": [-1500, 260, 1500, 900, 0, 0],
	"in": [772, 2.4, 14, 800, 4, -3], "in2": [812, 3, -17, 765, 5, 6], "hero": [770, 2.3, 13, 792, 1.6, -1],
	"shelter": [795, 3, -855, 850, 4, -880], "shelter_open": [800, 3, 772, 850, 3, 791], "barracks": [945, 3, -250, 990, 6, -300], "hq": [935, 4, -10, 985, 6, -50],
	"ops": [775, 4, -385, 812, 6, -425], "fire": [745, 4, 318, 794, 4, 350], "ware": [905, 4, 175, 940, 4, 120], "yard": [1085, 5, 163, 960, 5, 163],
	"fuel": [1170, 6, 440, 1240, 6, 505], "power": [1262, 5, 235, 1300, 5, 190], "water": [1130, 4, -290, 1180, 22, -330], "radar": [1350, 5, -800, 1345, 18, -885],
	"bunker": [1240, 4, 1055, 1225, 3, 1005], "gate": [1500, 3, 72, 1470, 3, 60], "big": [690, 4, 400, 800, 12, 470], "canteen": [930, 4, -125, 985, 4, -165], "work": [935, 4, 225, 985, 4, 262],
	"c_ops": [786, 2.5, -396, 805, 4.5, -416], "c_hq": [975, 2.5, -28, 985, 5, -45], "c_tower": [776, 2, -322, 797, 6, -337], "c_bar": [968, 2, -272, 985, 4, -284], "c_ware": [915, 2, 152, 930, 3, 138],
	"c_fuel": [1180, 3, 480, 1215, 5, 500], "c_hang": [752, 2, -36, 775, 6, -28], "c_door": [752, 2, 70, 762, 4, 84], "c_annex": [800, 2, 52, 795, 3, 33], "c_cab": [789, 39, -344, 800, 36, -335], "c_work": [958, 2, 243, 970, 3, 257], "c_pow": [1330, 3, 225, 1312, 3, 195], "c_bunk": [1215, 2, 1034, 1222, 3, 1010], "c_shel": [815, 2, 860, 840, 4, 878], "c_radar": [1270, 8, -875, 1290, 20, -860],
	"menu": [0, 0, 0, 0, 0, 0],
}
func _ready() -> void:
	var a: Dictionary = Shot.args
	var mods: PackedStringArray = a.get("mods", "sky,terrain,airbase").split(",")
	for m in mods:
		var p: String = {"sky": "res://sky/sky.tscn", "terrain": "res://terrain/terrain.tscn", "airbase": "res://airbase/airbase.tscn", "buildings": "res://airbase/buildings/buildings.tscn", "fx": "res://fx/postfx.tscn"}[m]
		if ResourceLoader.exists(p):
			var t := Time.get_ticks_msec()
			add_child(load(p).instantiate())
			print("LOAD ", m, " ", Time.get_ticks_msec() - t, " ms")
	var vp := get_viewport()
	vp.scaling_3d_scale = Settings.get_value("render_scale")
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var cam := Camera3D.new()
	cam.far = 60000.0; cam.near = 0.2; cam.fov = 65.0
	add_child(cam); cam.make_current()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	if a.has("solid"):   # what a jet would hit: from, to
		await get_tree().physics_frame
		await get_tree().physics_frame
		var sp := get_world_3d().direct_space_state
		for r: Array in [["hero door, centre", 700, 3, 0, 900, 3, 0], ["hero door, wing at 19 m", 700, 3, 19, 900, 3, 19], ["hero door, 11 m up", 700, 11, 0, 900, 11, 0], ["hero wall", 700, 3, 23, 900, 3, 23], ["hero roof", 790, 80, 0, 790, 0, 0], ["closed hangar 5", 700, 3, 84, 900, 3, 84],
				["tower", 700, 20, -335, 900, 20, -335], ["shelter 1", 780, 3, -765, 880, 3, -801], ["shelter 5, open", 780, 3, 765, 880, 3, 801], ["tank", 1100, 5, 476, 1300, 5, 476], ["gate lane", 1500, 3, 65.5, 1440, 3, 65.5]]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(r[1], r[2] + 40.0, r[3]), Vector3(r[4], r[5] + 40.0, r[6]))
			var hit := sp.intersect_ray(q)
			print("SOLID ", r[0], ": ", (str(hit.position) + " " + str(hit.collider.is_in_group("solid"))) if hit else "nothing")
	for h: String in String(a.get("hours", "16.5")).split(","):
		Settings.set_value("time_of_day", float(h), false)
		for v: String in String(a.get("views", "taxi")).split(","):
			var c: Array = VIEWS[v]
			if v == "menu":
				cam.global_transform = (get_tree().root.find_child("HeroHangarCam", true, false) as Node3D).global_transform
			else:
				cam.look_at_from_position(Vector3(c[0], c[1] + 40.0, c[2]), Vector3(c[3], c[4] + 40.0, c[5]))
			for i in int(a.get("settle", "50")):
				await get_tree().process_frame
			var gpu := 0.0
			for i in 20:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()) / 20.0
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [a.get("sheet", "shots/basebuildings"), v, h.replace(".", "")], 0.88)
			print("VIEW %s %s gpu=%.2f draws=%d prims=%d vram=%d" % [v, h, gpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	get_tree().quit()
