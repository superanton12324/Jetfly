extends Node
## HUD tour: a still jet, many cases in one run. Each view: name|case|chase or cockpit|pitch,roll,heading|x,height,z|hour|WxH
## tools/gd run res://ui/hud/test.tscn -- --shot=x --wait=100000 --quit=140 --only=sky,terrain,hud --views="a|warn|chase|4,-25,95|8500,120,0|12|1280x720;..."
## Cases: none, land, warn, stall, turn, gear, crash, chal, gun, photo (presses H). Pictures: shots/ui_<name>.png
class FakeJet extends Node3D:
	var state := JetState.new()
	var aim_dir := Vector3.FORWARD
	var camera_rig := {"mode": &"chase"}

class FakeInfo extends Node:
	var active := false
	var title := ""
	var objective := "Fly through the rings against the clock"
	var time := 83.42
	var score := 1200
	var progress := 3
	var total := 12
	var next_point := Vector3.ZERO
	var has_next := true
	var message := "Ring 3  −0.42"
	var message_time := 0.0
	var exposure := 0.7
	var countdown := 2
	var show_time := true
	var has_aim := false
	var aim_point := Vector3.ZERO
	var weapons := {}
	func weapon_status() -> Dictionary: return weapons

var j := FakeJet.new()
var info := FakeInfo.new()
var cam := Camera3D.new()
var hud: Node

func _ready() -> void:
	var m: Node = load("res://main/main.tscn").instantiate()
	add_child(m)
	hud = m.nodes.hud
	add_child(j)
	add_child(cam)
	info.add_to_group("challenge_info")
	info.add_to_group("challenges")
	add_child(info)
	cam.far = 60000.0
	cam.fov = 70.0
	cam.make_current()
	Game.register_jet(j)
	for v: String in str(Shot.args.get("views", "a|warn|chase|4,-25,95|8500,120,0|12|1600x900")).split(";"):
		await _view(v.split("|"))
	print("TOUR done")
	get_tree().quit()

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _view(v: PackedStringArray) -> void:
	var kind := v[1]
	var res := v[6].split("x")
	get_window().size = Vector2i(int(res[0]), int(res[1]))
	Settings.set_value("time_of_day", float(v[5]), false)
	var sky := get_tree().root.find_child("Sky", true, false)
	if sky and sky.has_method("snap"):
		sky.snap()
	var fight := kind in ["lock", "locked", "away"]
	var challenge := fight or kind in ["chal", "gun"]
	info.active = challenge
	info.message_time = 9.0 if kind == "chal" else 0.0
	info.has_aim = kind == "gun"
	info.countdown = 2 if kind == "chal" else 0
	info.exposure = 0.7 if kind == "chal" else 0.0
	Game._set_mode(Game.Mode.CHALLENGE if challenge else Game.Mode.FREE_ROAM)
	Game.register_jet(j)
	var att := v[3].split_floats(",")
	var at := v[4].split_floats(",")
	var b := Basis(Vector3.UP, -deg_to_rad(att[2])) * Basis(Vector3.RIGHT, deg_to_rad(att[0])) * Basis(Vector3.BACK, -deg_to_rad(att[1]))
	var pos := Vector3(at[0], at[1] + World.surface_at(at[0], at[2]), at[2])
	j.global_transform = Transform3D(b, pos)
	var s := JetState.new()
	j.state = s
	s.position = pos; s.basis = b; s.velocity = -b.z * 190.0
	s.airspeed = 190.0; s.mach = 0.57; s.altitude = pos.y; s.agl = at[1]; s.vertical_speed = s.velocity.y
	s.g_load = 2.3; s.aoa = 4.2; s.heading = att[2]; s.pitch = att[0]; s.roll = att[1]
	s.throttle = 0.85; s.afterburner = 0.6; s.gear = 0.0; s.on_ground = false
	j.aim_dir = (-b.z + b.x * 0.12 + b.y * 0.05).normalized()
	info.next_point = pos - b.z * 1900.0 + b.x * (150.0 if kind == "gun" else 3000.0)
	info.aim_point = pos - b.z * 1500.0 - b.y * 60.0
	info.weapons = {} if not fight else {"weapon": "Missile" if kind != "away" else "Gun", "missiles": 4, "bombs": 6, "flares": 24, "gun": 480,
		"lock": 0.6, "locked": kind == "locked", "target_pos": pos - b.z * 2400.0 + b.x * (3500.0 if kind == "away" else 260.0) + b.y * 120.0, "target_name": "Fighter",
		"target_dist": 2420.0, "threat": kind != "lock", "threat_dir": b.z * 900.0 - b.x * 500.0, "wave": 3, "enemies_left": 4, "score": 2350}
	match kind:
		"land": s.gear = 1.0; s.throttle = 0.4; s.afterburner = 0.0; s.velocity = Vector3(-b.z.x, -0.05, -b.z.z) * 75.0; s.airspeed = 75.0
		"warn": s.warning = "PULL UP"; s.airbrake = 1.0; s.gear = 0.5
		"stall": s.warning = "STALL"
		"turn": s.warning = "TURN BACK"
		"gear": s.warning = "GEAR"
		"crash": s.crashed = true
	var cock := v[2] == "cockpit"
	j.camera_rig.mode = &"cockpit" if cock else &"chase"
	cam.global_transform = Transform3D(b, pos) if cock else Transform3D(b, pos + b.z * 16.0 + b.y * 3.5)
	await _wait(3.2)
	if kind == "photo":
		for down in [true, false]:
			var e := InputEventKey.new()
			e.keycode = KEY_H; e.physical_keycode = KEY_H; e.pressed = down
			Input.parse_input_event(e)
		await _wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("shots/ui_%s.png" % v[0])
	print("TOUR %s window=%s canvas=%s hud=%s" % [v[0], get_window().size, get_viewport().get_visible_rect().size, hud.visible])
