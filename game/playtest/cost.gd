extends Node
## Switches the parts of the game off one at a time and prints what each costs on the GPU.
var vp: RID
func gpu() -> float:
	await get_tree().create_timer(0.5).timeout
	var s := 0.0
	for i in 25:
		await get_tree().process_frame
		s += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return s / 25.0
func _ready() -> void:
	var main: Node = load("res://main/main.tscn").instantiate()
	add_child(main)
	for i in 300:
		await get_tree().create_timer(0.1).timeout
		if Game.jet: break
	get_window().always_on_top = true; get_window().grab_focus()
	vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(4.0).timeout
	var all := await gpu()
	print("COST all %.1f ms, fps %d, %s scale %.2f" % [all, Engine.get_frames_per_second(), get_window().size, get_viewport().scaling_3d_scale])
	for n in main.get_children():
		if n is Node3D and n.visible:
			n.visible = false
			print("COST %-14s %.1f" % [n.name, all - await gpu()])
			n.visible = true
	var we := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	for e in we.compositor.compositor_effects:
		e.enabled = false
		print("COST effect %s %.1f" % [(e.get_script() as Script).resource_path, all - await gpu()])
		e.enabled = true
	for p in ["ssr_enabled", "ssao_enabled", "ssil_enabled", "sdfgi_enabled", "glow_enabled", "volumetric_fog_enabled"]:
		if we.environment.get(p):
			we.environment.set(p, false); print("COST env %s %.1f" % [p, all - await gpu()]); we.environment.set(p, true)
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if l.shadow_enabled:
			l.shadow_enabled = false; print("COST sun shadow %.1f" % (all - await gpu())); l.shadow_enabled = true
	get_viewport().scaling_3d_scale = 0.5
	print("COST at scale 0.5: %.1f ms" % await gpu())
	print("COST end, all again %.1f" % await gpu()); get_tree().quit()
