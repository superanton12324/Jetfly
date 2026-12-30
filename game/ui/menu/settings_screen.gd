extends "res://ui/menu/screen.gd"
## All settings. The picture behind changes at once.
const W := 760.0
const PAGES := [
	["Picture", ["quality", "render_scale", "raytracing", "fullscreen", "vsync"]],
	["Effects", ["motion_blur", "bloom", "lens_flare", "camera_shake", "fov"]],
	["Sound", ["vol_master", "vol_engine", "vol_effects", "vol_music", "vol_ui"]],
	["Flying", ["mouse_flight", "sensitivity", "invert_pitch", "assist", "units", "auto_update"]],
]
const NOTES := {
	"quality": "Number of rays, trees and details. Turn it down if the picture stutters.",
	"render_scale": "How much of the screen is drawn in full. The graphics card works out the rest.",
	"raytracing": "Rays for reflections, shadows and light between surfaces.",
	"fullscreen": "The game fills the whole screen.",
	"vsync": "Follows the rhythm of the screen, so the picture never tears.",
	"motion_blur": "Blurs whatever moves fast.",
	"bloom": "A soft glow around strong light.",
	"lens_flare": "Reflections in the lens when you look towards the sun.",
	"camera_shake": "Shaking at high speed, with afterburner and in hard turns.",
	"fov": "How far you see to the sides. A wider angle feels faster.",
	"vol_master": "Turns all sound up and down.",
	"vol_engine": "The jet engine and the wind.",
	"vol_effects": "Rings, wheels, gun and weather.",
	"vol_music": "Music in the menu and in flight.",
	"vol_ui": "Sounds in the menus.",
	"mouse_flight": "The jet flies where you point. Turn it off to use only keys or a gamepad.",
	"sensitivity": "How fast the aim follows the mouse.",
	"invert_pitch": "Swaps up and down.",
	"assist": "The computer keeps the jet steady and stops you from stalling.",
	"auto_update": "Fetches new versions from GitHub in the background and puts them in when you close the game.",
	"units": "Used for speed and height in flight.",
}
const OFF_ON := ["Off", "On"]
var glass: ColorRect
var tabs := Tabs.new()
var rows := {}
var note: Label
var reset: Control
var _page := 0

func build() -> void:
	title = "Settings"
	glass = add_glass()
	glass.show_behind_parent = true
	for p in PAGES:
		tabs.names.append(p[0])
	tabs.changed.connect(_open_page)
	add_child(tabs)
	var pct := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)
	_row("quality", Row.choice("Graphics quality", 0, ["Low", "Medium", "High", "Ultra"]))
	_row("render_scale", Row.slider("Resolution", 0.67, 0.5, 1.0, 0.01, pct))
	_row("raytracing", Row.choice("Ray tracing", 0, ["Off", "Medium", "High"]))
	_row("fullscreen", Row.choice("Full screen", false, OFF_ON, [false, true]))
	_row("vsync", Row.choice("Vsync", false, OFF_ON, [false, true]))
	_row("motion_blur", Row.slider("Motion blur", 0.0, 0.0, 1.0, 0.05, pct))
	_row("bloom", Row.slider("Bloom", 0.0, 0.0, 1.5, 0.05, pct))
	_row("lens_flare", Row.slider("Lens flare", 0.0, 0.0, 1.5, 0.05, pct))
	_row("camera_shake", Row.slider("Camera shake", 0.0, 0.0, 1.0, 0.05, pct))
	_row("fov", Row.slider("Field of view", 70.0, 55.0, 100.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v)))
	_row("vol_master", Row.slider("Master volume", 0.0, 0.0, 1.0, 0.05, pct))
	_row("vol_engine", Row.slider("Engine and wind", 0.0, 0.0, 1.0, 0.05, pct))
	_row("vol_effects", Row.slider("Effects", 0.0, 0.0, 1.0, 0.05, pct))
	_row("vol_music", Row.slider("Music", 0.0, 0.0, 1.0, 0.05, pct))
	_row("vol_ui", Row.slider("Menu sounds", 0.0, 0.0, 1.0, 0.05, pct))
	_row("auto_update", Row.choice("Update by itself", false, OFF_ON, [false, true]))
	_row("mouse_flight", Row.choice("Fly with the mouse", false, OFF_ON, [false, true]))
	_row("sensitivity", Row.slider("Mouse sensitivity", 1.0, 0.2, 3.0, 0.1, func(v: float) -> String: return ("%.1f" % v)))
	_row("invert_pitch", Row.choice("Invert pitch", false, OFF_ON, [false, true]))
	_row("assist", Row.choice("Flight assist", false, OFF_ON, [false, true]))
	_row("units", Row.choice("Units", 0, ["Knots and feet", "Km/h and metres"]))
	note = add_text(S.T_BODY, S.MUTED)
	reset = Item.make("Reset this page", _reset, "plain", 22)
	reset.focus_entered.connect(func(): note.text = "Puts this page back to how the game came.")
	add_child(reset)
	Settings.changed.connect(func(k: String, v: Variant): if rows.has(k): rows[k].set_silent(v))
	tabs.index = clampi(int(Shot.args.get("tab", "0")), 0, 3)

func _row(key: String, r: Control) -> void:
	rows[key] = r
	r.control_w = 440.0
	r.changed.connect(func(v): Settings.set_value(key, v, not Shot.active))
	r.focus_entered.connect(func(): note.text = NOTES[key])
	add_child(r)

func open() -> void:
	for k in rows:
		rows[k].set_silent(Settings.get_value(k))
	if menu.stage:
		menu.stage.shift = (W + S.MARGIN * 2) / size.x
	_open_page(tabs.index)

func _open_page(i: int) -> void:
	_page = i
	for k in rows:
		rows[k].visible = PAGES[i][1].has(k)
	first = rows[PAGES[i][1][0]]
	if menu.stack.back() == "settings" and not tabs.has_focus():
		first.grab_focus()
	layout(size)

func on_step(dir: int) -> void:
	tabs.go(tabs.index + dir)

func _reset() -> void:
	for k in PAGES[_page][1]:
		Settings.set_value(k, Settings.DEFAULTS[k], not Shot.active)

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W + S.MARGIN * 2, sz.y)
	put(tabs, S.MARGIN, 128, W)
	var y := 206.0
	for k in PAGES[_page][1]:
		put(rows[k], S.MARGIN, y, W, 62)
		y += 62
	put(note, S.MARGIN, y + 26, W - 40, 60)
	put(reset, S.MARGIN, sz.y - 136)

func _draw() -> void:
	heading()
	S.vline(self, W + S.MARGIN * 2, 0, size.y, S.LINE_STRONG)
	keys_line(self, S.MARGIN, size.y - 40, [["Esc", "B", "Back"], ["Q  E", "LB  RB", "Change page"], ["Left and right arrow", "D-pad", "Adjust"]])
