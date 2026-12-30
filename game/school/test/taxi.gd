extends SceneTree
## What happens to a beginner who steers hard while rolling: tools/gd script res://school/test/taxi.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var jet: Node3D = load("res://challenges/test/pilot_jet.gd").new(); root.add_child(jet)
	var m: RefCounted = jet.model; m.assist = true; m.arcade = true
	for c: Array in [["turn key", 1.0, 0.0], ["rudder half", 0.0, 0.5], ["rudder full", 0.0, 1.0], ["both", 1.0, 1.0]]:
		for hold: float in [0.7, 2.0, 12.0]:
			for thr: float in [0.35, 1.0]:
				jet.reset(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 40, -1350)), 0.0)
				var t := 0.0
				while t < 14.0 and not m.crashed and m.on_ground:
					var on := t > 3.0 and t < 3.0 + hold
					m.throttle = thr; m.afterburner_on = false; m.stick = Vector2(0, 0.6 if m.speed > 78.0 and thr > 0.9 else 0.0)
					m.turn = c[1] * clampf(1.0 - m.speed / 40.0, 0.1, 1.0) if on else 0.0
					m.rudder = c[2] * clampf(1.0 - m.speed / 40.0, 0.1, 1.0) if on else 0.0      # both as in flight/pilot.gd
					jet.step(1.0 / 120.0); t += 1.0 / 120.0
				print("TAXI %-12s held %4.1f s throttle %.2f: %s after %.1f s at %3d m/s, x=%d" % [c[0], hold, thr, "CRASH " + m.crash_reason if m.crashed else "in the air" if not m.on_ground else "fine", t, roundi(m.speed), roundi(m.pos.x)])
	quit(0)
