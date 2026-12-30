extends CanvasLayer
## In-flight display. Reads Game.jet.state and hands the facts to its drawing nodes. H hides it (photo mode).
const Shade := preload("res://ui/hud/shade.gd")
const Combat := preload("res://ui/hud/combat.gd")
const Symbols := preload("res://ui/hud/symbols.gd")
const Guide := preload("res://ui/hud/guide.gd")
const Panel_ := preload("res://ui/hud/panel.gd")
const Map := preload("res://ui/hud/map.gd")
const RUNWAY_HALF := 1500.0
const RUNWAY_W := 45.0
const GLIDE := 3.0
const INFO := ["title", "objective", "time", "score", "progress", "total", "next_point", "has_next",
	"message", "message_time", "exposure", "countdown", "show_time", "has_aim", "aim_point"]

var state: JetState
var cockpit := false
var craft := PlaneSpec.new()   # which aircraft: its cockpit may have no head-up glass, its engine no afterburner
var metric := false
var safe_top := 0.0
var glass := Vector3.ZERO     # head-up glass on the screen: middle and radius, written by symbols.gd
var aim := Vector3.ZERO       # mouse-flight aim direction, ZERO = none
var landing := {}
var challenge := {}
var combat := {}              # weapon_status() while a combat runs, else empty
var photo := false
var _slow := 0.0
var _land_alpha := 0.0

func _ready() -> void:
	for script: GDScript in [Shade, Symbols, Guide, Combat, Map, Panel_]:
		var n: Node2D = script.new()
		n.hud = self
		add_child(n)
	Game.mode_changed.connect(func(_m): _reset())
	Game.pause_changed.connect(func(_p): _show())
	Settings.changed.connect(func(_k, _v): _slow = 0.0)
	_reset()

func _reset() -> void:
	photo = false
	landing = {}
	challenge = {}
	combat = {}
	_land_alpha = 0.0
	state = null
	_show()

func _show() -> void:
	visible = Game.mode != Game.Mode.MENU and not photo and not get_tree().paused

func _unhandled_input(e: InputEvent) -> void:
	if Game.mode != Game.Mode.MENU and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H:
		photo = not photo
		_show()

func jet_basis() -> Basis:
	var j := Game.jet
	if is_instance_valid(j) and j.is_inside_tree():
		return j.get_global_transform_interpolated().basis.orthonormalized()
	return state.basis

func _process(d: float) -> void:
	var j := Game.jet
	state = j.get("state") if is_instance_valid(j) else null
	_slow -= d
	if _slow <= 0.0:
		_slow = 0.5
		metric = Settings.get_value("units") == 1
		_safe_area()
	if state == null or not visible:
		return
	var rig: Variant = get_tree().get_first_node_in_group("camera_rig")
	if rig == null:
		rig = j.get("camera_rig")
	craft = Fleet.current()
	cockpit = rig != null and rig.get("mode") == &"cockpit" and craft.hud_glass
	aim = Vector3.ZERO
	var a: Variant = j.get("aim_dir")
	if a is Vector3 and Settings.get_value("mouse_flight") and not state.on_ground:
		aim = a
	_challenge()
	_landing(d)

func _safe_area() -> void:
	safe_top = 0.0
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		var top: int = DisplayServer.get_display_safe_area().position.y - DisplayServer.screen_get_position().y
		safe_top = maxf(top, 0) / maxf(get_viewport().get_screen_transform().get_scale().y, 0.1)

func _challenge() -> void:
	challenge = {}
	combat = {}
	if Game.mode != Game.Mode.CHALLENGE:
		return
	var c := get_tree().get_first_node_in_group("challenges")
	if c and c.has_method("weapon_status"):
		combat = c.weapon_status()
	var n := get_tree().get_first_node_in_group("challenge_info")
	if n == null or not (n.get("active") or float(n.get("message_time")) > 0.0):
		return
	for k: String in INFO:
		challenge[k] = n.get(k)

## Guide to the nearest runway, from either end: the base or the airport of the city.
func _landing(d: float) -> void:
	var st := state
	var city := Game.mode == Game.Mode.FREE_ROAM and st.position.distance_squared_to(CityField.MID) < st.position.distance_squared_to(Vector3.ZERO)
	var dir := Vector3(0, 0, -1.0 if st.velocity.z <= 0.0 else 1.0)
	var half := RUNWAY_HALF
	var mid := Vector3(0, World.layout.base.height, 0)
	if Game.mode == Game.Mode.FREE_ROAM and st.position.x < -165.0: mid.x = -330.0; half = 1200.0      # runway 2 of the base
	if city:
		dir = Vector3(-1.0 if st.velocity.x <= 0.0 else 1.0, 0, 0); half = CityField.HALF; mid = CityField.MID
	var threshold := mid - dir * half
	var touch := threshold + dir * 300.0
	var along := (touch - st.position).dot(dir)
	var right := dir.cross(Vector3.UP)
	var side := (st.position - touch).dot(right)
	var on := st.gear > 0.5 and not st.on_ground and not st.crashed and along > 0.0 and along < 12000.0 \
			and absf(side) < along * 0.5 + 500.0 and st.velocity.dot(dir) > 30.0 and (Game.mode == Game.Mode.FREE_ROAM or Game.challenge_id in [&"school_6", &"school_8", &"school_11", &"school_12", &"school_c7"])
	_land_alpha = move_toward(_land_alpha, 1.0 if on else 0.0, d * 2.0)
	if _land_alpha <= 0.0:
		landing = {}
		return
	if not on:
		if not landing.is_empty():
			landing.alpha = _land_alpha
		return
	var w := right * RUNWAY_W * 0.5
	var far := threshold + dir * half * 2.0
	var gates := []
	if Settings.get_value("assist"):
		for i in range(1, 6):
			var back := i * 600.0
			if back < along - 250.0:
				var c := touch - dir * back + Vector3.UP * back * tan(deg_to_rad(GLIDE))
				gates.append([c - right * 40.0 + Vector3.UP * 22.0, c + right * 40.0 + Vector3.UP * 22.0,
					c + right * 40.0 - Vector3.UP * 22.0, c - right * 40.0 - Vector3.UP * 22.0])
	landing = {
		"alpha": _land_alpha, "dist": along, "gates": gates,
		"corners": [threshold - w, threshold + w, far + w, far - w],
		"loc": -rad_to_deg(atan2(side, along + 2500.0)),
		"slope": rad_to_deg(atan2(st.position.y - touch.y, along)) - GLIDE,
		"text": "RUNWAY " + Symbols.distance_text(along),
	}
