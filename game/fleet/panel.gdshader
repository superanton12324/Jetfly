shader_type spatial;
// Live instruments of the cockpit. mode 0: six round dials; mode 1: glass screen with horizon, speed, height and heading.
render_mode shadows_disabled;
uniform vec2 att = vec2(0.0);      // roll, pitch (rad)
uniform vec4 air = vec4(0.0);      // km/h, metres, heading, climb m/s
uniform vec4 eng = vec4(0.0);      // rpm, throttle, g, gear
uniform float mode = 0.0;
uniform float top_speed = 500.0;
uniform float night = 0.0;
uniform vec2 size = vec2(3.0, 2.0);
varying vec2 p;
void vertex() { p = vec2(UV.x, 1.0 - UV.y); }

float aa(float d, float w) { return 1.0 - smoothstep(-w, w, d); }
float seg(vec2 q, vec2 a, vec2 b, float w, float x) { vec2 d = b - a; float t = clamp(dot(q - a, d) / dot(d, d), 0.0, 1.0); return aa(length(q - a - d * t) - w, x); }
float digit(vec2 q, int n, float x) {      // q: 0..1 wide, 0..2 high
	int m[10] = int[](0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F);
	int s = m[n]; float r = 0.0; const float w = 0.10;
	if ((s & 1) != 0) r = max(r, seg(q, vec2(0.15, 1.8), vec2(0.85, 1.8), w, x));
	if ((s & 2) != 0) r = max(r, seg(q, vec2(0.85, 1.8), vec2(0.85, 1.0), w, x));
	if ((s & 4) != 0) r = max(r, seg(q, vec2(0.85, 1.0), vec2(0.85, 0.2), w, x));
	if ((s & 8) != 0) r = max(r, seg(q, vec2(0.15, 0.2), vec2(0.85, 0.2), w, x));
	if ((s & 16) != 0) r = max(r, seg(q, vec2(0.15, 1.0), vec2(0.15, 0.2), w, x));
	if ((s & 32) != 0) r = max(r, seg(q, vec2(0.15, 1.8), vec2(0.15, 1.0), w, x));
	if ((s & 64) != 0) r = max(r, seg(q, vec2(0.15, 1.0), vec2(0.85, 1.0), w, x));
	return r;
}
float number(vec2 q, float v, int digits, float h, float x) {      // q from the lower left corner
	q /= h * 0.5; x /= h * 0.5; float r = 0.0; int n = int(abs(v) + 0.5);
	int i = int(floor(q.x / 1.35)); if (i < 0 || i >= digits || q.y < 0.0 || q.y > 2.0) return 0.0;
	int k = digits - 1 - i; int d = n; for (int j = 0; j < k; j++) d /= 10;
	if (d == 0 && k > 0) return 0.0;
	return digit(vec2(q.x - float(i) * 1.35, q.y), d % 10, x);
}
vec3 horizon(vec2 q, float x, float reach) {
	float c = cos(att.x), s = sin(att.x); vec2 r = vec2(c * q.x - s * q.y, s * q.x + c * q.y); float y = r.y + att.y * reach;
	vec3 col = mix(vec3(0.20, 0.10, 0.035), vec3(0.05, 0.22, 0.50), smoothstep(-x, x, y));
	col = mix(col, vec3(0.9), aa(abs(y) - 0.012, x));
	for (int i = 1; i <= 6; i++) { float a = float(i) * 0.1745; float w = (i % 2 == 0) ? 0.22 : 0.13; col = mix(col, vec3(0.85), max(aa(abs(y - a * reach) - 0.007, x), aa(abs(y + a * reach) - 0.007, x)) * aa(abs(r.x) - w, x)); }
	vec3 o = vec3(1.0, 0.62, 0.05); col = mix(col, o, max(seg(q, vec2(-0.55, 0.0), vec2(-0.22, 0.0), 0.022, x), seg(q, vec2(0.22, 0.0), vec2(0.55, 0.0), 0.022, x))); return mix(col, o, aa(length(q) - 0.03, x));
}
float ticks(vec2 q, int n, float from, float span, float x) {
	float a = atan(q.x, q.y); a = mod(a - from + TAU, TAU); float r = length(q); float k = a / span * float(n); float d = abs(k - round(k)) * span / float(n) * r;
	float big = mod(round(k), 2.0) < 0.5 ? 0.66 : 0.76;
	return (k > float(n) + 0.3) ? 0.0 : aa(d - 0.018, x) * aa(abs(r - (0.88 + big) * 0.5) - (0.88 - big) * 0.5, x);
}
float needle(vec2 q, float a, float l, float x) { vec2 d = vec2(sin(a), cos(a)); return max(seg(q, -d * 0.16, d * l, 0.035, x), aa(length(q) - 0.10, x)); }

void fragment() {
	vec3 col = vec3(0.010); float x;
	if (mode < 0.5) {
		vec2 g = p * size; vec2 id = floor(g); vec2 q = (fract(g) - 0.5) * 2.0 / 0.94; x = fwidth(g.x) * 2.2; int k = int(id.x) + int(size.x) * int(id.y);      // row 0 = lower row
		float r = length(q); vec3 w = vec3(0.86, 0.86, 0.80); vec3 f = vec3(0.012);
		const float A = -2.4; const float S = 4.8;
		if (k == 3) { f += w * ticks(q, 20, A, S, x) + vec3(0.1, 0.5, 0.1) * aa(abs(r - 0.92) - 0.03, x) * step(abs(atan(q.x, q.y) + 0.3), 1.2); f = mix(f, w, number(q + vec2(0.34, 0.50), air.x, 3, 0.24, x)); f = mix(f, vec3(1.0), needle(q, A + S * clamp(air.x / top_speed, 0.0, 1.0), 0.80, x)); }
		else if (k == 4) f = horizon(q, x, 1.4);
		else if (k == 5) { f += w * ticks(q, 20, 0.0, TAU, x); f = mix(f, w, number(q + vec2(0.42, 0.50), air.y, 4, 0.24, x)); f = mix(f, vec3(1.0), max(needle(q, air.y / 1000.0 * TAU, 0.80, x), seg(q, vec2(0.0), 0.5 * vec2(sin(air.y / 10000.0 * TAU), cos(air.y / 10000.0 * TAU)), 0.06, x))); }
		else if (k == 0) { f += w * ticks(q, 20, A, S, x) + vec3(0.6, 0.03, 0.02) * aa(abs(r - 0.92) - 0.03, x) * step(abs(atan(q.x, q.y) - 2.2), 0.22); f = mix(f, vec3(1.0), needle(q, A + S * clamp(eng.x * 0.9, 0.0, 1.0), 0.80, x)); }
		else if (k == 1) { float h = radians(air.z); vec2 z = vec2(cos(h) * q.x + sin(h) * q.y, -sin(h) * q.x + cos(h) * q.y); z = vec2(cos(h) * q.x - sin(h) * -q.y, cos(h) * q.y - sin(h) * q.x); f += w * ticks(z, 36, 0.0, TAU, x); f = mix(f, vec3(0.9, 0.1, 0.05), seg(z, vec2(0.0, 0.40), vec2(0.0, 0.62), 0.05, x)); f = mix(f, vec3(1.0, 0.62, 0.05), max(seg(q, vec2(0.0, -0.4), vec2(0.0, 0.32), 0.04, x), max(seg(q, vec2(-0.32, 0.02), vec2(0.32, 0.02), 0.04, x), seg(q, vec2(-0.14, -0.34), vec2(0.14, -0.34), 0.03, x)))); }
		else { f += w * ticks(q, 12, A - 1.6 + 2.4 - 2.4, S, x); f = mix(f, vec3(1.0), needle(q, -1.5708 + clamp(air.w / 25.0, -1.0, 1.0) * 2.2, 0.80, x)); }
		col = mix(vec3(0.035, 0.036, 0.038), f, aa(r - 0.94, x)); col = mix(col, vec3(0.12), aa(abs(r - 0.96) - 0.035, x));
	} else if (mode > 2.5) {      // engines: two dials, bars, lines of figures
		vec2 q = (p - 0.5) * 2.0; x = fwidth(q.y) * 1.3; vec3 w = vec3(0.85); vec3 gr = vec3(0.10, 0.95, 0.35);
		for (int i = -1; i <= 1; i += 2) {
			vec2 a = (q - vec2(0.42 * float(i), 0.42)) / 0.36; float r = length(a); float t = atan(a.x, a.y) + 2.2; float v = clamp(eng.x, 0.0, 1.05) * 3.9;
			col = mix(col, vec3(0.10, 0.13, 0.15), aa(r - 0.84, x * 2.8) * step(0.0, t) * step(t, v));
			col = mix(col, w, aa(abs(r - 0.92) - 0.025, x * 2.8) * step(0.0, t) * step(t, 3.9)); col = mix(col, vec3(1.0, 0.08, 0.04), aa(abs(r - 0.92) - 0.05, x * 2.8) * step(3.75, t) * step(t, 3.9));
			float n = v - 2.2; col = mix(col, vec3(1.0), seg(a, vec2(0.0), 0.88 * vec2(sin(n), cos(n)), 0.025, x * 2.8));
			col = mix(col, gr, number(q - vec2(0.42 * float(i) - 0.02, 0.44), eng.x * 97.0, 3, 0.16, x));
			for (int k = 0; k < 4; k++) { float g = -0.10 - 0.17 * float(k); col = mix(col, k == 2 ? w : gr, number(q - vec2(0.52 * float(i) - 0.14, g - 0.08), k == 0 ? 340.0 + 390.0 * eng.x : (k == 1 ? 58.0 + 40.0 * eng.x : (k == 2 ? 400.0 + 2300.0 * eng.x * eng.x : 84.0)), 4, 0.105, x)); }
		}
		for (int k = 0; k < 4; k++) col = mix(col, vec3(0.05, 0.55, 0.75), aa(abs(q.y + 0.13 + 0.17 * float(k)) - 0.012, x) * step(abs(q.x), 0.10));
		col = mix(col, w, aa(abs(q.y + 0.02) - 0.004, x) * step(abs(q.x), 0.92)); 
		for (int k = 0; k < 3; k++) { vec2 a = q - vec2(-0.3 + 0.3 * float(k), -0.86); vec2 e = abs(a) - vec2(0.09, 0.055); col = mix(col, mix(vec3(0.10), gr, eng.w), aa(max(e.x, e.y), x)); }
		vec2 e = abs(p - 0.5) * 2.0; col *= step(max(e.x, e.y), 0.985);
	} else if (mode > 1.5) {      // map: compass arc, rings, route
		vec2 q = (p - 0.5) * 2.0; x = fwidth(q.y) * 1.3; vec3 w = vec3(0.85); vec2 a = q - vec2(0.0, -0.62); float r = length(a); float h = radians(air.z);
		float t = atan(a.x, a.y) + h; float d5 = abs(fract(t / 0.17453 + 0.5) - 0.5) * 0.17453 * r; float d1 = abs(fract(t / 0.087266 + 0.5) - 0.5) * 0.087266 * r;
		float in_arc = step(abs(atan(a.x, a.y)), 1.05);
		col = mix(col, w, in_arc * max(aa(abs(r - 1.25) - 0.006, x), max(aa(d5 - 0.006, x) * aa(abs(r - 1.21) - 0.04, x), aa(d1 - 0.004, x) * aa(abs(r - 1.23) - 0.02, x))));
		for (int i = 1; i <= 2; i++) col = mix(col, vec3(0.30), in_arc * aa(abs(r - 0.417 * float(i)) - 0.004, x) * step(0.5, fract(t * 9.0)));
		vec2 m = vec2(cos(h) * a.x + sin(h) * a.y, -sin(h) * a.x + cos(h) * a.y);      // north up
		vec3 mg = vec3(0.95, 0.15, 0.85); vec2 p0 = vec2(0.0), p1 = vec2(0.16, 0.42), p2 = vec2(0.52, 0.66), p3 = vec2(0.42, 1.15);
		float clip = step(r, 1.17); col = mix(col, mg, clip * max(seg(m, p0, p1, 0.008, x), max(seg(m, p1, p2, 0.008, x), seg(m, p2, p3, 0.008, x))));
		vec2 wp[5] = vec2[](p1, p2, vec2(-0.45, 0.55), vec2(-0.72, -0.2), vec2(0.65, -0.35));
		for (int i = 0; i < 5; i++) { vec2 e = abs(m - wp[i]); col = mix(col, i < 2 ? w : vec3(0.05, 0.65, 0.85), clip * aa(abs(e.x + e.y - 0.045) - 0.007, x)); }
		col = mix(col, vec3(1.0), max(seg(a, vec2(0.0, 0.06), vec2(-0.05, -0.07), 0.008, x), max(seg(a, vec2(0.0, 0.06), vec2(0.05, -0.07), 0.008, x), seg(a, vec2(-0.05, -0.07), vec2(0.05, -0.07), 0.008, x))));
		col = mix(col, vec3(0.0), step(abs(q.x), 0.20) * step(0.74, q.y)); col = mix(col, w, number(q - vec2(-0.16, 0.77), air.z, 3, 0.16, x));
		col = mix(col, vec3(0.10, 0.95, 0.35), number(q - vec2(-0.93, 0.80), air.x, 4, 0.12, x));
		vec2 e = abs(p - 0.5) * 2.0; col *= step(max(e.x, e.y), 0.985);
	} else {
		vec2 q = (p - 0.5) * 2.0; q.x *= 1.0; x = fwidth(q.y) * 1.3; vec3 w = vec3(0.92); vec3 gr = vec3(0.10, 0.95, 0.35);
		if (abs(q.x) < 0.52 && q.y > -0.62 && q.y < 0.86) col = horizon((q - vec2(0.0, 0.12)) * 1.3, x * 1.3, 1.3);
		vec2 a = q - vec2(-0.76, 0.12);      // speed tape
		if (abs(a.x) < 0.20 && abs(a.y) < 0.72) { col = vec3(0.05, 0.055, 0.065); float v = air.x / 20.0 + a.y * 5.0; col = mix(col, w, aa(abs(v - round(v)) / 5.0 - 0.006, x) * step(0.10, a.x)); }
		if (abs(a.x) < 0.22 && abs(a.y) < 0.10) { col = vec3(0.0); col = mix(col, gr, number(a + vec2(0.20, 0.07), air.x, 4, 0.14, x)); }
		a = q - vec2(0.76, 0.12);      // height tape
		if (abs(a.x) < 0.20 && abs(a.y) < 0.72) { col = vec3(0.05, 0.055, 0.065); float v = air.y / 50.0 + a.y * 5.0; col = mix(col, w, aa(abs(v - round(v)) / 5.0 - 0.006, x) * step(a.x, -0.10)); }
		if (abs(a.x) < 0.22 && abs(a.y) < 0.10) { col = vec3(0.0); col = mix(col, gr, number(a + vec2(0.20, 0.07), air.y, 4, 0.14, x)); }
		a = q - vec2(0.0, -0.80);      // heading and engine
		col = mix(col, w, number(a + vec2(0.14, 0.02), air.z, 3, 0.16, x));
		if (abs(a.x + 0.62) < 0.26 && abs(a.y) < 0.05) col = mix(vec3(0.06), gr, step(a.x + 0.88, 0.52 * eng.x));
		if (abs(a.x - 0.62) < 0.26 && abs(a.y) < 0.05) col = mix(vec3(0.06), vec3(0.1, 0.6, 1.0), step(a.x - 0.36, 0.52 * eng.y));
		vec2 e = abs(p - 0.5) * 2.0; col *= step(max(e.x, e.y), 0.985);
	}
	ALBEDO = col * (mode < 0.5 ? 0.9 : 0.05);
	EMISSION = col * (mode < 0.5 ? mix(0.03, 0.22, night) : mix(0.9, 0.35, night));
	ROUGHNESS = 0.14; SPECULAR = 0.4;
}
