class_name SchoolSave
extends RefCounted
## Progress and settings of the flight school in their own file. Tests set `path` (or run with Shot.active) and never touch the player's.
static var path := ""
static var _c: ConfigFile

static func _file() -> ConfigFile:
	if _c == null:
		if path == "": path = "user://test_school.cfg" if Shot.active or OS.get_cmdline_user_args().has("--test") else "user://school.cfg"
		_c = ConfigFile.new()
		_c.load(path)
	return _c

static func use(p: String, wipe := true) -> void:
	path = p; _c = ConfigFile.new()
	if not wipe: _c.load(p)

static func _put(section: String, key: String, v: Variant) -> void:
	_file().set_value(section, key, v)
	_file().save(path)

## Best result of a lesson: {rank 0..3, score, tries} or {}.
static func lesson(id: StringName) -> Dictionary: return _file().get_value("lessons", String(id), {})
static func passed(id: StringName) -> bool: return int(lesson(id).get("rank", 0)) > 0
static func started() -> bool: return _file().has_section("lessons") or _file().get_value("state", "started", false)
static func set_started() -> void:
	if not started(): _put("state", "started", true)

## Keeps the best result. Returns true when this one is better than the old.
static func record(id: StringName, rank: int, score: int) -> bool:
	var old := lesson(id)
	var better: bool = old.is_empty() or score > int(old.score)
	_put("lessons", String(id), {"rank": maxi(rank, int(old.get("rank", 0))), "score": maxi(score, int(old.get("score", 0))), "tries": int(old.get("tries", 0)) + 1})
	return better

static func option(key: String) -> Variant: return _file().get_value("options", key, {"subtitles": true, "voice": 0.8, "pace": 1.0}[key])
static func set_option(key: String, v: Variant) -> void: _put("options", key, v)

## Which lines of a group have been used, so that the next session goes on where this one stopped.
static func used(group: String) -> Array: return _file().get_value("lines", group, [])
static func set_used(group: String, a: Array) -> void: _file().set_value("lines", group, a)
static func flush() -> void: _file().save(path)
