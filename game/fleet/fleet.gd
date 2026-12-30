class_name Fleet
extends RefCounted
## The aircraft the player can fly. Everything about each one stands in plane.gd (names of the values) and here (the numbers).
## Fleet.get_plane(id) gives the data, Fleet.flown() says which one flies now.

const DEFAULT := &"light"
const IDS: Array[StringName] = [&"light", &"halberd", &"mastiff", &"hornbill", &"marmalade"]
static var _all := {}

static func get_plane(id: StringName) -> PlaneSpec:
	if not id in IDS: id = DEFAULT
	if not _all.has(id): _all[id] = _make(id)
	return _all[id]

## The player's choice, from the settings.
static func chosen() -> StringName:
	var id := StringName(str(Shot.args.get("aircraft", Settings.get_value("aircraft"))))      # --aircraft= for tests
	return id if id in IDS else DEFAULT

## Medal times stay comparable: every challenge and lesson is flown in the light fighter. Combat takes any armed aircraft.
static func allowed(challenge: StringName, id: StringName) -> bool:
	return id == DEFAULT or challenge == &"" or (challenge == &"combat" and get_plane(id).armed)

static func flown() -> StringName:
	if Game.mode == Game.Mode.CHALLENGE and Game.challenge_id == &"school_12": return &"marmalade"      # the lesson about her
	if Game.mode == Game.Mode.CHALLENGE and not allowed(Game.challenge_id, chosen()): return DEFAULT
	return chosen()

## Data of the aircraft that is in the air now (test jets without data count as the light fighter).
static func current() -> PlaneSpec:
	if is_instance_valid(Game.jet) and "craft" in Game.jet and Game.jet.craft: return Game.jet.craft
	return get_plane(DEFAULT)

static func _make(id: StringName) -> PlaneSpec:
	var p := PlaneSpec.new()
	p.id = id
	if id != DEFAULT: _from_model(p)
	match id:
		&"light":
			p.text = "Quick, honest and forgiving. The all-round jet, and the one every medal is flown in."
			p.bars = {"speed": 0.80, "turn": 0.62, "climb": 0.80, "firepower": 0.60, "size": 0.30}; p.facts = ["545 m wide", "3,400 m in 20 s", "15 m long"]
		&"halberd": _halberd(p)
		&"mastiff": _mastiff(p)
		&"hornbill": _hornbill(p)
		&"marmalade": _marmalade(p)
	return p

## Places that the build script measured on the model.
static func _from_model(p: PlaneSpec) -> void:
	var d: Dictionary = (load("res://fleet/data/%s.json" % p.id) as JSON).data
	var at := func(n: String) -> Vector3: return Vector3(d.marks[n][0], d.marks[n][1], d.marks[n][2])
	p.wheels = PackedVector3Array([at.call("WheelNose"), at.call("WheelL"), at.call("WheelR")])
	p.eye = at.call("Eye")
	p.tips = [at.call("TipL"), at.call("TipR")]
	p.hud_glass = false
	if d.marks.has("NozzleL"): p.nozzles = [at.call("NozzleL"), at.call("NozzleR")]
	elif d.marks.has("ExhaustL"): p.nozzles = [at.call("ExhaustL"), at.call("ExhaustR")]
	if d.marks.has("Gun"): p.guns = [at.call("Gun")]
	if d.marks.has("StoreL"): p.stations = [at.call("StoreL"), at.call("StoreR")]
	p.belly = d.box[0][1] + 0.1
	p.nose = -d.box[0][2]
	var tail: float = d.box[1][2]
	var top: float = d.box[1][1]
	var l: Vector3 = p.tips[0]; var r: Vector3 = p.tips[1]
	p.hull = PackedVector3Array([Vector3(0, 0, -p.nose), Vector3(0, 0.3, tail), l, r])
	p.rays = PackedVector3Array([Vector3(0, 0.3, tail - 0.6), Vector3(0, 0, -p.nose), l, r, Vector3(0, 0.8, tail - 2.0), Vector3(0, top, tail - 0.8)])
	p.span = r.x * 2.0
	p.tree_side = r.x * 0.66

static func _halberd(p: PlaneSpec) -> void:
	p.name = "HF-7 Halberd"
	p.kind = "Heavy fighter"
	p.text = "Two engines, two tails and nothing faster in the sky. Climbs like a rocket, but needs room to turn when slow."
	p.bars = {"speed": 1.0, "turn": 0.50, "climb": 1.0, "firepower": 0.90, "size": 0.45}; p.facts = ["690 m wide", "4,200 m in 20 s", "20 m long"]
	p.mass = 24000.0; p.wing = 58.0; p.inertia = Vector3(240000, 280000, 46000)
	p.thrust_dry = 160000.0; p.thrust_ab = 285000.0; p.induced = 0.125; p.drag_zero = 0.0185
	p.roll_k = 0.82; p.agility = 0.85; p.vs = 1.03
	p.v_idle = 92.0; p.v_cruise = 215.0; p.v_full = 350.0; p.v_ab = 540.0
	p.v_min = 66.0; p.v_settle = 82.0; p.v_land = Vector2(132, 90); p.v_rotate = 80.0
	p.push_most = 36.0; p.push_ab = 52.0; p.run_push = 17.0
	p.pitch_rate = 1.0; p.turn_rate = 0.66; p.roll_rate = 2.4; p.level_rate = 2.3; p.aim_pitch = 1.02; p.aim_turn = 0.84
	p.response = 6.5; p.heavy_slow = 0.55
	p.chase = Vector2(22.0, 4.3); p.close = Vector2(14.6, 2.9); p.lens = 13.0; p.size_k = 1.25
	p.wing_from = Vector3(8.6, 2.0, 7.4); p.wing_to = Vector3(-0.8, 0.45, -7.5)
	p.flame = 1.0; p.vapour = 1.35; p.vapour_at = Vector3(0, 0, 0.6)
	p.sound_pitch = 0.88; p.sound_gain = 1.18
	p.missiles = 10; p.bombs = 4; p.flares = 10; p.rounds = 500; p.hits = 4

static func _mastiff(p: PlaneSpec) -> void:
	p.name = "GA-4 Mastiff"
	p.kind = "Ground attack"
	p.text = "Slow, stubborn and wrapped around a very large gun. Turns on a plate down low and flies on after hits that end others."
	p.bars = {"speed": 0.37, "turn": 0.84, "climb": 0.32, "firepower": 1.0, "size": 0.42}; p.facts = ["285 m wide", "1,400 m in 20 s", "16 m long"]
	p.mass = 14500.0; p.wing = 47.0; p.inertia = Vector3(120000, 200000, 95000)
	p.lift_slope = 5.0; p.flap_lift = 0.55; p.induced = 0.065; p.drag_zero = 0.034
	p.engine = &"fan"; p.thrust_dry = 92000.0; p.thrust_ab = 0.0; p.n_max = 7.0; p.roll_k = 0.62; p.agility = 0.8; p.vs = 0.76
	p.v_idle = 66.0; p.v_cruise = 130.0; p.v_full = 200.0; p.v_ab = 200.0
	p.v_min = 46.0; p.v_settle = 58.0; p.v_land = Vector2(94, 66); p.v_rotate = 56.0
	p.push_most = 20.0; p.push_ab = 0.0; p.slow_most = 26.0; p.climb_loss = 0.42; p.run_push = 10.0; p.follow = 5.0
	p.pitch_rate = 1.25; p.turn_rate = 0.92; p.roll_rate = 2.5; p.level_rate = 2.6; p.aim_pitch = 1.3; p.aim_turn = 1.2; p.lean = 1.2; p.lean_low = 0.24
	p.chase = Vector2(20.5, 4.4); p.close = Vector2(13.4, 2.9); p.lens = 12.0; p.size_k = 1.2
	p.wing_from = Vector3(9.6, 2.0, 5.4); p.wing_to = Vector3(-0.4, 0.5, -5.5)
	p.flame = 0.0; p.hot = 0.0; p.vapour = 0.0; p.smoke = 0.7
	p.sound = &"fan"; p.sound_pitch = 1.22; p.sound_gain = 0.85
	p.missiles = 4; p.bombs = 12; p.flares = 14; p.rounds = 1100; p.hits = 7
	p.gun_rate = 65.0; p.gun_damage = 3; p.gun_pitch = 0.72

static func _hornbill(p: PlaneSpec) -> void:
	p.name = "TP-3 Hornbill"
	p.kind = "Aerobatic trainer"
	p.text = "One big propeller and a wing that never lets go. Turns tighter than anything here, gets up in 155 metres and lands almost anywhere."
	p.bars = {"speed": 0.27, "turn": 1.0, "climb": 0.22, "firepower": 0.25, "size": 0.18}; p.facts = ["170 m wide", "900 m in 20 s", "10 m long"]
	p.mass = 2700.0; p.wing = 17.2; p.inertia = Vector3(8200, 11000, 5200)
	p.lift_slope = 4.9; p.flap_lift = 0.6; p.induced = 0.062; p.drag_zero = 0.024
	p.engine = &"prop"; p.thrust_dry = 21000.0; p.thrust_ab = 0.0; p.power = 1.15e6; p.n_max = 7.0; p.roll_k = 0.95; p.agility = 1.0; p.vs = 0.52
	p.v_idle = 44.0; p.v_cruise = 92.0; p.v_full = 145.0; p.v_ab = 145.0
	p.v_min = 30.0; p.v_settle = 38.0; p.v_land = Vector2(64, 44); p.v_rotate = 35.0
	p.push_most = 15.0; p.push_ab = 0.0; p.slow_most = 20.0; p.climb_loss = 0.48; p.run_push = 7.0; p.run_brake = 8.0; p.follow = 5.5
	p.pitch_rate = 1.45; p.turn_rate = 1.1; p.roll_rate = 3.1; p.level_rate = 2.9; p.aim_pitch = 1.5; p.aim_turn = 1.4; p.lean = 1.2
	p.chase = Vector2(12.4, 2.7); p.close = Vector2(8.6, 1.9); p.lens = 7.6; p.size_k = 0.7
	p.wing_from = Vector3(5.6, 1.5, 4.2); p.wing_to = Vector3(-0.4, 0.4, -3.2)
	p.flame = 0.0; p.hot = 0.0; p.vapour = 0.0; p.smoke = 0.5
	p.sound = &"prop"; p.mask = false
	p.missiles = 2; p.bombs = 4; p.flares = 6; p.rounds = 500; p.hits = 2
	p.guns = [Vector3(-1.9, -0.35, -0.6), Vector3(1.9, -0.35, -0.6)]; p.gun_rate = 28.0; p.gun_pitch = 1.25
	p.stations = [Vector3(-2.6, -0.6, 0.2), Vector3(2.6, -0.6, 0.2)]

static func _marmalade(p: PlaneSpec) -> void:
	p.name = "NR-220 Marmalade"
	p.kind = "Passenger airliner"
	p.text = "A hundred and fifty seats, warm toast and no weapons at all. Please return your tray table before the loop."
	p.bars = {"speed": 0.49, "turn": 0.30, "climb": 0.40, "firepower": 0.0, "size": 1.0}; p.facts = ["970 m wide", "1,700 m in 20 s", "38 m long"]
	p.mass = 58000.0; p.wing = 124.0; p.inertia = Vector3(3.6e6, 5.2e6, 1.9e6)
	p.lift_slope = 5.2; p.flap_lift = 0.85; p.induced = 0.045; p.drag_zero = 0.021
	p.engine = &"fan"; p.thrust_dry = 235000.0; p.thrust_ab = 0.0; p.n_max = 3.5; p.n_min = -1.0; p.roll_k = 0.24; p.agility = 0.45; p.vs = 0.93
	p.v_idle = 80.0; p.v_cruise = 165.0; p.v_full = 262.0; p.v_ab = 262.0
	p.v_min = 56.0; p.v_settle = 70.0; p.v_land = Vector2(118, 80); p.v_rotate = 70.0; p.rotate_most = 0.72
	p.push_most = 13.0; p.push_ab = 0.0; p.slow_most = 20.0; p.climb_loss = 0.5; p.run_push = 7.5; p.run_brake = 8.0; p.follow = 3.2
	p.pitch_rate = 0.5; p.turn_rate = 0.34; p.roll_rate = 0.95; p.level_rate = 0.9; p.aim_pitch = 0.55; p.aim_turn = 0.42; p.lean = 0.85; p.lean_low = 0.1
	p.response = 3.4; p.flare = 1.7
	# Under the engines, and along the hull where a tail strike or a wing in the ground would be
	p.hull = PackedVector3Array([Vector3(0, 0, -17.4), Vector3(0, 1.4, 19.6), p.tips[0], p.tips[1], Vector3(-5.75, -3.4, -4.0), Vector3(5.75, -3.4, -4.0)])
	p.rays = PackedVector3Array([Vector3(0, 0.3, 18.0), Vector3(0, 0, -17.4), p.tips[0], Vector3(-2, -0.9, -1), Vector3(2, -0.9, -1), p.tips[1],
		Vector3(0, 2.2, 15.0), Vector3(0, 7.7, 19.0), Vector3(-5.75, -2.3, -1.5), Vector3(-5.75, -2.3, -5.5), Vector3(5.75, -2.3, -1.5), Vector3(5.75, -2.3, -5.5)])
	p.chase = Vector2(47.0, 10.0); p.close = Vector2(33.0, 6.6); p.lens = 26.0; p.size_k = 2.6; p.tree_size = 2.2
	p.wing_from = Vector3(14.5, 5.2, 11.0); p.wing_to = Vector3(-1.5, 0.6, -8.0)
	p.hangar = [
		[Vector3(-8.5, -1.9, -34.0), Vector3(-6.0, -2.2, -31.0), Vector3(0, 0.6, -6.0), Vector3(0, 0.8, -5.0), 42.0],
		[Vector3(-20.5, 4.5, 21.0), Vector3(-21.0, 2.5, 13.0), Vector3(0, 0.6, 1.0), Vector3(0, 0.6, -1.0), 62.0],
		[Vector3(-7.0, -2.7, -25.0), Vector3(-9.5, -2.5, -23.0), Vector3(0, 0.0, -11.0), Vector3(-1.5, -0.4, -8.0), 48.0]]
	p.flame = 0.0; p.hot = 0.0; p.vapour = 0.0; p.smoke = 0.35
	p.sound = &"fan"; p.sound_pitch = 0.86; p.sound_gain = 1.15; p.mask = false
	p.armed = false; p.missiles = 0; p.bombs = 0; p.flares = 0; p.rounds = 0

static func make_visual(id: StringName) -> Node3D:
	if id == DEFAULT: return load("res://jet/jet_visual.tscn").instantiate()
	var v := PlaneVisual.new()
	v.id = String(id)
	return v
