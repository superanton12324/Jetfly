extends RefCounted
## The first eight lessons as data; the others are in more_lessons.gd. school.gd runs them, goals.gd knows when a step is done.
## at: [x, metres above ground, z], heading in degrees, speed. marks: [x, above ground, z], or {rel: [right, up, ahead]} seen from the jet when the step begins.
## say: lines in order. text: what the HUD asks for. keys: input actions it shows. weight: what counts for the grade, see school.gd.
const RIVER := [[-2940, 36, -1900], [-3285, 38, -1230], [-2970, 38, -720], [-3245, 38, -240], [-3068, 34, 363], [-2812, 34, 1074], [-2988, 34, 1877], [-2568, 34, 2580], [-2774, 34, 3364], [-2700, 38, 4060], [-2560, 42, 4720]]

const LIST: Array[Dictionary] = [
	{"id": &"school_1", "title": "Wake the Stove", "what": "Engine and take-off", "minutes": 2,
		"about": "Push the lever, keep the long grey thing in the middle, and leave the ground on purpose.",
		"at": [0, 0, -1350], "heading": 180.0, "speed": 0.0, "weights": {"line": 40, "brisk": 20},
		"steps": [
			{"kind": "faster", "v": 24.0, "say": ["l1_hello", "l1_throttle", "l1_straight", "*l1_truth"], "text": "Hold the throttle forward", "keys": [&"throttle_up"], "runway": true},
			{"kind": "airborne", "agl": 25.0, "say": ["l1_rolling", "l1_lift"], "text": "Keep it held, stay in the middle", "keys": [&"throttle_up"], "runway": true},
			{"kind": "gear_up", "say": ["l1_up", "l1_gear"], "say_manual": ["l1_up", "l1_gear_key"], "text": "Wheels up", "keys": [&"gear"], "auto_gear": true},
			{"kind": "marks", "marks": [[0, 330, 4900], [350, 520, 7800], [0, 450, 10800]], "say": ["l1_climb", "*l1_soup", "*l1_form"], "text": "Fly into the turnips", "keys": [&"pitch_up", &"turn_left", &"turn_right"],
				"at": [0, 260, 2600], "heading": 180.0, "speed": 210.0},
		], "end": ["l1_end"]},
	{"id": &"school_2", "title": "Look Where You Are Going", "what": "Turning", "minutes": 3,
		"about": "Left turns, right turns and one very big one. Margaret is mentioned.",
		"at": [0, 600, 2800], "heading": 180.0, "speed": 180.0, "weights": {"centre": 35, "steady": 25},
		"steps": [
			{"kind": "marks", "marks": [[-2500, 600, 6300]], "say": ["l2_hello", "l2_aim", "l2_right"], "text": "Turn right to the turnip", "keys": [&"turn_right"]},
			{"kind": "marks", "marks": [[600, 600, 8800]], "say": ["l2_left"], "text": "Turn left to the next one", "keys": [&"turn_left"], "at": [-2300, 600, 5900], "heading": 205.0, "speed": 190.0},
			{"kind": "marks", "marks": [[2300, 600, 8300], [3600, 600, 9000], [4900, 600, 8200], [5000, 600, 6400]], "say": ["l2_level", "*l2_margaret", "*l2_margaret2"], "text": "Left and right, same height", "keys": [&"turn_left", &"turn_right"],
				"at": [300, 600, 8800], "heading": 90.0, "speed": 190.0},
			{"kind": "marks", "marks": [[2700, 650, 7600]], "say": ["l2_last"], "text": "The big turn, all the way back", "keys": [&"turn_left"], "at": [5000, 600, 6900], "heading": 0.0, "speed": 190.0},
		], "end": ["l2_end"]},
	{"id": &"school_3", "title": "Big Stove, Little Stove", "what": "Speed, climb and slow flight", "minutes": 3,
		"about": "Fast, then much faster, then so slow that the soup stays in the bowl.",
		"at": [0, 500, -2600], "heading": 180.0, "speed": 185.0, "weights": {"climb": 25, "slow": 35},
		"steps": [
			{"kind": "faster", "v": 255.0, "say": ["l3_hello", "l3_cruise"], "text": "Speed up to 500 knots", "keys": [&"throttle_up"]},
			{"kind": "faster", "v": 330.0, "say": ["l3_fast", "l3_boost"], "text": "Hold the afterburner", "keys": [&"afterburner"], "at": [0, 500, -600], "heading": 180.0, "speed": 255.0},
			{"kind": "marks", "marks": [{"rel": [300, 2100, 6000]}], "say": ["l3_boost_on", "l3_climb", "*l3_view"], "text": "Keep it burning and climb", "keys": [&"afterburner", &"pitch_up"], "at": [0, 550, 1200], "heading": 180.0, "speed": 320.0},
			{"kind": "slower", "v": 112.0, "say": ["l3_slow", "l3_brake"], "text": "Slow down to 215 knots", "keys": [&"throttle_down", &"brake"], "at": [0, 2300, 5000], "heading": 90.0, "speed": 240.0},
			{"kind": "slow_hold", "v": 128.0, "sec": 14.0, "say": ["l3_hold", "*l3_soup"], "text": "Stay slow and level", "keys": [&"throttle_down"], "at": [0, 2300, 5000], "heading": 90.0, "speed": 112.0},
		], "end": ["l3_end"]},
	{"id": &"school_4", "title": "Hedge Height", "what": "Low flying along a river", "minutes": 3,
		"about": "His altitude. Follow the river, under the line, over the frogs.",
		"at": [-2925, 260, -3300], "heading": 180.0, "speed": 160.0, "weights": {"low": 45, "centre": 15},
		"steps": [
			{"kind": "under", "agl": 62.0, "say": ["l4_hello", "l4_down"], "text": "Down to the river", "keys": [&"pitch_down"], "low": true, "point": 0},
			{"kind": "marks", "marks": [0, 1, 2, 3, 4, 5], "say": ["l4_follow", "l4_look", "*l4_turnip"], "text": "Follow the river, stay low", "keys": [&"turn_left", &"turn_right"], "low": true, "at": [-2933, 55, -2700], "heading": 180.0, "speed": 160.0},
			{"kind": "marks", "marks": [6, 7, 8, 9, 10], "say": ["*l4_half", "*l4_grounded"], "text": "Follow the river, stay low", "keys": [&"turn_left", &"turn_right"], "low": true, "at": [-2812, 50, 1074], "heading": 190.0, "speed": 160.0},
		], "end": ["l4_end"]},
	{"id": &"school_5", "title": "The Other Way Up", "what": "Roll and loop", "minutes": 2,
		"about": "The sky goes round and comes back. There is a lid on the soup.",
		"at": [0, 1500, 2600], "heading": 180.0, "speed": 230.0, "weights": {"roll": 20, "loop": 40},
		"steps": [
			{"kind": "roll", "dir": 1.0, "say": ["l5_hello", "l5_roll"], "text": "Roll right, all the way round", "keys": [&"roll_right"]},
			{"kind": "roll", "dir": -1.0, "say": ["l5_roll_done", "l5_left"], "text": "Roll left, all the way round", "keys": [&"roll_left"], "at": [0, 1500, 4000], "heading": 180.0, "speed": 230.0},
			{"kind": "loop", "say": ["l5_loop"], "mid": "l5_over", "text": "Loop: pull, and keep pulling", "keys": [&"pitch_up"], "at": [0, 1500, 5000], "heading": 180.0, "speed": 250.0},
			{"kind": "loop", "say": ["l5_loop_done", "l5_again", "*l5_margaret"], "mid": "", "text": "One more loop, straight this time", "keys": [&"pitch_up"], "at": [0, 1500, 6000], "heading": 180.0, "speed": 250.0},
		], "end": ["l5_story", "l5_end"]},
	{"id": &"school_6", "title": "Bring Back My Aeroplane", "what": "Approach and landing", "minutes": 3,
		"about": "Slow, wheels, frames, ground. In that order, please.",
		"at": [0, 470, 8600], "heading": 0.0, "speed": 165.0, "weights": {"soft": 35, "middle": 25}, "landing": true,
		"steps": [
			{"kind": "slower", "v": 118.0, "say": ["l6_hello", "l6_slow"], "text": "Slow down to 230 knots", "keys": [&"throttle_down"]},
			{"kind": "gear_down", "say": ["l6_gear"], "text": "Wheels down", "keys": [&"gear"], "at": [0, 400, 7000], "heading": 0.0, "speed": 118.0},
			{"kind": "touch", "say": ["l6_glide", "*l6_treaty"], "text": "Follow the frames down to the runway", "keys": [&"throttle_down", &"pitch_up"], "gear": true, "at": [0, 265, 6100], "heading": 0.0, "speed": 100.0},
			{"kind": "stop", "v": 6.0, "say": ["l6_down", "l6_brake"], "text": "Hold the brake", "keys": [&"brake"], "at": [0, 0, 900], "heading": 0.0, "speed": 38.0},
		], "end": ["l6_end"]},
	{"id": &"school_7", "title": "Goose Season Is Closed", "what": "Gun and flares", "minutes": 3,
		"about": "Targets are turnips. Rockets have corks. Geese are protected.",
		"at": [0, 520, 2600], "heading": 180.0, "speed": 160.0, "weights": {"rounds": 30, "corks": 30},
		"steps": [
			{"kind": "shoot", "n": 1, "say": ["l7_hello", "l7_target"], "text": "Shoot the turnip", "keys": [&"fire"]},
			{"kind": "shoot", "n": 4, "say": ["l7_first", "l7_more"], "last": "l7_last", "text": "Four more", "keys": [&"fire"], "at": [0, 520, 4500], "heading": 180.0, "speed": 160.0},
			{"kind": "flares", "n": 3, "say": ["l7_rocket", "*l7_margaret"], "text": "When the rocket comes, drop flares", "keys": [&"flare"], "at": [-7000, 800, 6000], "heading": 90.0, "speed": 190.0, "fresh": true},
		], "end": ["l7_end"]},
	{"id": &"school_8", "title": "Form 12", "what": "Graduation flight", "minutes": 4,
		"about": "The exam. He has promised not to say a word.",
		"at": [0, 0, -1350], "heading": 180.0, "speed": 0.0, "weights": {"centre": 10, "calm": 25, "soft": 25}, "landing": true, "exam": true,
		"steps": [
			{"kind": "airborne", "agl": 60.0, "say": ["l8_hello", "l8_word"], "text": "Take off", "keys": [&"throttle_up"], "runway": true},
			{"kind": "marks", "marks": [[-1500, 450, 5000], [700, 600, 7800]], "say": ["l8_quiet", "l8_turns"], "text": "Two turnips", "keys": [&"turn_left", &"turn_right"], "at": [0, 300, 2400], "heading": 190.0, "speed": 200.0},
			{"kind": "roll", "dir": 0.0, "say": ["l8_roll"], "text": "One roll, any side", "keys": [&"roll_left", &"roll_right"], "at": [700, 900, 7800], "heading": 140.0, "speed": 210.0},
			{"kind": "join", "near": 160.0, "sec": 6.0, "say": ["l8_gone", "l8_confess", "l8_lost", "l8_find"], "seen": "l8_seen", "text": "Find Turnip and fly beside her", "keys": [&"throttle_down"], "at": [1500, 700, 8600], "heading": 120.0, "speed": 180.0},
			{"kind": "lead", "to": [0, 330, 6400], "say": ["l8_lead", "*l8_why"], "half": ["l8_geese", "l8_peace"], "text": "Lead her home, slowly", "keys": [&"throttle_down"], "at": [4300, 450, 10300], "heading": 310.0, "speed": 100.0},
			{"kind": "touch", "say": ["l8_runway"], "text": "Land", "keys": [&"gear", &"throttle_down"], "gear": true, "at": [0, 265, 6100], "heading": 0.0, "speed": 105.0},
			{"kind": "stop", "v": 6.0, "say": [], "text": "Hold the brake", "keys": [&"brake"], "at": [0, 0, 900], "heading": 0.0, "speed": 38.0},
			{"kind": "watch", "sec": 40.0, "say": ["l8_landed"], "text": "Watch the runway behind you", "keys": [&"look_back"], "at": [0, 0, 300], "heading": 0.0, "speed": 0.0},
		], "end": ["l8_end", "l8_paint"]},
]

const More := preload("res://school/more_lessons.gd")
static var _flight: Array[Dictionary] = []

static func is_combat(id: StringName) -> bool: return String(id).begins_with("school_c")

## The lessons of one school in the order they are flown: looking around (9) comes before the river.
static func list(combat := false) -> Array[Dictionary]:
	if combat: return More.COMBAT
	if _flight.is_empty():
		_flight.append_array(LIST); _flight.append_array(More.FLIGHT.slice(1)); _flight.insert(3, More.FLIGHT[0])
	return _flight

static func all() -> Array[Dictionary]: return list() + list(true)

static func find(id: StringName) -> Dictionary:
	for l in list(is_combat(id)):
		if l.id == id: return l
	return {}

## Place in its own school, from 0.
static func index(id: StringName) -> int:
	var a := list(is_combat(id))
	for i in a.size():
		if a[i].id == id: return i
	return -1

static func after(id: StringName) -> StringName:
	var a := list(is_combat(id)); var i := index(id) + 1
	return a[i].id if i < a.size() else &""

static func mark(m: Variant) -> Vector3:
	var a: Array = RIVER[m] if m is int else m
	return Vector3(a[0], World.surface_at(a[0], a[2]) + a[1], a[2])

static func place(at: Array, heading: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(heading)), Vector3(at[0], World.surface_at(at[0], at[2]) + at[1], at[2]))
