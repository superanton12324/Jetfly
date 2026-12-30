class_name ExploreCatalog
extends RefCounted
## Every text and number of explore/. The logbook, the HUD and the runner read from here.
## Secrets: id, name, region, hint (before), letter (after), gives (reward id), next (arrow points there), r (metres), up (highest height above it).
## Extra conditions: night, storm, hours [from, to], above (at least this high over it), inverted, supersonic. radio: beacon range in metres.
const LETTERS_FOR_LAST := 12
const SECRETS: Array[Dictionary] = [
	{"id": &"arrow", "name": "Stop Zero", "region": "base", "r": 420.0, "up": 700.0, "next": &"scarecrows", "gives": &"smoke_white",
		"hint": "Take off to the north and look down to the left before the grass ends. Somebody painted something yellow.",
		"letter": "The Lantern Post: one aeroplane, one pilot, twenty-one stops. Follow the arrows. If you are reading this, I am late. Mina Tarp, pilot, postmaster, and the entire complaints department."},
	{"id": &"hare", "name": "The Runaway Drawing", "region": "grass", "r": 700.0, "up": 2600.0, "above": 320.0, "next": &"kite", "gives": &"",
		"hint": "Far south of Linden Grove a farmer swears his barley is normal. From the ground it is. Climb.",
		"letter": "To the farmer near Linden Grove: you asked for a portrait of your hare. It would not sit still, so I used the field."},
	{"id": &"scarecrows", "name": "Scarecrow United", "region": "grass", "r": 420.0, "up": 420.0, "night": true, "next": &"hare", "gives": &"horn",
		"hint": "South of Riverchurch, eleven scarecrows stand in neat rows all day. Nobody has asked what they do at night.",
		"letter": "To the captain, Scarecrow United: the league has accepted your application. Away games remain a problem. A horn is enclosed for the supporters."},
	{"id": &"wrong_valley", "name": "The Wrong Valley", "region": "alpine", "r": 800.0, "up": 2400.0, "above": 200.0, "next": &"mailbox", "gives": &"smoke_blue",
		"hint": "High in the snow of the Alps an expedition has left a very honest message. It is written for people in aeroplanes.",
		"letter": "To the Third Northern Expedition: the summit you are looking for is one valley to the left. So was the last one. Please buy a map. Please do not draw it yourselves."},
	{"id": &"mailbox", "name": "The Highest Letter Box", "region": "alpine", "r": 260.0, "up": 260.0, "radio": 5200.0, "next": &"upside_down", "gives": &"livery_glacier",
		"hint": "Emptied daily, says the sign, but nobody has said by whom. It ticks on the radio, loudest near a summit in the eastern Alps.",
		"letter": "To whoever puts a letter to the moon in this box every Tuesday: I have tried. Twice. The aeroplane makes a noise at eight thousand metres that I do not care for."},
	{"id": &"serpent", "name": "The Beast of Nordvik", "region": "fjord", "r": 330.0, "up": 300.0, "next": &"last_stop", "gives": &"",
		"hint": "West of Nordvik something with humps lies in the fjord. The tourist office is thrilled. The boat shop is missing seven boats.",
		"letter": "To the Nordvik Tourist Office: here is the green paint you ordered. Ninety litres is a great deal for one door. I ask no questions, and I have seen the humps."},
	{"id": &"upside_down", "name": "Number 4, Ceiling Street", "region": "fjord", "r": 420.0, "up": 420.0, "inverted": true, "next": &"serpent", "gives": &"livery_harlequin",
		"hint": "On a cliff in the inner fjord stands a red house. The owner only receives guests who arrive the right way up. His right way up.",
		"letter": "To the architect at Number 4: about your letter asking why the rain falls up. I turned the drawing round, and I believe I have found it. Do not take a bath."},
	{"id": &"port_patience", "name": "Port Patience", "region": "desert", "r": 380.0, "up": 320.0, "next": &"tea_dial", "gives": &"smoke_sand",
		"hint": "There is a working harbour on the salt flat, with a lighthouse keeper's cheer and no sea. Its buoys still blink at night.",
		"letter": "To the harbour master, Port Patience: tide tables enclosed, as every year. High water is expected in about four million years. Do keep the jetty painted."},
	{"id": &"tea_dial", "name": "The Tea Dial", "region": "desert", "r": 520.0, "up": 1500.0, "hours": [15.5, 17.6], "next": &"organ", "gives": &"livery_tea",
		"hint": "North of Port Patience a shadow walks round a ring of stones. It is only interesting in the late afternoon, around half past four.",
		"letter": "To the Desert Tea Society: your clock is correct. It has one hour on it, and it is the right hour. Two sugars. I shall be late."},
	{"id": &"organ", "name": "The Rim Organ", "region": "canyon", "r": 0.0, "up": 0.0, "next": &"paper_plane", "gives": &"smoke_red",
		"hint": "Twelve brass pipes stand on the edge of a mesa west of Red Rim. Fly along the whole row, close, and listen.",
		"letter": "To the organist of Red Rim: the parcel holds the last pipe. You wrote that the instrument is too large for any player. I know somebody with wings."},
	{"id": &"paper_plane", "name": "Return to Sender", "region": "canyon", "r": 320.0, "up": 320.0, "next": &"traffic_light", "gives": &"livery_airmail",
		"hint": "On a mesa above the lower canyon lies a sheet of paper. A large one. Folded, and with a stamp.",
		"letter": "To the school in Red Rim: thank you for the paper aeroplane. It is the only post I have ever received. It also overtook me."},
	{"id": &"lamp", "name": "The Lamp Under the Water", "region": "coast", "r": 380.0, "up": 420.0, "night": true, "next": &"breakfast", "gives": &"smoke_glow",
		"hint": "On dark nights the fishermen of Palm Sound steer round a patch of lagoon that shines from below.",
		"letter": "To the fishermen of Palm Sound: that glow is my spare lantern. It fell out of the door on a sharp turn, and it has not gone out in thirty years. I would like to meet the battery salesman."},
	{"id": &"traffic_light", "name": "The Only Traffic Light at Sea", "region": "coast", "r": 340.0, "up": 260.0, "next": &"lamp", "gives": &"",
		"hint": "North of the overwater huts, three rowing boats have been waiting in line since spring. They are very law-abiding.",
		"letter": "To the Department of Roads: the traffic light has been delivered to the address on the form. The address was a sandbank. There is now a queue."},
	{"id": &"breakfast", "name": "Somebody's Breakfast", "region": "volcanic", "r": 330.0, "up": 380.0, "next": &"smoke_rings", "gives": &"livery_breakfast",
		"hint": "On the black flats south of the volcano, the ground is hot enough to cook on. Somebody noticed.",
		"letter": "To the Ash Harbour Breakfast Committee: one egg, extra large, handle with care. How you got it I shall not ask. What laid it I would like to know before I land there again."},
	{"id": &"smoke_rings", "name": "The Old Smoker", "region": "volcanic", "r": 0.0, "up": 0.0, "next": &"lanterns", "gives": &"smoke_rings",
		"hint": "The volcano has a hobby. Watch the air above the crater, then fly through the middle of one.",
		"letter": "To the volcano: please find enclosed a leaflet about giving up."},
	{"id": &"lanterns", "name": "The Night Post", "region": "autumn", "r": 420.0, "up": 520.0, "night": true, "next": &"arrow", "gives": &"livery_lantern",
		"hint": "On Mirror Lake people send letters to those who have moved away. They fold them, light them and let them float. After dark, of course.",
		"letter": "To everybody at Mirror Lake: I cannot deliver these. No address, no stamp. So on clear nights I fly over and read them slowly. I think that counts."},
	{"id": &"kite", "name": "The Storm Kite", "region": "autumn", "r": 420.0, "up": 600.0, "storm": true, "next": &"wrong_valley", "gives": &"smoke_gold",
		"hint": "On a bare ridge by the sea, in the far north-east, there is a bicycle with a very long string. It needs worse weather than this.",
		"letter": "To the boy with the kite: it was a good idea to tie it to something heavy. It was a less good idea to tie it to my bicycle."},
	{"id": &"duck", "name": "The Harbour Inspector", "region": "city", "r": 360.0, "up": 340.0, "next": &"moon", "gives": &"smoke_teal",
		"hint": "South of Brasswick, off the end of the avenues, something yellow has stopped the ferries. It is not in any hurry.",
		"letter": "To the Harbour Office, Brasswick: your new inspector has arrived. I was told to deliver him somewhere wet. He was a good deal smaller when I signed for him."},
	{"id": &"moon", "name": "The Spare Moon", "region": "city", "r": 420.0, "up": 460.0, "night": true, "next": &"suitcases", "gives": &"",
		"hint": "The city is too bright to see the moon, people said. So somebody hung up another one, over the big park. Look at night.",
		"letter": "To the Moon Committee, Orchard Common: one moon, paper, extra large. Please bring it in when it rains. The other one manages, but the other one is not made of envelopes."},
	{"id": &"suitcases", "name": "Lost Property", "region": "city", "r": 340.0, "up": 320.0, "next": &"arrow", "gives": &"smoke_pink",
		"hint": "Every suitcase that ever missed its flight from Brasswick Harbour Airport is still there, beside the runway. They have been stacked with great care.",
		"letter": "To the Lost Property desk: I have found the owner of the blue one. He says he has bought new socks since then, and that you may keep it."},
	{"id": &"last_stop", "name": "The Last Stop", "region": "alpine", "r": 420.0, "up": 420.0, "night": true, "last": true, "next": &"arrow", "gives": &"livery_dandelion",
		"hint": "Collect twelve letters. Then look for a row of lamps in a high valley between the Alps and the fjord, at night.",
		"letter": "So you are the one who has been delivering my post. All of it, and no fuel receipts. The Dandelion still flies. Stay on my wing for a while, will you? It has been quiet up here."},
]

## Stunts: base points, how to do it. The gates and rules are in stunts.gd.
const STUNTS: Array[Dictionary] = [
	{"id": &"long_span", "name": "Mind the Ferry", "region": "fjord", "points": 200, "how": "Fly under the Fjord Bridge."},
	{"id": &"red_span", "name": "Low Bridge Ahead", "region": "canyon", "points": 200, "how": "Fly under the Canyon Bridge."},
	{"id": &"express", "name": "Express Service", "region": "alpine", "points": 350, "how": "Fly along the top of the Stone Viaduct like a train, lower than 40 m over the rails."},
	{"id": &"gate_river", "name": "Canyon Gate", "region": "canyon", "points": 300, "how": "Fly through the arch over the upper river."},
	{"id": &"gate_gorge", "name": "Eye of the Gorge", "region": "canyon", "points": 300, "how": "Fly through River Arch."},
	{"id": &"gate_mesa", "name": "Window Seat", "region": "canyon", "points": 300, "how": "Fly through Sky Arch on the mesa."},
	{"id": &"mixer", "name": "The Mixer", "region": "grass", "points": 400, "how": "Fly through the turning blades of a wind turbine."},
	{"id": &"tower_note", "name": "A Note From the Tower", "region": "base", "points": 250, "how": "Fly down the whole runway, lower than 20 m and faster than 850 km/h."},
	{"id": &"ceiling", "name": "Ceiling Inspection", "region": "base", "points": 400, "how": "Fly upside down along the runway for 600 metres, lower than 80 m."},
	{"id": &"deck", "name": "Not a Landing", "region": "coast", "points": 300, "how": "Pass low along the deck of the aircraft carrier."},
	{"id": &"skipping", "name": "Skipping Stone", "region": "coast", "points": 300, "how": "Stay lower than 12 m over the lagoon for a kilometre and a half."},
	{"id": &"shaker", "name": "Salt Shaker", "region": "desert", "points": 350, "how": "Break the sound barrier lower than 60 m over the salt flat."},
	{"id": &"moth", "name": "Moth", "region": "desert", "points": 350, "how": "Fly one full circle round the solar tower, close to the light."},
	{"id": &"chimneys", "name": "Chimney Count", "region": "grass", "points": 300, "how": "Cross Kingsford lower than 60 m above the streets."},
	{"id": &"drain", "name": "Down the Drain", "region": "canyon", "points": 400, "how": "Follow the canyon river for four kilometres, lower than 90 m."},
	{"id": &"knife", "name": "Paper Cut", "region": "coast", "points": 400, "how": "Pass the lighthouse on one wing, closer than 90 m."},
	{"id": &"gate_house", "name": "Express Lift", "region": "city", "points": 350, "how": "Fly through the passage in the Gate House, low over the avenue."},
	{"id": &"promise", "name": "I Do", "region": "city", "points": 350, "how": "Fly through The Promise, the bronze ring in the harbour."},
	{"id": &"ash_strait", "name": "Under the Rush Hour", "region": "city", "points": 200, "how": "Fly under Ash Strait Bridge, west of the city."},
	{"id": &"toll", "name": "Toll Dodger", "region": "city", "points": 300, "how": "Fly under Tollkeepers Bridge, on the east river."},
	{"id": &"signal", "name": "Commercial Break", "region": "city", "points": 300, "how": "Cross Signal Square lower than 90 m above the street."},
	{"id": &"lantern", "name": "Shortcut", "region": "city", "points": 400, "how": "Follow Lantern Way, the only street that runs askew, lower than 90 m."},
	{"id": &"stadium", "name": "Pitch Invasion", "region": "city", "points": 400, "how": "Dip into the stadium at Tanners Park, below the light masts."},
	{"id": &"overflow", "name": "Overflow", "region": "alpine", "points": 300, "how": "Cross the dam low from the lake, and dive down the other side."},
]

const EVENTS: Array[Dictionary] = [
	{"id": &"balloons", "name": "The Slow Race", "how": "Morning or late afternoon, calm weather, over the green country."},
	{"id": &"liner", "name": "Marzipan 12", "how": "Any time. Listen for a lost airliner."},
	{"id": &"weather_balloon", "name": "Up, Up and Gone", "how": "Any calm day. Somebody has let go of a string."},
	{"id": &"geese", "name": "The Fast Geese", "how": "By day, in calm weather, over green or red country."},
]

## Rewards: kind is livery, smoke or toy.
const REWARDS: Array[Dictionary] = [
	{"id": &"livery_standard", "kind": "livery", "name": "Service Grey", "from": "Yours from the start"},
	{"id": &"livery_airmail", "kind": "livery", "name": "Air Mail", "from": "Return to Sender"},
	{"id": &"livery_glacier", "kind": "livery", "name": "Glacier", "from": "The Highest Letter Box"},
	{"id": &"livery_harlequin", "kind": "livery", "name": "Ceiling Street", "from": "Number 4, Ceiling Street"},
	{"id": &"livery_tea", "kind": "livery", "name": "Tea and Brass", "from": "The Tea Dial"},
	{"id": &"livery_breakfast", "kind": "livery", "name": "Sunny Side Up", "from": "Somebody's Breakfast"},
	{"id": &"livery_lantern", "kind": "livery", "name": "Night Post", "from": "The Night Post"},
	{"id": &"livery_dandelion", "kind": "livery", "name": "Dandelion", "from": "The Last Stop"},
	{"id": &"livery_turnip", "kind": "livery", "name": "Prize Turnip", "from": "Flight School, the last lesson"},
	{"id": &"smoke_white", "kind": "smoke", "name": "White", "from": "Stop Zero"},
	{"id": &"smoke_red", "kind": "smoke", "name": "Brick Red", "from": "The Rim Organ"},
	{"id": &"smoke_blue", "kind": "smoke", "name": "Ice Blue", "from": "The Wrong Valley"},
	{"id": &"smoke_sand", "kind": "smoke", "name": "Rose Sand", "from": "Port Patience"},
	{"id": &"smoke_gold", "kind": "smoke", "name": "Storm Gold", "from": "The Storm Kite"},
	{"id": &"smoke_glow", "kind": "smoke", "name": "Lagoon Glow", "from": "The Lamp Under the Water"},
	{"id": &"smoke_teal", "kind": "smoke", "name": "Harbour Teal", "from": "The Harbour Inspector"},
	{"id": &"smoke_pink", "kind": "smoke", "name": "Signal Pink", "from": "Lost Property"},
	{"id": &"horn", "kind": "toy", "name": "Supporters' Horn", "from": "Scarecrow United"},
	{"id": &"smoke_rings", "kind": "toy", "name": "Smoke Rings", "from": "The Old Smoker"},
	{"id": &"geese_wing", "kind": "toy", "name": "Goose Escort", "from": "Event: The Fast Geese"},
	{"id": &"party_canopy", "kind": "toy", "name": "Confetti Boost", "from": "A chain of five stunts"},
]

static func _by(list: Array, id: StringName) -> Dictionary:
	for e: Dictionary in list:
		if e.id == id: return e
	return {}
static func secret(id: StringName) -> Dictionary: return _by(SECRETS, id)
static func stunt(id: StringName) -> Dictionary: return _by(STUNTS, id)
static func event(id: StringName) -> Dictionary: return _by(EVENTS, id)
static func reward(id: StringName) -> Dictionary: return _by(REWARDS, id)

static var _sites := {}
## Place of a secret on the ground (or water).
static func site(id: StringName) -> Vector3:
	if _sites.is_empty():
		_sites = JSON.parse_string(FileAccess.get_file_as_string("res://explore/sites.json"))
		_sites["smoke_rings"] = {"pos": [-11000.0, 1250.0, 11000.0], "yaw": 0.0}
	var s: Dictionary = _sites.get(String(id), {})
	return Vector3(s.pos[0], s.pos[1], s.pos[2]) if not s.is_empty() else Vector3.ZERO
static func yaw(id: StringName) -> float:
	site(id)
	return float(_sites.get(String(id), {}).get("yaw", 0.0))
