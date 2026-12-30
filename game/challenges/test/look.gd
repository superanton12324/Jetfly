extends Node
## Chase camera pictures of challenges in the full game, put on one sheet:
##   RES=960x540 tools/gd run res://challenges/test/look.tscn -- --sheet=shots/challenges_a.png --cols=2 --views=ring_fjord:3@17,0/targets:0@19,0
## View: id:place@hour,weather[,metres before the gate]. place = gate or target number (3:miss, 3:end), or start, or wait4 (seconds after the start).
const Ghost := preload("res://challenges/ghost.gd")

var _result := false

func _ready() -> void:
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_tree().create_timer(140.0).timeout.connect(get_tree().quit)
	Settings.set_value("fullscreen", false, false)
	add_child(load("res://main/main.tscn").instantiate())
	_run.call_deferred()

func _run() -> void:
	var a: Dictionary = Shot.args
	var imgs: Array[Image] = []
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(3)
	var g: Node3D = get_tree().get_first_node_in_group("challenge_info")
	g.save_results = false
	for v: String in a.views.split("/"):
		var p := v.get_slice("@", 0).split(":"); var at := v.get_slice("@", 1).split(",")
		_result = false
		get_tree().paused = false            # the game pauses by itself when its window loses the focus
		Game.start_challenge(StringName(p[0]))
		Settings.set_value("time_of_day", float(at[0]), false)
		Settings.set_value("weather", int(at[1]), false)
		var sky := get_tree().get_first_node_in_group("sky")
		if sky and sky.has_method("snap"): sky.snap()
		await frames(3)
		if p[1] == "start":
			await get_tree().create_timer(1.5).timeout
		elif p[1].begins_with("wait"):
			await get_tree().create_timer(3.0 + float(p[1].trim_prefix("wait"))).timeout
		else:
			var x := _go_to(g, int(p[1]), float(at[2]) if at.size() > 2 else 420.0)
			for i in 6:
				Game.jet.reset(x, g.rule.start_speed)
				await frames(8)
			Game.jet.reset(x, g.rule.start_speed)
			await frames(14)
			if p.size() > 2 and p[2] == "miss":
				g.rule._miss()
				await frames(10)
			elif p.size() > 2 and p[2] == "end":       # through the last gate and on to the result
				_result = true
				g.rule.at = g.rule.gates.size() - 1
				g.rule._pass()
				await get_tree().create_timer(4.0).timeout
				await frames(5)
		if not _draw_hidden(): await RenderingServer.frame_post_draw
		imgs.append(get_viewport().get_texture().get_image())
		print("LOOK ", v, " phase ", g.phase, " ", g.objective, " | ", g.message)
	var cols := int(a.get("cols", "2")); var s := imgs[0].get_size()
	var out := Image.create(s.x * cols, s.y * ceili(imgs.size() / float(cols)), false, imgs[0].get_format())
	@warning_ignore("integer_division")
	for i in imgs.size(): out.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols, i / cols) * s)
	out.save_png(a.sheet)
	get_tree().quit()

## Skips to a gate or target. A made-up ghost flies a little ahead.
func _go_to(g: Node3D, n: int, back: float) -> Transform3D:
	g.phase = g.RUN; g.countdown = 0
	Game.jet.controls_enabled = true; Game.jet.hold = false
	var r: RefCounted = g.rule
	if "boards" in r:
		var p: Vector3 = r.boards[n].pos
		var from := p + Vector3(0, back * 0.2, back)
		r.fire = true
		return Transform3D(Basis.looking_at(p - from), from)
	var o: RefCounted = r.course
	if not "gates" in r:
		return o.start
	for i in n: r.gates[i].visible = false
	r.at = n
	r._point()
	var i0: int = maxi(o.rings[n].at - int(back / o.DS), 1)
	if g.ghost == null:
		g.ghost = Ghost.new()
		g.stage.add_child(g.ghost)
	var d := {"t": PackedFloat32Array(), "p": PackedVector3Array(), "q": PackedFloat32Array()}
	for k in o.line.size() - i0 - 1:
		var q := Basis.looking_at(o.tangent(i0 + k)).get_rotation_quaternion()
		d.t.append(k * o.DS / o.speed); d.p.append(o.line[i0 + k] + Vector3.UP * 9.0)
		d.q.append_array([q.x, q.y, q.z, q.w])
	for c in g.ghost.get_children(): c.free()
	g.ghost.setup(d)
	g.time = 0.45; g._next_sample = 1e9
	return Transform3D(Basis.looking_at(o.tangent(i0)), o.line[i0])

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		_draw_hidden()

func _draw_hidden() -> bool:
	if get_tree().paused and not _result and Game.has_method("set_paused"): Game.set_paused(false)
	if DisplayServer.window_can_draw(): return false
	RenderingServer.force_draw(false)
	return true
