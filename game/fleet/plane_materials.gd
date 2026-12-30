extends RefCounted
## Materials of the fleet. The painted skin of an aircraft lives only as long as somebody shows that aircraft.

static var _skins := {}      # id + size -> WeakRef

static func skin(id: String, small := false) -> ORMMaterial3D:
	var key := id + ("_small" if small else "")
	var r: WeakRef = _skins.get(key)
	var m: ORMMaterial3D = r.get_ref() if r else null
	if m: return m
	m = ORMMaterial3D.new()
	var p := "res://fleet/textures/" + key
	m.albedo_texture = load(p + "_albedo.png")
	m.orm_texture = load(p + "_orm.png")
	if not small:      # small = for aircraft that only stand parked, a sixteenth of the memory
		m.normal_enabled = true
		m.normal_texture = load("res://fleet/textures/%s_normal.png" % id)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_skins[key] = weakref(m)
	return m

## Compiles to the same program as a real skin, with pictures of one pixel.
static func blank() -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	var i := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(0.5, 0.5, 1.0))
	var t := ImageTexture.create_from_image(i)
	m.albedo_texture = t; m.orm_texture = t; m.normal_enabled = true; m.normal_texture = t
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func detail() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://fleet/detail.gdshader")
	return m

static func glass() -> ShaderMaterial:
	return JetMaterials.get_material("jet_glass")
