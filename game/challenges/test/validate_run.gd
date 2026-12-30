extends RefCounted
const Catalog := preload("res://challenges/catalog.gd")
const Progress := preload("res://challenges/progress.gd")
const Course := preload("res://challenges/course.gd")
const Radar := preload("res://challenges/rules/radar.gd")
const PilotJet := preload("res://challenges/test/pilot_jet.gd")
const Autopilot := preload("res://challenges/test/autopilot.gd")
const DT := 1.0 / 120.0
## From daring to careful. The best result sets gold, the beginner sets bronze.
const SKILLS := [
	{"name": "expert", "v": 415.0, "g": 6.0, "ab": true, "wobble": 0.0},
	{"name": "good", "v": 270.0, "g": 4.6, "ab": true, "wobble": 3.0},
	{"name": "beginner", "v": 185.0, "g": 3.2, "ab": false, "wobble": 8.0},
]
var a := {}
var result := {}

func run(tree: SceneTree) -> int:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Progress.path = "user://test_progress.cfg"       # never touch the player's results
	Progress.ghost_dir = "user://test_ghosts/"
	var bad := 0
	var baked: Dictionary = Course.json(Catalog.BAKED).duplicate(true)
	var map := relief(1300) if a.has("draw") else null
	for c in Catalog.all():
		if a.has("only") and not a.only.split(",").has(String(c.id)):
			continue
		var entry: Dictionary = baked.get(String(c.id), {})
		if c.course.has("points") or c.course.has("spiral"):
			var o := Course.from_hints(c)
			var p: PackedStringArray = o.check()
			var more := ""
			if c.type == "radar":
				more = "  limit %d m" % Radar.height_limit(o, Radar.place(o, c.course), c.course.limit)
			bad += p.size()
			print("COURSE %-13s %s%s%s" % [c.id, o.summary(), more, "" if p.is_empty() else "\n   " + "\n   ".join(p)])
			entry.merge(o.to_baked(), true)
			if a.has("plan"):
				for r in o.rings:
					print("     ", r.pos.round(), " ", r.radius)
			if map:
				for q in o.line: dot(map, q, 0, Color.WHITE)
				for r in o.rings: dot(map, r.pos, 2, Color.RED)
				dot(map, o.start.origin, 4, Color.YELLOW)
		if a.has("bake") or a.has("fly"):
			var got := []
			for s in SKILLS:
				if a.has("skill") and a.skill != s.name:
					continue
				var r := fly(tree, c, s, entry)
				if r.success:
					got.append(r.value)
				else:
					if s.name != "expert":
						bad += 1
				print("  FLY %-13s %-8s %s  %s  max %.1f g  %3.0f m/s  %s" % [c.id, s.name, "ok  " if r.success else "FAIL", Catalog.format_result(c, r.value) if r.success else r.get("reason", "?"),
					r.hard, r.fast, " | ".join(r.get("details", []).map(func(d): return "%s %s" % [d.label, d.value]))])
			if got.is_empty():
				bad += 1
			elif not a.has("skill"):
				entry.medals = medals(c, got)
				print("  MEDALS %s" % [entry.medals])
		baked[String(c.id)] = entry
	if a.has("bake"):
		FileAccess.open(Catalog.BAKED, FileAccess.WRITE).store_string(JSON.stringify(baked, " "))
		print("written ", Catalog.BAKED)
	if map:
		map.save_png(a.draw)
	print("VALIDATE problems=", bad)
	return bad

## Gold asks for a run close to the best test flight, bronze is well within reach of the slowest.
func medals(c: Dictionary, got: Array) -> Dictionary:
	if c.metric == "score":
		return c.medals
	var best: float = got.min(); var slow: float = got.max()
	var gold := ceilf(best * 1.09)
	var bronze := ceilf(maxf(slow * 1.12, gold * 1.45))
	return {"gold": gold, "silver": ceilf(lerpf(gold, bronze, 0.38)), "bronze": bronze}

func fly(tree: SceneTree, c: Dictionary, skill: Dictionary, entry: Dictionary) -> Dictionary:
	var jet := PilotJet.new()
	tree.root.add_child(jet)
	Game.jet = jet
	var g: Node3D = load("res://challenges/challenges.gd").new()
	g.manual = true
	g.save_results = false
	tree.root.add_child(g)
	result = {}
	var done := func(_id: StringName, r: Dictionary): result = r
	Game.challenge_finished.connect(done)
	g.begin(c.id)
	if not entry.has("start"):
		var f: Vector3 = -g.rule.start.basis.z
		var p: Vector3 = g.rule.start.origin
		entry.start = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1), snappedf(rad_to_deg(atan2(f.x, -f.z)), 0.01)]
	var pilot := Autopilot.new(g, jet, skill)
	var hard := 0.0; var fast := 0.0; var t := 0.0
	while result.is_empty() and t < 420.0:
		t += DT
		if g.phase == g.RUN:
			pilot.fly(DT)
		jet.step(DT)
		g.tick(DT)
		if a.has("trace") and fmod(t, 2.0) < DT:
			print("     t %5.1f  pos %s  agl %4.0f  v %3.0f  bank %4.0f  at %d  %s %s" % [t, jet.model.pos.round(), jet.model.agl, jet.model.speed, rad_to_deg(jet.model.bank), g.progress, g.message, jet.model.warning])
		hard = maxf(hard, jet.model.g_load); fast = maxf(fast, jet.model.speed)
	if result.is_empty():
		result = {"success": false, "reason": "never finished", "value": 0.0}
	result.hard = hard; result.fast = fast
	if jet.model.crashed:
		result.reason += " at %s" % jet.model.pos.round()
	Game.challenge_finished.disconnect(done)
	Game.jet = null
	g.free(); jet.free()
	return result

## Simple shaded map to draw the lines on.
func relief(n: int) -> Image:
	var im := Image.create(n, n, false, Image.FORMAT_RGB8)
	var k: float = World.SIZE / n
	for j in n:
		for i in n:
			var x: float = (i + 0.5) * k - World.HALF
			var z: float = (j + 0.5) * k - World.HALF
			var h: float = World.height_at(x, z)
			var light := clampf(0.55 + (h - World.height_at(x + k, z + k)) / k * 0.7, 0.05, 1.0)
			var c := Color(0.35, 0.5, 0.3).lerp(Color(0.85, 0.8, 0.75), clampf(h / 1500.0, 0.0, 1.0)) * light
			if World.water_level_at(x, z) > World.NO_WATER:
				c = Color(0.1, 0.25, 0.45)
			im.set_pixel(i, j, c)
	return im

func dot(im: Image, p: Vector3, r: int, c: Color) -> void:
	var n := im.get_width()
	var i := int((p.x + World.HALF) / World.SIZE * n)
	var j := int((p.z + World.HALF) / World.SIZE * n)
	im.fill_rect(Rect2i(i - r, j - r, 2 * r + 1, 2 * r + 1), c)
