class_name ChallengeCatalog
extends RefCounted
## Every challenge in the game. For the menu:
##   ChallengeCatalog.all() -> Array of Dictionaries, ChallengeCatalog.find(id) -> Dictionary
##   gate_positions(id), format_result(c, value), medal_line(c, "gold"), MEDAL_NAMES, MEDAL_COLORS
## Keys: id, title, desc, type, type_name, region, region_name, difficulty 1-3, metric ("time": low is good,
## "score": high is good), unit, medals {gold, silver, bronze}, speed (expected m/s), start (Transform3D),
## start_speed, course (hints for course.gd). Medals and starts come from courses.json, written by validate.gd.

const BAKED := "res://challenges/courses.json"
const TYPE_NAMES := {
	"rings": "Ring course", "landing": "Precision landing", "radar": "Low flying", "targets": "Gunnery",
	"speed": "Speed trial", "formation": "Formation", "gates": "Gates", "aerobatics": "Aerobatics", "combat": "Combat",
}
const REGION_NAMES := {
	"base": "The Base", "grass": "The Green Country", "alpine": "The Alps", "desert": "Death Valley", "canyon": "The Red Canyon",
	"coast": "The Lagoon", "fjord": "The Fjord", "volcanic": "Volcano Island", "autumn": "The Autumn Forests",
}
const MEDAL_NAMES := {"gold": "Gold", "silver": "Silver", "bronze": "Bronze", "none": "No medal"}
const MEDAL_RANK := {"none": 0, "bronze": 1, "silver": 2, "gold": 3}
const MEDAL_COLORS := {"gold": Color(0.98, 0.78, 0.36), "silver": Color(0.82, 0.86, 0.90), "bronze": Color(0.80, 0.53, 0.34), "none": Color(0.5, 0.54, 0.58)}

## course.points: [x, z, height above ground]. follow: "low" finds low ground between the points,
## "route:<id>" uses world/routes.json (falls back to the points), weave swings it from side to side.
const LIST: Array[Dictionary] = [
	{"id": &"ring_base", "title": "First Lap", "type": "rings", "region": "base", "difficulty": 1,
		"desc": "A calm lap around the base through big rings. Learn to steer smoothly and look ahead to the next one.",
		"medals": {"gold": 80.0, "silver": 100.0, "bronze": 150.0}, "speed": 190.0,
		"course": {"ring": 60.0, "spacing": 1250.0, "g": 2.4, "points": [[0, 3300, 190], [0, 1200, 130], [0, -1400, 130], [900, -3500, 190],
			[2900, -3300, 220], [3500, -700, 190], [2900, 1900, 170], [900, 3900, 180], [-1500, 3700, 170], [-3000, 1700, 140], [-2700, -900, 140], [-900, -2700, 150]]}},
	{"id": &"ring_lagoon", "title": "Lagoon Islands", "type": "rings", "region": "coast", "difficulty": 1,
		"desc": "Skim the turquoise water and wind between the limestone islands. Watch out for the cliffs.",
		"medals": {"gold": 70.0, "silver": 88.0, "bronze": 130.0}, "speed": 200.0,
		"course": {"ring": 62.0, "spacing": 1150.0, "g": 2.7, "points": [[-6700, 1900, 120], [-8300, 1700, 80], [-9900, 800, 80], [-11400, 300, 85], [-12600, 1300, 85], [-13000, 2900, 80],
			[-12300, 4300, 80], [-10700, 4100, 80], [-9200, 3300, 80], [-7700, 2800, 100]]}},
	{"id": &"ring_autumn", "title": "Mirror Lake", "type": "rings", "region": "autumn", "difficulty": 1,
		"desc": "Glide across the still lake and on around the red and yellow forests.",
		"medals": {"gold": 72.0, "silver": 90.0, "bronze": 135.0}, "speed": 205.0,
		"course": {"ring": 60.0, "spacing": 1150.0, "g": 2.7, "points": [[6600, -7300, 150], [8200, -9200, 80], [10000, -9900, 75], [12100, -10300, 80],
			[13800, -11900, 120], [12600, -13700, 130], [10400, -13500, 120], [8700, -12100, 110], [9000, -10200, 75], [10900, -9000, 80]]}},
	{"id": &"ring_alps", "title": "Alpine Valley", "type": "rings", "region": "alpine", "difficulty": 2,
		"desc": "Up the valley, across the turquoise lake, over the pass and down the other side.",
		"medals": {"gold": 62.0, "silver": 80.0, "bronze": 125.0}, "speed": 210.0,
		"course": {"ring": 45.0, "spacing": 1000.0, "g": 3.4, "points": [[-3000,-4200,120],[-2700,-5800,100],[-2350,-7200,90],[-1900,-8300,80],[-800,-8700,90],[300,-8400,90],[1400,-8000,90],[2500,-7900,90],[3000,-6800,90],[2500,-5400,90],[1300,-4400,100]]}},
	{"id": &"ring_fjord", "title": "Fjord Slalom", "type": "rings", "region": "fjord", "difficulty": 2,
		"desc": "Deep blue water and sheer cliffs. Swing from side to side up the arms of the fjord.",
		"medals": {"gold": 62.0, "silver": 80.0, "bronze": 125.0}, "speed": 210.0,
		"course": {"ring": 50.0, "spacing": 950.0, "g": 2.6, "points": [[-8200, -1700, 150], [-8700, -3900, 110], [-9100, -5300, 70], [-9150, -6500, 95], [-9700, -7700, 120],
			[-10200, -8700, 80], [-10300, -9700, 60], [-10550, -10900, 100], [-11050, -12000, 130], [-11250, -13000, 85], [-11050, -14100, 70], [-10700, -15000, 110]]}},
	{"id": &"ring_volcano", "title": "Volcano Spiral", "type": "rings", "region": "volcanic", "difficulty": 2,
		"desc": "Start by the sea and spiral up the volcano. The finish lies straight across the crater lake.",
		"medals": {"gold": 78.0, "silver": 98.0, "bronze": 150.0}, "speed": 205.0,
		"course": {"ring": 48.0, "spacing": 1250.0, "g": 3.4, "spiral": {"center": [-11000, 11000], "from": 4100.0, "to": 2800.0, "start_deg": 45.0, "turns": 0.8, "agl": 130.0, "exit": 1500.0}}},
	{"id": &"ring_desert", "title": "Death Valley Dash", "type": "rings", "region": "desert", "difficulty": 2,
		"desc": "Flat out, close above dunes and salt flats. Hold your speed through the long bends.",
		"medals": {"gold": 50.0, "silver": 66.0, "bronze": 105.0}, "speed": 240.0,
		"course": {"ring": 46.0, "spacing": 1050.0, "g": 2.6, "floor": 16.0, "points": [[10800, 6000, 110], [9900, 4100, 62], [11200, 2300, 60], [10000, 500, 60],
			[11200, -1300, 60], [10000, -3200, 62], [10900, -5200, 80]]}},
	{"id": &"ring_canyon", "title": "Red Canyon Run", "type": "rings", "region": "canyon", "difficulty": 3,
		"desc": "Narrow rings down between the canyon walls, just above the green river. There is no room for mistakes.",
		"medals": {"gold": 64.0, "silver": 82.0, "bronze": 125.0}, "speed": 175.0,
		"course": {"ring": 40.0, "spacing": 850.0, "g": 3.6, "follow": "route:canyon", "from": 0.02, "to": 0.9, "agl": 75.0, "lift": 90.0,
			"points": [[13800, 7000, 100], [12000, 8600, 100], [12400, 10200, 100], [10300, 10800, 100], [9900, 12600, 100], [7600, 12800, 100], [5200, 14500, 100]]}},
	{"id": &"arches", "title": "Through the Arches", "type": "gates", "region": "canyon", "difficulty": 3,
		"desc": "Fly through nature's own gates: the rock arches, and under the bridge. Your wings will just fit.",
		"medals": {"gold": 90.0, "silver": 115.0, "bronze": 180.0}, "speed": 180.0,
		"course": {"crest": 1.0, "ring": 42.0, "spacing": 1300.0, "g": 2.8, "agl": 110.0, "turn": 1300.0, "run_in": 2200.0, "run_out": 600.0,
			"via": [["arch_river", 1], ["canyon_bridge", 1, 120], ["arch_mesa", -1], ["arch_gorge", 1, 300, 1500]],
			"points": [[14700, 6200, 160], [13015, 7584, 110], [11980, 8589, 110], [10700, 10500, 110], [8613, 9245, 110], [7500, 9500, 110], [10720, 10592, 110], [12000, 10500, 120]]}},
	{"id": &"landing_day", "title": "Spot Landing", "type": "landing", "region": "base", "difficulty": 1,
		"desc": "Set the jet down gently on the marked field, on the centre line and at the right speed.",
		"metric": "score", "unit": "points", "medals": {"gold": 900.0, "silver": 750.0, "bronze": 500.0}, "speed": 80.0,
		"weather": 0, "course": {"distance": 6500.0, "slope": 3.0, "aim": 350.0}},
	{"id": &"landing_storm", "title": "Home Through the Storm", "type": "landing", "region": "base", "difficulty": 3,
		"desc": "Dusk, rain and low cloud. Find the runway lights and bring the jet down safely.",
		"metric": "score", "unit": "points", "medals": {"gold": 850.0, "silver": 700.0, "bronze": 450.0}, "speed": 80.0,
		"weather": 3, "time_of_day": 19.0, "course": {"distance": 8000.0, "slope": 3.0, "aim": 350.0, "offset": 260.0}},
	{"id": &"radar_run", "title": "Under the Radar", "type": "radar", "region": "grass", "difficulty": 2,
		"desc": "Stay low as you fly through the glowing domes. If you are seen for too long, it is over.",
		"medals": {"gold": 68.0, "silver": 86.0, "bronze": 135.0}, "speed": 220.0,
		"course": {"ring": 46.0, "spacing": 1500.0, "g": 2.8, "limit": 110.0, "points": [[-2700, 3300, 85], [-2900, 5200, 70], [-2300, 7200, 70], [-300, 8700, 70],
			[1900, 9100, 70], [3700, 10600, 70], [2700, 12600, 70], [300, 13300, 80]],
			"radars": [0.27, 0.52, 0.8], "dome": 1500.0}},
	{"id": &"targets", "title": "Gunnery Range", "type": "targets", "region": "desert", "difficulty": 2,
		"desc": "Hit the ten practice targets on the desert floor with the cannon. Dive calmly, aim, and pull up in good time.",
		"medals": {"gold": 90.0, "silver": 125.0, "bronze": 220.0}, "speed": 190.0,
		"course": {"start": [10600, 6200, 420], "heading": 0.0, "targets": [[10500, 3300], [10540, 3060], [10380, 1450], [10340, 1210], [10620, -400],
			[10660, -640], [10480, -2250], [10440, -2490], [10680, -4100], [10640, -4340]]}},
	{"id": &"speed_run", "title": "Salt Flat Sprint", "type": "speed", "region": "desert", "difficulty": 1,
		"desc": "Full afterburner across the salt flat. Your speed is measured between the two gates, and you must stay below 60 metres.",
		"metric": "score", "unit": "km/h", "medals": {"gold": 1290.0, "silver": 1180.0, "bronze": 950.0}, "speed": 330.0,
		"course": {"x": 10500.0, "run_in": 6200.0, "gate_z": -1200.0, "trap": 1000.0, "limit": 60.0, "width": 170.0}},
	{"id": &"formation", "title": "Follow the Leader", "type": "formation", "region": "coast", "difficulty": 2,
		"desc": "Slide into the glowing slot behind and beside the leader, and stay there as you fly out over the sea and home again.",
		"metric": "score", "unit": "%", "medals": {"gold": 70.0, "silver": 50.0, "bronze": 25.0}, "speed": 185.0,
		"course": {"ring": 30.0, "spacing": 1500.0, "g": 2.0, "points": [[-3600, -900, 420], [-6200, -300, 360], [-9000, 1300, 260], [-11500, 1700, 220], [-13500, 3700, 240],
			[-12200, 6100, 320], [-9400, 6300, 380], [-6900, 4700, 400]]}},
	{"id": &"aerobatics", "title": "Air Ballet", "type": "aerobatics", "region": "base", "difficulty": 2,
		"desc": "Fly four figures: roll, loop, Immelmann and split-S. Follow the glowing line, and finish straight and level.",
		"metric": "score", "unit": "points", "medals": {"gold": 850.0, "silver": 650.0, "bronze": 400.0}, "speed": 240.0,
		"course": {"start": [0, 6500, 1300], "heading": 0.0, "figures": ["roll", "loop", "immelmann", "split_s"]}},
	{"id": &"combat", "title": "Combat", "type": "combat", "region": "desert", "difficulty": 1, "menu": false,
		"desc": "Five waves of drones, interceptors and missile sites. Lock on, fire, and drop flares when something comes back at you.",
		"metric": "score", "unit": "points", "medals": {"gold": 6200.0, "silver": 5400.0, "bronze": 4200.0}, "speed": 220.0, "course": {}},
]

static var _all: Array[Dictionary] = []
static var _hidden: Array[Dictionary] = []       # "menu": false, started from their own place in the menu

static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var baked: Dictionary = {}
		if FileAccess.file_exists(BAKED):
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKED))
			if j is Dictionary:
				baked = j
		for e in LIST:
			(_all if e.get("menu", true) else _hidden).append(_complete(e, baked.get(String(e.id), {})))
	return _all

static func find(id: StringName) -> Dictionary:
	for c in all() + _hidden:
		if c.id == id:
			return c
	return {}

static func reload() -> void:
	_all.clear()
	_hidden.clear()

static func _complete(e: Dictionary, b: Dictionary) -> Dictionary:
	var c := e.duplicate(true)
	c.type_name = TYPE_NAMES[c.type]
	c.region_name = REGION_NAMES[c.region]
	c.metric = c.get("metric", "time")
	c.unit = c.get("unit", "s")
	c.baked = b
	if b.has("medals") and c.metric == "time" and c.type != "targets":
		c.medals = b.medals
	c.start_speed = c.speed
	if b.has("start"):
		var s: Array = b.start
		c.start = Transform3D(Basis(Vector3.UP, -deg_to_rad(s[3])), Vector3(s[0], s[1], s[2]))
	else:
		c.start = Game.spawn_transform(&"air")
	return c

## Gate, target or route positions for a map. Baked when possible, else the rough hints on the ground.
static func gate_positions(id: StringName) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c := find(id)
	if c.is_empty():
		return out
	if c.baked.has("gates"):
		for p in c.baked.gates:
			out.append(Vector3(p[0], p[1], p[2]))
		return out
	for p in c.course.get("points", c.course.get("targets", [])):
		out.append(Vector3(p[0], World.surface_at(p[0], p[1]) + (p[2] if p.size() > 2 else 0.0), p[1]))
	return out

## "gold", "silver", "bronze" or "none" for a time or score.
static func medal_for(c: Dictionary, value: float) -> String:
	for m in ["gold", "silver", "bronze"]:
		if (value <= c.medals[m]) if c.metric == "time" else (value >= c.medals[m]):
			return m
	return "none"

static func better(c: Dictionary, a: float, b: float) -> bool:
	return a < b if c.metric == "time" else a > b

static func format_time(t: float) -> String:
	var cs := int(round(t * 100.0))
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [cs / 6000, cs / 100 % 60, cs % 100]

static func format_result(c: Dictionary, value: float) -> String:
	if c.metric == "time":
		return format_time(value)
	return "%d %s" % [roundi(value), c.unit]

static func medal_line(c: Dictionary, medal: String) -> String:
	return "%s: %s" % [MEDAL_NAMES[medal], format_result(c, c.medals[medal])]
