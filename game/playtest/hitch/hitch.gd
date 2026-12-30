extends Node
## Finds freezes: runs the whole game and prints every frame over 120 ms with what the engine was doing.
##   tools/gd run res://playtest/hitch/hitch.tscn -- --shot=shots/x.png --wait=100000 --quit=30 --mode=challenge:ring_alps
##   --then=challenge:ring_alps starts that from the menu after 6 seconds, as a player does (use --mode=menu)
var _last := 0
var _then := 6.0
var _mon := {}
var _all: Array[Node] = []
var _seen := {}
const WATCH := {
	"pipe_canvas": Performance.PIPELINE_COMPILATIONS_CANVAS, "pipe_mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"pipe_surface": Performance.PIPELINE_COMPILATIONS_SURFACE, "pipe_draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"pipe_spec": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION, "nodes": Performance.OBJECT_NODE_COUNT,
	"objects": Performance.OBJECT_COUNT, "vram": Performance.RENDER_VIDEO_MEM_USED,
	"tex": Performance.RENDER_TEXTURE_MEM_USED, "buf": Performance.RENDER_BUFFER_MEM_USED,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	add_child(load("res://main/main.tscn").instantiate())
	RenderingServer.frame_pre_draw.connect(func(): _mark("pre_draw"))
	RenderingServer.frame_post_draw.connect(func(): _mark("post_draw"))

var _at := {}
func _mark(k: String) -> void:
	_at[k] = Time.get_ticks_usec()

func _process(d: float) -> void:
	if _then > 0.0 and Shot.args.has("then") and Engine.get_process_frames() > 120:
		_then -= minf(d, 0.1)
		if _then <= 0.0:
			print("THEN ", Shot.args.then)
			if Shot.args.then == "free": Game.start_free_roam(&"runway")
			else: Game.start_challenge(StringName(Shot.args.then.get_slice(":", 1)))
	var now := Time.get_ticks_usec()
	var made: float = Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) - _mon.get("pipe_surface", 0.0)
	if _last and (now - _last > 120000 or made > 0.0):
		var s := "HITCH frame %d at %.1f s: %d ms (to pre_draw %d, draw %d, after %d)" % [Engine.get_process_frames(), now / 1e6, (now - _last) / 1000,
			(_at.get("pre_draw", 0) - _last) / 1000, (_at.get("post_draw", 0) - _at.get("pre_draw", 0)) / 1000, (now - _at.get("post_draw", 0)) / 1000]
		for k: String in WATCH:
			var v := Performance.get_monitor(WATCH[k])
			if v != _mon.get(k, v):
				s += "  %s %+d" % [k, v - _mon[k]]
		var cam := get_viewport().get_camera_3d()
		print(s, "  camera ", cam.global_position.round() if cam else Vector3.ZERO)
		if Engine.get_process_frames() > 5:
			var said := {}
			for n: Node in find_children("*", "VisualInstance3D", true, false):
				if n.is_visible_in_tree() and not _seen.has(n):
					var m: Material = n.material_override if n is GeometryInstance3D else null
					var o: Node = n
					while o and not o.get_script(): o = o.get_parent()
					var line := "   new: %s  %s  by %s" % [n.get_class(), (m.shader.resource_path if m is ShaderMaterial and m.shader else str(m)), o.get_script().resource_path if o else "?"]
					if not said.has(line): print(line)
					said[line] = true
	for k: String in WATCH:
		_mon[k] = Performance.get_monitor(WATCH[k])
	if Engine.get_process_frames() % 60 == 1:
		_all = find_children("*", "VisualInstance3D", true, false)
	_seen = {}
	for n: Node in _all:
		if is_instance_valid(n) and n.is_visible_in_tree():
			_seen[n] = true
	if _marks.is_empty() or made > 0.0 or Engine.get_process_frames() % 3 == 0:
		var fresh := {}
		for n: Node in find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree(): fresh[n] = _sign(n)
		if made > 0.0 and Engine.get_process_frames() > 5:
			for n: Node in fresh:
				if _marks.has(n) and _marks[n] != fresh[n]: print("   changed: ", n.get_path(), "  ", _marks[n], " -> ", fresh[n])
		_marks = fresh
	_last = now

var _marks := {}
## What decides which graphics program a node needs.
func _sign(n: GeometryInstance3D) -> String:
	var mesh: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null
	var t := "%d %s %.2f" % [n.cast_shadow, n.material_override, n.transparency]
	if mesh:
		t += " surfaces %d" % mesh.get_surface_count()
		if n is MeshInstance3D:
			for i in mesh.get_surface_count(): t += " %s" % n.get_active_material(i)
	return t + " mirrored %s" % (n.global_basis.determinant() < 0.0)
