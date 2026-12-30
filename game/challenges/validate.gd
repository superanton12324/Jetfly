extends SceneTree
## Checks every course on the maps as they are now:
##   tools/gd script res://challenges/validate.gd                  build from the hints and check
##   tools/gd script res://challenges/validate.gd -- --bake        also fly them and write courses.json
##   options: --only=ring_base,arches   --fly (test flights without writing)   --plan (print ring positions)
## Exit code 1 when a course has a problem.
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	await process_frame
	var bad: int = await load("res://challenges/test/validate_run.gd").new().run(self)
	quit(1 if bad else 0)
