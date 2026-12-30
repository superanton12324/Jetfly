shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Streets, pavements, yards, lawns, docks, apron and runway: drawn from a picture of distances (city/build/shore.py) and the plan of the streets.
#include "res://city/city.gdshaderinc"
uniform sampler2D ground : filter_linear, repeat_disable;      // r metres to the kerb / 32 + .5, b the same for the airport
uniform sampler2D place : filter_nearest, repeat_disable;       // g: kind of place, 255 nothing
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform bool edge = false;
#include "res://city/light.gdshaderinc"
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_far = city_far(v_w); }
float line(float d, float w, float px) { return 1.0 - smoothstep(w - 0.5 * px, w + 0.5 * px + 0.01, d); }
void fragment() {
	vec2 u = (v_w.xz - C_AT) / C_SIZE, x = v_w.xz; vec4 g = textureLod(ground, u, 0.0); float kind = floor(textureLod(place, u, 0.0).g * 255.0 + 0.5);
	if (kind > 250.0) { if (edge) discard; kind = 0.0; }
	float r = (g.r - 0.5) * 32.0, a = (g.b - 0.5) * 32.0, px = max(length(vec2(dFdx(x.x), dFdx(x.y))), length(vec2(dFdy(x.x), dFdy(x.y)))), pc = clamp(px, 0.02, 3.0);
	vec4 m = texture(tex_macro, x / 61.0), m2 = texture(tex_macro, x / 17.0 + 0.3); vec3 c, n = vec3(0.0, 1.0, 0.0), glow = vec3(0.0); float rough = 0.9, layer = 14.0, tile = 6.0;
	bool east = x.x > -3000.0; vec2 o = east ? vec2(-2834.0, 11200.0) : vec2(-5612.0, 10560.0), P = vec2(232.0, 80.0);
	vec2 e = (fract((x - o) / P + 0.5) - 0.5) * P; vec2 half_ = east ? vec2(8.0, 5.0) : vec2(13.0, 6.0);      // metres from the nearest avenue and street
	float road = 1.0 - smoothstep(-0.5 * pc, 0.5 * pc, r);
	if (kind == 3.0 || kind == 4.0) {
		c = kind == 3.0 ? vec3(0.27, 0.265, 0.25) : vec3(0.105, 0.105, 0.108); layer = kind == 3.0 ? 1.0 : 14.0; tile = kind == 3.0 ? 12.0 : 6.0;
		c *= 0.82 + 0.36 * m.r; vec2 j = abs(fract(x / 7.5) - 0.5) * 7.5; if (kind == 3.0) c *= 1.0 - 0.3 * line(3.75 - max(j.x, j.y), 0.05, pc);
		float rz = abs(x.y - 14600.0), along = min(x.x + 2950.0, -350.0 - x.x);
		if (rz < 30.0 && kind == 4.0) c = mix(c, vec3(0.028), 0.75 * smoothstep(9.0, 2.0, abs(rz - 4.5)) * smoothstep(150.0, 330.0, along) * smoothstep(800.0, 500.0, along) * (0.6 + 0.6 * m2.r));
		float shoulder = rz < 60.0 ? smoothstep(22.5, 22.6 + pc, rz) : 0.0; c = mix(c, vec3(0.075, 0.074, 0.072), shoulder * step(rz, 40.0) * (kind == 4.0 ? 1.0 : 0.0));
		glow = kind == 3.0 ? c * vec3(1.0, 0.86, 0.68) * 0.9 * g_night : vec3(0.0);
	} else if (road > 0.01) {
		c = vec3(0.062, 0.062, 0.064) * (0.78 + 0.5 * m.r); c = mix(c, vec3(0.036), 0.5 * step(0.62, m2.g)); 
		bool ave = abs(e.x) < half_.x, str = abs(e.y) < half_.y; float paint = 0.0; vec3 col = vec3(0.60);
		bool grid = east || (x.x > -5630.0 && x.x < -3740.0 && x.y > 10520.0 && x.y < 14440.0);
		float inner = grid ? 1.0 : 0.0; float wear = 0.55 + 0.6 * m2.r;
		if (grid && ave && !str) {
			float q = abs(e.y) - half_.y;      // metres from the crossing
			float zebra = step(1.2, q) * step(q, 4.4) * (1.0 - smoothstep(0.27, 0.27 + pc, abs(fract(e.x / 1.25) - 0.5) * 1.25)); zebra = mix(zebra, step(1.2, q) * step(q, 4.4) * 0.42, smoothstep(0.4, 1.0, pc));
			float lanes = east ? 3.6 : 3.9; float l = abs(fract(e.x / lanes + 0.5) - 0.5) * lanes; float dash = line(l, 0.07, pc) * step(fract(x.y / 9.0), 0.36) * step(6.0, q) * step(1.0, abs(e.x)) * step(abs(e.x), half_.x - 1.2);
			paint = max(zebra, dash); paint = max(paint, line(abs(q - 5.6), 0.22, pc) * step(0.0, e.x * e.y)); float y = line(abs(abs(e.x) - 0.2), 0.07, pc) * step(5.5, q); if (y > paint) { paint = y; col = vec3(0.55, 0.33, 0.02); }
		} else if (grid && str && !ave) {
			float q = abs(e.x) - half_.x; float zebra = step(1.2, q) * step(q, 4.4) * (1.0 - smoothstep(0.27, 0.27 + pc, abs(fract(e.y / 1.25) - 0.5) * 1.25)); zebra = mix(zebra, step(1.2, q) * step(q, 4.4) * 0.42, smoothstep(0.4, 1.0, pc));
			paint = max(zebra, line(abs(abs(e.y) - half_.y + 2.3), 0.05, pc) * step(6.0, q) * 0.6);
		} else if (!grid) paint = line(abs(r + 0.9), 0.08, pc);
		c = mix(c, col, paint * wear * 0.85);
		c = mix(c, vec3(0.022), 0.35 * smoothstep(-0.2, -1.4, r) * smoothstep(-3.2, -1.6, r) * m.a);
		rough = 0.85;
		vec3 pave = vec3(0.23, 0.225, 0.21); c = mix(pave, c, road);
	}
	if (kind < 3.0 || kind == 5.0) if (road < 0.99) {
		vec3 b = vec3(0.235, 0.228, 0.212) * (0.75 + 0.45 * m.r); float s = r;
		vec2 j = abs(fract(x / 1.6) - 0.5) * 1.6; b *= 1.0 - 0.28 * (1.0 - smoothstep(0.02, 0.05 + pc, 0.8 - max(j.x, j.y))) * smoothstep(0.7, 0.1, pc);
		if (kind == 0.0) { float yard = smoothstep(6.0, 9.0, s); float q = hash21(floor(x / vec2(11.0, 24.0))); vec3 y = q < 0.4 ? vec3(0.16, 0.15, 0.135) : q < 0.7 ? vec3(0.055, 0.080, 0.028) : q < 0.85 ? vec3(0.13, 0.095, 0.065) : vec3(0.075); b = mix(b, y * (0.7 + 0.6 * m2.r), yard); }
		else if (kind == 1.0) b = mix(b, mix(vec3(0.050, 0.082, 0.022), vec3(0.085, 0.095, 0.035), m.a) * (0.7 + 0.6 * m2.r), smoothstep(4.4, 4.6 + pc, s));
		else if (kind == 5.0) { b = vec3(0.135, 0.13, 0.12) * (0.7 + 0.6 * m2.r); b = mix(b, vec3(0.5, 0.33, 0.03), 0.6 * line(abs(fract(x.x / 14.0) - 0.5) * 14.0, 0.1, pc)); }
		b = mix(b, vec3(0.34, 0.33, 0.31), 1.0 - smoothstep(0.18, 0.24 + pc, abs(s - 0.1)));      // kerb
		c = road > 0.01 ? mix(b, c, road) : b; layer = road > 0.5 ? 14.0 : 1.0; tile = road > 0.5 ? 6.0 : 12.0;
	}
	float f = smoothstep(1.5, 0.3, px); vec4 t = texture(tex_albedo, vec3(x / tile, layer)); c = mix(c, c * t.rgb * 2.0, 0.8 * f);
	if (px < 0.15) { vec2 q = texture(tex_normal, vec3(x / tile, layer)).rg * 2.0 - 1.0; n = normalize(vec3(q.x, 1.2, q.y)); }
	float sky = open_sky(v_w, vec3(0.0, 1.0, 0.0));
	// pools of the street lamps, headlights in rows
	if (kind != 3.0 && kind != 4.0) {
		float al = abs(e.x) < abs(e.y) * 2.0 ? x.y / 17.0 : x.x / 23.0; float pool = exp(-r * r / 60.0) * (0.55 + 0.45 * cos(al * 6.2831853)) + 0.22 * exp(-max(r, 0.0) / 9.0);
		float bright = 1.0 + 5.0 * exp(-dot(x - vec2(-4900.0, 12970.0), x - vec2(-4900.0, 12970.0)) / 9000.0);
		glow += (c + 0.012) * mix(STREET_LIGHT, vec3(1.0, 0.8, 0.85), clamp(bright - 1.0, 0.0, 1.0) * 0.5) * pool * 1.15 * bright * lamps_on();
	}
	float wet = g_wetness * smoothstep(0.35, 0.75, m2.r * 0.5 + m.a * 0.5 + 0.12 * road);
	c *= 1.0 - 0.45 * g_wetness; rough = mix(rough, 0.12, wet);
	if (wet > 0.05) { vec3 v = normalize(v_w - CAMERA_POSITION_WORLD), rr = reflect(v, normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.8))); float fr = 0.03 + 0.97 * pow(1.0 - max(-v.y, 0.0), 5.0); glow += mirror(v_w, rr, sky, px < 1.0) * fr * wet; }
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.3; EMISSION = glow; AO = mix(0.25, 1.0, sky); AO_LIGHT_AFFECT = 0.0;
	v_sun = sun_in_city(v_w, vec3(0.0, 1.0, 0.0)) * v_far; v_back = 0.05 * (1.0 - sky);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
