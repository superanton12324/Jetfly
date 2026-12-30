extends Control
## Base of a full-screen page. Children are placed by layout(), so any window shape works.
const S := preload("res://ui/shared/style.gd")
const Widget := preload("res://ui/menu/widget.gd")
const Item := preload("res://ui/menu/item.gd")
const Row := preload("res://ui/menu/row.gd")
const Tabs := preload("res://ui/menu/tabs.gd")
const Places := preload("res://ui/menu/places.gd")
const Catalog := preload("res://challenges/catalog.gd")
const Progress := preload("res://challenges/progress.gd")

var menu: Node
var first: Control                # gets the focus when the page opens
var title := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func build() -> void: pass
func open() -> void: pass
func close() -> void: pass
func layout(_sz: Vector2) -> void: pass
func on_step(_dir: int) -> void: pass

func on_back() -> void:
	menu.back()

func put(c: Control, x: float, y: float, w := -1.0, h := -1.0) -> void:
	var m := c.get_combined_minimum_size()
	c.position = Vector2(x, y).round()
	c.size = Vector2(w if w >= 0.0 else m.x, h if h >= 0.0 else m.y).round()

func add_glass(color := S.GLASS) -> ColorRect:
	var g := ColorRect.new()
	g.color = color
	g.material = S.glass_material()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)
	return g

func add_label(s: String, size := S.T_BODY, color := S.TEXT, font: Font = null) -> Label:
	var l := S.label(s, size, color, font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

## Several lines of reading text.
func add_text(size := S.T_BODY, color := S.MUTED) -> Label:
	var l := add_label("", size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func heading(x := float(S.MARGIN), y := 92.0) -> void:
	S.text(self, S.display(), Vector2(x, y), title, S.T_HEAD)

## Small reminders at the bottom edge. Each: [key text, pad text, meaning].
const Controls := preload("res://flight/controls.gd")
func keys_line(ci: CanvasItem, x: float, y: float, list: Array) -> void:
	for k: Array in list:
		var t: String = k[1] if Widget.pad_live else Controls.key_name(k[0])
		var w := S.bold().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, S.T_SMALL).x
		S.frame(ci, Rect2(x, y - 19, w + 16, 26), S.LINE_STRONG, 1.0)
		S.text(ci, S.bold(), Vector2(x + 8, y), t, S.T_SMALL)
		x += w + 26
		x += S.text(ci, S.body(), Vector2(x, y), k[2], S.T_SMALL, S.MUTED) + 30
