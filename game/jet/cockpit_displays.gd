extends Node
## Live cockpit screens and head-up symbols, drawn in two small viewports from the parent's JetState.
## Panel atlas (pixels): engine page 0,0 384x384; map 384,0 384x384; attitude 768,0 346x384;
## strip 0,388 256x64; 8 gauges 560+74i,388 72x72; 8 lamps 66i,458 62x30.

const PANEL := Vector2i(1152, 512)
const HUD_PX := 768
const HUD_HALF := 13.0            # degrees from the nose to the edge of the symbol texture
const PX := HUD_PX * 0.5 / HUD_HALF
const WHITE := Color(0.86, 0.91, 0.92); const DIM := Color(0.42, 0.49, 0.52); const FAINT := Color(0.17, 0.21, 0.23)
const CYAN := Color(0.35, 0.80, 0.95); const GREEN := Color(0.35, 0.92, 0.50); const AMBER := Color(1.0, 0.66, 0.16); const RED := Color(1.0, 0.24, 0.16)
const BACK := Color(0.010, 0.016, 0.020)
const MAP_SPAN := 12000.0

var _panel := SubViewport.new()
var _hud := SubViewport.new()
var _page := Control.new()
var _sym := Control.new()
var _map := ColorRect.new()
var _map_mat := ShaderMaterial.new()
var _hud_mat := ShaderMaterial.new()
var _screen_mat := StandardMaterial3D.new()
var _font: Font
var _active := false
var _hud_on := true
var _tick := 0
var _s: JetState
var _egt := 0.0
var _fuel := 1.0

## Called once by JetVisual with the two meshes that show the pictures.
func setup(screens: MeshInstance3D, glass: MeshInstance3D) -> void:
	_font = preload("res://ui/shared/style.gd").face("digits", ["DIN Alternate", "Helvetica Neue", "Arial"], 400)
	for v: SubViewport in [_panel, _hud]:
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(v)
	_panel.size = PANEL
	_panel.msaa_2d = Viewport.MSAA_4X
	_hud.size = Vector2i(HUD_PX, HUD_PX)
	_hud.transparent_bg = true
	_hud.msaa_2d = Viewport.MSAA_2X
	_map_mat.shader = load("res://jet/cockpit_map.gdshader")
	_map.material = _map_mat
	_map.position = Vector2(384, 0); _map.size = Vector2(384, 384)
	_panel.add_child(_map)
	_page.size = PANEL; _sym.size = _hud.size
	_panel.add_child(_page); _hud.add_child(_sym)
	_page.draw.connect(_draw_page); _sym.draw.connect(_draw_symbols)
	_screen_mat.albedo_color = Color(0.004, 0.005, 0.006)
	_screen_mat.roughness = 0.22
	_screen_mat.emission_enabled = true
	_screen_mat.emission_texture = _panel.get_texture()
	screens.set_surface_override_material(0, _screen_mat)
	_hud_mat.shader = load("res://jet/hud_glass.gdshader")
	_hud_mat.set_shader_parameter("symbols", _hud.get_texture())
	_hud_mat.set_shader_parameter("half_angle", deg_to_rad(HUD_HALF))
	glass.set_surface_override_material(0, _hud_mat)

func set_active(on: bool) -> void:
	_active = on

func set_hud_visible(on: bool) -> void:
	_hud_on = on
	_hud_mat.set_shader_parameter("energy", 0.0)

## Brighter by day, so the picture stands up against the sky.
func set_night(n: float) -> void:
	_screen_mat.emission_energy_multiplier = lerpf(1.25, 0.42, n)
	if _hud_on:
		_hud_mat.set_shader_parameter("energy", lerpf(1.7, 0.45, n))

func update(s: JetState, d: float) -> void:
	_s = s
	_egt = lerpf(_egt, 180.0 + 520.0 * s.engine_rpm + 160.0 * s.afterburner, 1.0 - exp(-d * 1.5))
	_fuel = maxf(0.0, _fuel - d * (0.00006 + 0.0002 * s.throttle + 0.0007 * s.afterburner)) if not s.on_ground else _fuel
	_tick += 1
	if _active and _hud_on:
		_sym.queue_redraw()
		_hud.render_target_update_mode = SubViewport.UPDATE_ONCE
	# From outside the screens are a few pixels, so a slow refresh is enough.
	if _tick % (3 if _active else 45) == 1:
		_map_mat.set_shader_parameter("centre", Vector2(s.position.x, s.position.z))
		_map_mat.set_shader_parameter("turn", deg_to_rad(s.heading))
		_map_mat.set_shader_parameter("span", MAP_SPAN)
		_map_mat.set_shader_parameter("alt", s.altitude)
		_page.queue_redraw()
		_panel.render_target_update_mode = SubViewport.UPDATE_ONCE

# ---------- panel ----------

func _text(c: Control, p: Vector2, t: String, size: int, col: Color, align := 0) -> void:
	# align: -1 left, 0 centre, 1 right. p is the middle of the line.
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(_font, p + Vector2(-w * 0.5 * (align + 1), size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _arc(p: Vector2, r: float, a: float, b: float, col: Color, w: float) -> void:
	_page.draw_arc(p, r, deg_to_rad(a), deg_to_rad(b), maxi(6, int(absf(b - a) / 6.0)), col, w)

func _bar(p: Vector2, w: float, v: float, label: String, value: String, col: Color) -> void:
	_text(_page, p + Vector2(0, -13), label, 17, DIM, -1)
	_text(_page, p + Vector2(w, -13), value, 20, WHITE, 1)
	_page.draw_rect(Rect2(p, Vector2(w, 7)), FAINT)
	_page.draw_rect(Rect2(p, Vector2(w * clampf(v, 0.0, 1.0), 7)), col)

func _base_info() -> Vector2:
	var to := Vector2(-_s.position.x, -_s.position.z)
	return Vector2(fposmod(rad_to_deg(atan2(to.x, -to.y)), 360.0), to.length())

func _draw_page() -> void:
	if _s == null:
		return
	_engine_page()
	_map_page()
	_attitude_page()
	var b := _base_info()
	_page.draw_rect(Rect2(0, 388, 256, 64), BACK)
	_text(_page, Vector2(12, 420), "BASE", 24, CYAN, -1)
	_text(_page, Vector2(156, 420), "%03d°" % (roundi(b.x) % 360), 30, GREEN, 1)
	_text(_page, Vector2(246, 420), _km(b.y), 30, GREEN, 1)
	var g: Array = [["OIL", 0.2 + 0.55 * _s.engine_rpm], ["HYD", 0.72 * smoothstep(0.02, 0.3, _s.engine_rpm)], ["FUEL", _fuel], ["TEMP", _egt / 1000.0],
		["G", clampf((_s.g_load + 3.0) / 12.0, 0.0, 1.0)], ["AOA", clampf((_s.aoa + 5.0) / 35.0, 0.0, 1.0)], ["MACH", _s.mach / 2.0], ["VOLT", 0.70 if _s.engine_rpm > 0.1 else 0.45]]
	for i in 8:
		_gauge(Vector2(596 + 74 * i, 424), g[i][0], g[i][1])
	var moving := _s.gear > 0.01 and _s.gear < 0.99
	var lamps: Array = [["GEAR", AMBER if moving else GREEN, _s.gear > 0.01], ["FLAP", GREEN, _s.flaps > 0.02], ["BRAKE", AMBER, _s.airbrake > 0.05 or _s.wheel_brake > 0.05], ["A/B", GREEN, _s.afterburner > 0.05],
		["ENGINE", RED, _s.engine_rpm < 0.15], ["LOW", RED, _s.warning == "PULL UP"], ["STALL", RED, _s.stalling or _s.warning == "STALL"], ["CANPY", AMBER, _s.canopy > 0.02]]
	for i in 8:
		var r := Rect2(66 * i, 458, 62, 30)
		var on: bool = lamps[i][2]; var c: Color = lamps[i][1]
		_page.draw_rect(r, c * Color(0.85, 0.85, 0.85) if on else Color(0.018, 0.020, 0.022))
		_text(_page, r.get_center(), lamps[i][0], 18, Color(0.02, 0.02, 0.02) if on else Color(0.26, 0.28, 0.29))

func _km(m: float) -> String:
	return ("%.1f km" % (m / 1000.0))

func _gauge(p: Vector2, label: String, v: float) -> void:
	_page.draw_rect(Rect2(p - Vector2(36, 36), Vector2(72, 72)), Color(0.012, 0.014, 0.016))
	_arc(p, 28, 135, 345, DIM, 2.5)
	_arc(p, 28, 345, 405, AMBER, 2.5)
	for k in 7:
		var u := Vector2.from_angle(deg_to_rad(135.0 + 45.0 * k))
		_page.draw_line(p + u * 22.0, p + u * 28.0, WHITE, 2.0)
	var n := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * clampf(v, 0.0, 1.0)))
	_page.draw_line(p - n * 5.0, p + n * 23.0, AMBER, 3.5)
	_page.draw_circle(p, 4.0, WHITE)
	_text(_page, p + Vector2(0, 15), label, 14, WHITE)

func _engine_page() -> void:
	var s := _s
	_page.draw_rect(Rect2(0, 0, 384, 384), BACK)
	_text(_page, Vector2(18, 24), "ENGINE", 22, CYAN, -1)
	_text(_page, Vector2(366, 24), "AFTERBURNER" if s.afterburner > 0.05 else ("IDLE" if s.engine_rpm < 0.35 else "NORMAL"), 20, AMBER if s.afterburner > 0.05 else GREEN, 1)
	var c := Vector2(112, 140)
	_arc(c, 76, 135, 405, FAINT, 12)
	_arc(c, 76, 135, 135 + 270 * clampf(s.engine_rpm, 0.01, 1.0), GREEN if s.afterburner < 0.05 else AMBER, 12)
	for k in 11:
		var u := Vector2.from_angle(deg_to_rad(135.0 + 27.0 * k))
		_page.draw_line(c + u * 86.0, c + u * 93.0, DIM, 2.0)
	_text(_page, c + Vector2(0, -4), "%d" % roundi(s.engine_rpm * 100.0), 52, WHITE)
	_text(_page, c + Vector2(0, 34), "% RPM", 17, DIM)
	_bar(Vector2(222, 84), 144, s.throttle, "THR", "%d %%" % roundi(s.throttle * 100.0), CYAN)
	_bar(Vector2(222, 136), 144, s.afterburner, "A/B", "%d %%" % roundi(s.afterburner * 100.0), AMBER)
	_bar(Vector2(222, 188), 144, _egt / 1000.0, "TEMP", "%d °C" % (roundi(_egt / 5.0) * 5), AMBER if _egt > 780.0 else GREEN)
	_page.draw_line(Vector2(18, 232), Vector2(366, 232), FAINT, 2.0)
	_bar(Vector2(18, 276), 180, _fuel, "FUEL", "%d kg" % (roundi(_fuel * 320.0) * 10), AMBER if _fuel < 0.2 else GREEN)
	_bar(Vector2(18, 324), 180, s.flaps, "FLAPS", "%d°" % roundi(s.flaps * 20.0), CYAN)
	_bar(Vector2(18, 366), 180, s.airbrake, "AIRBRAKE", "%d %%" % roundi(s.airbrake * 100.0), CYAN)
	# Wheels: green down, amber moving, dark up.
	var w := AMBER if s.gear > 0.01 and s.gear < 0.99 else (GREEN if s.gear > 0.5 else FAINT)
	_text(_page, Vector2(280, 262), "GEAR", 17, DIM)
	for p: Vector2 in [Vector2(280, 294), Vector2(236, 342), Vector2(324, 342)]:
		_page.draw_circle(p, 14.0, w)
	_page.draw_line(Vector2(280, 312), Vector2(280, 342), FAINT, 3.0)
	_page.draw_line(Vector2(254, 342), Vector2(306, 342), FAINT, 3.0)

func _map_page() -> void:
	var o := Vector2(384, 0)
	var c := o + Vector2(192, 246)
	var k := 384.0 / MAP_SPAN
	var clip := Rect2(o + Vector2(6, 40), Vector2(372, 338))
	for r: float in [2000.0, 4000.0]:
		_page.draw_arc(c, r * k, 0, TAU, 72, Color(0.8, 0.9, 0.95, 0.35), 1.5)
	var h := deg_to_rad(_s.heading)
	for i in 12:
		var u := Vector2.from_angle(i * TAU / 12.0 - h - PI * 0.5)
		var t: String = ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"][i]
		_text(_page, c + u * (4000.0 * k + 13.0), t, 19 if i % 3 == 0 else 15, WHITE if i % 3 == 0 else Color(0.7, 0.76, 0.78))
	# Runway at the origin, and an arrow at the edge when it is off the map.
	var rel := Vector2(-_s.position.x, -_s.position.z).rotated(-h) * k
	var along := Vector2(0, 1500.0 * k).rotated(-h)
	if clip.grow(-8).has_point(c + rel):
		_page.draw_line(c + rel - along, c + rel + along, WHITE, 4.0)
	else:
		var u := rel.normalized(); var e := c + u * minf(rel.length(), 116.0)
		_page.draw_colored_polygon([e + u * 12.0, e + u.orthogonal() * 8.0, e - u.orthogonal() * 8.0], CYAN)
	_page.draw_colored_polygon([c + Vector2(0, -15), c + Vector2(10, 11), c + Vector2(0, 5), c + Vector2(-10, 11)], WHITE)
	_page.draw_rect(Rect2(o, Vector2(384, 36)), Color(BACK, 0.85))
	_text(_page, o + Vector2(18, 19), "MAP", 22, CYAN, -1)
	_text(_page, o + Vector2(192, 19), "%03d°" % (roundi(_s.heading) % 360), 26, WHITE)
	_text(_page, o + Vector2(366, 19), "4 km", 20, DIM, 1)

func _attitude_page() -> void:
	var o := Vector2(768, 0); var size := Vector2(346, 384)
	var c := o + Vector2(173, 190); var k := 5.2
	var pitch := clampf(_s.pitch, -85.0, 85.0)
	var roll := deg_to_rad(_s.roll)
	var right := Vector2.from_angle(-roll); var down := right.orthogonal() * -1.0
	if down.dot(Vector2(-sin(-roll), cos(-roll))) < 0.0: down = -down
	var hz := c + down * clampf(pitch, -34.0, 34.0) * k
	_page.draw_rect(Rect2(o, size), Color(0.055, 0.19, 0.34))
	# Ground half plane, clipped to the page.
	var big := PackedVector2Array([hz - right * 700, hz + right * 700, hz + right * 700 + down * 900, hz - right * 700 + down * 900])
	var box := PackedVector2Array([o, o + Vector2(size.x, 0), o + size, o + Vector2(0, size.y)])
	for poly: PackedVector2Array in Geometry2D.intersect_polygons(big, box):
		_page.draw_colored_polygon(poly, Color(0.17, 0.105, 0.055))
	var e := minf(150.0, 170.0)
	_page.draw_line(hz - right * e, hz + right * e, WHITE, 2.5)
	for a in range(-80, 81, 10):
		var p := c + down * (pitch - a) * k
		if a == 0 or absf((pitch - a) * k) > 118.0: continue
		_page.draw_line(p - right * 38, p + right * 38, WHITE, 2.0)
		_text(_page, p + right * 54, str(absi(a)), 15, WHITE)
	_arc(c, 138, 210, 330, WHITE, 2.0)
	for a: float in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]:
		var u := Vector2.from_angle(deg_to_rad(a - 90.0)); _page.draw_line(c + u * 138, c + u * (150 if int(a) % 30 == 0 else 145), WHITE, 2.0)
	var t := Vector2.from_angle(-roll - PI * 0.5)
	_page.draw_colored_polygon([c + t * 136, c + t * 122 + t.orthogonal() * 8, c + t * 122 - t.orthogonal() * 8], AMBER)
	for x: float in [-1.0, 1.0]:
		_page.draw_line(c + Vector2(26 * x, 0), c + Vector2(66 * x, 0), AMBER, 5.0)
		_page.draw_line(c + Vector2(26 * x, 0), c + Vector2(26 * x, 10), AMBER, 5.0)
	_page.draw_circle(c, 4.0, AMBER)
	# Speed and altitude.
	_page.draw_rect(Rect2(o, Vector2(size.x, 34)), Color(BACK, 0.9))
	_page.draw_rect(Rect2(o + Vector2(0, 332), Vector2(size.x, 52)), Color(BACK, 0.9))
	_text(_page, o + Vector2(173, 18), "%03d°" % (roundi(_s.heading) % 360), 26, WHITE)
	_text(_page, o + Vector2(12, 344), "km/h", 15, DIM, -1)
	_text(_page, o + Vector2(12, 367), "%d" % roundi(_s.airspeed * 3.6), 30, WHITE, -1)
	_text(_page, o + Vector2(334, 344), "m", 15, DIM, 1)
	_text(_page, o + Vector2(334, 367), "%d" % roundi(_s.altitude), 30, WHITE, 1)
	_text(_page, o + Vector2(173, 344), "m/s", 15, DIM)
	_text(_page, o + Vector2(173, 367), "%+d" % roundi(_s.vertical_speed), 24, CYAN)

# ---------- head-up symbols ----------

## Direction in jet space -> pixel in the symbol texture.
static func _dir_px(d: Vector3) -> Vector2:
	return Vector2(atan2(d.x, -d.z), -atan2(d.y, Vector2(d.x, d.z).length())) * (180.0 / PI) * PX + Vector2.ONE * HUD_PX * 0.5

func _line(a: Vector2, b: Vector2, w := 4.0) -> void:
	_sym.draw_line(a, b, Color.WHITE, w)

func _label(p: Vector2, t: String, size: int, align := 0) -> void:
	_text(_sym, p, t, size, Color.WHITE, align)

func _draw_symbols() -> void:
	if _s == null:
		return
	var s := _s
	var mid := Vector2.ONE * HUD_PX * 0.5
	var inv := s.basis.orthonormalized().inverse()
	# Horizon and pitch ladder, laid out in the world and seen from the seat.
	var nose := -s.basis.z
	var fwd := Vector3(nose.x, 0, nose.z)
	if fwd.length() > 0.05:
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		var level := int(roundf(s.pitch / 5.0)) * 5
		for e in range(level - 10, level + 11, 5):
			if absi(e) > 85: continue
			var c := inv * (fwd * cos(deg_to_rad(e)) + Vector3.UP * sin(deg_to_rad(e)))
			var r := inv * right
			var pc := _dir_px(c)
			if (pc - mid - Vector2(0, 40)).length() > 175.0: continue
			var side := (_dir_px(c + r * 0.02) - pc).normalized()
			var up := Vector2(side.y, -side.x)
			var inner := 1.6 * PX; var outer := (6.2 if e == 0 else 3.7) * PX
			for q: float in [-1.0, 1.0]:
				if e >= 0:
					_line(pc + side * q * inner, pc + side * q * outer)
				else:
					for j in 3:
						var a := lerpf(inner, outer, j / 3.0); _line(pc + side * q * a, pc + side * q * (a + (outer - inner) * 0.2))
				if e != 0:
					_line(pc + side * q * outer, pc + side * q * outer - up * signf(e) * 9.0)
			if e != 0:
				_sym.draw_set_transform(pc + side * (outer + 20.0), side.angle())
				_label(Vector2.ZERO, str(absi(e)), 26)
				_sym.draw_set_transform(Vector2.ZERO)
	# Where the nose points, and where the jet really goes.
	_line(mid + Vector2(-16, 0), mid + Vector2(-5, 0)); _line(mid + Vector2(5, 0), mid + Vector2(16, 0)); _line(mid + Vector2(0, -14), mid + Vector2(0, -5))
	var v := inv * s.velocity
	if s.airspeed > 25.0 and v.z < 0.0:
		var p := _dir_px(v)
		p = mid + Vector2(clampf(p.x - mid.x, -150, 150), clampf(p.y - mid.y, -110, 170))
		_sym.draw_arc(p, 9.0, 0, TAU, 24, Color.WHITE, 4.0)
		_line(p + Vector2(9, 0), p + Vector2(25, 0)); _line(p - Vector2(9, 0), p - Vector2(25, 0)); _line(p - Vector2(0, 9), p - Vector2(0, 20))
	# Speed left, altitude right.
	var y := mid.y + 38.0
	for q: Array in [[mid.x - 205.0, 1.0, roundi(s.airspeed * 3.6), "km/h"], [mid.x + 205.0, -1.0, roundi(s.altitude), "m"]]:
		var x: float = q[0]; var a: float = q[1]
		_sym.draw_polyline([Vector2(x - 40, y - 17), Vector2(x + 40, y - 17), Vector2(x + 40, y + 17), Vector2(x - 40, y + 17), Vector2(x - 40, y - 17)], Color.WHITE, 3.5)
		_label(Vector2(x, y), str(q[2]), 33)
		_label(Vector2(x, y + 32), q[3], 21)
		_line(Vector2(x + 40 * a, y), Vector2(x + 50 * a, y))
	_label(Vector2(mid.x - 245, y + 68), ("M %.2f" % s.mach), 26, -1)
	_label(Vector2(mid.x - 245, y + 98), ("G %.1f" % s.g_load), 26, -1)
	_label(Vector2(mid.x + 245, y + 68), "%+d m/s" % roundi(s.vertical_speed), 26, 1)
	if s.agl < 1500.0:
		_label(Vector2(mid.x + 245, y + 98), "R %d" % roundi(s.agl), 26, 1)
	# Heading tape.
	var top := mid.y - 108.0
	for i in range(int(ceilf((s.heading - 13.0) / 5.0)), int(floorf((s.heading + 13.0) / 5.0)) + 1):
		var x := mid.x + (i * 5 - s.heading) * 9.0
		_line(Vector2(x, top), Vector2(x, top + (11 if i % 2 == 0 else 6)), 2.5)
		if i % 2 == 0: _label(Vector2(x, top - 14), "%02d" % (posmod(i * 5, 360) / 10), 25)
	_line(Vector2(mid.x, top + 14), Vector2(mid.x - 7, top + 25), 2.5); _line(Vector2(mid.x, top + 14), Vector2(mid.x + 7, top + 25), 2.5)
	if s.warning and Engine.get_process_frames() % 30 < 20:
		_label(mid + Vector2(0, 120), s.warning, 38)
	if s.gear > 0.5:
		_label(Vector2(mid.x - 245, y + 128), "GEAR", 26, -1)
