extends "res://ui/menu/screen.gd"
## Who and what the game was made with, and the licences that have to come along.
const W := 860.0
const TEXT := [
	["Jetfly", "Made by superanton12324 together with Claude from Anthropic.\nThe world, the aircraft, the sounds, the music and the texts were made for this game."],
	["Engine", "Godot Engine, copyright 2014-present Godot Engine contributors, copyright 2007-2014 Juan Linietsky and Ariel Manzur. MIT licence."],
	["Models", "Made in Blender from the Blender Foundation, by scripts written for the game."],
	["The voice of Gasket Krogh", "Synthetic voice made with OmniVoice (weights under CC BY-NC, non-commercial) and Higgs Audio 2 from Boson AI. Built with Meta Llama 3. The voice was designed from a written description and imitates nobody."],
	["Terrain", "The turning of rock walls comes from Terrain3D, copyright 2023-2026 Cory Petkovsek, Roope Palmroos and contributors. MIT licence."],
	["Lettering", "Noto Sans, copyright 2022 The Noto Project Authors, under the SIL Open Font License 1.1. On a Mac the game uses the fonts of the system."],
	["Free to play", "Jetfly is free and not for sale. It is not connected with any aircraft maker or air force."],
]
var glass: ColorRect
var scroll := ScrollContainer.new()
var box := VBoxContainer.new()
var _full := false
var _all: Label

func build() -> void:
	title = "Credits"
	glass = add_glass(); glass.show_behind_parent = true
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.add_child(box); add_child(scroll)
	for t: Array in TEXT:
		box.add_child(S.label(t[0], 28, S.ACCENT, S.display()))
		box.add_child(_text(t[1], S.T_BODY, S.TEXT))
		var gap := Control.new(); gap.custom_minimum_size.y = 12; box.add_child(gap)
	box.add_child(S.label("Licences in full", 28, S.ACCENT, S.display()))
	_all = _text("", S.T_SMALL, S.MUTED); box.add_child(_all)
	first = scroll

func _text(t: String, size_: int, c: Color) -> Label:
	var l := S.label(t, size_, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func open() -> void:
	if menu.stage: menu.stage.shift = (W + S.MARGIN * 2) / size.x
	if not _full:
		_full = true
		_all.text = "%s\n\n%s\n\n%s" % [FileAccess.get_file_as_string("res://THIRD_PARTY.md"), FileAccess.get_file_as_string("res://ui/shared/fonts/OFL-NotoSans.txt"), _godot()]
	await get_tree().process_frame
	scroll.scroll_vertical = int(Shot.args.get("scroll", "0"))

## The engine's own licence and those of the parts inside it.
static func _godot() -> String:
	var out := "GODOT ENGINE\n" + Engine.get_license_text() + "\nPARTS OF THE ENGINE\n"
	for c: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in c.parts: out += "%s: %s (%s)\n" % [c.name, "; ".join(p.copyright), p.license]
	var l := Engine.get_license_info()
	for k: String in l: out += "\n%s\n%s\n" % [k, l[k]]
	return out

func _process(dt: float) -> void:
	if not visible: return
	var v := Input.get_axis("ui_up", "ui_down")
	if v != 0.0: scroll.scroll_vertical += int(v * 900.0 * dt)

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W + S.MARGIN * 2, sz.y)
	put(scroll, S.MARGIN, 128, W, sz.y - 128 - 86)

func _draw() -> void:
	heading()
	S.vline(self, W + S.MARGIN * 2, 0, size.y, S.LINE_STRONG)
	keys_line(self, S.MARGIN, size.y - 40, [["Esc", "B", "Back"], ["Up and down arrow", "D-pad", "Scroll"]])
