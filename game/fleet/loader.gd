extends RefCounted
## Reads the files of one aircraft in the background, so that nothing stands still when it appears. Keep the loader as long as the
## aircraft may be needed: it holds the files in memory.
var id: StringName
var kept: Array[Resource] = []
var _paths: Array[String] = []

func _init(plane: StringName) -> void:
	id = plane
	for p in files(plane):
		if ResourceLoader.has_cached(p): kept.append(load(p))
		else:
			ResourceLoader.load_threaded_request(p)
			_paths.append(p)

static func files(plane: StringName) -> Array[String]:
	if plane == Fleet.DEFAULT: return ["res://jet/jet_visual.tscn"]
	return ["res://fleet/models/%s.glb" % plane, "res://fleet/textures/%s_albedo.png" % plane, "res://fleet/textures/%s_normal.png" % plane, "res://fleet/textures/%s_orm.png" % plane]

func ready() -> bool:
	while not _paths.is_empty():
		var p: String = _paths.back()
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
		kept.append(ResourceLoader.load_threaded_get(p))
		_paths.pop_back()
	return true
