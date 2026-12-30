extends RefCounted
## Decides where everything stands: reads World.land, returns plain arrays (see _init). settlements/bake.gd saves them, settlements.gd draws them.
## Local frame of a lot: x towards the street, z along it. Models have their front at +x.
const Kit := preload("res://settlements/kit.gd")
const Trees := preload("res://vegetation/tree_query.gd")
const CELL := 448.0
const FAR_CELL := 2048.0
# region -> walls, roofs, doors. A name can stand several times to make it common.
const STYLE := {
	"kingsford": [["brick", "brick", "brick", "brick_dark", "brick_brown", "brick_yellow", "brick_white", "lime", "cream", "ochre", "grey", "rose"], ["tile_red", "tile_red", "tile_orange", "tile_brown", "tile_brown", "tile_black", "tile_grey", "slate", "slate_dark"]],
	"saltmouth": [["lime", "lime", "blue", "cream", "rose", "ochre", "sage", "brick_white", "plank_white", "plank_blue", "brick"], ["tile_orange", "tile_red", "slate", "slate", "slate_dark", "tile_black", "tile_brown"]],
	"grass": [["lime", "lime", "cream", "ochre", "brick", "brick", "brick_yellow", "brick_brown", "plank_black", "plank_red", "rose", "stone_warm"], ["tile_red", "tile_red", "tile_orange", "tile_brown", "thatch", "thatch", "tile_black", "slate"]],
	"alpine": [["chalet_dark", "chalet", "chalet", "chalet_light", "chalet_dark", "lime"], ["slate_warm", "slate_warm", "slate_dark", "slate", "tile_brown"]],
	"fjord": [["plank_red", "plank_red", "plank_rust", "plank_white", "plank_white", "plank_ochre", "plank_grey", "plank_blue"], ["slate_dark", "slate", "slate", "turf", "turf", "tile_black", "steel_dark"]],
	"autumn": [["plank_white", "plank_white", "plank_grey", "plank_red", "plank_blue", "plank_green", "plank_ochre", "log"], ["slate_warm", "slate_dark", "shingle_green", "shingle_red", "slate"]],
	"desert": [["adobe", "adobe", "adobe_pale", "adobe_pink", "adobe_red", "lime"], ["steel_rust", "steel", "tile_orange", "slate_warm"]],
	"canyon": [["adobe_red", "adobe", "adobe_pink", "stone_warm", "plank_grey", "adobe_pale", "log"], ["steel_rust", "steel_rust", "steel_red", "slate_warm", "tile_orange"]],
	"coast": [["bamboo", "bamboo", "teal", "coral", "plank_white", "plank_blue"], ["thatch", "thatch", "thatch", "steel_blue"]],
	"volcanic": [["lime", "coral", "teal", "sage", "plank_blue", "ochre", "bamboo", "plank_green"], ["steel_red", "steel_rust", "steel", "thatch", "thatch", "steel_blue"]],
}
const HOMES := {
	"kingsford": ["villa", "villa", "cottage", "cottage_pv", "gable_house", "angle_house", "modern", "bungalow", "bungalow"], "saltmouth": ["villa", "cottage", "gable_house", "cottage_pv", "harbour_b", "bungalow"],
	"grass": ["cottage", "cottage", "bungalow", "villa", "gable_house", "cottage_pv", "angle_house"], "alpine": ["chalet_a", "chalet_a", "chalet_b"], "fjord": ["fjord_house", "fjord_house", "gable_house", "cottage"],
	"autumn": ["fjord_house", "gable_house", "villa", "cottage", "bungalow"], "desert": ["adobe_a", "adobe_b", "adobe_a", "ranch"], "canyon": ["adobe_a", "adobe_b", "ranch", "ranch"], "coast": ["stilt_hut"], "volcanic": ["stilt_hut", "stilt_hut", "ranch", "harbour_b"],
}
const TREES := {   # vegetation's kinds, see species.json
	"grass": ["oak_f", "birch", "fruit", "fruit", "fruit", "beech", "scots", "poplar", "bush"], "alpine": ["spruce_b", "birch", "fruit", "larch"], "fjord": ["birch", "birch", "spruce_b", "alder"], "autumn": ["maple_red", "birch_gold", "oak_orange", "spruce_b"],
	"desert": ["palm_b", "cactus", "joshua", "sage"], "canyon": ["oak_f", "sage", "joshua", "cactus"], "coast": ["palm_a", "palm_b", "palm_b", "jungle_b"], "volcanic": ["palm_a", "palm_b", "jungle_a", "jungle_b"],
}
const CARS := ["car_a", "car_a", "car_b", "car_b", "van", "pickup"]
const CAR_COLS := ["white", "white", "silver", "silver", "grey", "grey", "black", "black", "red", "blue", "navy", "green", "beige", "wine", "sky"]
const DOORS := ["white", "green", "teal", "navy", "wine", "brown", "black", "blue", "red", "grey", "wood", "yellow"]
const SIGNS := ["bakery", "books", "cafe", "pharmacy", "flowers", "toys", "bikes", "hotel", "bank", "grocer", "gallery"]

var K: Kit
var land: Dictionary
var out := {}
var r := RandomNumberGenerator.new()
var wall_i := {}; var roof_i := {}; var acc_i := {}
var _box := {}                 # model -> AABB
var _lots := {}                # 64 m grid of lots
var _roads := {}               # 32 m grid of road points: [x, z, dir x, dir z, half width, kind]
var _taken: Array = []         # circles of free sites already used: Vector3(x, z, radius)
var species := {}
var counts := {}

func _init(kit: Kit, l: Dictionary) -> void:
	K = kit; land = l
	# inst: cell -> model -> floats (12 transform, 4 custom). far, glow, pool, trees: the same by kind. solid: cell -> [centre 3, size 3, yaw].
	out = {"inst": {}, "far": {}, "glow": {}, "pool": {}, "trees": {}, "solid": {}, "patch": {}, "wire": {}, "bridge": {}, "path": PackedFloat32Array(), "cars": {}}
	var i := 0
	for k in Kit.WALLS: wall_i[k] = i; i += 1
	i = 0
	for k in Kit.ROOFS: roof_i[k] = i; i += 1
	i = 0
	for k in Kit.ACCENTS: acc_i[k] = i; i += 1
	var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://vegetation/data/species.json"))
	for k in sp.species.size(): species[sp.species[k].name] = k

# ---- helpers
func gy(x: float, z: float) -> float: return World.height_at(x, z)
func gp(p: Vector2, up := 0.0) -> Vector3: return Vector3(p.x, World.height_at(p.x, p.y) + up, p.y)
func pick(a: Array) -> Variant: return a[r.randi() % a.size()]
func chance(p: float) -> bool: return r.randf() < p

func box(id: String) -> AABB:
	if not _box.has(id):
		var b: AABB = K.meshes(id)[0].get_aabb()
		if K.meshes(id)[1]: b = b.merge(K.meshes(id)[1].get_aabb())
		_box[id] = b
	return _box[id]

func _push(where: Dictionary, size: float, id: Variant, t: Transform3D, c: Color) -> void:
	var cell := Vector2i(floori(t.origin.x / size), floori(t.origin.z / size))
	if not where.has(cell): where[cell] = {}
	if not where[cell].has(id): where[cell][id] = PackedFloat32Array()
	var b := t.basis; var o := t.origin
	# packed arrays inside a dictionary are values: take, change, put back
	var a: PackedFloat32Array = where[cell][id]
	where[cell].erase(id)
	a.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, c.a])
	where[cell][id] = a
	counts[id] = counts.get(id, 0) + 1

func style(wall := "lime", roof := "tile_red", acc := "white") -> Color:
	return Color(wall_i[wall], roof_i[roof], acc_i[acc], r.randf())

func prop(id: String, t: Transform3D, acc := "white", hit := false) -> void:
	_push(out.inst, CELL, id, t, Color(0, 0, acc_i[acc], r.randf()))
	if hit: _solids(id, t)

func _solids(id: String, t: Transform3D) -> void:
	var cell := Vector2i(floori(t.origin.x / 1024.0), floori(t.origin.z / 1024.0))
	if not out.solid.has(cell): out.solid[cell] = []
	var s := t.basis.get_scale(); var yaw := t.basis.orthonormalized().get_euler().y
	for b: Array in K.meta(id).get("solids", []):
		var c: Vector3 = t * Vector3(b[0][0], b[0][1], b[0][2])
		var turned := absf(sin(deg_to_rad(b[2]))) > 0.7
		var sz := Vector3(b[1][0] * (s.z if turned else s.x), b[1][1] * s.y, b[1][2] * (s.x if turned else s.z))
		out.solid[cell].append([c.x, c.y, c.z, sz.x, sz.y, sz.z, yaw + deg_to_rad(b[2])])

## A building with its far shape, collision and the light of a few windows.
func building(id: String, t: Transform3D, st: Color, blind := false) -> void:
	_push(out.inst, CELL, id, t, st)
	_solids(id, t)
	var s := t.basis.get_scale()
	for f: Array in K.meta(id).get("far", []):
		var turn := Basis(Vector3.UP, deg_to_rad(f[2])); var turned := absf(sin(deg_to_rad(f[2]))) > 0.7
		var w: float = f[3] * (s.z if turned else s.x); var l: float = f[4] * (s.x if turned else s.z)
		var b := (t.basis.orthonormalized() * turn).scaled_local(Vector3(w, f[5], l))
		_push(out.far, FAR_CELL, int(f[7]), Transform3D(b, t * Vector3(f[0], 0, f[1])), Color(st.r + (64 if blind else 0), st.g, (f[5] + f[6]) / f[5], st.a))
	if not blind:
		var b := box(id)
		for k in (2 if b.size.z > 15.0 else 1):
			if chance(0.6): glow(t * Vector3((1 if chance(0.6) else -1) * b.size.x * 0.52, 1.8 + 2.9 * floorf(r.randf() * maxf(1.0, b.end.y / 6.0)), r.randf_range(-0.35, 0.35) * b.size.z), Color(1.0, r.randf_range(0.52, 0.74), r.randf_range(0.22, 0.42)) * 0.5, -0.55)

func glow(p: Vector3, c: Color, size: float) -> void:
	_push(out.glow, FAR_CELL, 0, Transform3D(Basis(), p), Color(c.r, c.g, c.b, size))

func tree(kind: String, p: Vector2, size := 1.0, tint := Vector3.ONE) -> void:
	if not species.has(kind): return
	var s := size * r.randf_range(0.8, 1.15); var v := r.randf_range(0.86, 1.12)
	var q := (tint * v * 100.0).clamp(Vector3.ZERO, Vector3.ONE * 250.0).floor()
	_push(out.trees, 1024.0, species[kind], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.92, 1.1), s)), gp(p, -0.1)), Color(q.x + q.y * 256.0 + q.z * 65536.0, 0, 1, species[kind]))

## A run of fence or hedge from a to b. unit = length of the model along z; hedges are stretched, others repeated.
func fence(id: String, a: Vector2, b: Vector2, unit: float) -> void:
	var l := a.distance_to(b)
	if l < 0.8: return
	var n := maxi(1, roundi(l / (4.0 if id == "hedge" else unit)))
	if id == "hedge":      # as few pieces as the ground allows
		for k in range(1, n):
			var even := true
			for i in k:
				var u := gp(a.lerp(b, float(i) / k)); var v := gp(a.lerp(b, float(i + 1) / k))
				for q in [0.25, 0.5, 0.75]:
					var m := u.lerp(v, q); even = even and absf(m.y - gy(m.x, m.z)) < 0.16
			if even: n = k; break
	for i in n:
		var p := gp(a.lerp(b, float(i) / n)); var q := gp(a.lerp(b, float(i + 1) / n))
		var z := q - p; var flat := Vector3(z.x, 0, z.z).normalized()
		# sheared, so that posts stay upright on slopes
		prop(id, Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP * (r.randf_range(0.85, 1.1) if id == "hedge" else 1.0), z / unit), (p + q) * 0.5))

## Rectangle on the ground: middle, x axis, half size. layer: later ones lie on top.
func patch(kind: int, c: Vector2, ax: Vector2, hx: float, hz: float, layer := 0.0) -> void:
	var cell := Vector2i(floori(c.x / 1024.0), floori(c.y / 1024.0))
	if not out.patch.has(cell): out.patch[cell] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var P: Array = out.patch[cell]
	var az := Vector2(-ax.y, ax.x); var nx := maxi(1, ceili(hx / 2.5)); var nz := maxi(1, ceili(hz / 2.5)); var base: int = P[0].size()
	var o := Vector2(cell) * 1024.0; var seed_ := r.randf()
	for j in nz + 1:
		for i in nx + 1:
			var u := Vector2((2.0 * i / nx - 1.0) * hx, (2.0 * j / nz - 1.0) * hz); var p := c + ax * u.x + az * u.y
			P[0].append(Vector3(p.x - o.x, gy(p.x, p.y) + 0.07 + 0.03 * layer, p.y - o.y)); P[1].append(World.normal_at(p.x, p.y, 5.0)); P[2].append(u); P[3].append(Vector2(hx, hz)); P[4].append(Color(kind / 8.0, seed_, layer / 4.0))
	for j in nz:
		for i in nx:
			var a := base + j * (nx + 1) + i; var b := a + nx + 1
			P[5].append_array([a, a + 1, b, a + 1, b + 1, b])

func road_gap(p: Vector2) -> float:
	var c := Trees._tap(World.land_a, p.x / World.SIZE + 0.5, p.y / World.SIZE + 0.5, false)
	return 99.0 if c.r > 0.98 else c.r * 64.0 - c.g * 16.0
func stream_gap(p: Vector2) -> float:
	var c := Trees._tap(World.land_a, p.x / World.SIZE + 0.5, p.y / World.SIZE + 0.5, false)
	return 99.0 if c.b > 0.98 else c.b * 64.0 - c.a * 16.0

func lots_near(p: Vector2, d: float) -> Array:
	var a := []
	var c := Vector2i(floori(p.x / 64.0), floori(p.y / 64.0)); var n := ceili(d / 64.0)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			for l: Dictionary in _lots.get(c + Vector2i(i, j), []):
				if Vector2(l.pos[0], l.pos[2]).distance_to(p) < d: a.append(l)
	return a

func in_lot(p: Vector2, margin: float, but: Variant = null) -> bool:
	for l: Dictionary in lots_near(p, 45.0):
		if l == but: continue
		var f := Vector2(-sin(l.yaw), -cos(l.yaw)); var q := p - Vector2(l.pos[0], l.pos[2])
		if absf(q.dot(f)) < l.d * 0.5 + margin and absf(q.dot(f.orthogonal())) < l.w * 0.5 + margin: return true
	return false

# ---- everything
func build() -> Dictionary:
	if land.is_empty(): return out
	for l: Dictionary in land.lots:
		var c := Vector2i(floori(l.pos[0] / 64.0), floori(l.pos[2] / 64.0))
		if not _lots.has(c): _lots[c] = []
		_lots[c].append(l)
	for i in land.lots.size():
		r.seed = 1000 + i * 7919
		_lot(land.lots[i], i)
	load("res://settlements/roads.gd").all(self)
	return out

const T := preload("res://settlements/layout.gd")
func _lot(l: Dictionary, i: int) -> void: T.lot(self, l, i)
