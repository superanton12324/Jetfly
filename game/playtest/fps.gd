extends Node
## Frames per second in the full game: res://playtest/fps.tscn -- --mode=free --spawn=...
func _ready() -> void:
	add_child(load("res://main/main.tscn").instantiate())
	for i in 300:
		await get_tree().create_timer(0.1).timeout
		if Game.jet: break
	get_window().always_on_top = true; get_window().grab_focus()
	await get_tree().create_timer(4.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec()
	await get_tree().create_timer(5.0).timeout
	print("FPS %.1f | gpu %.1f ms cpu %.1f ms | %s scale %.2f quality %s | video %d MB" % [(Engine.get_frames_drawn() - f) * 1000.0 / (Time.get_ticks_msec() - t),
		RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp), get_window().size,
		get_viewport().scaling_3d_scale, Settings.get_value("quality"), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	get_tree().quit()
