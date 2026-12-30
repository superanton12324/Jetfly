extends RefCounted
## All controls in one place: the menu draws them, and ensure_actions() creates the input actions.
## keys, mouse and pad are the texts the player sees. codes, buttons and axes are the real bindings.
## Letters use physical keys, so they sit in the same place on every keyboard layout.
## Actions with an empty name are extra bindings that need no line in the menu.

const FLY := "Flying"
const ENGINE := "Engine and brakes"
const VIEW := "Camera"
const GAME := "Game"

const LIST: Array[Dictionary] = [
	{"action": &"turn_left", "name": "Turn left", "group": FLY, "keys": ["A"], "mouse": "Aim left", "pad": "D-pad left",
		"codes": [KEY_A], "buttons": [JOY_BUTTON_DPAD_LEFT]},
	{"action": &"turn_right", "name": "Turn right", "group": FLY, "keys": ["D"], "mouse": "Aim right", "pad": "D-pad right",
		"codes": [KEY_D], "buttons": [JOY_BUTTON_DPAD_RIGHT]},
	{"action": &"pitch_up", "name": "Nose up", "group": FLY, "keys": ["S", "Down arrow"], "mouse": "Aim up", "pad": "LS down",
		"codes": [KEY_S, KEY_DOWN, KEY_KP_5], "axes": [[JOY_AXIS_LEFT_Y, 1.0]]},
	{"action": &"pitch_down", "name": "Nose down", "group": FLY, "keys": ["W", "Up arrow"], "mouse": "Aim down", "pad": "LS up",
		"codes": [KEY_W, KEY_UP, KEY_KP_8], "axes": [[JOY_AXIS_LEFT_Y, -1.0]]},
	{"action": &"roll_left", "name": "Roll left", "group": FLY, "keys": ["Left arrow", "Num 4"], "mouse": "", "pad": "LS left",
		"codes": [KEY_LEFT, KEY_KP_4], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	{"action": &"roll_right", "name": "Roll right", "group": FLY, "keys": ["Right arrow", "Num 6"], "mouse": "", "pad": "LS right",
		"codes": [KEY_RIGHT, KEY_KP_6], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	{"action": &"yaw_left", "name": "Rudder and nose wheel left", "group": FLY, "keys": ["Q"], "mouse": "", "pad": "LB",
		"codes": [KEY_Q], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	{"action": &"yaw_right", "name": "Rudder and nose wheel right", "group": FLY, "keys": ["E"], "mouse": "", "pad": "RB",
		"codes": [KEY_E], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	{"action": &"throttle_up", "name": "Speed up", "group": ENGINE, "keys": ["Shift", "X"], "mouse": "Scroll up", "pad": "RT",
		"codes": [KEY_SHIFT, KEY_X], "axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"action": &"throttle_down", "name": "Slow down and brake", "group": ENGINE, "keys": ["Ctrl", "Z"], "mouse": "Scroll down", "pad": "LT",
		"codes": [KEY_CTRL, KEY_Z], "axes": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	{"action": &"afterburner", "name": "Afterburner boost (hold)", "group": ENGINE, "keys": ["Tab"], "mouse": "", "pad": "A",
		"codes": [KEY_TAB], "buttons": [JOY_BUTTON_A]},
	{"action": &"brake", "name": "Wheel brakes and airbrake", "group": ENGINE, "keys": ["Space"], "mouse": "", "pad": "B",
		"codes": [KEY_SPACE], "buttons": [JOY_BUTTON_B]},
	{"action": &"gear", "name": "Landing gear up and down", "group": ENGINE, "keys": ["G"], "mouse": "", "pad": "X",
		"codes": [KEY_G], "buttons": [JOY_BUTTON_X]},
	{"action": &"flaps", "name": "Flaps up and down", "group": ENGINE, "keys": ["F"], "mouse": "", "pad": "D-pad down",
		"codes": [KEY_F], "buttons": [JOY_BUTTON_DPAD_DOWN]},
	{"action": &"camera_next", "name": "Change camera", "group": VIEW, "keys": ["C"], "mouse": "", "pad": "Y",
		"codes": [KEY_C], "buttons": [JOY_BUTTON_Y]},
	{"action": &"look_back", "name": "Look back", "group": VIEW, "keys": ["V"], "mouse": "", "pad": "RS (press)",
		"codes": [KEY_V], "buttons": [JOY_BUTTON_RIGHT_STICK]},
	{"action": &"free_look", "name": "Look around freely (hold)", "group": VIEW, "keys": ["Alt"], "mouse": "Right button", "pad": "RS",
		"codes": [KEY_ALT], "mouse_buttons": [MOUSE_BUTTON_RIGHT]},
	{"action": &"fire", "name": "Fire the gun", "group": GAME, "keys": ["Enter"], "mouse": "Left button", "pad": "D-pad up",
		"codes": [KEY_ENTER], "mouse_buttons": [MOUSE_BUTTON_LEFT], "buttons": [JOY_BUTTON_DPAD_UP]},
	{"action": &"missile", "name": "Launch missile or drop bomb", "group": GAME, "keys": ["1", "M"], "mouse": "", "pad": "LS (press)",
		"codes": [KEY_1, KEY_M], "buttons": [JOY_BUTTON_LEFT_STICK]},
	{"action": &"weapon_next", "name": "Missiles or bombs", "group": GAME, "keys": ["2", "N"], "mouse": "", "pad": "Paddle 1",
		"codes": [KEY_2, KEY_N], "buttons": [JOY_BUTTON_PADDLE1]},
	{"action": &"flare", "name": "Flares", "group": GAME, "keys": ["3", "B"], "mouse": "", "pad": "Paddle 2",
		"codes": [KEY_3, KEY_B], "buttons": [JOY_BUTTON_PADDLE2]},
	{"action": &"restart", "name": "Restart", "group": GAME, "keys": ["R"], "mouse": "", "pad": "Back",
		"codes": [KEY_R], "buttons": [JOY_BUTTON_BACK]},
	{"action": &"pause", "name": "Pause", "group": GAME, "keys": ["Esc"], "mouse": "", "pad": "Start",
		"codes": [KEY_ESCAPE], "buttons": [JOY_BUTTON_START]},
]

## Creates the actions that do not exist yet. Safe to call more than once.
static func ensure_actions() -> void:
	for c in LIST:
		if InputMap.has_action(c.action):
			continue
		InputMap.add_action(c.action, 0.12)
		for k: Key in c.get("codes", []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(c.action, e)
		for b: JoyButton in c.get("buttons", []):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.device = -1
			InputMap.action_add_event(c.action, e)
		for b: MouseButton in c.get("mouse_buttons", []):
			var e := InputEventMouseButton.new()
			e.button_index = b
			InputMap.action_add_event(c.action, e)
		for a: Array in c.get("axes", []):
			var e := InputEventJoypadMotion.new()
			e.axis = a[0]
			e.axis_value = a[1]
			e.device = -1
			InputMap.action_add_event(c.action, e)
