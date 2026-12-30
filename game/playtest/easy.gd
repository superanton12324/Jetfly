extends Node
## Flies the full game with real key events: godot --path . res://playtest/easy.tscn -- --mode=free
var fails := 0
func _ready() -> void:
	add_child(load("res://main/main.tscn").instantiate())
	run()
func key(k: Key, on: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on
	Input.parse_input_event(e)
func hold(ks: Array, t: float) -> void:
	# Pressed again all the time: the system lets go of keys when the window loses focus
	for i in int(t / 0.05):
		get_tree().paused = false      # the menu pauses when the window loses focus
		for k in ks: key(k, true)
		await get_tree().create_timer(0.05, true, true).timeout
	for k in ks: key(k, false)
func say(what: String, ok: bool) -> void:
	var m = Game.jet.model
	if not ok: fails += 1
	print("EASY %s %s | %d kt, agl %d, bank %d, climb %d, g %.1f %s" % ["ok  " if ok else "FAIL", what, m.speed * 1.944, m.agl, rad_to_deg(m.bank), rad_to_deg(m.gamma), m.g_load, "throttle %.2f %s" % [m.throttle, m.crash_reason]])
func heading() -> float:
	var v: Vector3 = Game.jet.model.vel
	return rad_to_deg(atan2(v.x, -v.z))
func run() -> void:
	for i in 400:
		await get_tree().create_timer(0.1).timeout
		if Game.jet and Game.jet.get("model") and Game.jet.is_physics_processing(): break
	await get_tree().create_timer(4.0).timeout
	var m = Game.jet.model
	get_window().always_on_top = true; get_window().grab_focus()
	print("EASY start on_ground=%s arcade=%s playing=%s" % [m.on_ground, m.arcade, Game.mode])
	await hold([KEY_SHIFT], 9.0); say("Shift alone takes off", not m.on_ground and not m.crashed and m.agl > 15.0)
	await hold([KEY_SHIFT, KEY_S], 0.6); await hold([KEY_SHIFT], 6.0); say("climbs away", m.agl > 200.0)
	var h := heading()
	await hold([KEY_D], 3.0); say("D turns right %d deg" % wrapf(heading() - h, -180, 180), wrapf(heading() - h, -180, 180) > 60.0)
	await hold([], 2.0); say("level again", absf(m.bank) < 0.12)
	h = heading()
	await hold([KEY_A], 3.0); say("A turns left %d deg" % wrapf(heading() - h, -180, 180), wrapf(heading() - h, -180, 180) < -60.0)
	await hold([], 2.0)
	await hold([KEY_RIGHT], 0.5); say("arrow rolls", m.bank > 0.7)
	await hold([], 3.0); say("levels by itself", absf(m.bank) < 0.2)
	await hold([KEY_TAB], 4.0); say("boost", m.speed > 260.0)
	var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec()
	await hold([KEY_S, KEY_SHIFT], 7.0); say("loop, no crash", not m.crashed)
	print("EASY fps %.0f at %s" % [(Engine.get_frames_drawn() - f) * 1000.0 / (Time.get_ticks_msec() - t), get_window().size])
	await hold([KEY_Z], 5.0); say("Z slows down", m.speed < 150.0 and not m.crashed)
	await hold([], 4.0)
	m.pos.y = World.surface_at(m.pos.x, m.pos.z) + 700.0
	await hold([KEY_W], 0.9); await hold([], 0.5); var dive: float = m.gamma
	say("W dives and stays down", dive < -0.4)
	await hold([], 14.0); say("no automatic pull-up", m.crashed)
	print("EASY fails=%d" % fails); get_tree().quit()
