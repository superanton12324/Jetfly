shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// One material for all landmark models, so each one is a single draw call.
// UV: metres. UV2.x: layer (+32 indoors). UV2.y: baked sky exposure. COLOR.rgb: tint. COLOR.a: baked lamp light (square root).
// Instance colour multiplies the tint. Layers 0..15 are textures, 16 night lamp, 17 red obstruction light, 18 indoor lamp, 19 window with a room behind, 20 plain paint.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.86, 0.68);
uniform vec3 indoor_color : source_color = vec3(0.98, 0.95, 0.88);

const float TILE[16] = float[](4.0, 12.0, 4.0, 4.0, 3.0, 3.0, 3.0, 2.4, 3.0, 2.4, 3.0, 8.0, 2.0, 4.0, 6.0, 4.0);
const float RUST[16] = float[](0.0, 0.0, 0.8, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.0, 0.0, 0.0);
uniform float rust_more = 0.0;
const float METAL[16] = float[](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.55, 0.0, 0.0, 0.0);

varying flat float v_layer;
varying flat float v_indoor;
varying flat vec3 v_origin;
varying vec3 v_local;
varying float v_sun;
varying float v_bounce;

void vertex() {
	float l = floor(UV2.x + 0.5);
	v_indoor = step(31.5, l);
	v_layer = l - 32.0 * v_indoor;
	v_local = VERTEX;
	v_origin = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_sun = sun_visibility(w) * cloud_shadow(w);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// A box shaped room behind the glass: the view ray is followed to its back wall, side wall, floor or ceiling.
// uv.y grows downwards, dir.z points into the room.
vec3 room(vec2 uv, vec2 size, vec3 dir, float seed, out float lit) {
	vec2 id = floor(uv / size);
	float r = hash(id + floor(seed * 91.0));
	lit = step(0.52, r) * (0.55 + 0.45 * hash(id + 7.0));
	vec3 p = vec3(fract(uv / size) * size, 0.0);
	vec3 far = vec3(step(0.0, dir.xy) * size, 4.5);
	vec3 t = (far - p) / (dir + vec3(1e-5));
	float k = min(t.x, min(t.y, t.z));
	vec3 h = p + dir * k;
	vec3 c = mix(vec3(0.62, 0.58, 0.52), vec3(0.45, 0.52, 0.54), step(0.7, fract(r * 7.0)));
	if (k == t.y) {
		c = dir.y > 0.0 ? vec3(0.22, 0.19, 0.16) : vec3(0.7) + 2.2 * lit * step(abs(fract(h.z / 1.5) - 0.5), 0.12) * step(abs(h.x / size.x - 0.5), 0.3);
	} else if (k == t.z) {
		c = mix(c, vec3(0.16, 0.13, 0.11), step(h.x, size.x * 0.4) * step(size.y * 0.62, h.y));
	}
	c *= exp(-h.z * 0.16);
	// blinds pulled down on some windows
	float blind = step(0.62, fract(r * 13.0)) * step(fract(uv.y / size.y), 0.22 + 0.5 * fract(r * 29.0));
	return mix(c, vec3(0.62, 0.6, 0.55) * (0.8 + 0.2 * step(0.5, fract(uv.y * 16.0))), blind);
}

void fragment() {
	vec3 n = NORMAL;
	v_bounce = 0.13 * (1.0 - v_indoor) * (1.0 - 0.9 * (INV_VIEW_MATRIX * vec4(n, 0.0)).y) * clamp(UV2.y, 0.0, 1.0);
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV), duy = dFdy(UV);
	vec3 cx = cross(dpy, n), cy = cross(n, dpx);
	vec3 T = cx * dux.x + cy * duy.x;
	vec3 B = cx * dux.y + cy * duy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	T *= inv; B *= inv;

	float ao = clamp(UV2.y, 0.0, 1.0);
	float lamp = COLOR.a * COLOR.a * 4.0;
	vec3 lamp_light = mix(lamp_color * g_night, indoor_color * mix(0.75, 1.0, g_night), v_indoor) * lamp;
	int l = int(v_layer + 0.5);
	if (l < 16) {
		vec3 uv = vec3(UV / TILE[l], v_layer);
		vec4 a = texture(tex_albedo, uv);
		vec4 nm = texture(tex_normal, uv);
		vec2 off = v_origin.xz * 0.013;
		vec4 m = texture(tex_macro, UV / 31.0 + off);
		vec4 runs = texture(tex_macro, UV / vec2(13.0, 34.0) + off.yx);
		float outdoor = 1.0 - v_indoor;
		float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
		float wall = 1.0 - smoothstep(0.35, 0.7, abs(up));
		vec3 c = a.rgb * 2.0 * COLOR.rgb;
		c *= 1.0 + (m.r - 0.5) * mix(0.16, 0.34, outdoor);
		c *= 1.0 - 0.26 * smoothstep(0.52, 0.85, runs.g) * wall * outdoor;
		float rust = a.a * RUST[l] * (l == 6 ? 0.4 : 1.0) * mix(0.35, smoothstep(0.42, 0.75, 0.5 * m.r + 0.5 * runs.r), outdoor);
		rust = max(rust, smoothstep(0.62 - 0.3 * rust_more, 0.98 - 0.25 * rust_more, 0.6 * m.r + 0.4 * m.a) * RUST[l] * rust_more);
		rust = max(rust, smoothstep(0.7, 0.98, runs.b) * RUST[l] * 0.55 * wall * outdoor);
		c = mix(c, vec3(0.19, 0.085, 0.035) * (0.6 + 0.8 * m.a), rust);
		// splashed dirt along the ground, dust in corners
		float low = (1.0 - smoothstep(0.0, 0.9 + 0.9 * m.r, v_local.y)) * wall * outdoor;
		c = mix(c, vec3(0.16, 0.14, 0.115), 0.42 * low);
		c *= mix(0.78, 1.0, smoothstep(0.0, 0.55, ao));
		float wet = g_wetness * outdoor * smoothstep(0.35, 0.8, ao);
		ALBEDO = c * (1.0 - 0.35 * wet);
		ROUGHNESS = mix(clamp(nm.b + rust * 0.3 + low * 0.2, 0.05, 1.0), 0.12, wet * smoothstep(0.6, 0.95, up) * 0.85);
		METALLIC = METAL[l] * (1.0 - rust);
		vec2 nxy = nm.rg * 2.0 - 1.0;
		NORMAL = normalize(T * nxy.x - B * nxy.y + n * sqrt(max(1.0 - dot(nxy, nxy), 0.05)));
		EMISSION = ALBEDO * lamp_light * nm.a;
		AO = ao * nm.a;
		if (v_indoor > 0.5) {
			// daylight through the door is added here; AO stays open so floors can mirror the reflection probe
			EMISSION += ALBEDO * sky_color(vec3(0.0, 1.0, 0.0)) * ao * 0.8;
			AO = nm.a;
		}
	} else if (l == 19) {
		vec3 dir = vec3(dot(-VIEW, normalize(T)), dot(-VIEW, normalize(B)), max(dot(VIEW, n), 0.03));
		float lit;
		vec2 size = max(COLOR.rg * 10.0, vec2(1.0));
		vec3 c = room(UV + vec2(0.0, 1000.0 * size.y), size, dir, COLOR.b + fract(v_origin.x * 0.137 + v_origin.z * 0.0731), lit);
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, n), 0.0, 1.0), 5.0);
		ALBEDO = c * 0.16 * (1.0 - f);
		EMISSION = c * vec3(1.0, 0.68, 0.36) * lit * 3.2 * smoothstep(0.15, 0.7, g_night) * (1.0 - f);
		ROUGHNESS = 0.06;
		SPECULAR = 0.75;
		AO = ao;
		// panes are never quite flat, which breaks up the reflection
		vec2 w = texture(tex_macro, UV / 5.0 + COLOR.b).ra - 0.5;
		NORMAL = normalize(n + (T * w.x + B * w.y) * 0.02);
		// double glazing mirrors more of the sky than one surface does
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		EMISSION += sky_color(vec3(r.x, abs(r.y), r.z)) * 0.14 * smoothstep(-0.1, 0.15, r.y) * ao;
	} else if (l == 20) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.55;
		AO = ao;
		EMISSION = ALBEDO * lamp_light;
	} else {
		ALBEDO = COLOR.rgb * 0.5;
		ROUGHNESS = 0.4;
		float on = l == 16 ? smoothstep(0.1, 0.5, g_night) * 16.0 : 5.0;
		if (l == 17) {
			on = mix(0.5, 6.0, g_night) * (0.35 + 0.65 * smoothstep(-0.3, 0.6, sin(g_time * 2.6)));
		}
		EMISSION = COLOR.rgb * on;
	}
}

// The engine's own shading, plus sunlight that mountains and clouds can block.
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 e = LIGHT_COLOR * ATTENUATION * nl * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0);
	DIFFUSE_LIGHT += e / PI;
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR / PI * v_sun * v_bounce * max(g_sun_dir.y, 0.0);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 1e-3), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004), a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float vis = 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-3);
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	SPECULAR_LIGHT += e * SPECULAR_AMOUNT * vis * a2 / (PI * d * d) * (f0 + (1.0 - f0) * pow(1.0 - lh, 5.0));
}
