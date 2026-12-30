shader_type spatial;
// All paving on the base. Shapes come from a distance map, painted lines from segments stored per 8 m cell, runway markings are computed.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://airbase/lit.gdshaderinc"
uniform sampler2D paved_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D zones_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D cells_tex : filter_nearest, repeat_disable;
uniform sampler2D segs_tex : filter_nearest, repeat_disable;
uniform sampler2D asphalt_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glyph_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 map_rect;   // corner xz, size xz
uniform float map_range = 12.0;
uniform float cell_size = 8.0;
varying vec3 v_pos;
varying float v_sky;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 l = terrain_light(v_pos);
	v_sun = l.x * cloud_shadow(v_pos);
	v_sky = l.y;
}

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// Covered share of a pixel of width w by a band of half width h around c.
float band(float x, float c, float h, float w) { float d = abs(x - c); return clamp((min(d + 0.5 * w, h) - max(d - 0.5 * w, -h)) / w, 0.0, 1.0); }
float range_(float x, float a, float b, float w) { return band(x, 0.5 * (a + b), 0.5 * (b - a), w); }
float glyph(float i, vec2 q, vec2 dx, vec2 dy) {   // q: units from the middle, glyph is 4 x 6, y up
	vec2 px = vec2(q.x, -q.y) * 11.0 + vec2(32.0, 48.0);
	if (any(lessThan(px, vec2(0.0))) || px.x > 64.0 || px.y > 96.0) return 0.0;
	vec2 s = vec2(11.0 / 512.0, -11.0 / 768.0);
	float v = textureGrad(glyph_tex, (px + vec2(mod(i, 8.0) * 64.0, floor(i / 8.0) * 96.0)) / vec2(512.0, 768.0), dx * s, dy * s).r;
	float w = max(length(dx), length(dy)) * 1.6;
	return clamp((v - 0.5) / clamp(w, 0.12, 1.0) + 0.5, 0.0, 1.0);
}

// x white, y yellow. p from the middle of the runway, len half its length, side: which letters it carries
vec2 runway_paint(vec2 p, float len, bool east, vec2 w, vec2 dx, vec2 dy) {
	float s = p.y > 0.0 ? 1.0 : -1.0, z = len - abs(p.y), x = p.x * s, ax = abs(x), v = 0.0;
	if (z < 0.0) {   // chevrons on the overrun
		float q = mod(z - ax * 1.0, 30.0) - 15.0;
		return vec2(0.0, band(q, 0.0, 0.65, w.x + w.y) * step(ax, 21.5) * step(-198.0, z));
	}
	v = band(ax, 21.9, 0.45, w.x) + range_(z, 0.0, 1.8, w.y) * step(ax, 22.3);
	v += band(x, 0.0, 0.45, w.x) * range_(mod(z - 78.0, 50.0), 0.0, 30.0, w.y) * step(78.0, z);
	if (z < 40.0) v += range_(z, 6.0, 38.0, w.y) * band(mod(ax - 0.1, 3.5), 1.75, 0.9, w.x) * step(ax, 21.0);
	else if (z < 70.0) {
		vec2 k = vec2(1.0 / 1.35, 1.0 / 2.0);
		float d0 = s > 0.0 ? 3.0 : 1.0, d1 = s > 0.0 ? 6.0 : 8.0;
		vec2 q = vec2(x, z - 63.0) * k, sx = vec2(s, -s) * k;
		v += x < 0.0 ? glyph(d0, q + vec2(2.9, 0.0), dx * sx, dy * sx) : glyph(d1, q - vec2(2.9, 0.0), dx * sx, dy * sx);
		v += glyph(east == (s > 0.0) ? 25.0 : 20.0, q + vec2(0.0, 7.6), dx * sx, dy * sx);
	} else if (z < 940.0) {
		v += band(ax, 11.0, 3.0, w.x) * range_(z, 300.0, 345.0, w.y);
		float n = z < 200.0 ? 3.0 : (z > 580.0 && z < 800.0 ? 2.0 : (z > 880.0 ? 1.0 : 0.0));
		float c = z < 200.0 ? 150.0 : (z < 660.0 ? 600.0 : (z < 800.0 ? 750.0 : 900.0));
		float i = clamp(floor((ax - 8.0) / 3.0), 0.0, max(n - 1.0, 0.0));
		if (n > 0.0) v += band(ax, 9.0 + i * 3.0, 0.9, w.x) * band(z, c, 11.25, w.y);
	}
	return vec2(min(v, 1.0), 0.0);
}

const vec3 PAINT[4] = { vec3(0.62, 0.40, 0.055), vec3(0.66, 0.65, 0.61), vec3(0.42, 0.045, 0.03), vec3(0.05, 0.12, 0.35) };

void fragment() {
	vec2 p = v_pos.xz;
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec2 wxy = abs(dx) + abs(dy) + 1e-4;
	float fw = max(length(dx), length(dy)), fmin = min(length(dx), length(dy)) + 1e-4;
	vec2 uv = (p - map_rect.xy) / map_rect.zw;
	// Mip level from the short side of the pixel: seen flat, the long side would blur the runway away.
	float lod = log2(max(fmin * 0.7, 0.01) / 1.25);
	vec2 sd = (textureLod(paved_tex, uv, lod).rg - 0.5) * 2.0 * map_range;
	vec4 n0 = texture(noise_tex, p / 9.0), n1 = texture(noise_tex, p.yx / 71.0), n2 = texture(noise_tex, p / 430.0 + 0.3), n3 = texture(noise_tex, vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6) / 187.0);
	// Grass eats into the edge.
	float edge = -sd.x + (n0.b - 0.5) * 1.1 + (n1.b - 0.5) * 0.9;
	if (edge < 0.0) discard;
	vec4 zone = textureLod(zones_tex, uv, lod - 2.0);
	float is_c = clamp(0.5 - sd.y / max(wxy.x + wxy.y, 0.02), 0.0, 1.0);
	// Two runways: the long one on x = 0, the second on x = -330
	bool west = p.x < -200.0;
	float r_len = west ? 1200.0 : 1500.0;
	vec2 rp = vec2(west ? p.x + 330.0 : p.x, p.y);
	bool rwy = abs(rp.x) < 29.5 && abs(p.y) < r_len + 200.0;
	vec4 mac = texture(macro_tex, p / 64.0), mac2 = texture(macro_tex, vec2(p.y, -p.x) / 151.0 + 0.37);
	vec3 col; vec2 nrm; float rough, height;

	// Asphalt
	vec4 as = texture(asphalt_tex, p / 2.0), as2 = texture(asphalt_tex, p.yx / 5.3);
	float tone = mix(zone.r, 0.36, rwy ? 1.0 : 0.0) - 0.5;
	vec3 a_col = vec3(0.083, 0.081, 0.078) * (1.0 + 0.5 * tone) * mix(0.55, 1.45, as.b) * mix(0.85, 1.15, as2.b);
	a_col *= 1.0 + (mac.g - 0.5) * 0.55 + (n1.r - 0.5) * 0.35 + (n2.r - 0.5) * 0.3;
	float lane = rwy ? rp.x : (abs(sd.x) + 0.7);
	float lj = band(mod(lane + 2.5, 5.0), 2.5, 0.02, wxy.x + wxy.y);
	float crack = max(mac.r, mac2.r * 0.6);
	a_col = mix(a_col, vec3(0.022), max(mac.a * 0.75, lj * 0.5));
	a_col *= 1.0 - 0.6 * crack;
	// Concrete slabs, 7.5 m
	vec4 cs = texture(concrete_tex, p / 4.0), cs2 = texture(concrete_tex, p.yx / 13.0);
	vec2 sl = p / 7.5, id = floor(sl), f = (fract(sl) - 0.5) * 7.5;
	float slab = mix(hash(id), 0.5, smoothstep(2.0, 9.0, fw));
	vec3 c_col = mix(vec3(0.205, 0.197, 0.180), vec3(0.172, 0.172, 0.166), hash(id + 7.0)) * (0.84 + 0.32 * slab) * mix(0.72, 1.28, cs.b) * mix(0.85, 1.15, cs2.b);
	c_col *= 1.0 + (n1.r - 0.5) * 0.6 + (n3.r - 0.5) * 0.5 + (n2.r - 0.5) * 0.3;
	// Every fourth joint is wide and filled with tar.
	vec2 wide = abs(fract(p / 30.0 + 0.5) - 0.5) * 30.0;
	c_col = mix(c_col, vec3(0.03), max(band(wide.x, 0.0, 0.05, wxy.x), band(wide.y, 0.0, 0.05, wxy.y)) * 0.8);
	float joint = max(band(3.75 - abs(f.x), 0.0, 0.022, wxy.x), band(3.75 - abs(f.y), 0.0, 0.022, wxy.y));
	float grime = max(smoothstep(0.7, 0.0, 3.75 - abs(f.x)), smoothstep(0.7, 0.0, 3.75 - abs(f.y))) * n0.b * smoothstep(3.0, 0.5, fw);
	c_col *= 1.0 - 0.32 * grime;
	c_col = mix(c_col, vec3(0.045, 0.042, 0.038), joint * 0.85);
	c_col *= 1.0 - 0.5 * mac.r * step(0.45, hash(id + 3.0));
	col = mix(a_col, c_col, is_c);
	vec2 na = (as.rg - 0.5) * 1.5, nc = (cs.rg - 0.5) * 1.1;
	nrm = mix(na, nc, is_c);
	height = mix(as.a, cs.a, is_c);
	rough = mix(0.86 - 0.1 * as.b, 0.80 - 0.12 * cs.b, is_c);

	// Paint
	float worn = smoothstep(0.30, 0.62, n0.b * 0.55 + n1.b * 0.3 + height * 0.35), pa = 0.0;
	vec3 pc = vec3(0.0);
	if (rwy && abs(rp.x) < 22.8) {
		vec2 q = runway_paint(rp, r_len, !west, wxy, dx, dy);
		pa = max(q.x, q.y); pc = q.x > q.y ? PAINT[1] : PAINT[0] * 0.8;
	}
	if (fmin < 1.4) {
		float cell = texelFetch(cells_tex, ivec2((p - map_rect.xy) / cell_size), 0).r;
		int cnt = int(mod(cell, 32.0)), at = int(cell / 32.0);
		for (int i = 0; i < cnt; i++) {
			ivec2 t = ivec2(((at + i) & 255) * 2, (at + i) >> 8);
			vec4 a = texelFetch(segs_tex, t, 0), b = texelFetch(segs_tex, t + ivec2(1, 0), 0);
			int code = int(b.y + 0.5), st = code & 7;
			float v;
			if (st == 4) {
				vec2 up = a.zw, rt = vec2(-up.y, up.x), q = p - a.xy; float k = 3.0 / b.x;
				v = glyph(b.z, vec2(dot(q, rt), dot(q, up)) * k, vec2(dot(dx, rt), dot(dx, up)) * k, vec2(dot(dy, rt), dot(dy, up)) * k);
			} else {
				vec2 ab = a.zw - a.xy; float L = length(ab); vec2 d = ab / L, q = p - a.xy;
				float u = dot(q, d), c = dot(q, vec2(-d.y, d.x));
				float over = max(max(-u, u - L), 0.0);
				float w = abs(dot(dx, vec2(-d.y, d.x))) + abs(dot(dy, vec2(-d.y, d.x))) + 1e-4;
				float dist = length(vec2(c, over));
				v = band(dist, 0.0, b.x, w);
				if (st == 1) v *= range_(mod(b.w + u, b.z), 0.0, b.z * 0.5, abs(dot(dx, d)) + abs(dot(dy, d)) + 1e-4);
				if (st == 2) col = mix(col, vec3(0.02), band(dist, 0.0, b.x + 0.15, w) * 0.8 * is_c * (0.4 + 0.6 * worn));
			}
			if (v > pa) { pa = v; pc = PAINT[code >> 3]; }
		}
		pa *= smoothstep(1.4, 0.6, fmin);
	}
	pa *= 0.35 + 0.6 * worn;
	pa *= 1.0 - 0.5 * crack - 0.6 * joint * is_c;
	col = mix(col, pc * (0.75 + 0.4 * n1.r) * mix(0.8, 1.1, height), pa);
	rough = mix(rough, 0.62, pa); nrm *= 1.0 - 0.5 * pa;

	// Rubber, wheel paths and oil
	if (rwy) {
		float z = r_len - abs(p.y);
		float t = smoothstep(120.0, 330.0, z) * smoothstep(1000.0, 480.0, z);
		float ax = abs(rp.x), lat = exp(-pow((ax - 2.4) / 1.5, 2.0)) + 0.55 * exp(-pow(ax / 7.0, 2.0));
		vec4 st = texture(noise_tex, p / vec2(11.0, 150.0)), s2 = texture(noise_tex, p / vec2(4.0, 90.0) + 0.5);
		float rub = clamp(t * lat * (0.35 + 1.1 * st.g) * (0.5 + s2.g) + 0.22 * exp(-pow(ax / 6.0, 2.0)) * st.g, 0.0, 0.92);
		col = mix(col, vec3(0.017, 0.0165, 0.017), rub); rough = mix(rough, 0.58, rub);
	}
	col *= 1.0 - zone.g * (0.16 + 0.30 * n0.g) * (0.5 + 0.8 * n1.b);
	float oil = clamp(max(mac.b * (0.25 + 1.6 * zone.b), zone.b * mac2.b * 1.4) * (0.5 + n1.b), 0.0, 1.0) * mix(0.6, 1.0, is_c);
	col = mix(col, col * vec3(0.24, 0.22, 0.20), oil); rough = mix(rough, 0.48, oil * 0.8);
	// Soil and moss near the edge, tufts in the cracks
	float soil = smoothstep(1.5 + 1.2 * n1.r, 0.0, edge) * (0.45 + 0.55 * n0.b);
	col = mix(col, mix(vec3(0.105, 0.085, 0.056), vec3(0.055, 0.066, 0.026), n0.r), soil * 0.8);
	float moss = max(joint * is_c, crack) * smoothstep(0.52, 0.72, n1.a * 0.6 + n0.b * 0.45);
	col = mix(col, vec3(0.042, 0.050, 0.022), moss * 0.7);
	rough = mix(rough, 0.95, max(soil, moss));

	// Water: a few damp spots that never dry, puddles when it is wet
	float low = n1.a * 0.32 + n3.a * 0.38 + n2.a * 0.15 + (1.0 - height) * 0.08 + n0.a * 0.12 + joint * 0.02;
	float lvl = mix(0.800, 0.605, g_wetness);
	float damp = max(smoothstep(lvl - 0.06, lvl - 0.012, low) * 0.8, g_wetness * 0.85);
	float pool = smoothstep(lvl, lvl + 0.012, low) * (rwy ? 0.6 + 0.4 * g_wetness : 1.0);
	damp *= 1.0 - 0.3 * soil;
	col *= mix(1.0, 0.52, damp);
	rough = mix(rough, 0.34, damp * 0.75);
	rough = mix(rough, 0.045, pool); nrm *= 1.0 - 0.97 * pool;
	if (g_rain > 0.01 && fw < 0.06) {
		vec2 c = floor(p * 5.0), q = fract(p * 5.0) - 0.5; float h = hash(c), a = fract(g_time * 1.3 + h * 9.0), r = length(q - (vec2(h, hash(c + 5.0)) - 0.5) * 0.4);
		nrm += normalize(q + 1e-4) * sin((r - a * 0.4) * 50.0) * exp(-pow((r - a * 0.4) * 14.0, 2.0)) * (1.0 - a) * 0.25 * g_rain * max(pool, 0.3 * damp);
	}

	// Lamps along the runway and the street lamps light the ground at night.
	vec3 glow = vec3(0.0);
	if (g_night > 0.01) {
		glow = vec3(1.0, 0.66, 0.34) * zone.a * zone.a * 3.0;
		if (abs(p.y) < r_len + 30.0 && abs(rp.x) < 60.0) {
			vec2 q = vec2(abs(rp.x) - 24.5, mod(p.y + 30.0, 60.0) - 30.0);
			glow += vec3(1.0, 0.80, 0.52) * 4.0 / (dot(q, q) * 0.5 + 1.0);
			q = vec2(rp.x, mod(p.y + 7.5, 15.0) - 7.5);
			glow += vec3(1.0, 0.92, 0.75) * 0.4 / (dot(q, q) * 2.0 + 0.3);
		}
		float tx = abs(p.x - (west ? -480.0 : 200.0));
		if (tx < 40.0 && abs(p.y) < r_len) {
			vec2 q = vec2(tx - 16.0, mod(p.y + 15.0, 30.0) - 15.0);
			glow += vec3(0.08, 0.22, 1.0) * 2.0 / (dot(q, q) * 1.2 + 0.8);
		}
		glow *= g_night;
	}
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	AO = v_sky; AO_LIGHT_AFFECT = 0.0;
	EMISSION = glow * col;
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm.x, 1.0, nrm.y, 0.0)).xyz);
}
