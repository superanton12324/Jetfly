extends Node3D
## The picture behind the menu: the jet in the hero hangar, or a live view of a place in the world.
const Loader := preload("res://fleet/loader.gd")
const SHOT_TIME := 15.0
## Camera moves around the jet, in jet space (-z = nose): from, to, look from, look to, lens, sideways shift.
const SHOTS := [
	[Vector3(-9.8, -0.5, -14.0), Vector3(-11.6, -0.2, -10.4), Vector3(0, 0.1, -1.4), Vector3(0, 0.1, -0.4), 40.0],
	[Vector3(-12.2, 3.5, 12.5), Vector3(-14.4, 2.5, 7.5), Vector3(0, 0.3, 1.0), Vector3(0, 0.3, 0.0), 40.0],
	[Vector3(-4.2, -1.25, -16.5), Vector3(-2.4, -1.35, -15.2), Vector3(0, 0.2, -4.0), Vector3(0, 0.3, -4.0), 36.0],
]
var cam := Camera3D.new()
var jet: Node3D
var plane: StringName             # which aircraft stands there
var _next: StringName            # and which one is on its way
var _loader: RefCounted
var _files: RefCounted           # keeps the files of the one that stands there
var base := Transform3D()         # where the jet stands
var _attr := CameraAttributesPractical.new()
var _dark := ColorRect.new()
var _layer := CanvasLayer.new()
var shift := 0.3                  # middle of the free part of the screen, -1 left .. 1 right
var _shift := 0.3
var _shot := int(Shot.args.get("cut", "0"))
var _t := 0.0
var _place := {}                  # live view: from, dir, speed. Empty = hangar
var _want := {}
var _wait := -1.0
var _found := false
var _wait_plane := 0.0
var _search := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_layer.layer = 10
	add_child(_layer)
	_dark.color = Color(0.027, 0.039, 0.047)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_dark)
	cam.near = 0.2
	cam.far = 60000.0
	add_child(cam)
	_next = Fleet.chosen()
	_loader = Loader.new(_next)
	while not _loader.ready(): OS.delay_msec(2)
	_swap()
	_copy_exposure()
	cam.attributes = _attr
	_find_hangar()
	cam.make_current()

## Depth of field needs own camera attributes; the exposure stays the world's.
func _copy_exposure() -> void:
	var we := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	if we and we.camera_attributes is CameraAttributesPractical:
		_attr = we.camera_attributes.duplicate()
	elif we and we.camera_attributes:
		_attr.exposure_multiplier = we.camera_attributes.exposure_multiplier
		_attr.exposure_sensitivity = we.camera_attributes.exposure_sensitivity

func _find_hangar() -> void:
	var n := get_tree().root.find_child("HeroHangarJet", true, false) as Node3D
	_found = n != null
	if n:
		base = n.global_transform.orthonormalized()
	else:
		base = Game.spawn_transform(&"runway").translated(Vector3.DOWN * 0.12)
	_stand()

func _stand() -> void:
	if jet: jet.global_transform = base.translated(Vector3.UP * -Fleet.get_plane(plane).wheels[1].y)

func _swap() -> void:
	if jet: jet.queue_free()
	plane = _next; _files = _loader; _loader = null
	jet = Fleet.make_visual(plane)
	jet.night_override = 0.0      # no navigation lights indoors
	add_child(jet)
	_stand()

## Puts another aircraft in the hangar. Its files are read in the background; the light goes out for a moment when it comes.
func show_plane(id: StringName) -> void:
	if id == _next: return
	_next = id
	_loader = Loader.new(id) if id != plane else null
	_wait_plane = 0.18

func show_hangar() -> void:
	if _place.is_empty() and _want.is_empty():
		return
	_want = {"hangar": true}
	_wait = 0.0

## Live view from a start transform. Waits a moment, so quick browsing does not jump around.
func show_place(x: Transform3D, speed: float) -> void:
	var dir := -x.basis.z
	dir.y = 0.0
	_want = {"from": x.origin, "dir": dir.normalized(), "slow": speed < 1.0}
	_wait = 0.22

func _process(dt: float) -> void:
	_t += dt
	_shift = lerpf(_shift, shift, 1.0 - exp(-dt * 5.0))
	if not _found:
		_search -= dt
		if _search <= 0.0:
			_search = 0.5
			_find_hangar()
	if _wait > 0.0:
		_wait -= dt
	var changing := not _want.is_empty() and _wait <= 0.0
	_wait_plane -= dt
	var new_plane: bool = _loader != null and _wait_plane <= 0.0 and _loader.ready()
	changing = changing or new_plane
	var last := _t > SHOT_TIME - 0.45 and _place.is_empty()
	var dark := move_toward(_dark.color.a, 1.0 if changing or last else 0.0, dt / (0.18 if changing else 0.45))
	_dark.color.a = dark
	_dark.visible = dark > 0.002
	if dark >= 1.0:
		if new_plane:
			_swap()
			_shot = 0; _t = 0.0
		if not _want.is_empty() and _wait <= 0.0:
			_place = {} if _want.has("hangar") else _want
			_want = {}
			_t = 0.0
		elif last:
			_shot = (_shot + 1) % SHOTS.size()
			_t = 0.0
	if _place.is_empty():
		_hangar_view()
	else:
		_place_view()
	# Turns away from the text, so the subject stands in the middle of the free part.
	var vp := get_viewport().get_visible_rect().size
	cam.rotate_object_local(Vector3.UP, atan(_shift * tan(deg_to_rad(cam.fov * 0.5)) * vp.x / vp.y))
	if not Shot.args.has("cam") and not cam.current:
		cam.make_current()

func _hangar_view() -> void:
	var craft := Fleet.get_plane(plane)
	var s: Array = SHOTS[_shot]
	var big := craft.chase.x / 17.5
	if not craft.hangar.is_empty(): s = craft.hangar[_shot]; big = 1.0
	elif big != 1.0:
		# The same moves, as far away as the size asks for, at the same height of the eye above the floor
		var f := Vector3(big, big, big); var low := Vector3(0, 1.95 * big + craft.wheels[1].y, 0)
		s = [s[0] * f + low, s[1] * f + low, s[2] * f, s[3] * f, s[4]]
	var k := smoothstep(-0.15, 1.15, _t / SHOT_TIME)
	var p: Vector3 = jet.global_transform * (s[0] as Vector3).lerp(s[1], k)
	var l: Vector3 = jet.global_transform * (s[2] as Vector3).lerp(s[3], k)
	cam.fov = s[4]
	cam.look_at_from_position(p, l)
	var d := p.distance_to(l)
	_attr.dof_blur_far_enabled = true
	_attr.dof_blur_far_distance = d + 7.0
	_attr.dof_blur_far_transition = 22.0
	_attr.dof_blur_amount = 0.06

func _place_view() -> void:
	_attr.dof_blur_far_enabled = false
	cam.fov = 58.0
	var dir: Vector3 = _place.dir
	var from: Vector3 = _place.from
	if _place.slow:
		var side := dir.cross(Vector3.UP)
		var q := from - dir * (34.0 - _t * 0.25) + side * 9.0 + Vector3.UP * 5.5
		cam.look_at_from_position(q, from + dir * 260.0 + Vector3.UP * 12.0)
		return
	var p := from + dir * _t * 22.0
	p.y = maxf(p.y, World.surface_at(p.x, p.z) + 90.0)
	if _place.has("y"):
		p.y = lerpf(_place.y, p.y, 1.0 - exp(-get_process_delta_time() * 0.8))
	_place.y = p.y
	cam.look_at_from_position(p, p + dir.rotated(Vector3.UP, sin(_t * 0.05) * 0.35) * 100.0 + Vector3.DOWN * 17.0)
