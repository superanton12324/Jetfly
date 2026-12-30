extends RefCounted
## Names and short texts for the places of the world.
const TEXT := {
	&"runway": "The jet is waiting on the runway. Full throttle, keep the nose straight, and pull gently when the speed is there.",
	&"air": "Already airborne south of the base. A good place to get to know the jet.",
	&"alps": "Sharp, snow-covered peaks up to 2,600 metres, with glaciers and turquoise lakes in the valleys.",
	&"death_valley": "White salt flats, golden dunes and bare mountains on both sides. Fly as low as you dare.",
	&"canyon": "A winding canyon, 300 metres deep, with a green river below and red rock towers all around.",
	&"lagoon": "Clear shallow water, white beaches and steep limestone islands. Best when the sun is low.",
	&"fjord": "Deep blue water between sheer cliffs a thousand metres high. Waterfalls all the way in.",
	&"volcano": "An island with a 1,500 metre volcano. A lake in the crater, black sand, and jungle on the wet side.",
	&"city": "A city of towers on a long island between two rivers. Four great bridges, a park as big as a village, and streets just wide enough.",
	&"city_airport": "The runway of Brasswick Harbour Airport, beside the water. Take off straight towards the skyline.",
	&"autumn": "Highlands with red, orange and gold forests around a great still lake.",
}
const REGIONS := {
	"grass": "The Green Country", "alpine": "The Alps", "desert": "Death Valley", "canyon": "The Red Canyon", "coast": "The Lagoon",
	"fjord": "The Fjord", "volcanic": "Volcano Island", "autumn": "The Autumn Forests", "base": "The Base", "city": "Brasswick",
}
const WEATHER := ["Clear", "Scattered", "Overcast", "Storm"]

static func region_name(id: Variant) -> String:
	return REGIONS.get(String(id), String(id).capitalize())

static func time_name(h: float) -> String:
	for p in [[4.5, "Night"], [6.5, "Dawn"], [10.0, "Morning"], [14.0, "Midday"], [16.5, "Afternoon"], [18.5, "Late afternoon"], [20.0, "Sunset"], [21.5, "Dusk"]]:
		if h < p[0]:
			return p[1]
	return "Night"
