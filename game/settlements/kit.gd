extends RefCounted
## Shared by settlements.gd, placer.gd and the test sheets: models, colours, materials.
const DIR := "res://settlements/"
enum L { STONE, DAM, CORR, PLASTER, TILES, SLATE, PAINT, BRICK, PLANK, LOG, THATCH, ROCK, GALV, GRAVEL, ROAD, CARVED }
# name -> [sRGB colour, texture layer]; the order gives the index
const WALLS := {
	"lime": ["ddd8ca", L.PLASTER], "cream": ["d6c7a2", L.PLASTER], "ochre": ["c39a56", L.PLASTER], "rose": ["c49a84", L.PLASTER], "sage": ["a3ab90", L.PLASTER], "grey": ["a9a8a2", L.PLASTER], "blue": ["93a6b0", L.PLASTER],
	"brick": ["94523d", L.BRICK], "brick_dark": ["6e4236", L.BRICK], "brick_yellow": ["b3966a", L.BRICK], "brick_brown": ["80594a", L.BRICK], "brick_white": ["cfc9bd", L.BRICK],
	"plank_black": ["33322f", L.PLANK], "plank_grey": ["837d73", L.PLANK], "plank_red": ["7e2c22", L.PLANK], "plank_rust": ["8c3b28", L.PLANK], "plank_white": ["dad7cd", L.PLANK], "plank_ochre": ["c0954a", L.PLANK], "plank_green": ["5b6b57", L.PLANK], "plank_blue": ["5f7787", L.PLANK],
	"chalet_dark": ["5e3f28", L.PLANK], "chalet": ["7d5736", L.PLANK], "chalet_light": ["9a7148", L.PLANK],
	"adobe": ["b98d64", L.PLASTER], "adobe_pink": ["c08c70", L.PLASTER], "adobe_pale": ["cdb594", L.PLASTER], "adobe_red": ["a5694a", L.PLASTER],
	"stone": ["938b7e", L.STONE], "stone_warm": ["a8977c", L.STONE], "log": ["8a5f3a", L.LOG], "bamboo": ["a88a5c", L.PLANK], "teal": ["6fa09a", L.PLANK], "coral": ["c77f63", L.PLANK], "steel": ["98a19f", L.CORR], "steel_green": ["66786a", L.CORR], "steel_white": ["c4c4bc", L.CORR], "concrete": ["a8a69f", L.DAM],
}
const ROOFS := {
	"tile_red": ["94492f", L.TILES], "tile_orange": ["a85c38", L.TILES], "tile_brown": ["6d4334", L.TILES], "tile_black": ["3d3b3a", L.TILES], "tile_grey": ["6a6765", L.TILES],
	"slate": ["4d5257", L.SLATE], "slate_dark": ["383b3e", L.SLATE], "slate_warm": ["5c544d", L.SLATE], "shingle_green": ["4c5747", L.SLATE], "shingle_red": ["6b3b30", L.SLATE], "thatch": ["8a7350", L.THATCH],
	"steel": ["9aa0a0", L.CORR], "steel_rust": ["8a6a55", L.CORR], "steel_red": ["7c3b2f", L.CORR], "steel_dark": ["4a4f50", L.CORR], "turf": ["56632f", L.THATCH], "steel_blue": ["5b7480", L.CORR],
}
const ACCENTS := {
	"white": ["d8d6cf"], "silver": ["9a9da0"], "black": ["1a1c1e"], "grey": ["55595c"], "red": ["8c1f1a"], "blue": ["234a78"], "navy": ["1d2b40"], "green": ["2f5241"], "teal": ["2f6d70"], "yellow": ["c79a2b"], "orange": ["b5561f"], "brown": ["55392a"], "beige": ["b3a68a"], "wine": ["5a1f26"], "sky": ["6d9bb5"], "farm_green": ["2e6a2c"], "wood": ["7a5b3c"], "leaf": ["3b4a22"], "leaf_dark": ["26331d"], "leaf_gold": ["8a6a1f"], "leaf_red": ["7a3318"],
}
var mats := {}
var _mesh := {}
var _meta := {}

static func col(e: Array) -> Vector4:
	var c := Color(e[0]).srgb_to_linear()
	return Vector4(c.r, c.g, c.b, e[1] if e.size() > 1 else 0.0)

static func table(d: Dictionary, n: int) -> PackedVector4Array:
	var a := PackedVector4Array()
	a.resize(n)
	var i := 0
	for k in d: a[i] = col(d[k]); i += 1
	return a

func _init() -> void:
	var tex := "res://landmarks/tex/"
	for id in ["building", "vehicle", "far", "glow", "glow_moving", "pool", "wire", "patch"]:
		mats[id] = mat(id)
	for id in mats: mats[id].set_shader_parameter("tex_macro", load(tex + "macro.res"))

func mat(id: String) -> ShaderMaterial:
	var tex := "res://landmarks/tex/"
	var m := ShaderMaterial.new()
	m.shader = load(DIR + id + ".gdshader")
	m.set_shader_parameter("tex_macro", load(tex + "macro.res"))
	if id in ["building", "vehicle", "patch"]:
		m.set_shader_parameter("tex_albedo", load(tex + "albedo.res"))
	if id in ["building", "vehicle"]:
		m.set_shader_parameter("tex_normal", load(tex + "normal.res"))
	if id in ["building", "vehicle", "far"]:
		m.set_shader_parameter("wall_pal", table(WALLS, 40))
		m.set_shader_parameter("roof_pal", table(ROOFS, 20))
		m.set_shader_parameter("accent_pal", table(ACCENTS, 24))
	return m

## [main mesh, detail mesh]; the second may be null.
func meshes(id: String) -> Array:
	if not _mesh.has(id):
		var out := [null, null]
		var n: Node = load(DIR + "models/%s.glb" % id).instantiate()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			out[1 if m.name.contains("_detail") else 0] = m.mesh
		n.free()
		if out[0] == null: out = [out[1], null]
		_mesh[id] = out
	return _mesh[id]

func meta(id: String) -> Dictionary:
	if not _meta.has(id):
		_meta[id] = JSON.parse_string(FileAccess.get_file_as_string(DIR + "models/meta/%s.json" % id))
	return _meta[id]
