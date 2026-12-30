extends Node
## Contact sheets of the combat school. tools/gd run res://school/test/album.tscn -- --test --mode=free --out=<folder> [--what=foes|play] [--lessons=c1,c2]
var cells: Array[Image] = []
var out := ""

func _ready() -> void:
	load("res://school/save.gd").use("user://test_school.cfg"); load("res://explore/save.gd").use("user://test_explore_school.cfg")
	out = Shot.args.get("out", "user://")
	var main: Node = load("res://main/main.tscn").instantiate(); add_child(main)
	while not main.nodes.has("school") or Game.jet == null or get_tree().paused: await get_tree().process_frame
	await wait(3.0)
	var g: Node = main.nodes.school
	for id: String in String(Shot.args.get("lessons", "c1,c2,c3,c4,c5,c6,c7")).split(","):
		Game.start_challenge(StringName("school_" + id)); await wait(1.2)
		if Shot.args.get("what", "foes") == "foes": await foes(main, g)
		else: await play(main, g)
	sheet()
	get_tree().quit()

var _last := 0
var _made := 0.0
## Freezes and graphics programs built during play, apart from the frames that save a picture.
func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec(); var made := Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	if _last > 0 and out != "" and now - _last > 100000: print("SLOW %d ms, %d programs, %s" % [(now - _last) / 1000, made - _made, Game.challenge_id])
	_last = now; _made = made

func wait(sec: float) -> void: await get_tree().create_timer(sec).timeout

## Every sort of target once, from close by.
func foes(main: Node, g: Node) -> void:
	main.nodes.hud.visible = false; g.hud.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 45; cam.far = 60000.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in g.lesson.steps.size():
		for u: RefCounted in g.range_.units.duplicate():
			if get_meta("seen", {}).has(u.kind) or not is_instance_valid(u.node): continue
			var seen: Dictionary = get_meta("seen", {}); seen[u.kind] = true; set_meta("seen", seen)
			for k in 3:
				if not is_instance_valid(u.node): break
				var r: float = maxf(u.size * 2.6, 9.0)
				cam.make_current(); cam.look_at_from_position(u.node.global_position + Vector3(0.8, 0.45, 1.0).normalized() * r, u.node.global_position)
				await get_tree().process_frame
			grab(u.kind)
		if g.index + 1 >= g.lesson.steps.size(): break
		g.skip(); await wait(0.4)
	cam.queue_free()

## What the player sees: the nose is laid on the first target of each task, and the weapon is used.
func play(main: Node, g: Node) -> void:
	for i in g.lesson.steps.size():
		var u: RefCounted = g.range_.near if g.range_ else null
		if u and g.goal.kind in ["hunt", "lock", "behind"]:
			var st: JetState = Game.jet.state
			var far: float = 330.0 if u.air else 620.0
			var dir: Vector3 = u.way if u.air else Vector3(st.velocity.x, 0, st.velocity.z).normalized()
			var from: Vector3 = u.pos - dir * far + Vector3.UP * (4.0 if u.air else 150.0)
			var fwd: Vector3 = (u.pos - from).normalized()
			Game.jet.reset(Transform3D(Basis.looking_at(fwd), from), 150.0)
			await wait(0.6)
			g.range_.fire = true; await wait(0.5)
			grab(g.goal.kind); await wait(0.7); g.range_.fire = false
			grab(g.goal.kind)
		else:
			await wait(1.4); grab(g.goal.kind)
		if g.index + 1 >= g.lesson.steps.size(): break
		g.skip(); await wait(0.3)

func grab(_name: String) -> void:
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); cells.append(im); _last = 0

func sheet() -> void:
	var n := 0
	while not cells.is_empty():
		var part := cells.slice(0, 12); cells = cells.slice(12)
		var im := Image.create_empty(1920, 360 * ceili(part.size() / 3.0), false, Image.FORMAT_RGB8)
		for i in part.size(): im.blit_rect(part[i], Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
		im.save_png("%s/%s_%d.png" % [out, Shot.args.get("what", "foes"), n]); n += 1
	print("ALBUM %d sheets" % n)
