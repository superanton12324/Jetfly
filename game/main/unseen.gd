extends Node
## Rests the world while nobody can see the window (covered or minimised). Nothing is drawn then, but the graphics work the
## world orders every frame would pile up: the app ran out of graphics memory after 53 minutes in the background (30 Dec 2026).
const SLOW := 10
var world: Array[Node] = []
var _modes := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_dt: float) -> void: show_world(DisplayServer.window_can_draw())

func show_world(seen: bool) -> void:
	if seen == _modes.is_empty(): return
	if seen:
		for n: Node in _modes: n.process_mode = _modes[n]
		_modes.clear()
	else:
		for n in world:
			_modes[n] = n.process_mode
			n.process_mode = Node.PROCESS_MODE_DISABLED
	Engine.max_fps = 0 if seen else SLOW
