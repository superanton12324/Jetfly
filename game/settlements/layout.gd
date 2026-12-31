extends RefCounted
## What stands on a lot: the building, garden, yard and edges. P is the placer.

static func frame(l: Dictionary) -> Transform3D:
	var f = Vector3(-sin(l.yaw), 0, -cos(l.yaw))
	return Transform3D(Basis(f, Vector3.UP, f.cross(Vector3.UP)), Vector3(l.pos[0], 0, l.pos[2]))

static func at(t: Transform3D, x: float, z: float) -> Vector2:
	var p = t * Vector3(x, 0, z)
	return Vector2(p.x, p.z)

## Transform for a model on the ground at local x, z.
static func on(P, t: Transform3D, x: float, z: float, yaw = 0.0, s = Vector3.ONE, up = 0.0) -> Transform3D:
	var p = at(t, x, z)
	return Transform3D((t.basis * Basis(Vector3.UP, yaw)).scaled_local(s), P.gp(p, up))

## Same, tilted with the ground (vehicles, animals).
static func lying(P, t: Transform3D, x: float, z: float, yaw = 0.0, up = 0.02) -> Transform3D:
	var o = on(P, t, x, z, yaw, Vector3.ONE, up)
	var n = World.normal_at(o.origin.x, o.origin.z, 4.0)
	var a = Vector3.UP.cross(n)
	if a.length() > 0.001: o.basis = Basis(a.normalized(), Vector3.UP.angle_to(n)) * o.basis
	return o

## Puts a building down level. Its foundation reaches 5 m down; on steeper ground it gets a retaining terrace.
static func house(P, t: Transform3D, id: String, x: float, z: float, st: Color, s = Vector3.ONE, yaw = 0.0, blind = false) -> Transform3D:
	var b: AABB = P.box(id)
	var lo = INF; var hi = -INF; var mid = 0.0
	var turn = t.basis * Basis(Vector3.UP, yaw); var o = at(t, x, z)
	for e in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.5)]:
		var q = turn * (Vector3(b.position.x + b.size.x * e.x, 0, b.position.z + b.size.z * e.y) * s)
		var h: float = P.gy(o.x + q.x, o.y + q.z)
		lo = minf(lo, h); hi = maxf(hi, h); mid += h * 0.2
	var y = maxf(lerpf(mid, hi, 0.55), hi - 1.3) + 0.05
	var w = Transform3D(turn.scaled_local(s), Vector3(o.x, y, o.y))
	P.building(id, w, st, blind)
	if y - lo > 2.2:      # a stone terrace around the downhill side
		var c = w * (b.get_center() * Vector3(1, 0, 1)); var depth = maxf(y - lo + 1.0, 4.0)
		P.prop("terrace", Transform3D(turn.scaled_local(Vector3((b.size.x * s.x + 3.0) / 4.0, depth / 4.0, (b.size.z * s.z + 3.0) / 4.0)), Vector3(c.x, y - 0.25, c.z)))
	return w

static func car(P, t: Transform3D, x: float, z: float, yaw: float) -> void:
	P.prop(P.pick(P.CARS), lying(P, t, x, z, yaw + P.r.randf_range(-0.05, 0.05) + (PI if P.chance(0.4) else 0.0)), P.pick(P.CAR_COLS), true)

static func fits(P, id: String, w: float, d: float) -> float:
	var b: AABB = P.box(id)
	return minf(w / b.size.z, d / b.size.x)

## A model from the list that fits, and the scale for it.
static func choose(P, list: Array, w: float, d: float) -> Array:
	for k in 6:
		var id: String = P.pick(list)
		if fits(P, id, w, d) >= 0.97: return [id, 1.0]
	var best = ""; var bs = 0.0
	for id: String in list:
		var s = fits(P, id, w, d)
		if s > bs: bs = s; best = id
	return [best, clampf(bs, 0.72, 1.0)]

static func who(l: Dictionary) -> String:
	if l.town == "brasswick": return "kingsford"
	return l.town if l.town in ["kingsford", "saltmouth"] else l.region

static func lot(P, l: Dictionary, i: int) -> void:
	var t = frame(l); var key = who(l)
	var st: Array = P.STYLE[key]
	match l.use:
		"house", "adobe": home(P, l, t, key, st)
		"row": row(P, l, t, key, st, i)
		"shop": shop(P, l, t, key, st, i)
		"hut": hut(P, l, t, st)
		"cabin": cabin(P, l, t, st)
		"church": church(P, l, t, key, st)
		"school": school(P, l, t)
		"industry": industry(P, l, t, i)
		"farm": farm(P, l, t, key, st)
		"barn": barn(P, l, t, st, i)
		"harbour": harbour(P, l, t, key, st)

## Fences or hedges along the sides, only once between two neighbours. gap: where the drive meets the street.
static func edges(P, l: Dictionary, t: Transform3D, kind: String, gap: float, front = true) -> void:
	var unit: float = {"hedge": 1.0, "field_fence": 6.0}.get(kind, 3.0)
	var hw: float = l.w * 0.5 - 0.3; var hd: float = l.d * 0.5 - 0.4
	var fx = hd - 0.8 if kind != "plank_fence" else hd - 9.0
	P.fence(kind, at(t, -hd, hw), at(t, fx, hw), unit)
	if not P.in_lot(at(t, 0, -hw - 3.0), 0.0, l): P.fence(kind, at(t, -hd, -hw), at(t, fx, -hw), unit)
	if not P.in_lot(at(t, -hd - 4.0, 0), 0.0, l) or P.chance(0.5): P.fence(kind, at(t, -hd, -hw), at(t, -hd, hw), unit)
	if front and kind != "plank_fence":
		P.fence(kind, at(t, fx, -hw), at(t, fx, gap - 2.0), unit)
		P.fence(kind, at(t, fx, gap + 2.0), at(t, fx, hw), unit)

static func home(P, l: Dictionary, t: Transform3D, key: String, st: Array) -> void:
	var dry: bool = l.region in ["desert", "canyon"]
	var list: Array = P.HOMES[key]
	var c = choose(P, list, l.w - 4.5, l.d - 9.0)
	if key == "kingsford" and l.w > 27.5: c = ["flats_b", 1.0]
	var id: String = c[0]; var b: AABB = P.box(id); var s: float = c[1]
	var side = 1.0 if P.chance(0.5) else -1.0
	var room: float = l.w * 0.5 - b.size.z * s * 0.5 - 0.6
	var z = -side * maxf(0.0, room) - b.get_center().z * s
	var set_back: float = P.r.randf_range(4.5, 7.0) if l.town == "kingsford" else P.r.randf_range(4.0, 8.0)
	var x: float = maxf(l.d * 0.5 - set_back - b.end.x * s, -l.d * 0.5 + 1.5 - b.position.x * s)
	var wall: String = P.pick(st[0]); var roof: String = P.pick(st[1])
	if id == "modern": wall = P.pick(["lime", "lime", "brick_white", "brick_dark", "plank_black", "grey"])
	if id == "flats_b": wall = P.pick(["brick", "brick_yellow", "grey", "cream"])
	if roof == "thatch" and not id in ["cottage", "stilt_hut", "gable_house"]: roof = st[1][0]
	if id == "ranch": wall = P.pick(["plank_grey", "log", "plank_ochre", "adobe_pale"])
	var jitter: float = P.r.randf_range(-0.03, 0.03) if key in ["kingsford", "saltmouth"] else P.r.randf_range(-0.12, 0.12)
	house(P, t, id, x, z, P.style(wall, roof, P.pick(P.DOORS)), Vector3.ONE * s, jitter)
	# drive beside the house, path to the door
	var zd: float = side * (l.w * 0.5 - 2.4); var xs: float = l.d * 0.5
	var hard = 5 if dry else P.r.randi() % 2
	var free: float = l.w - b.size.z * s
	var deep: float = minf(12.0 if free > 5.0 else set_back + 1.0, l.d * 0.5)
	P.patch(hard, at(t, xs + 1.2 - deep * 0.5, zd), Vector2(t.basis.x.x, t.basis.x.z), deep * 0.5 + 1.2, 1.7, 1.0)
	if not dry: P.patch(4, at(t, (xs + x + b.end.x * s) * 0.5, z), Vector2(t.basis.x.x, t.basis.x.z), (xs - x - b.end.x * s) * 0.5, 0.75, 1.0)
	else: P.patch(5, at(t, x, z), Vector2(t.basis.x.x, t.basis.x.z), 10.0, minf(l.w * 0.5, 9.0))
	if P.chance(0.72): car(P, t, xs - minf(deep - 2.6, P.r.randf_range(2.8, 6.0)), zd, PI * 0.5)
	if free > 6.0 and l.d > 26.0 and P.chance(0.4) and id != "bungalow" and key != "alpine":
		house(P, t, "garage", xs - 15.5, side * (l.w * 0.5 - 3.0), P.style(wall, roof if roof != "thatch" else "tile_brown", "white"), Vector3.ONE, 0.0, true)
	P.prop("letterbox", on(P, t, xs - 0.6, zd - side * 2.4, 0.0), P.pick(["red", "black", "green", "grey"]))
	# the garden behind
	var bx = x + b.position.x * s        # back wall
	var hx: float = -l.d * 0.5
	var back = bx - hx
	if dry:
		if P.chance(0.5): P.prop("shed", on(P, t, hx + 3.0, -side * (l.w * 0.5 - 3.5), P.r.randf() * 0.4))
		if P.chance(0.35): P.prop("tractor" if P.chance(0.2) else "trailer", lying(P, t, hx + 4.0, side * 4.0, P.r.randf() * TAU), P.pick(["wine", "farm_green", "grey", "orange"]))
		for k in P.r.randi_range(0, 2): P.tree(P.pick(P.TREES[l.region]), at(t, P.r.randf_range(hx + 1.0, bx - 2.0), P.r.randf_range(-0.45, 0.45) * l.w), 0.8)
		if P.chance(0.45): edges(P, l, t, P.pick(["field_fence", "field_fence", "plank_fence", "stone_wall"]), zd)
		return
	if back > 5.0:
		P.patch(4, at(t, bx - 1.8, z), Vector2(t.basis.x.x, t.basis.x.z), 1.9, 3.0, 1.0)
		if P.chance(0.55): P.prop("garden_set", on(P, t, bx - 2.0, z + P.r.randf_range(-1, 1), P.r.randf() * TAU), P.pick(["white", "sky", "red", "beige", "yellow", "teal"]))
	if back > 9.0:
		var spots = [[hx + 4.2, side * (l.w * 0.5 - 4.2)], [hx + 4.0, -side * (l.w * 0.5 - 3.6)], [hx + 4.4, 0.0]]
		var kinds = ["beds", "shed", "trampoline", "pool", "shed", "beds", "none", "none"]
		for e: Array in spots:
			if absf(e[1]) < 1.0 and l.w < 21.0: continue
			var k: String = P.pick(kinds)
			kinds.erase(k)
			if k == "none" or (k == "pool" and l.region in ["alpine", "fjord"]): continue
			if k == "shed": P.prop("shed", on(P, t, e[0], e[1], 0.0 if P.chance(0.5) else PI * 0.5))
			elif k == "pool": P.prop("pool", on(P, t, e[0], e[1], PI * 0.5 if absf(e[1]) < 1.0 else 0.0, Vector3(0.8, 1, 0.8), 0.05))
			else: P.prop(k, on(P, t, e[0], e[1], P.r.randf_range(-0.2, 0.2)))
	var trees: Array = P.TREES[l.region]
	for k in P.r.randi_range(1, 4 if l.town != "kingsford" else 3):
		var front: bool = P.chance(0.3)
		var q = at(t, P.r.randf_range(xs - 3.5, xs - 1.5) if front else P.r.randf_range(hx + 1.0, minf(hx + 9.0, bx - 2.5)), (-side * P.r.randf_range(0.2, 0.46) if front else P.r.randf_range(-0.46, 0.46)) * l.w)
		P.tree(P.pick(trees), q, P.r.randf_range(0.45, 0.85))
	for k in P.r.randi_range(0, 3): P.tree("bush", at(t, x + b.end.x * s + 0.8, z + P.r.randf_range(-0.5, 0.5) * b.size.z * s), 0.45)
	var e: float = P.r.randf()
	if key in ["alpine"]: if e < 0.35: edges(P, l, t, "field_fence", zd)
	if key in ["fjord", "autumn"]: if e < 0.45: edges(P, l, t, "picket", zd)
	if key in ["kingsford", "saltmouth", "grass"]:
		edges(P, l, t, "hedge" if e < 0.62 else ("picket" if e < 0.74 else ("plank_fence" if e < 0.88 else "stone_wall")), zd, P.chance(0.75))

static func row(P, l: Dictionary, t: Transform3D, key: String, st: Array, i: int) -> void:
	var tp = Vector2(-2128, 5872) if l.town == "kingsford" else Vector2(-5520, 1712)
	var far: float = Vector2(l.pos[0], l.pos[2]).distance_to(tp) / (520.0 if l.town == "kingsford" else 400.0)
	if l.town == "brasswick": far = 0.2 if i % 3 else 0.5
	var list = ["row_2", "row_2", "row_3", "row_4", "row_2", "row_3"] if far < 0.33 else (["row_1", "row_2", "row_3", "row_5", "row_1"] if far < 0.6 else ["row_1", "row_1", "row_5", "row_5", "row_3"])
	var id: String = P.pick(list)
	var s = Vector3(1, P.r.randf_range(0.95, 1.06), (l.w + 0.03) / 9.0)
	var b: AABB = P.box(id)
	var w = house(P, t, id, l.d * 0.5 - 2.2 - b.end.x, -b.get_center().z * s.z, P.style(P.pick(st[0]), P.pick(st[1]), P.pick(P.DOORS)), s)
	ends(P, l, w, id)
	P.patch(4, at(t, l.d * 0.5 - 0.6, 0), Vector2(t.basis.x.x, t.basis.x.z), 2.2, l.w * 0.5 + 0.2, 1.0)
	var hx: float = -l.d * 0.5
	P.patch(4, at(t, hx + 7.0, 0), Vector2(t.basis.x.x, t.basis.x.z), 1.6, l.w * 0.4, 1.0)
	P.fence(P.pick(["plank_fence", "plank_fence", "hedge"]), at(t, hx + 0.3, l.w * 0.5), at(t, hx + 7.5, l.w * 0.5), 3.0)
	P.fence("plank_fence", at(t, hx + 0.3, -l.w * 0.5), at(t, hx + 0.3, l.w * 0.5), 3.0)
	if P.chance(0.5): P.prop("shed", on(P, t, hx + 2.6, l.w * 0.5 - 2.6, PI * 0.5, Vector3.ONE * 0.85))
	if P.chance(0.4): P.tree(P.pick(P.TREES.grass), at(t, hx + P.r.randf_range(2.0, 4.5), -l.w * 0.25), 0.5)
	if P.chance(0.35): P.prop("garden_set", on(P, t, hx + 6.6, 0, P.r.randf() * 3.0), P.pick(["white", "sky", "red", "beige"]))
	if P.chance(0.55): car(P, t, l.d * 0.5 + 1.3, P.r.randf_range(-0.2, 0.2) * l.w, 0.0)

## Windows, ivy or an old painted advert on the end wall of a row where no neighbour hides it.
static func ends(P, l: Dictionary, w: Transform3D, id: String) -> void:
	var b: AABB = P.box(id)
	var floors: int = {"row_1": 2, "row_2": 3, "row_3": 2, "row_4": 4, "row_5": 1, "shop_1": 3, "shop_2": 2, "shop_3": 5, "shop_4": 2}.get(id, 0)
	if floors == 0: return
	var half: float = 4.5 if id.begins_with("row") else 5.5
	for side in [-1.0, 1.0]:
		var hid = false
		for x in [-3.0, 3.0]:
			var p: Vector3 = w * Vector3(x, 0, side * (half + 1.2))
			hid = hid or P.in_lot(Vector2(p.x, p.z), 0.0, l)
		if hid: continue
		var kind = "end_%d" % floors
		if floors >= 2 and P.chance(0.34): kind = "end_ad%d" % (P.r.randi() % 4)
		elif floors >= 2 and P.chance(0.25): kind = "end_ivy"
		var squeeze: float = {"row_1": 0.86, "row_5": 0.72, "row_2": 0.95}.get(id, 1.0)
		P.prop(kind, Transform3D(w.basis.orthonormalized() * Basis(Vector3.UP, 0.0 if side > 0.0 else PI), w * Vector3(0, 0, side * (half + 0.01))).scaled_local(Vector3(squeeze, 1, 1)))
		P.counts["ends"] = P.counts.get("ends", 0) + 1

static func shop(P, l: Dictionary, t: Transform3D, key: String, st: Array, i: int) -> void:
	var town: bool = l.town in ["kingsford", "saltmouth"]
	var list = ["shop_1", "shop_1", "shop_2", "shop_3", "shop_4", "shop_1", "shop_3"] if l.town == "kingsford" else (["shop_1", "shop_2", "shop_4", "shop_4"] if l.town == "saltmouth" or l.region in ["grass", "fjord", "alpine"] else ["false_front"])
	if l.region == "volcanic": list = ["shop_4", "false_front"]
	var id: String = P.pick(list); var b: AABB = P.box(id)
	var s = Vector3(1, P.r.randf_range(0.96, 1.08), (l.w + 0.03) / 11.0 if town else minf(1.0, l.w / 11.0))
	var wall: String = P.pick(st[0]); var roof: String = P.pick(st[1])
	if roof == "thatch": roof = st[1][0]
	if id == "false_front": wall = P.pick(["plank_grey", "plank_white", "plank_rust", "plank_ochre", "plank_green", "plank_blue"])
	var w = house(P, t, id, l.d * 0.5 - 2.6 - b.end.x + (1.4 if id == "shop_1" or id == "shop_4" else 0.0), 0.0, P.style(wall, roof, P.pick(["green", "navy", "wine", "teal", "black", "red", "blue", "brown", "orange"])), s)
	ends(P, l, w, id)
	var sy = 5.9 if id == "false_front" else 3.13
	var sx: float = {"shop_1": 6.2, "shop_2": 6.45, "shop_3": 6.7, "shop_4": 5.7, "false_front": 6.27}[id]
	var letters = "pub" if id == "shop_2" else P.SIGNS[(i * 5 + 3) % P.SIGNS.size()] as String
	P.prop("sign_" + letters, w * Transform3D(Basis().scaled(Vector3(1, 1 if sy < 4.0 else 1.8, 1 if sy < 4.0 else 1.8)), Vector3(sx, sy / 1.0 - (0.14 if sy < 4.0 else 0.4), 0)))
	P.patch(4 if town else 1, at(t, l.d * 0.5 - 0.2, 0), Vector2(t.basis.x.x, t.basis.x.z), 2.8, l.w * 0.5 + 0.2, 1.0)
	P.patch(0, at(t, -l.d * 0.5 + 3.4, 0), Vector2(t.basis.x.x, t.basis.x.z), 3.6, l.w * 0.5, 1.0)
	if P.chance(0.5): car(P, t, -l.d * 0.5 + 3.4, P.r.randf_range(-0.2, 0.2) * l.w, PI * 0.5)
	if P.chance(0.6): car(P, t, l.d * 0.5 + 1.4, P.r.randf_range(-0.2, 0.2) * l.w, 0.0)
	if letters in ["cafe", "pub", "bakery"]:
		for k in [-2.6, 2.6]: P.prop("garden_set", on(P, t, l.d * 0.5 - 0.9, k, P.r.randf() * 3.0, Vector3.ONE * 0.9), P.pick(["red", "green", "beige"]))

static func hut(P, l: Dictionary, t: Transform3D, st: Array) -> void:
	var c = choose(P, ["stilt_hut", "stilt_hut", "adobe_b"] if l.region == "volcanic" and l.w > 13.0 else ["stilt_hut"], l.w - 0.5, l.d - 0.5)
	house(P, t, c[0], 0.0, 0.0, P.style(P.pick(st[0]), P.pick(st[1]), P.pick(["teal", "blue", "yellow", "white", "green", "red"])), Vector3.ONE * c[1], P.r.randf_range(-0.2, 0.2))
	P.patch(5, at(t, l.d * 0.5 - 2.0, 0), Vector2(t.basis.x.x, t.basis.x.z), 3.5, 2.5)
	for k in P.r.randi_range(1, 3): P.tree(P.pick(P.TREES[l.region]), at(t, P.r.randf_range(-0.5, 0.4) * l.d, (0.46 if P.chance(0.5) else -0.46) * l.w), 0.8)
	if P.chance(0.3): P.prop("boat_small", lying(P, t, l.d * 0.4, l.w * 0.4, P.r.randf() * 3.0, 0.45), P.pick(["teal", "blue", "red", "yellow"]))
	if P.chance(0.3): P.prop("beds", on(P, t, -l.d * 0.4, 0, 0.0, Vector3.ONE * 0.8))
	if P.chance(0.25): car(P, t, l.d * 0.5, l.w * 0.3, PI * 0.5)

static func cabin(P, l: Dictionary, t: Transform3D, st: Array) -> void:
	if l.region == "coast": hut(P, l, t, st); return
	var id: String = P.pick(["cabin", "cabin", "aframe"]) if l.region != "fjord" else "fjord_house"
	house(P, t, id, 0.0, 0.0, P.style(P.pick(st[0]), P.pick(st[1]), "wood"), Vector3.ONE, P.r.randf_range(-0.15, 0.15))
	P.patch(1, at(t, l.d * 0.5 - 1.0, 0), Vector2(t.basis.x.x, t.basis.x.z), 3.0, 4.0)
	if P.chance(0.7): car(P, t, l.d * 0.5 - 0.5, 1.0, PI * 0.5)

static func church(P, l: Dictionary, t: Transform3D, key: String, st: Array) -> void:
	var dry: bool = l.region in ["desert", "canyon"]
	var id = "mission" if dry else ("white_church" if l.region in ["autumn", "fjord"] else "spire_church")
	var wall: String = P.pick(["adobe_pale", "lime"]) if dry else ("plank_white" if id == "white_church" else P.pick(["brick", "lime", "stone_warm", "brick_brown"]))
	var b: AABB = P.box(id)
	house(P, t, id, l.d * 0.5 - 4.0 - b.end.x, 0.0, P.style(wall, "slate_dark" if l.region != "grass" else P.pick(["slate", "tile_red", "slate_dark"]), "brown"))
	P.patch(1, at(t, l.d * 0.5 - 1.5, 0), Vector2(t.basis.x.x, t.basis.x.z), 4.5, 2.6, 1.0)
	var n: int = 1 if l.w < 26.0 else 2
	for side in [-1.0, 1.0]:
		for k in n:
			for m in 2: P.prop("graves_s", on(P, t, l.d * 0.18 - 11.5 * m, side * (8.6 + 5.4 * k), PI * 0.5))
		for k in 3: P.tree(P.pick(P.TREES[l.region]), at(t, l.d * (0.42 - 0.4 * k), side * (l.w * 0.5 - 0.8)), 0.8)
	edges(P, l, t, "stone_wall" if l.region != "grass" or P.chance(0.5) else "hedge", 0.0)

static func school(P, l: Dictionary, t: Transform3D) -> void:
	var s: float = minf(1.0, (l.w - 2.0) / 45.0)
	house(P, t, "school", l.d * 0.5 - 14.5, l.w * 0.5 - 22.8, P.style(P.pick(["brick", "brick_yellow"]), "tile_red", "blue"), Vector3(s, 1, s))
	P.patch(7, at(t, l.d * 0.5 - 4.0, -l.w * 0.5 + 6.5), Vector2(t.basis.x.x, t.basis.x.z), 6.0, 6.0, 1.0)
	for k in 4: car(P, t, l.d * 0.5 - 1.5 - 5.2 * (k / 2), -l.w * 0.5 + 3.0 + 2.6 * (k % 3), PI * 0.5)
	P.prop("playground", on(P, t, -l.d * 0.5 + 8.5, -l.w * 0.5 + 8.0))
	P.patch(0, at(t, -2.0, -6.0), Vector2(t.basis.x.x, t.basis.x.z), 6.0, 6.0)
	for k in 6: P.tree(P.pick(P.TREES.grass), at(t, -l.d * 0.5 + 1.0 + 5.0 * k, -l.w * 0.5 + 0.8), 0.8)
	edges(P, l, t, "hedge", -l.w * 0.5 + 6.5)

static func industry(P, l: Dictionary, t: Transform3D, i: int) -> void:
	var ax = Vector2(t.basis.x.x, t.basis.x.z); var n: int = P.counts.get("ind_" + l.town, 0); P.counts["ind_" + l.town] = n + 1
	var kinds = ["market", "factory", "fuel", "warehouse", "flats_a", "hall", "warehouse", "flats_a", "silos"] if l.town == "kingsford" else ["fish_hall", "warehouse", "fuel", "silos", "fish_hall"]
	var id: String = kinds[n % kinds.size()]
	P.patch(0, at(t, 0, 0), ax, l.d * 0.5 - 0.5, l.w * 0.5 - 0.5)
	P.patch(0, at(t, l.d * 0.5 + 2.0, 0), ax, 3.5, 4.0, 1.0)
	var b: AABB = P.box(id); var s = clampf(fits(P, id, l.w - 1.0, l.d - 1.0), 0.75, 1.0)
	var st: Color = P.style(P.pick(["steel", "steel_white", "steel_green", "brick", "brick_yellow"]), P.pick(["steel", "steel_dark", "steel_red"]), P.pick(["blue", "green", "orange", "red", "teal"]))
	if id == "flats_a": st = P.style(P.pick(["brick", "brick_yellow", "grey"]), "tile_grey", P.pick(["white", "teal", "yellow"]))
	house(P, t, id, l.d * 0.5 - (12.0 if id in ["market", "warehouse", "fish_hall", "flats_a"] else 2.0) - b.end.x * s if b.size.x * s < l.d - 13.0 else -b.get_center().x * s, -b.get_center().z * s, st, Vector3(s, 1, s), 0.0, not id in ["flats_a", "market"])
	if id in ["market", "flats_a"]:
		P.patch(7, at(t, l.d * 0.5 - 5.5, 0), ax, 5.3, l.w * 0.5 - 2.0, 2.0)
		for k in int(l.w / 2.6) - 3:
			if P.chance(0.6): car(P, t, l.d * 0.5 - 3.0, -l.w * 0.5 + 4.6 + 2.6 * k, PI * 0.5)
	elif id != "fuel":
		for k in 3: P.prop("lorry", lying(P, t, l.d * 0.5 - 5.5, l.w * (-0.32 + 0.2 * k), PI * 0.5), P.pick(["white", "red", "blue", "green"]), true)
		for k in 5: P.prop("container", on(P, t, -l.d * 0.5 + 3.4, -l.w * 0.5 + 3.0 + 2.6 * k, PI * 0.5, Vector3.ONE, 0.0 if k != 2 else 0.0), P.pick(["blue", "red", "green", "orange", "grey"]), true)
	if id == "silos": house(P, t, "hall", -6.0, 8.0, st, Vector3.ONE, 0.0, true)
	for k in 5: P.tree(P.pick(["birch", "poplar", "oak_f"]), at(t, -l.d * 0.5 + 0.4, l.w * (-0.42 + 0.21 * k)), 0.7)
	for side in [-1.0, 1.0]: P.glow(P.gp(at(t, l.d * 0.4, side * l.w * 0.45), 8.0), Color(0.75, 0.85, 1.0) * 0.8, 0.8)

static func farm(P, l: Dictionary, t: Transform3D, key: String, st: Array) -> void:
	var dry: bool = l.region in ["desert", "canyon"]
	var id = "ranch" if dry else ("chalet_b" if l.region == "alpine" else ("fjord_house" if l.region == "fjord" else ("villa" if P.chance(0.2) else "farmhouse")))
	var b: AABB = P.box(id)
	var roof: String = P.pick(st[1])
	house(P, t, id, l.d * 0.5 - 6.0 - b.end.x, -b.get_center().z, P.style(P.pick(["lime", "lime", "ochre", "brick", "brick_yellow", "cream"]) if not dry and l.region == "grass" else P.pick(st[0]), roof, P.pick(P.DOORS)))
	P.patch(5 if dry else 1, at(t, -4.0, 0), Vector2(t.basis.x.x, t.basis.x.z), 14.0, l.w * 0.5 + 3.0)
	P.prop("tractor", lying(P, t, -l.d * 0.3, l.w * 0.25, P.r.randf() * TAU), P.pick(["farm_green", "red", "blue", "farm_green"]), true)
	if P.chance(0.7): P.prop("trailer", lying(P, t, -l.d * 0.34, -l.w * 0.2, P.r.randf() * TAU), P.pick(["red", "green", "orange", "blue"]), true)
	car(P, t, l.d * 0.3, l.w * 0.42, PI * 0.5)
	for k in P.r.randi_range(4, 7): P.tree(P.pick(P.TREES[l.region]), at(t, P.r.randf_range(-0.4, 0.5) * l.d, (0.52 if P.chance(0.5) else -0.52) * l.w), 0.9)
	if not dry: P.prop("beds", on(P, t, l.d * 0.5 - 3.5, -l.w * 0.32))
	fields(P, l)

## Animals, bales and a tank around a farm.
static func fields(P, l: Dictionary) -> void:
	var c = Vector2(l.pos[0], l.pos[2])
	var herds = 0; var stacks = 0
	for k in 60:
		var p: Vector2 = c + Vector2.from_angle(P.r.randf() * TAU) * P.r.randf_range(65.0, 330.0)
		if P.road_gap(p) < 12.0 or P.stream_gap(p) < 10.0 or P.in_lot(p, 12.0) or World.water_level_at(p.x, p.y) > -900.0: continue
		var n = World.normal_at(p.x, p.y, 10.0)
		if n.y < 0.965: continue
		var f: Array = P.Trees.field_at(p.x, p.y)
		var green: bool = l.region != "grass" or f[0] > 0.68
		if green and herds < 2:
			herds += 1
			var kind: String = P.pick(["cow", "cow_b", "sheep", "cow"]) if not l.region in ["fjord", "alpine"] else P.pick(["sheep", "cow_b"])
			for q in P.r.randi_range(9, 22):
				var s: Vector2 = p + Vector2(P.r.randfn(0, 16.0), P.r.randfn(0, 13.0))
				if P.road_gap(s) < 5.0 or P.stream_gap(s) < 3.0 or P.in_lot(s, 3.0): continue
				P.prop(kind, lying(P, Transform3D(Basis(), Vector3(s.x, 0, s.y)), 0, 0, P.r.randf() * TAU, 0.0))
		elif l.region == "grass" and f[0] > 0.60 and f[0] < 0.68 and stacks < 3:
			stacks += 1
			for q in 14:
				var s: Vector2 = p + Vector2(P.r.randf_range(-60, 60), P.r.randf_range(-60, 60))
				var g: Array = P.Trees.field_at(s.x, s.y)
				if absf(g[0] - f[0]) > 0.001 or g[2] < 8.0 or P.road_gap(s) < 6.0: continue
				P.prop("bale", on(P, Transform3D(Basis(), Vector3(s.x, 0, s.y)), 0, 0, P.r.randf() * TAU))

static func barn(P, l: Dictionary, t: Transform3D, st: Array, i: int) -> void:
	var dry: bool = l.region in ["desert", "canyon"]; var ax = Vector2(t.basis.x.x, t.basis.x.z)
	var long: bool = l.d > l.w
	var kinds = ["barn_a", "hall", "barn_a", "silos", "barn_b", "hall"] if l.region == "grass" else (["barn_b", "barn_b", "silos", "barn_b"] if l.region in ["autumn", "canyon", "desert"] else ["barn_a", "barn_b"])
	var id: String = kinds[i % kinds.size()]
	if l.town == "" and P.chance(0.07) and l.region == "grass": id = "greenhouse"
	var b: AABB = P.box(id)
	var wall: String = P.pick({"grass": ["brick", "lime", "plank_black", "plank_red", "steel_green", "brick_brown"], "alpine": ["chalet_dark", "chalet"], "fjord": ["plank_red", "plank_rust"], "autumn": ["plank_red", "plank_rust", "plank_red", "plank_white"]}.get(l.region, ["plank_grey", "plank_rust", "plank_grey"]))
	var roof: String = P.pick(["steel", "steel_rust", "tile_red", "steel_dark", "tile_brown", "steel_red"]) if l.region == "grass" else P.pick(["steel_rust", "steel", "steel_dark", "slate_warm"])
	var turn: float = PI * 0.5 if b.size.z > b.size.x and long and id != "silos" else 0.0
	var fx = b.size.z if turn > 0.0 else b.size.x; var fz = b.size.x if turn > 0.0 else b.size.z
	var s = clampf(minf((l.w - 1.0) / fz, (l.d - 1.0) / fx), 0.7, 1.05)
	house(P, t, id, 0.0, 0.0, P.style(wall, roof, P.pick(["white", "green", "wood", "brown"])), Vector3.ONE * s, turn, true)
	P.patch(5 if dry or l.region == "alpine" else 1, at(t, 0, 0), ax, l.d * 0.5 + 2.0, l.w * 0.5 + 1.0)
	if P.chance(0.5): P.prop("bales", on(P, t, -l.d * 0.5 + 1.0, -l.w * 0.5 - 1.5, PI * 0.5), "white", true)
	if P.chance(0.4): P.prop("tractor" if P.chance(0.5) else "trailer", lying(P, t, l.d * 0.5 + 1.0, l.w * 0.3, P.r.randf() * TAU), P.pick(["farm_green", "red", "orange", "blue"]), true)
	if l.town == "" and not dry:      # wind break
		var side = 1.0 if i % 2 else -1.0
		if not P.in_lot(at(t, 0, side * (l.w * 0.5 + 6.0)), 0.0, l):
			for k in 6: P.tree(["poplar", "spruce_a", "alder"][i % 3] if l.region == "grass" else P.TREES[l.region][0], at(t, l.d * (-0.5 + 0.2 * k), side * (l.w * 0.5 + 4.5)), 0.85)

static func harbour(P, l: Dictionary, t: Transform3D, key: String, st: Array) -> void:
	var tall: bool = l.town == "saltmouth" or l.region == "coast"
	var c = choose(P, ["harbour_a", "harbour_b", "harbour_a", "boathouse"] if tall else (["boathouse", "fjord_house", "boathouse"] if l.region != "volcanic" else ["harbour_b", "boathouse"]), l.w - 1.0, l.d - 3.0)
	var b: AABB = P.box(c[0])
	house(P, t, c[0], l.d * 0.5 - 4.0 - b.end.x * c[1], 0.0, P.style(P.pick(["plank_red", "plank_white", "plank_rust", "plank_blue"]) if c[0] == "boathouse" else P.pick(st[0]), P.pick(st[1]) if P.pick(st[1]) != "turf" else "slate", P.pick(["blue", "teal", "green", "white", "navy", "yellow"])), Vector3.ONE * c[1])
	# the shore in front
	var x: float = l.d * 0.5 - 2.0; var lv = World.NO_WATER
	while x < 110.0:
		var p = at(t, x, 0)
		lv = World.water_level_at(p.x, p.y)
		if lv > -900.0 and lv - P.gy(p.x, p.y) > (0.05 if l.town == "saltmouth" else 0.5): break
		x += 1.0
	if x >= 110.0: return
	var out_ = at(t, x + 45.0, 0)
	if World.water_level_at(out_.x, out_.y) < -900.0: return      # only a pond
	var quay: bool = l.town == "saltmouth"
	var end = x
	if quay:
		# the wall stands in the first shallow water and reaches back over the beach
		var top = lv + 1.7
		var q = Transform3D(t.basis.scaled_local(Vector3(1.3, 1, (l.w + 12.0) / 20.0)), Vector3(at(t, x + 2.5, 0).x, top, at(t, x + 2.5, 0).y))
		P.patch(1, at(t, (l.d * 0.5 + x - 5.0) * 0.5, 0), Vector2(t.basis.x.x, t.basis.x.z), (x - 5.0 - l.d * 0.5) * 0.5 + 2.0, 4.0, 1.0)
		P.prop("quay", q, "white", true); end = x + 11.8
		var n: int = P.counts.get("quays", 0); P.counts["quays"] = n + 1
		if n % 4 == 1: P.prop("port_crane", Transform3D(t.basis, q.origin), "white", true); P.glow(q.origin + Vector3(0, 30, 0), Color(1, 0.1, 0.06), 0.5)
		for k in P.r.randi_range(2, 6): P.prop("container", Transform3D(t.basis * Basis(Vector3.UP, PI * 0.5), q * Vector3(-5.5 / 1.3, 2.6 * floorf(k / 4.0), (-7.5 + 2.7 * (k % 4)))), P.pick(["blue", "red", "green", "orange", "grey"]), true)
		P.glow(q.origin + Vector3(0, 7, 0), Color(1.0, 0.8, 0.55), 0.8)
	else:
		for k in 3: P.prop("pier", Transform3D(t.basis * Basis(Vector3.UP, PI * 0.5), Vector3(at(t, x + 1.0 + 10.0 * k, 0).x, lv - 0.3, at(t, x + 1.0 + 10.0 * k, 0).y)))
		end = x + 8.0
	for k in 3:
		var side = 1.0 if k % 2 else -1.0
		var p = at(t, end + 3.0 if quay else end + 6.0 + 7.0 * k, (-6.0 + 7.0 * k) if quay else side * 4.0)
		var w = World.water_level_at(p.x, p.y)
		if w < -900.0 or w - P.gy(p.x, p.y) < (0.3 if quay else 1.0): continue
		var id: String = P.pick(["boat_fish", "boat_fish", "boat_small", "boat_sail"]) if quay else P.pick(["boat_small", "boat_sail", "boat_small", "boat_fish"])
		P.prop(id, Transform3D(t.basis * Basis(Vector3.UP, (0.0 if quay else PI * 0.5) + P.r.randf_range(-0.1, 0.1) + (PI if P.chance(0.5) else 0.0)), Vector3(p.x, w, p.y)), P.pick(["blue", "red", "teal", "white", "navy", "green", "orange"]))
