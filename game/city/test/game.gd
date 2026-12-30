extends "res://fleet/test/game.gd"
## The city in the real game with the real jet, pictures shots/fg_city_<name>.png:
##   RES=960x540 tools/gd run res://city/test/game.tscn -- --shot=x --wait=100000 --quit=140 --mode=menu --do=runs [--planes=..] [--set=time_of_day:21.5]
## --do: runs (streets, bridges, ring), crash, landing, fast (430 m/s, freezes), again (spawns, restart, pause, menu), tour (pictures)
const LINES := {
	"avenue": [195.0, [[-4684, 60, 15000], [-4684, 38, 14500], [-4684, 42, 13320], [-4684, 48, 12600], [-4684, 60, 11600], [-4684, 60, 11000], [-4684, 90, 10700], [-4684, 160, 10000]]],
	"lantern_way": [170.0, [[-4789, 90, 13195], [-4880, 70, 13034], [-5148, 60, 12560], [-5290, 120, 12310], [-5600, 200, 11800]]],
	"west_bridge": [200.0, [[-6200, 40, 13300], [-6200, 25, 12500], [-6200, 25, 11520], [-6200, 25, 11000], [-6200, 120, 10000]]],
	"east_bridges": [190.0, [[-3190, 60, 14700], [-3190, 24, 14100], [-3190, 22, 13520], [-3190, 22, 12320], [-3190, 22, 11040], [-3200, 30, 10700], [-3300, 160, 9900]]],
	"promise": [150.0, [[-5790, 68, 15100], [-5790, 68, 14500], [-5790, 68, 14080], [-5790, 80, 13700], [-5900, 200, 13000]]],
}

func fly(n: String, way: Array, speed: float, pics := 0) -> bool:
	var jet: Node = Game.jet; var P := []
	for p: Array in way: P.append(Vector3(p[0], p[1], p[2]))
	jet.reset(Transform3D(Basis.looking_at(P[1] - P[0], Vector3.UP), P[0]), speed); jet.model.gear_down = false; jet.model.gear = 0.0; jet.model._auto_gear_done = true
	jet.camera_rig.set_mode(&"chase"); var i := 1; var t := 0.0; var shots := 0; var low := 1e9; var v := Vector2(1e9, 0); worst_ms = 0.0
	while i < P.size() and t < 60.0 and not jet.model.crashed:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second; var m: RefCounted = jet.model; var a: Vector3 = P[i - 1]; var d: Vector3 = (P[i] - a).normalized(); var along: float = (m.pos - a).dot(d)
		if along > a.distance_to(P[i]) - speed * 0.25: i += 1; continue
		jet.pilot.aim_active = true; jet.pilot.aim_dir = (a + d * (along + speed * 0.9) - m.pos).normalized()
		m.throttle = clampf(m.throttle + (speed - m.speed) * 0.0006, 0.2, 1.0)
		low = minf(low, m.pos.y); v = Vector2(minf(v.x, m.speed), maxf(v.y, m.speed))
		if pics > 0 and i > 1 and shots < pics and i >= 1 + (shots + 1) * (P.size() - 1) / (pics + 1): shots += 1; await pic("city_%s%d%s" % [n, shots, Shot.args.get("tag", "")])
	var ok: bool = i >= P.size() and not jet.model.crashed
	check(ok, "%s: %.0f s, lowest %.0f m, %.0f to %.0f m/s, longest frame %.0f ms %s" % [n, t, low, v.x, v.y, worst_ms, "" if ok else "%s at %s" % [jet.model.crash_reason, jet.model.pos]])
	return ok

func do_runs() -> void:
	for p in planes:
		await _start(p, &"city"); print(p)
		for n: String in LINES:
			if Shot.args.has("lines") and not n in String(Shot.args.lines).split(","): continue
			var s: float = LINES[n][0]; if p == "hornbill": s = 110.0
			await fly(n, LINES[n][1], s, 2 if p == planes[0] and not Shot.args.has("nopics") else 0)
			if Game.jet.model.crashed: Game.restart(); await wait(1.0)
	ended = 1

func do_crash() -> void:
	await _start("light", &"city")
	var hits := {"The Plumb Line": [[-4568, 220, 11700], [-4568, 220, 12600]], "bridge deck": [[-6200, 46, 12100], [-6200, 46, 11200]], "low house": [[-2300, 200, 11300], [-2210, 14, 12600]],
		"Gate House leg": [[-4640, 40, 14300], [-4650, 40, 13200]], "suspension tower": [[-5790, 120, 12100], [-5790, 120, 11200]], "airliner": [[-2060, 12, 14600], [-2060, 9, 14330]], "crane": [[-2938, 28, 14600], [-2938, 28, 13500]]}
	for n: String in hits:
		var jet: Node = Game.jet; var a := Vector3(hits[n][0][0], hits[n][0][1], hits[n][0][2]); var b := Vector3(hits[n][1][0], hits[n][1][1], hits[n][1][2])
		jet.reset(Transform3D(Basis.looking_at(b - a, Vector3.UP), a), 190.0); jet.model.gear_down = false; jet.model.gear = 0.0; var t := 0.0
		while t < 8.0 and not jet.model.crashed: await get_tree().physics_frame; t += 1.0 / Engine.physics_ticks_per_second; jet.pilot.aim_active = true; jet.pilot.aim_dir = (b - a).normalized()
		check(jet.model.crashed, "%s: %s after %.1f s at %s" % [n, jet.model.crash_reason, t, jet.model.pos.round()])
		await wait(0.4); if n == "The Plumb Line": await pic("city_crash")
		Game.restart(); await wait(1.0); check(not jet.model.crashed, "restarted")
	ended = 1

## As do_land, in the city: aimed once from 2 km out over the water, the slow-down key held, nothing else.
func do_landing() -> void:
	for p in planes:
		for east: float in [1.0, -1.0]:
			await _start(p, &"city_airport"); var jet: Node = Game.jet
			check(jet.model.on_ground or jet.model.agl < 6.0, "%s stands at the airport" % p) if east > 0.0 else null
			var way := Vector3(east, 0, 0); var to := CityField.MID - way * (CityField.HALF - 350.0); var from := to - way * 1900.0 + Vector3.UP * 125.0
			jet.reset(Transform3D(Basis.looking_at(to - from, Vector3.UP), from), 130.0); jet.pilot.aim_active = true; jet.pilot.aim_dir = (to - from).normalized(); act("throttle_down", true)
			var t := 0.0; var shot := false
			while t < 75.0 and not jet.model.crashed and not (jet.model.on_ground and jet.model.speed < 1.0):
				await wait(0.1); t += 0.1
				if t > 5.0 and not shot: shot = true; await pic("city_land_%s%s" % [p, "E" if east > 0.0 else "W"])
			act("throttle_down", false); var past: Vector3 = jet.model.pos - to
			check(not jet.model.crashed and jet.model.on_ground, "%s lands %s after %.0f s, %.0f m past the aim, %.0f m off the middle %s" % [p, "east" if east > 0.0 else "west", t, past.dot(way), absf(past.cross(way).y), jet.model.crash_reason])
	ended = 1

func do_fast() -> void:
	await _start("light", &"air")
	for w: Array in [["in_from_far", [[-4684, 300, 3000], [-4684, 260, 9000], [-4450, 420, 12000], [-4450, 420, 16000]]], ["across", [[-9000, 560, 12960], [-6000, 230, 12960], [-1000, 260, 12960], [2000, 400, 12900]]], ["low", [[-3310, 70, 16000], [-3310, 65, 14000], [-3310, 300, 13000], [-3310, 300, 8000]]]]:
		await fly(w[0], w[1], 430.0)
	ended = 1

func do_again() -> void:
	for s: StringName in [&"city", &"city_airport"]:
		await _start("light", s); await wait(1.5); await pic("city_spawn_%s" % s); check(not Game.jet.model.crashed, "%s at %s" % [s, Game.jet.model.pos.round()])
		Game.restart(); await wait(1.0); check(not Game.jet.model.crashed, "restart")
		await key(KEY_ESCAPE); await wait(0.6); check(get_tree().paused, "pause"); await key(KEY_ESCAPE); await wait(0.6); check(not get_tree().paused, "goes on")
	Game.to_menu(); await wait(1.5); check(Game.mode == Game.Mode.MENU, "menu"); main.nodes.menu.go("roam"); await wait(3.0); await pic("city_menu")
	for r in main.nodes.menu._screens.roam.find_children("*", "Control", true, false):
		if r.focus_mode == Control.FOCUS_ALL and r.is_visible_in_tree() and "text" in r and "rasswick" in String(r.text): r.grab_focus(); await wait(1.0); await pic("city_menu2"); break
	ended = 1
