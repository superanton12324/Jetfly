class_name JetMaterials
extends RefCounted
## Builds the jet's materials once and hands them out by the slot names used in the glb files.

const DIR := "res://jet/textures/"
static var _cache := {}

static func get_material(slot: String) -> Material:
	if not _cache.has(slot):
		_cache[slot] = _make(slot)
	return _cache[slot]

## Puts materials on every mesh below a node.
static func apply(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if src:
				var mat := get_material(src.resource_name)
				if mat:
					m.set_surface_override_material(i, mat)

static func _tex(set_name: String, kind: String) -> Texture2D:
	var p := DIR + set_name + "_" + kind + ".png"
	return load(p) if ResourceLoader.exists(p) else null

static func _textured(set_name: String, flat: Color, rough := 0.45) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	var a := _tex(set_name, "albedo")
	m.albedo_texture = a
	m.albedo_color = Color.WHITE if a else flat
	m.orm_texture = _tex(set_name, "orm")
	if not m.orm_texture:
		m.roughness = rough
	m.normal_texture = _tex(set_name, "normal")
	m.normal_enabled = m.normal_texture != null
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func _shader(path: String, set_name := "", flat := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	if set_name:
		var a := _tex(set_name, "albedo")
		m.set_shader_parameter("albedo_tex", a)
		m.set_shader_parameter("tint", Color.WHITE if a else flat)
		m.set_shader_parameter("orm_tex", _tex(set_name, "orm"))
		m.set_shader_parameter("normal_tex", _tex(set_name, "normal"))
	return m

static func lamp(c: Color, energy: float, base := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * base
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

static func _make(slot: String) -> Material:
	match slot:
		"jet_fuselage", "jet_wings": return _textured(slot.trim_prefix("jet_"), Color(0.38, 0.41, 0.45))
		"jet_parts": return _textured("parts", Color(0.62, 0.63, 0.65), 0.5)
		"jet_cockpit": return _textured("cockpit", Color(0.12, 0.125, 0.135), 0.6)
		"jet_nozzle": return _shader("res://jet/nozzle.gdshader", "parts", Color(0.35, 0.33, 0.32))
		"jet_pilot": return _shader("res://jet/pilot.gdshader", "cockpit", Color(0.30, 0.32, 0.24))
		"jet_glass": return _shader("res://jet/glass.gdshader")
		"jet_glass_parked":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.035, 0.032, 0.024); g.metallic = 0.35; g.roughness = 0.06; g.metallic_specular = 0.7
			return g
		"jet_light_red": return lamp(Color(1.0, 0.04, 0.02), 2.0)
		"jet_light_green": return lamp(Color(0.02, 1.0, 0.25), 2.0)
		"jet_light_white": return _shader("res://jet/lamp.gdshader")
		"jet_hud": return _shader("res://jet/glass.gdshader")   # clear until the symbology exists
		"jet_displays": return lamp(Color(0.02, 0.05, 0.05), 0.0, 0.3)   # dark screens until the live displays exist
		"jet_strips": return lamp(Color(0.66, 0.90, 0.36), 0.0, 0.55)
		"jet_legends": return _shader("res://jet/legends.gdshader")
	return null
