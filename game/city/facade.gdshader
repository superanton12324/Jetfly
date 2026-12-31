shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// All houses. UV: metres along the wall and above the foot of the tier. UV2: size of the wall. COLOR: style, variant, seed, kind (build/kit.py).
#include "res://city/city.gdshaderinc"
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform vec4 s_wall[40];      // rgb, texture
uniform vec4 s_bay[40];       // bay, floor, share of glass x y
uniform vec4 s_deep[40];      // recess, shine, pier, band
uniform vec4 s_span[40];      // rgb between the floors, use
uniform vec4 s_glass[40];     // rgb, spread of the wall colour
uniform vec4 s_trim[40];      // rgb, shops
uniform vec4 s_pane[40];      // panes across and up
const float TILE[16] = float[](4.0, 12.0, 4.0, 4.0, 3.0, 3.0, 3.0, 2.4, 3.0, 2.4, 3.0, 8.0, 2.0, 4.0, 6.0, 4.0);
varying flat vec4 v_c;
varying flat vec2 v_size;
varying flat vec3 v_n;
#include "res://city/light.gdshaderinc"

void vertex() {
	v_c = COLOR; v_size = UV2; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_far = city_far(v_w);
}
// Share of a pixel of width w around x that lies in the pulse |x| < h, repeated with period 1 (x in -.5...5).
float pulse(float x, float h, float w) { w = max(w, 1e-4); return clamp((min(x + 0.5 * w, h) - max(x - 0.5 * w, -h)) / w, 0.0, 1.0); }
float cover(float x, float h, float w) { return mix(pulse(x, h, w), min(2.0 * h, 1.0), smoothstep(0.35, 0.9, w)); }

vec3 room_tone(float a, float b, float use) {
	vec3 warm = mix(vec3(1.0, 0.44, 0.14), vec3(1.0, 0.64, 0.33), fract(a * 5.0)), cool = mix(vec3(1.0, 0.80, 0.56), vec3(0.80, 0.90, 1.0), step(0.62, fract(a * 3.0)));
	return mix(cool * (0.5 + 0.6 * b), warm * (0.25 + 1.1 * b * b), step(0.5, use));
}
// Light behind the windows of bay i on floor j. Offices light up in runs and whole floors, homes flat by flat.
vec3 lights(vec2 id, float seed, float use, float level) {
	float share = lit_share, hs = hash11(seed * 91.0), house = 0.14 + 1.55 * hs * hs;
	vec2 g = use < 0.5 ? vec2(floor(id.x / 5.0), id.y) : vec2(floor(id.x / 2.0), id.y);
	float r = hash21(g + seed * 311.0), fl = hash21(vec2(id.y, seed * 173.0)), one = hash21(id + seed * 57.0), mean, on;
	if (use < 0.5) { mean = share * house * 0.75; on = step(1.0 - share * house, r * 0.6 + fl * 0.4) * step(0.15, one) + step(0.985, one) + step(0.97, fl) * step(0.05, one); on *= 0.45 + 0.75 * hash21(g + 5.0); }
	else if (use < 1.5) { mean = share * 0.8; on = step(1.0 - share * 0.95, r) * step(0.25, one); on *= 0.4 + 0.9 * one; }
	else { mean = share * 0.7; on = step(1.0 - share * 0.7, one); }
	vec3 tone = room_tone(hash21(g + 7.7 + seed * 13.0), hash21(g * 1.7 + 3.3 + seed), use) * mix(vec3(1.0), use < 0.5 ? mix(vec3(1.0, 0.82, 0.6), vec3(0.85, 0.95, 1.1), hash11(seed * 29.0)) : vec3(1.0), 0.8);
	if (level < 0.5) return tone * min(on, 1.1);
	// several rooms in one pixel: their average, still a little uneven
	vec3 avg = use < 0.5 ? mix(vec3(0.90, 0.60, 0.33), vec3(0.62, 0.68, 0.70), pow(hash11(seed * 29.0), 2.0)) : vec3(0.75, 0.42, 0.17);
	return avg * mean * mix(0.06 + 5.0 * pow(one, 6.0), 0.55, clamp(level * 0.10 - 0.1, 0.0, 0.55)) * (0.35 + 1.1 * fl);
}

void fragment() {
	int st = int(v_c.r * 255.0 + 0.5), kind = int(v_c.a * 255.0 + 0.5);
	float var = v_c.g, seed = v_c.b, dist = length(VERTEX);
	vec4 A = s_wall[st], B = s_bay[st], C = s_deep[st], D = s_span[st], Gl = s_glass[st], F = s_trim[st];
	vec3 n = v_n, T = abs(n.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(-n.z, 0.0, n.x)), U = abs(n.y) > 0.95 ? vec3(0.0, 0.0, 1.0) : cross(T, n);
	if (abs(n.y) <= 0.95 && U.y < 0.0) U = -U;
	vec3 view = normalize(v_w - CAMERA_POSITION_WORLD), V = vec3(dot(view, T), dot(view, U), max(-dot(view, n), 0.04));
	vec3 L = vec3(dot(g_sun_dir, T), dot(g_sun_dir, U), dot(g_sun_dir, n));
	vec2 fw = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y))));
	float px = max(fw.x, fw.y), h = v_w.y - LEVEL;
	// colour of this house
	float k1 = hash11(seed * 71.0 + var) - 0.5, k2 = hash11(seed * 37.0 + 5.0) - 0.5;
	vec3 tone = max(vec3(1.0) + Gl.a * (k1 * vec3(2.0) + k2 * vec3(1.0, 0.1, -1.0)), vec3(0.2));
	vec3 wall = A.rgb * tone, trim = mix(F.rgb, wall, 0.25), span = D.rgb * mix(vec3(1.0), tone, 0.6);
	// Air and soot take the colour out of real walls: every house keeps a different share of it.
	float keep = 0.34 + 0.32 * hash11(seed * 43.0 + 2.0), age = hash11(seed * 67.0 + 8.0);
	wall = mix(vec3(dot(wall, vec3(0.3, 0.55, 0.15))), wall, keep) * (0.72 + 0.26 * hash11(seed * 83.0));
	trim = mix(vec3(dot(trim, vec3(0.3, 0.55, 0.15))), trim, keep) * 0.84; span = mix(vec3(dot(span, vec3(0.3, 0.55, 0.15))), span, keep + 0.15);
	float sun = sun_in_city(v_w, n) * v_far, sky = open_sky(v_w, n);
	vec4 m = texture(tex_macro, UV / 37.0 + vec2(seed * 5.3, seed * 9.1));
	vec3 c = wall, glow = vec3(0.0); float rough = 0.85, metal = 0.0, ao = 1.0, glass = 0.0, shade = 1.0; vec3 nn = n;
	int tex = int(A.a + 0.5);
	bool flat_ = false;
	if (kind == 2) {      // roofs: tar, gravel, silver paint, white sheets
		flat_ = true; float t = hash11(seed * 131.0 + var * 7.0);
		c = t < 0.34 ? vec3(0.085, 0.083, 0.080) : t < 0.58 ? vec3(0.15, 0.14, 0.125) : t < 0.76 ? vec3(0.23, 0.232, 0.23) : t < 0.90 ? vec3(0.35, 0.348, 0.335) : vec3(0.11, 0.065, 0.05);
		c *= 0.86 + 0.28 * hash11(seed * 19.0);
		vec4 s = texture(tex_macro, UV / 9.0 + seed);
		c *= 0.62 + 0.76 * mix(m.r, s.r, 0.45); c = mix(c, vec3(0.045), 0.45 * smoothstep(0.55, 0.8, m.g));
		// mended places, puddles that dried, and the paths people walk
		vec2 gq = UV / vec2(7.3, 5.1) + seed * 17.0, gi = floor(gq), gp = abs(fract(gq) - 0.5); float gr = hash21(gi + seed); vec2 gh = vec2(0.14 + 0.30 * fract(gr * 7.0), 0.12 + 0.30 * fract(gr * 13.0));
		float mend = step(0.60, gr) * smoothstep(gh.x + 0.02, gh.x - 0.02, gp.x) * smoothstep(gh.y + 0.02, gh.y - 0.02, gp.y); c = mix(c, mix(vec3(0.07), vec3(0.26), fract(gr * 31.0)), mend * 0.55);
		c *= 1.0 - 0.30 * smoothstep(0.52, 0.62, s.b) * (1.0 - smoothstep(0.62, 0.66, s.b));
		vec2 e = min(UV, v_size - UV); float rim = min(e.x, e.y);
		c *= mix(0.72, 1.0, smoothstep(0.0, 1.6, rim));
		float seam = 1.0 - pulse(fract(UV.x / 3.2) - 0.5, 0.485, fw.x / 3.2); c *= 1.0 - 0.22 * seam * smoothstep(0.9, 0.2, px);
		tex = 13; rough = 0.92;
		c = mix(c, c * 0.5, g_wetness * 0.6); rough = mix(rough, 0.18, g_wetness * smoothstep(0.45, 0.6, m.a));
	} else if (kind == 3) { c = trim; }
	else if (kind == 4) { c = mix(vec3(0.30, 0.31, 0.31), A.rgb, 0.4) * tone; rough = 0.45; tex = 12; float rib = fract(UV.x / 0.45) - 0.5; nn = normalize(n + T * rib * 0.7 * smoothstep(0.3, 0.08, fw.x)); }
	else if (kind == 5) { c = vec3(0.32, 0.055, 0.03); rough = 0.6; }
	else if (kind == 6) { c = trim * 0.7; glow = mix(vec3(1.0, 0.70, 0.36), hash11(seed * 5.0) < 0.3 ? vec3(0.35, 0.65, 1.0) : vec3(1.0, 0.86, 0.66), hash11(seed * 9.0)) * 1.9 * lamps_on(); }
	else if (kind == 8) { c = vec3(0.155, 0.225, 0.190) * (0.75 + 0.5 * m.r); rough = 0.7; float rib = fract(UV.x / 0.6) - 0.5; nn = normalize(n + T * rib * 0.5 * smoothstep(0.4, 0.1, fw.x)); tex = 3; }
	else if (kind == 7) { glass = 1.0; C.y = max(C.y, 0.6); Gl.rgb = vec3(0.018, 0.024, 0.03); vec2 q = fract(UV / vec2(1.5, 2.2)) - 0.5, w = fw / vec2(1.5, 2.2); glass = pulse(q.x, 0.46, w.x) * pulse(q.y, 0.46, w.y); c = vec3(0.09); }
	bool shop = kind == 0 && F.a > 0.5 && h < 4.9 && UV.y < 5.0;
	if (shop) {
		float bw = v_size.x / max(floor(v_size.x / 5.6 + 0.5), 1.0), i = floor(UV.x / bw), x = (fract(UV.x / bw) - 0.5) * bw, r = hash21(vec2(i, seed * 97.0));
		glass = cover(x / bw, 0.44, fw.x / bw) * smoothstep(0.35, 0.5, h) * (1.0 - smoothstep(3.3, 3.5, h));
		vec3 band = 0.09 + 0.5 * vec3(hash11(r * 9.0), hash11(r * 11.0), hash11(r * 13.0)) * hash11(r * 17.0); band = mix(vec3(dot(band, vec3(0.33))), band, 0.45) * 0.75;
		c = mix(trim * 0.5, band, smoothstep(3.4, 3.6, h) * (1.0 - smoothstep(4.4, 4.6, h)) * step(0.25, r));
		float open = step(0.16, fract(r * 7.0));
		vec3 lamp = mix(vec3(1.0, 0.72, 0.42), vec3(0.95, 0.97, 1.0), step(0.6, fract(r * 23.0)));
		glow += glass * lamp * open * (0.25 + 0.75 * fract(r * 31.0)) * 1.5 * lamps_on() + band * lamp * smoothstep(3.5, 3.7, h) * (1.0 - smoothstep(4.3, 4.5, h)) * open * 2.6 * lamps_on() * step(0.3, r);
		Gl.rgb = mix(Gl.rgb, band * 0.4, 0.5); C.y = 0.35; tex = -1;
	} else if (kind == 0 && B.z > 0.01) {
		// Every house has its own rhythm: blank corners, windows in pairs or threes, wide and narrow ones, other heights below and at the top.
		bool holes = B.z < 0.80 && D.a < 2.5, curtain = B.z > 0.90; float h1 = hash11(seed * 13.0 + 1.0), h2 = hash11(seed * 29.0 + 4.0), h3 = hash11(seed * 53.0 + 6.0);
		float edge = holes ? min(mix(0.35, 1.9, h1), v_size.x * 0.10) : 0.0; vec2 bay = B.xy * (holes ? vec2(0.88 + 0.50 * h2, 1.0) : curtain ? vec2(1.0 + floor(h2 * 2.0) * 0.45, 1.0) : vec2(1.0));
		vec2 area = vec2(v_size.x - 2.0 * edge, v_size.y), num = max(floor(area / bay + 0.5), vec2(1.0)), cell = max(area / num, vec2(0.05)), at = vec2(UV.x - edge, UV.y);
		vec2 q = at / cell, id = floor(q), p = (q - id - 0.5) * cell, hw = B.zw * cell * 0.5, w = fw / cell;
		if (B.z > 0.99) hw.x = cell.x;
		float within = step(0.0, id.x) * step(id.x, num.x - 0.5), arch = 0.0, off = 0.0; vec2 pn = s_pane[st].xy;
		if (holes) {
			float odd = mod(id.x, 2.0), third = mod(id.x, 3.0) - 1.0; hw.x *= 0.86 + 0.34 * h3; hw.y *= 0.86 + 0.24 * hash11(seed * 17.0);
			if (C.z < 0.01 || D.a > 0.5) {
				if (h1 < 0.30) off = (0.5 - odd) * 2.0 * max(cell.x * 0.5 - hw.x - 0.16, 0.0) * 0.85;
				else if (h1 < 0.55) { hw.x = min(hw.x * (odd < 0.5 ? 1.42 : 0.62), cell.x * 0.45); hw.y *= odd < 0.5 ? 1.0 : 0.80; }
				else if (h1 < 0.78) { off = -third * max(cell.x * 0.5 - hw.x - 0.12, 0.0) * 0.9; hw.x *= third == 0.0 ? 1.12 : 0.84; }
				arch = h2 < 0.30 ? 0.16 : 0.0;
			}
			if (id.y > num.y - 1.5 && num.y > 3.5) { hw.y *= h3 < 0.5 ? 0.74 : 0.94; if (h3 > 0.62) arch = 0.62; }
			else if (id.y < 2.5 && id.y > 0.5) { hw.y = min(hw.y * 1.18, cell.y * 0.43); hw.x *= 1.06; }
			p.x -= off; if (D.a > 0.5) pn = h3 < 0.62 ? vec2(1.0, 2.0) : h3 < 0.82 ? vec2(2.0, 2.0) : vec2(2.0, 3.0);
			else pn = h3 < 0.40 ? vec2(1.0, 2.0) : h3 < 0.55 ? vec2(3.0, 3.0) : pn;
		}
		float plant = !holes && num.y > 16.0 ? step(mod(id.y + floor(h1 * 9.0), 15.0 + floor(h2 * 8.0)), 0.5) : 0.0;      // floors of machines behind louvres
		float near = 1.0 - smoothstep(0.10, 0.45, px / min(cell.x, cell.y) * 1.0);
		// strips between the piers lie back, the glass deeper still
		vec2 d1 = V.xy / V.z * C.z * near; float inx = abs(p.x + d1.x) < hw.x ? 1.0 : 0.0;
		float colx = mix(cover(p.x / cell.x, hw.x / cell.x, w.x), step(abs(p.x), hw.x), near);
		vec2 p1 = p + d1, d2 = V.xy / V.z * C.x * near, p2 = p1 + d2;
		float open = cover(p1.x / cell.x, hw.x / cell.x, w.x) * cover(p1.y / cell.y, hw.y / cell.y, w.y) * within;
		float top1 = hw.y - arch * hw.x * p1.x * p1.x / (hw.x * hw.x), top2 = hw.y - arch * hw.x * p2.x * p2.x / (hw.x * hw.x);
		open *= mix(1.0, smoothstep(top1 + px, top1 - px, p1.y), near * step(0.01, arch)); colx *= within;
		float side = near * colx * (1.0 - inx);      // flank of a pier
		vec3 body = mix(wall, span, colx * (1.0 - side));
		vec2 in2 = step(abs(p2), hw); in2.y *= step(p2.y, top2); float reveal = near * open * (1.0 - in2.x * in2.y);
		glass = open * (1.0 - reveal) * (1.0 - side);
		// frames
		vec2 g = (p2 / hw * 0.5 + 0.5) * pn; vec2 gs = 2.0 * hw / pn; vec2 e = (0.5 - abs(fract(g) - 0.5)) * gs;
		vec2 rim = hw - abs(p2); rim.y = min(rim.y, top2 - p2.y);
		float bar = 1.0 - smoothstep(0.028, 0.028 + px * 1.2, min(e.x, e.y)); if (holes) bar = max(bar, 1.0 - smoothstep(0.075, 0.075 + px * 1.2, min(rim.x, rim.y))); bar *= smoothstep(0.30, 0.06, px);
		// shadow of the wall on the glass and the strips
		vec2 ls = L.xy / max(L.z, 0.05) * C.x; vec2 s2 = smoothstep(hw + 0.06 + px, hw - px, abs(p2 + ls));
		shade = mix(1.0, mix(mix(1.0, s2.x * s2.y, open), mix(1.0, 0.55, open), 1.0 - near), 1.0);
		if (C.z > 0.0) shade *= mix(1.0, smoothstep(hw.x + 0.1 + px, hw.x - px, abs(p1.x + L.x / max(L.z, 0.05) * C.z)), colx * near);
		ao = 1.0 - 0.4 * reveal - 0.3 * side - 0.12 * colx * step(0.05, C.z);
		c = mix(body, trim * 0.8, reveal);
		// sills and a line of stone at some floors
		float sill = near * step(abs(p.x), hw.x + 0.12) * smoothstep(0.0, 0.03 + px, -p.y - hw.y) * (1.0 - smoothstep(0.14, 0.16 + px, -p.y - hw.y)) * step(C.z, 0.01) * step(0.12, C.x);
		c = mix(c, trim, sill * 0.8);
		if (C.w > 0.5 && mod(id.y, C.w) < 0.5) c = mix(c, trim, 0.7 * (1.0 - colx * open));
		float hf = hash11(seed * 23.0); vec3 frame = holes ? (hf < 0.34 ? vec3(0.50, 0.49, 0.45) : hf < 0.52 ? vec3(0.055, 0.075, 0.06) : hf < 0.68 ? vec3(0.12, 0.065, 0.045) : vec3(0.05)) : mix(trim * 0.6, vec3(0.03), step(0.4, hf));
		if (holes) {      // a lintel, and the dark runs of rain below the sill
			float up = p.y - hw.y; c = mix(c, trim, near * (1.0 - open) * step(0.35, fract(h1 * 7.0)) * step(abs(p.x), hw.x + 0.14) * smoothstep(0.0, 0.03 + px, up) * (1.0 - smoothstep(0.20, 0.23 + px, up)) * step(arch, 0.3) * 0.7);
			float down = -p.y - hw.y, run = texture(tex_macro, vec2(UV.x / 1.9 + seed * 7.0, UV.y / 26.0)).g;
			c *= 1.0 - (1.0 - open) * (0.10 + 0.30 * age) * smoothstep(0.30, 0.75, run) * smoothstep(hw.x + 0.25, hw.x - 0.15, abs(p.x)) * smoothstep(0.0, 0.2, down) * exp(-max(down, 0.0) * 0.8);
			// a few windows were bricked up long ago
			float shut = step(0.965 - 0.05 * age, hash21(id * 1.7 + seed * 41.0)) * open; c = mix(c, wall * (0.82 + 0.3 * hash21(id + 5.0)), shut); glass *= 1.0 - shut;
		}
		if (plant > 0.5) { glass = 0.0; bar = 0.0; float slat = fract(UV.y / 0.24) - 0.5; c = mix(vec3(0.045, 0.047, 0.05), wall, 0.18) * (1.0 + 0.5 * slat * smoothstep(0.12, 0.03, px)); } c = mix(c, frame, glass * bar); glass *= 1.0 - bar;
		// rooms
		float lod = max(log2(max(w.x, w.y) * 2.2), 0.0), k = floor(lod); vec2 i0 = floor(q / exp2(k)), i1 = floor(q / exp2(k + 1.0));
		vec3 li = mix(lights(i0 * (1.0 + k * 0.0) + k * 17.0, seed, D.a, k), lights(i1 + (k + 1.0) * 17.0, seed, D.a, k + 1.0), fract(lod));
		if (D.a < 2.5) {
			float r = hash21(id + seed * 7.0), blind = step(curtain ? 0.72 : 0.42, r) * step(1.0 - 1.1 * fract(r * 9.0), (p2.y / hw.y) * 0.5 + 0.5);
			float r2 = hash21(id * 1.3 + seed * 19.0 + 2.0); if (holes && D.a > 0.5 && r2 < 0.42) blind = max(blind, step(hw.x * (0.35 + 1.2 * r2), abs(p2.x + (r2 - 0.2) * 0.3)));      // curtains drawn to the sides
			vec3 in_ = vec3(0.045, 0.043, 0.04); float deep = 1.0;
			if (dist < 420.0 && px < 0.35) {      // the room behind: walls, floor, ceiling with lamps
				vec3 o = vec3(p2 + 0.5 * cell, 0.0), far = vec3(step(vec2(0.0), V.xy) * cell, 5.0), t = (far - o) / (sign(V + 1e-5) * max(abs(V), vec3(1e-3)));
				float tt = max(min(t.x, min(t.y, t.z)), 0.0); vec3 hp = o + V * tt; vec3 rc = tt == t.y ? (V.y > 0.0 ? vec3(0.75) : vec3(0.22, 0.17, 0.13)) : tt == t.z ? vec3(0.42, 0.38, 0.33) * (0.6 + 0.4 * step(0.4, fract(r * 13.0))) : vec3(0.5, 0.47, 0.42);
				if (tt == t.y && V.y > 0.0 && D.a < 0.5) rc *= 1.0 + 3.0 * step(abs(fract(hp.z / 1.6) - 0.5), 0.12);
				deep = 1.6 * exp(-hp.z * 0.22); in_ = rc * deep * 0.09; li *= mix(vec3(1.0), rc * deep * 1.5, smoothstep(420.0, 260.0, dist));
			}
			vec3 cloth = mix(vec3(0.62, 0.59, 0.52), vec3(0.34, 0.35, 0.37), fract(r * 5.0)) * (0.65 + 0.6 * fract(r * 17.0)); if (fract(r * 29.0) > 0.86) cloth *= vec3(0.75, 0.55, 0.42);
			in_ = mix(in_ * (0.5 + 1.1 * fract(r * 37.0)), cloth * 0.42, blind); li *= mix(1.0, 0.55, blind * near);
			Gl.rgb = mix(Gl.rgb * 0.35, in_, D.a < 0.5 && C.y > 0.5 ? 0.35 : 0.8);
			glow += li * glass * 0.95 * lamps_on();
		}
		if (holes && D.a > 0.5 && near > 0.0 && hash21(id * 2.1 + seed * 61.0) > 0.86 - 0.10 * age) {      // cooling boxes hang in some windows
			vec2 b = vec2(p2.x, p2.y + hw.y - 0.24); float box = step(abs(b.x), min(0.36, hw.x)) * step(abs(b.y), 0.24) * open * near;
			c = mix(c, vec3(0.40, 0.39, 0.36) * (0.75 + 0.3 * step(0.0, fract(b.y / 0.07) - 0.5) * smoothstep(0.05, 0.02, px)), box); glass *= 1.0 - box; shade = mix(shade, 1.0, box);
			c *= 1.0 - 0.35 * near * step(abs(p.x), 0.40) * smoothstep(-0.7, 0.0, p.y + hw.y) * step(p.y, -hw.y);
		}
		if (curtain && glass > 0.0) {      // panes bulge a little and none hangs quite straight
			float tone_ = hash21(id * 1.9 + seed * 33.0); Gl.rgb *= 0.72 + 0.6 * tone_; vec2 b = p / cell;
			nn = normalize(n + (T * b.x + U * b.y) * 0.030 * smoothstep(0.5, 0.1, w.x) + (T * (tone_ - 0.5) + U * (fract(tone_ * 7.0) - 0.5)) * 0.030);
		} else if (dist < 900.0 && glass > 0.0) { vec2 wob = vec2(hash21(id + 3.0 + seed), hash21(id + 9.0 + seed)) - 0.5; nn = normalize(n + (T * wob.x + U * wob.y) * (holes ? 0.070 : 0.026) * smoothstep(900.0, 300.0, dist) + (T * (m.r - 0.5) + U * (m.a - 0.5)) * 0.012); }
	}
	if (tex >= 0 && px < 1.2 && kind != 6) {      // grain of the material
		float t = TILE[tex]; vec3 uv = vec3(UV / t + seed * 3.0, float(tex)); float f = smoothstep(1.2, 0.3, px) * (1.0 - glass);
		if (tex == 0 || tex == 15) uv.xy *= 1.7; vec4 a = texture(tex_albedo, uv); if (tex == 0 || tex == 15) a.rgb = mix(vec3(dot(a.rgb, vec3(0.4, 0.3, 0.3))), a.rgb, 0.12) * 0.75 + 0.12;      // town stone is washed, no moss
		c = mix(c, c * a.rgb * 2.0, f * (flat_ ? 0.6 : 0.9));
		if (px < 0.12) { vec2 q = texture(tex_normal, uv).rg * 2.0 - 1.0; nn = normalize(mix(nn, normalize(T * q.x + U * -q.y + n * 0.9), f * smoothstep(0.12, 0.04, px))); }
	}
	if (!flat_ && glass < 1.0) {      // soot and rain on the walls
		vec4 run = texture(tex_macro, UV / vec2(13.0, 47.0) + seed); float dirt = smoothstep(0.45, 0.85, run.g) * 0.20 + (1.0 - smoothstep(0.0, 14.0, h)) * 0.10;
		vec4 patch_ = texture(tex_macro, UV / vec2(9.0, 7.0) + seed * 3.7), streak = texture(tex_macro, vec2(UV.x / 3.4 + seed * 11.0, UV.y / 61.0)); float old = 0.35 + 0.65 * age;
		dirt += old * (0.26 * smoothstep(0.48, 0.80, streak.r) * smoothstep(0.0, 30.0, UV.y + 8.0) + 0.20 * smoothstep(3.5, 0.0, v_size.y - UV.y)); dirt = min(dirt, 0.62);
		c *= (0.80 + 0.42 * m.r) * (1.0 + old * 0.34 * (patch_.b - 0.5)) * (1.0 - dirt);
	}
	float f0 = mix(0.075, 0.30, C.y), nv = clamp(dot(-view, nn), 0.0, 1.0), fres = (f0 + (1.0 - f0) * pow(1.0 - nv, 5.0)) * glass; fres = min(fres, 0.98);
	ALBEDO = mix(c, Gl.rgb, glass) * (1.0 - fres);
	if (fres > 0.004) glow += mirror(v_w, reflect(view, nn), sky, dist < 3500.0) * fres * mix(1.0, shade, 0.25);
	// sun disc in the glass
	float sd = max(dot(reflect(view, nn), g_sun_dir), 0.0); glow += g_sun_color * v_far * sun * fres * (2.2 * pow(sd, 900.0) + 0.10 * pow(sd, 60.0)) * step(0.0, g_sun_dir.y);
	// street lamps from below
	glow += ALBEDO * STREET_LIGHT * lamps_on() * 0.55 * exp(-max(h, 0.0) / 9.0) * step(-0.5, n.y) * (flat_ ? 0.3 : 1.0) * smoothstep(-20.0, 0.0, h);
	glow += ALBEDO * STREET_LIGHT * lamps_on() * 0.020 * exp(-max(h, 0.0) / 120.0);      // glow of the whole city
	if (!(dot(ALBEDO, vec3(1.0)) >= 0.0)) ALBEDO = vec3(0.12);
	EMISSION = glow; ROUGHNESS = mix(rough, 0.25, glass); METALLIC = metal; SPECULAR = 0.5 * (1.0 - glass);
	AO = ao * mix(0.32, 1.0, sky); AO_LIGHT_AFFECT = 0.0;
	v_sun = sun * shade; v_back = (flat_ ? 0.05 : 0.095) * mix(0.5, 1.0, sky) * ao;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	if (!(dot(EMISSION, vec3(1.0)) >= 0.0 && dot(EMISSION, vec3(1.0)) < 2000.0)) EMISSION = vec3(0.0);
	if (!(dot(NORMAL, NORMAL) > 0.1)) NORMAL = vec3(0.0, 0.0, 1.0);
}
