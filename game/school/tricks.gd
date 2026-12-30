extends Node3D
## Borrowed toys for the lesson about them: purple smoke and a horn, whether or not the pupil owns any. Works like explore/rewards.gd does in free roam.
const Save := preload("res://explore/save.gd")
var g: Node3D
var smoking := false
var horns := 0
var allowed := false
var _trail: VfxRibbon

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trail = VfxRibbon.new(700, 9.0, {"albedo": Vector3(0.46, 0.13, 0.36), "opacity": 0.85, "life": 26.0, "width0": 0.7, "width1": 13.0, "spread_time": 12.0, "lump": 7.0, "erosion": 0.45, "near_fade": 9.0, "sway": 3.0})
	add_child(_trail)

func reset() -> void:
	smoking = false; horns = 0; allowed = false; _trail.clear()

func smoke() -> void: smoking = not smoking; g.sound("click", -4.0)
func horn() -> void:
	horns += 1
	var e := get_tree().get_first_node_in_group("explore")
	if e: e.sound("x_horn", -2.0)

func tick(dt: float, st: JetState) -> void:
	if allowed and not g.manual:
		var pad: bool = g.pad()
		if Input.is_action_just_pressed("flare") or pad and Input.is_action_just_pressed("fire"): smoke()
		if Input.is_action_just_pressed("weapon_next") or pad and Input.is_action_just_pressed("missile"): horn()
	if smoking and not st.crashed and not st.on_ground: _trail.push(st.position + st.basis * Vector3(0, 0, 8.0), 1.0, dt)
	else: _trail.cut(dt)
