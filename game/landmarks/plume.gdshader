shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Steam and smoke: soft cards that rise, grow and drift with the wind. INSTANCE_CUSTOM: phase, size, speed, spread.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.8);
uniform float height = 90.0;
uniform float grow = 26.0;
uniform float density = 0.35;
uniform float glow = 0.0;
varying float life;
varying flat float id;
varying vec3 wp;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	life = fract(k.x + g_time * k.z / height);
	id = k.x * 17.0;
	vec3 o = MODEL_MATRIX[3].xyz;
	float up = height * life * (1.25 - 0.25 * life);
	vec2 drift = (g_wind + vec2(1.5, 0.5)) * (height / max(k.z, 0.5)) * 0.32 * life * life;
	vec2 wob = vec2(sin(id * 5.0 + life * 6.0), cos(id * 7.0 + life * 5.0)) * k.w * (0.3 + life);
	vec3 c = o + vec3(drift.x + wob.x, up, drift.y + wob.y);
	float s = k.y * mix(0.18, 1.0, sqrt(life)) * grow, a = id * 9.0 + life * 1.5;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	wp = c + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	v_sun = land_sun(c);
}
void fragment() {
	vec2 p = UV - 0.5;
	float n = texture(tex_macro, UV * 0.45 + id).r * 0.65 + texture(tex_macro, UV * 1.1 + id * 1.7 + g_time * 0.01).a * 0.35;
	float a = smoothstep(0.5, 0.06, length(p)) * smoothstep(0.30, 0.75, n + 0.12);
	a *= smoothstep(0.0, 0.06, life) * pow(1.0 - life, 1.3) * density;
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	float fwd = 0.35 + 0.9 * pow(max(dot(v, normalize(g_sun_dir)), 0.0), 6.0);
	vec3 amb = sky_color(vec3(0.0, 1.0, 0.0)) * 0.7 + sky_color(normalize(vec3(-g_sun_dir.x, 0.15, -g_sun_dir.z))) * 0.35;
	vec3 sun = g_sun_color * v_sun * smoothstep(-0.03, 0.12, g_sun_dir.y) * fwd * (0.7 + 0.6 * (n - 0.5) + 0.5 * p.y);
	vec3 c = tint * (amb + sun) + vec3(1.0, 0.25, 0.05) * glow * pow(1.0 - life, 6.0);
	ALBEDO = veil(c, SCREEN_UV, CAMERA_POSITION_WORLD, wp);
	ALPHA = clamp(a, 0.0, 1.0);
}
