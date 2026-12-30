extends Control
## Base of everything the player can select: one highlight shared by mouse, keyboard and gamepad.
signal pressed

const S := preload("res://ui/shared/style.gd")
static var mouse_live := false     # the last input came from the mouse
static var pad_live := false       # the last input came from a gamepad
static var quiet := true           # no sound while a screen places its first focus

var heat := 0.0:                   # 0 idle .. 1 focused, eased
	set(v):
		heat = v
		queue_redraw()
var hover_focus := true
var press_sound := "click"
var _tw: Tween

func _init() -> void:
	focus_mode = Control.FOCUS_ALL

func _ready() -> void:
	focus_entered.connect(func(): _warm(1.0); sound("hover"))
	focus_exited.connect(func(): _warm(0.0))
	mouse_entered.connect(func(): if hover_focus and mouse_live and not has_focus(): grab_focus())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func sound(n: String) -> void:
	if not (quiet and n == "hover"):
		(Engine.get_main_loop() as SceneTree).call_group("ui_sound", "play_ui", n)

func press() -> void:
	sound(press_sound)
	pressed.emit()

func _warm(to: float) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tw.tween_property(self, "heat", to, S.FAST)

func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept"):
		accept_event()
		press()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		press()
