extends Node
## Runs the real game through its modes and prints what plays:  tools/gd run res://audio/test/life.tscn --headless -- --only=audio,jet,challenges
var a: Node

func _ready() -> void:
	var m: Node = load("res://main/main.tscn").instantiate()
	add_child(m)
	a = m.nodes.audio
	_run.call_deferred()

func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout

func say(what: String) -> void:
	var l := []
	for n: String in a.loops:
		if a.loops[n].p.playing: l.append("%s %.2f" % [n.trim_prefix("eng_").trim_prefix("amb_"), a.loops[n].gain])
	for n: String in a.music:
		if a.music[n].p.playing: l.append("MUSIC %s %.2f" % [n, a.music[n].gain])
	for p in a._shots:
		if p.playing: l.append("<%s>" % p.stream.resource_path.get_file().get_basename())
	print("%-22s %3.0f us  warn '%s'  %s" % [what, a.cost_us, a._warn_now, ", ".join(l)])

func _run() -> void:
	Game.to_menu(); await wait(2.5); say("menu")
	Game.start_free_roam(&"runway"); await wait(2.5); say("runway")
	Game.jet.model.throttle = 1.0; Game.jet.model.afterburner_on = true; await wait(4.0); say("take-off run")
	Game.start_free_roam(&"alps"); await wait(1.5); say("alps chase")
	Game.jet.camera_rig.set_mode(&"cockpit"); await wait(3.0); say("cockpit")
	Game.jet.camera_rig.set_mode(&"tower"); await wait(4.0); say("fly-by")
	Game.set_paused(true); await wait(1.0); say("paused")
	Game.set_paused(false); await wait(1.0); say("resumed")
	Game.jet.model.hit_something(); await wait(0.6); say("crashed")
	Game.restart(); await wait(1.0); say("restarted")
	for id in ["ring_fjord", "targets"]:
		var c: Array = load("res://challenges/catalog.gd").all().filter(func(e): return String(e.id).begins_with(id.left(4)))
		if c.is_empty(): continue
		Game.start_challenge(c[0].id); await wait(3.2); say("challenge " + c[0].id)
		Input.action_press("fire"); await wait(1.0); say("  fire held"); Input.action_release("fire")
		await wait(0.2); say("  fire released")
	Settings.set_value("weather", 3, false); await wait(9.0); say("storm")
	Game.to_menu(); await wait(3.0); say("menu again")
	print("LIFE done")
	get_tree().quit()
