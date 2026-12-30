// Painted things: bridges, cranes, ships, street furniture, vehicles. COLOR: root of the colour, kind (build/kit.py). INSTANCE_CUSTOM.x: colour or picture.
// MOVING (traffic): custom = slot, metres in a cycle, slots in a cycle + 32 x (mode + 4 x paint), delay or speed.
#include "res://city/city.gdshaderinc"
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float reach = 900.0;
uniform float moving_ship = 0.0;
varying flat vec4 v_i;
varying vec4 v_c;
varying vec3 v_n;
#include "res://city/light.gdshaderinc"
#include "res://city/traffic.gdshaderinc"
vec3 paint_of(float r, float p) {
	if (p > 2.5) return mix(vec3(0.50, 0.49, 0.46), vec3(0.05, 0.10, 0.22), step(0.6, r));
	if (p > 1.5) return mix(vec3(0.10, 0.22, 0.38), vec3(0.52, 0.53, 0.52), step(0.5, r));
	if (p > 0.5) return vec3(0.62, 0.33, 0.012);
	float k = fract(r * 13.7);
	return r < 0.24 ? vec3(0.012) : r < 0.44 ? vec3(0.50) : r < 0.60 ? vec3(0.20, 0.205, 0.21) : r < 0.72 ? vec3(0.075) : r < 0.80 ? vec3(0.20, 0.012, 0.01) : r < 0.89 ? vec3(0.012, 0.035, 0.12) : r < 0.94 ? vec3(0.02, 0.06, 0.035) : mix(vec3(0.17, 0.12, 0.07), vec3(0.03, 0.10, 0.13), k);
}
void vertex() {
	v_i = INSTANCE_CUSTOM; v_c = COLOR; v_c.rgb *= v_c.rgb;
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz, w; float size = 1.0;
#ifdef MOVING
	vec4 id; vec3 at = traffic_place(MODEL_MATRIX, INSTANCE_CUSTOM, TIME, id);
	float d = distance(cam, at); size = (1.0 - smoothstep(reach * 0.93, reach, d)) * id.y; v_i = id;
	w = at + mat3(MODEL_MATRIX) * (VERTEX * size);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
#else
	float d = distance(cam, MODEL_MATRIX[3].xyz); size = 1.0 - smoothstep(reach * 0.93, reach, d);
	VERTEX *= size; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
	v_n = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
	v_w = w; v_far = city_far(w);
}
void fragment() {
	int k = int(v_c.a * 255.0 + 0.5); vec3 c = v_c.rgb, n = normalize(v_n), view = normalize(v_w - CAMERA_POSITION_WORLD), glow = vec3(0.0);
	float rough = 0.6, mirror_ = 0.0, sky = open_sky(v_w, n), night = lamps_on(), h = v_w.y - LEVEL, dist = length(VERTEX);
	vec4 m = texture(tex_macro, UV / 13.0 + v_w.xz * 0.003);
	if (k == 1) { c *= 0.75 + 0.5 * m.r; c = mix(c, vec3(0.13, 0.055, 0.025), 0.35 * smoothstep(0.62, 0.9, m.b)); rough = 0.55; }
	else if (k == 2) { c *= texture(tex_albedo, vec3(UV / 12.0, 1.0)).rgb * 2.0 * (0.8 + 0.4 * m.r); rough = 0.9; }
	else if (k == 3) { glow = c * 3.2 * night; c *= 0.5; }
	else if (k == 5) { mirror_ = 0.09; c = vec3(0.012, 0.016, 0.02); rough = 0.2; }
	else if (k == 6) { c *= texture(tex_albedo, vec3(UV / 5.0, 0.0)).rgb * 2.0 * (0.72 + 0.5 * m.r); rough = 0.9; }
	else if (k == 8) { c *= 0.7 + 0.5 * m.r; rough = 0.9; }
	else if (k == 9) {      // road on a bridge
		float x = UV.y, w = UV2.x; c *= texture(tex_albedo, vec3(UV / 6.0, 14.0)).rgb * 2.0; float px = length(vec2(dFdx(UV.y), dFdy(UV.y)));
		if (w > 8.0) { float l = abs(fract((x - 0.5 * w) / 3.5 + 0.5) - 0.5) * 3.5, mid = abs(x - 0.5 * w); float line = (1.0 - smoothstep(0.08, 0.08 + px, l)) * step(0.45, fract(UV.x / 10.0)) * step(2.0, mid) * step(mid, 0.5 * w - 2.0); c = mix(c, vec3(0.55), line * 0.8); c = mix(c, vec3(0.5, 0.32, 0.02), (1.0 - smoothstep(0.12, 0.12 + px, abs(mid - 0.22))) * 0.8); }
		glow += c * STREET_LIGHT * 0.8 * night; rough = mix(0.9, 0.2, g_wetness * 0.8);
	}
	else if (k == 10) {
#ifdef MOVING
		c = paint_of(v_i.x, v_i.z); mirror_ = 0.05; rough = 0.3;
#else
		c *= paint_of(v_i.x, 0.0); mirror_ = 0.03; rough = 0.4;
#endif
	}
	else if (k == 11) {
		vec2 uv = clamp(UV, 0.002, 0.998); float i = floor(fract(v_i.x * 7.13 + 0.01) * 16.0);
		vec2 o = vec2(mod(i, 4.0), floor(i / 4.0)); vec4 s = textureGrad(signs, (o + uv) / 4.0, dFdx(UV) / 4.0, dFdy(UV) / 4.0);
		c = s.rgb * 0.5; float pulse_ = 0.85 + 0.15 * sin(TIME * (0.6 + v_i.x) + v_i.x * 40.0);
		glow = s.rgb * (mix(0.25, 3.4, night) * pulse_) * (v_i.y > 0.5 ? 1.0 : 0.6);
		if (v_i.y > 0.5 && dist < 260.0) { vec2 g = abs(fract(UV * UV2 * 5.0) - 0.5); glow *= mix(1.0, 0.55 + 0.75 * step(max(g.x, g.y), 0.38), smoothstep(120.0, 40.0, dist)); }
	}
	else if (k == 12) { glow = c * 6.0 * night; }
	else if (k == 13) { c = vec3(0.10, 0.006, 0.004); glow = vec3(1.0, 0.03, 0.015) * 2.0 * night; }
	else if (k == 14) { c *= 0.6 + 0.8 * m.r; rough = 0.9; }
	vec3 r = reflect(view, n);
	if (mirror_ > 0.0) { float f = mirror_ + (1.0 - mirror_) * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0); glow += mirror(v_w, r, sky, false) * f; }
	glow += c * STREET_LIGHT * night * 0.6 * exp(-max(h - 1.0, 0.0) / 8.0) * in_city((v_w.xz - C_AT) / C_SIZE);
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.4; EMISSION = glow; AO = mix(0.35, 1.0, sky) * (n.y < -0.5 ? 0.6 : 1.0); AO_LIGHT_AFFECT = 0.0;
	v_sun = sun_in_city(v_w, n) * v_far; v_back = n.y < -0.3 ? 0.10 : 0.05;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
