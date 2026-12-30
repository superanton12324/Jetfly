extends Node
## Player settings, saved to user://settings.cfg. Read with Settings.get_value("key").
signal changed(key: String, value: Variant)

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"quality": 2,            # 0 low, 1 medium, 2 high, 3 ultra
	"render_scale": 0.67,    # MetalFX or FSR 2 upscales the rest
	"fullscreen": true,
	"vsync": true,
	"raytracing": 2,         # 0 off, 1 medium, 2 high
	"motion_blur": 0.6,      # 0..1
	"bloom": 1.0, "lens_flare": 1.0, "camera_shake": 0.7,
	"time_of_day": 17.0, "weather": 0,   # 0 clear, 1 scattered, 2 overcast, 3 storm
	"vol_master": 0.8, "vol_engine": 0.8, "vol_effects": 0.8, "vol_music": 0.5, "vol_ui": 0.7,
	"invert_pitch": false, "mouse_flight": true, "assist": true, "sensitivity": 1.0,
	"units": 0,              # 0 = knots/feet, 1 = km/h and metres
	"fov": 70.0,
	"auto_update": true,     # see updater.gd
	"aircraft": "light",     # see fleet/fleet.gd
}
var _v := DEFAULTS.duplicate()

func _enter_tree() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in DEFAULTS:
			_v[k] = c.get_value("s", k, DEFAULTS[k])

func get_value(key: String) -> Variant:
	return _v.get(key, DEFAULTS.get(key))

func set_value(key: String, value: Variant, save := true) -> void:
	if _v.get(key) == value:
		return
	_v[key] = value
	if save:
		var c := ConfigFile.new()
		for k in _v:
			c.set_value("s", k, _v[k])
		c.save(PATH)
	changed.emit(key, value)
