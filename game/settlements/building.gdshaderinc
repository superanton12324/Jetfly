// All buildings, props and (with MOVING) vehicles. UV: metres. UV2.x: layer + 64 x slot (1 wall, 2 roof, 3 accent). UV2.y: baked sky exposure. COLOR.rgb: tint, .a: baked lamp light.
// INSTANCE_CUSTOM: wall, roof, accent index, seed. Layers 0..15 textures, 16 lamp, 17 red light, 19 window with a room behind, 20 plain paint.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://settlements/palette.gdshaderinc"
#include "res://settlements/path.gdshaderinc"
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.80, 0.56);
uniform float reach = 900.0;     // metres; things shrink to end_scale over the last tenth, then disappear
uniform float end_scale = 0.0;
uniform sampler2D paths : filter_nearest, repeat_disable;
const float TILE[16] = float[](4.0, 12.0, 4.0, 4.0, 3.0, 3.0, 3.0, 2.4, 3.0, 2.4, 3.0, 8.0, 2.0, 4.0, 6.0, 4.0);
const float RUST[16] = float[](0.0, 0.0, 0.6, 0.0, 0.0, 0.0, 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.0, 0.0, 0.0);
varying flat float v_layer;
varying flat vec3 v_col;
varying flat float v_seed;
varying flat float v_slot;
varying vec3 v_local;
varying float v_sun;
varying float v_bounce;
#ifdef MOVING
varying flat float v_fade;
#endif

void vertex() {
	float l = floor(UV2.x + 0.5), slot = floor(l / 64.0);
	v_layer = l - 64.0 * slot; v_slot = slot;
	v_seed = INSTANCE_CUSTOM.w;
	v_col = COLOR.rgb;
	if (slot > 2.5) {
		v_col *= accent_pal[int(INSTANCE_CUSTOM.z + 0.5)].rgb;
	} else if (slot > 0.5) {
		vec4 a = slot < 1.5 ? wall_pal[int(INSTANCE_CUSTOM.x + 0.5)] : roof_pal[int(INSTANCE_CUSTOM.y + 0.5)];
		v_col *= a.rgb * (0.88 + 0.24 * fract(v_seed * 17.3 + slot * 0.37));
		v_layer = a.a;
	}
	v_local = VERTEX;
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
#ifdef MOVING
	vec3 pos; mat3 b;
	v_fade = path_place(MODEL_MATRIX, paths, TIME, pos, b);
	float d = distance(cam, pos);
	vec3 w = b * (VERTEX * (1.0 - smoothstep(reach * 0.9, reach, d))) + pos;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(b * NORMAL, 0.0)).xyz;
#else
	float d = distance(cam, MODEL_MATRIX[3].xyz);
	VERTEX *= d > reach ? 0.0 : mix(1.0, end_scale, smoothstep(reach * 0.9, reach, d));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
	v_sun = 1.0;
	if (!IN_SHADOW_PASS && d < reach) v_sun = sun_visibility(w) * cloud_shadow(w);
}

// A box shaped room behind the glass: the view ray is followed to its back wall, side wall, floor or ceiling.
vec3 room(vec2 uv, vec2 size, vec3 dir, float seed, out float lit) {
	vec2 id = floor(uv / size);
	float r = hash21(id + floor(seed * 91.0));
	lit = step(1.0 - lit_share, r);
	vec3 p = vec3(fract(uv / size) * size, 0.0);
	vec3 far = vec3(step(0.0, dir.xy) * size, 4.5);
	vec3 t = (far - p) / (mix(vec3(-1.0), vec3(1.0), step(0.0, dir)) * max(abs(dir), vec3(1e-3)));
	float k = clamp(min(t.x, min(t.y, t.z)), 0.0, 30.0);
	vec3 h = p + dir * k;
	vec3 c = mix(vec3(0.62, 0.58, 0.52), vec3(0.45, 0.52, 0.54), step(0.7, fract(r * 7.0)));
	if (k == t.y) c = dir.y > 0.0 ? vec3(0.22, 0.19, 0.16) : vec3(0.7);
	else if (k == t.z) c = mix(c, vec3(0.16, 0.13, 0.11), step(h.x, size.x * 0.4) * step(size.y * 0.62, h.y));
	c *= exp(-h.z * 0.16);
	float side = min(fract(uv.x / size.x), 1.0 - fract(uv.x / size.x));
	float curtain = step(0.5, fract(r * 13.0)) * step(side, 0.30);
	return mix(c, vec3(0.60, 0.57, 0.50) * (0.85 + 0.15 * sin(uv.x * 50.0)), curtain);
}

void fragment() {
#ifdef MOVING
	if (v_fade < 0.999 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)) + fract(TIME * 7.0) * 0.6)) >= v_fade) discard;
#endif
	vec3 n = NORMAL;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	v_bounce = 0.13 * (1.0 - 0.9 * up) * clamp(UV2.y, 0.0, 1.0);
	float ao = clamp(UV2.y, 0.0, 1.0);
	vec3 lamp_light = lamp_color * g_night * COLOR.a * COLOR.a * 4.0;
	int l = int(v_layer + 0.5);
	if (l < 16 || l == 19) {
		vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
		vec2 dux = dFdx(UV), duy = dFdy(UV);
		vec3 cx = cross(dpy, n), cy = cross(n, dpx);
		vec3 T = cx * dux.x + cy * duy.x, B = cx * dux.y + cy * duy.y;
		float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
		T *= inv; B *= inv;
		if (!(dot(T, T) > 1e-6)) T = normalize(cross(n, vec3(0.31, 0.9, 0.2)));
		if (!(dot(B, B) > 1e-6)) B = cross(n, T);
		if (l < 16) {
			vec3 uv = vec3(UV / TILE[l] + (v_slot > 0.5 ? v_seed * 7.0 : 0.0), v_layer);
			vec4 a = texture(tex_albedo, uv), nm = texture(tex_normal, uv);
			vec2 off = vec2(v_seed * 5.3, v_seed * 9.1);
			vec4 m = texture(tex_macro, UV / 29.0 + off), runs = texture(tex_macro, UV / vec2(11.0, 31.0) + off.yx);
			float wall = 1.0 - smoothstep(0.35, 0.7, abs(up)), wear = 0.5 + fract(v_seed * 7.7);
			vec3 c = a.rgb * 2.0 * v_col;
			c *= 1.0 + (m.r - 0.5) * 0.34;
			c *= 1.0 - 0.15 * wear * smoothstep(0.52, 0.85, runs.g) * wall;
			float rust = max(a.a * RUST[l] * smoothstep(0.42, 0.75, 0.5 * m.r + 0.5 * runs.r), smoothstep(0.74, 0.98, runs.b) * RUST[l] * 0.6 * wear);
			c = mix(c, vec3(0.19, 0.085, 0.035) * (0.6 + 0.8 * m.a), rust);
			// moss and lichen on old roofs, splashed dirt along the ground
			float moss = v_slot == 2.0 ? smoothstep(0.55, 0.8, 0.55 * m.a + 0.45 * runs.r + 0.12 * wear) * 0.5 : 0.0;
			c = mix(c, vec3(0.085, 0.09, 0.045), moss);
			float low = (1.0 - smoothstep(0.0, 0.5 + 0.9 * m.r, v_local.y)) * wall * step(0.5, v_slot) * step(v_slot, 2.5);
			c = mix(c, vec3(0.16, 0.14, 0.115), 0.38 * low);
			c *= mix(0.72, 1.0, smoothstep(0.0, 0.55, ao));
			float wet = g_wetness * smoothstep(0.35, 0.8, ao);
			ALBEDO = c * (1.0 - 0.35 * wet);
			ROUGHNESS = mix(clamp(nm.b + rust * 0.3 + low * 0.2, 0.05, 1.0), 0.12, wet * smoothstep(0.6, 0.95, up) * 0.85);
			if (v_slot > 2.5 && l == 6) ROUGHNESS = 0.38;
			vec2 nxy = nm.rg * 2.0 - 1.0;
			NORMAL = normalize(T * nxy.x - B * nxy.y + n * sqrt(max(1.0 - dot(nxy, nxy), 0.05)));
			EMISSION = ALBEDO * lamp_light * nm.a;
			AO = ao * nm.a;
		} else {
			vec3 dir = vec3(dot(-VIEW, normalize(T + vec3(1e-6, 0.0, 0.0))), dot(-VIEW, normalize(B + vec3(0.0, 1e-6, 0.0))), max(dot(VIEW, n), 0.03));
			float lit = 0.0, s = COLOR.b + v_seed * 3.7;
			vec2 size = max(COLOR.rg * 10.0, vec2(1.0));
			vec3 c = room(UV + vec2(0.0, 1000.0 * size.y), size, dir, s, lit);
			float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, n), 0.0, 1.0), 5.0);
			ALBEDO = c * 0.14 * (1.0 - f);
			vec3 warm = room_light(hash21(vec2(s, 3.0)), hash21(vec2(s, 8.0)));
			float col_ = hash21(vec2(floor(UV.x / 3.0), floor(v_seed * 83.0)));
			if (COLOR.r > 0.5) { lit = step(hash21(vec2(s, 5.0)), lit_share > 0.3 ? 0.85 : 0.25); warm = vec3(1.0, 0.72, 0.44) * 1.1; }      // shop windows
			else if (col_ < 0.05) { lit = 1.0; warm = vec3(0.95, 0.85, 0.62) * 0.7; }      // stairwells
			EMISSION = c * warm * lit * 1.5 * smoothstep(0.15, 0.7, g_night) * (1.0 - f);
			ROUGHNESS = 0.06; SPECULAR = 0.75; AO = ao;
			vec2 w = texture(tex_macro, UV / 5.0 + s).ra - 0.5;
			NORMAL = normalize(n + (T * w.x + B * w.y) * 0.02);
			vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
			EMISSION += sky_color(vec3(r.x, abs(r.y), r.z)) * 0.14 * smoothstep(-0.1, 0.15, r.y) * ao;
		}
	} else if (l == 20) {
		ALBEDO = v_col; ROUGHNESS = 0.15; AO = ao;
		EMISSION = ALBEDO * lamp_light;
	} else {
		ALBEDO = v_col * 0.5; ROUGHNESS = 0.4;
		float on = l == 16 ? smoothstep(0.1, 0.5, g_night) * 14.0 : mix(0.3, 6.0, g_night) * (0.35 + 0.65 * smoothstep(-0.3, 0.6, sin(g_time * 2.6)));
		EMISSION = v_col * on;
	}
	// one bad pixel would spread through the temporal filter
	if (!(dot(NORMAL, NORMAL) > 0.1 && dot(NORMAL, NORMAL) < 4.0)) NORMAL = n;
	if (!(dot(EMISSION, vec3(1.0)) >= 0.0 && dot(EMISSION, vec3(1.0)) < 1000.0)) EMISSION = vec3(0.0);
	if (!(dot(ALBEDO, vec3(1.0)) >= 0.0 && dot(ALBEDO, vec3(1.0)) < 10.0)) ALBEDO = vec3(0.3);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 e = LIGHT_COLOR * ATTENUATION * nl * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0);
	DIFFUSE_LIGHT += e / PI;
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR / PI * v_sun * v_bounce * max(g_sun_dir.y, 0.0);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 1e-3), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02), a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0;
	// capped: a sun glint on glass must not overflow the 16 bit picture
	float g = min(0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-3) * a2 / (PI * d * d), 120.0);
	SPECULAR_LIGHT += e * SPECULAR_AMOUNT * g * (0.04 + 0.96 * pow(1.0 - lh, 5.0));
}
