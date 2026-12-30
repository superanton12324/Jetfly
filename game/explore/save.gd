class_name ExploreSave
extends RefCounted
## Progress of explore/ in its own file. Tests set `path` (or run with Shot.active) and never touch the player's.
static var path := ""
static var _c: ConfigFile
static var _ids: Array[StringName] = []

static func _file() -> ConfigFile:
	if _c == null:
		if path == "": path = "user://test_explore.cfg" if Shot.active or OS.get_cmdline_user_args().has("--test") else "user://explore.cfg"
		_c = ConfigFile.new()
		_c.load(path)
	return _c

static func use(p: String, wipe := true) -> void:
	path = p; _c = ConfigFile.new(); _ids.clear()
	if not wipe: _c.load(p)

static func _put(section: String, key: String, v: Variant) -> void:
	_file().set_value(section, key, v)
	_file().save(path)

static func found(id: StringName) -> bool: return _file().has_section_key("found", String(id))
static func found_count() -> int: return _file().get_section_keys("found").size() if _file().has_section("found") else 0
static func found_ids() -> Array[StringName]:
	if _ids.size() != found_count():
		_ids.clear()
		for k in _file().get_section_keys("found"): _ids.append(StringName(k))
	return _ids
static func letters() -> int: return found_count() - (1 if found(&"last_stop") else 0)
static func set_found(id: StringName) -> void: _put("found", String(id), Time.get_date_string_from_system())
static func stunt(id: StringName) -> Dictionary: return _file().get_value("stunts", String(id), {})
static func set_stunt(id: StringName, d: Dictionary) -> void: _put("stunts", String(id), d)
static func stunt_count() -> int: return _file().get_section_keys("stunts").size() if _file().has_section("stunts") else 0
static func best_chain() -> Dictionary: return _file().get_value("best", "chain", {})
static func set_best_chain(d: Dictionary) -> void: _put("best", "chain", d)
static func event(id: StringName) -> Dictionary: return _file().get_value("events", String(id), {})
static func set_event(id: StringName, d: Dictionary) -> void: _put("events", String(id), d)
static func owns(id: StringName) -> bool: return id == &"livery_standard" or _file().has_section_key("rewards", String(id))
static func give(id: StringName) -> void: _put("rewards", String(id), true)
static func choice(kind: String) -> StringName: return _file().get_value("use", kind, {"livery": &"livery_standard", "smoke": &"smoke_white"}.get(kind, &""))
static func choose(kind: String, id: StringName) -> void: _put("use", kind, id)
static func toy(id: StringName) -> bool: return owns(id) and _file().get_value("toys", String(id), id != &"geese_wing")
static func set_toy(id: StringName, on: bool) -> void: _put("toys", String(id), on)
