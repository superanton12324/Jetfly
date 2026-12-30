class_name ChallengeProgress
extends RefCounted
## Best results, medals and best-run recordings, kept in user://progress.cfg and user://ghosts/.
## Menu: best(id) -> {value, medal, tries, splits} or {}, medal(id), is_unlocked(id), unlock_text(id), medal_counts().
const Catalog := preload("res://challenges/catalog.gd")
## Finished runs (any medal or none) needed before a challenge of that difficulty opens.
const NEED := {1: 0, 2: 1, 3: 3}

static var path := "user://progress.cfg"
static var ghost_dir := "user://ghosts/"
static var _cfg: ConfigFile

static func _file() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(path)
	return _cfg

static func best(id: StringName) -> Dictionary:
	return _file().get_value("best", String(id), {})

static func medal(id: StringName) -> String:
	return best(id).get("medal", "none")

static func finished_count() -> int:
	var n := 0
	for c in Catalog.all():
		if not best(c.id).is_empty():
			n += 1
	return n

static func medal_counts() -> Dictionary:
	var r := {"gold": 0, "silver": 0, "bronze": 0}
	for c in Catalog.all():
		var m := medal(c.id)
		if r.has(m):
			r[m] += 1
	return r

static func is_unlocked(id: StringName) -> bool:
	var c := Catalog.find(id)
	return not c.is_empty() and (not best(id).is_empty() or finished_count() >= NEED[int(c.difficulty)])

static func unlock_text(id: StringName) -> String:
	if is_unlocked(id):
		return ""
	var left: int = NEED[int(Catalog.find(id).difficulty)] - finished_count()
	return "Complete %d more challenge%s" % [left, "" if left == 1 else "s"]

## Stores a finished run. Returns true when it is a new best.
static func record(id: StringName, value: float, medal_: String, splits: Array) -> bool:
	var c := Catalog.find(id)
	var old := best(id)
	var is_best: bool = old.is_empty() or Catalog.better(c, value, old.value)
	var e := old.duplicate()
	e.tries = int(old.get("tries", 0)) + 1
	if is_best:
		e.value = value
		e.splits = splits
	if Catalog.MEDAL_RANK[medal_] >= Catalog.MEDAL_RANK[old.get("medal", "none")]:
		e.medal = medal_
	_file().set_value("best", String(id), e)
	_file().save(path)
	return is_best

static func save_ghost(id: StringName, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ghost_dir)
	var f := FileAccess.open(ghost_dir + String(id) + ".bin", FileAccess.WRITE)
	if f:
		f.store_var(data)

static func load_ghost(id: StringName) -> Dictionary:
	var f := FileAccess.open(ghost_dir + String(id) + ".bin", FileAccess.READ)
	var d: Variant = f.get_var() if f else null
	return d if d is Dictionary else {}
