extends Node
## Pictures of moments that need a set-up. tools/gd run res://school/test/look.tscn -- --test --mode=free --what=card|paint|join|geese --shot=... --wait=...
func _ready() -> void:
	load("res://school/save.gd").use("user://test_school.cfg")
	load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var main: Node = load("res://main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	var g: Node = main.nodes.school
	match String(Shot.args.get("what", "")):
		"card":
			Game.start_challenge(&"school_8")
			await get_tree().create_timer(0.5).timeout
			g.tally.skips = 0
			g.card = {"rank": 3, "score": 97, "better": true, "lines": [{"label": "Through the middle of the turnips", "value": "10 of 10"}, {"label": "Kind to an old lady", "value": "25 of 25"}, {"label": "Soft landing", "value": "22 of 25"}, {"label": "Still in one piece", "value": "25 of 25"}, {"label": "All by yourself", "value": "15 of 15"}]}
			g._show_card()
		"paint":
			load("res://explore/rewards.gd").paint(Game.jet.visual, &"livery_turnip")
		"join", "geese":
			Game.start_challenge(&"school_8")
			await get_tree().create_timer(0.4).timeout
			while g.index < (3 if Shot.args.what == "join" else 4): g.skip(); await get_tree().process_frame
			if Shot.args.what == "geese":
				await get_tree().create_timer(0.5).timeout
				g.turnip.bring_geese(); g.turnip.pos = Game.jet.state.position + Game.jet.state.basis * Vector3(-26, 3, -22)
				for q in g.turnip._geese: q.p = g.turnip.pos
				await get_tree().create_timer(1.0).timeout
				var cam := Camera3D.new(); add_child(cam); cam.fov = 40; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.make_current()
				print("GEESE ", g.turnip._geese.map(func(q: Dictionary) -> String: return "%s %.0f" % [q.b.visible, q.b.global_position.distance_to(g.turnip.pos)]))
				while true: cam.make_current(); cam.look_at_from_position(g.turnip.pos + g.turnip.global_basis * Vector3(-14, 6, 26), g.turnip.pos); await get_tree().process_frame
			else:
				g.turnip.pos = Game.jet.state.position + Game.jet.state.basis * Vector3(16, 4, -60)
