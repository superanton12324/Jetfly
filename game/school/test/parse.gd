extends SceneTree
## Loads every script of the school once: tools/gd script res://school/test/parse.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var bad := 0
	for d in ["", "ui/"]:
		for f in DirAccess.get_files_at("res://school/" + d):
			if f.ends_with(".gd"):
				var s: GDScript = load("res://school/" + d + f)
				if s == null or not s.can_instantiate(): bad += 1; print("BAD ", d, f)
	print("PARSE bad=", bad)
	quit(bad)
