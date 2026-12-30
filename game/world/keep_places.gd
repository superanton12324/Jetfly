extends SceneTree
## Tells landmarks that its places still fit after land.py (the ground at landmarks never changes): writes the new map key.
##   tools/gd script res://world/keep_places.gd
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var path := "res://landmarks/placement.json"
	var t := FileAccess.get_file_as_string(path)
	var old: String = JSON.parse_string(t).key
	var now: String = load("res://landmarks/placer.gd").map_key(root.get_node("World"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(t.replace("\"key\": \"%s\"" % old, "\"key\": \"%s\"" % now))
	print("key ", old, " -> ", now)
	quit()
