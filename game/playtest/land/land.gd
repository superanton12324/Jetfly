extends SceneTree
## Lands like real people do, with the steering players get by default: tools/gd script res://playtest/land/land.gd
## Each case: speed, glide angle, height where the player levels out (0 = never), bank from a late turn, gear by hand.
const DT := 1.0 / 120.0
var world: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	world = root.get_node("World")
	var Model: GDScript = load("res://flight/flight_model.gd")
	var why := {}
	var good := 0; var all := 0
	for speed: float in [75.0, 95.0, 120.0, 150.0, 190.0]:
		for glide: float in [3.0, 6.0, 12.0]:
			for level: float in [0.0, 6.0, 25.0]:
				for off: float in [0.0, 12.0]:
					for gear: bool in [true, false]:
						for keys: bool in [false, true]:
							var m: RefCounted = Model.new()
							m.assist = true; m.arcade = true
							var h := 160.0
							var d := h / tan(deg_to_rad(glide))
							var z := 900.0 + d
							var from := Vector3(off, world.height_at(0, 900) + h, z)
							var slope := -deg_to_rad(glide)
							m.reset(Transform3D(Basis.IDENTITY.rotated(Vector3.RIGHT, slope), from), speed)
							m._auto_gear_done = true
							m.gear_down = gear; m.gear = 1.0 if gear else 0.0
							m.throttle = clampf((speed - 85.0) / 210.0, 0.0, 0.5)
							var spot := Vector3(0, world.height_at(0, 900), 900)
							var t := 0.0; var touched := -1.0; var info := ""
							while t < 60.0 and not m.crashed:
								t += DT
								var agl: float = m.agl
								var to: Vector3 = (spot - m.pos).normalized()
								var flat := level > 0.0 and agl < level + 2.0
								if keys:
									m.aim_on = false
									var want := 0.02 if flat else slope
									m.stick.y = clampf((want - asin(-m.basis.z.y)) * 6.0, -1.0, 1.0) if not m.on_ground else 0.0
								else:
									m.aim_on = true
									m.aim = Vector3(to.x, 0.0, -1.0).normalized() if flat or m.on_ground or m.pos.z < 950.0 else to
								if m.on_ground:
									if touched < 0.0:
										touched = t; info = "%d m/s" % m.speed
									m.throttle = 0.0; m.brake = 1.0
									if m.speed < 8.0: break
								elif flat: m.throttle = 0.0
								m.step(DT)
							all += 1
							if touched >= 0.0 and not m.crashed: good += 1
							else:
								var r: String = m.crash_reason if m.crashed else "never down"
								var k := "%-10s %s gear, %s" % [r, "with" if gear else "without", "after touching" if touched >= 0 else "at the ground"]
								why[k] = why.get(k, []) + ["%d,%d@%d " % [m.pos.z, m.agl, m.speed] + "%d/%d/%d%s" % [speed, glide, level, "k" if keys else "m"]]
	print("LAND %d of %d" % [good, all])
	for k in why: print("  %3d %s   %s" % [why[k].size(), k, " ".join(why[k].slice(0, 9))])
	quit()
