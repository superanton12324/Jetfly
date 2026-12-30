shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// A smoke ring: a torus whose density comes from the view angle and rolling noise. UV: around the ring, around the tube.
#include "res://core/world.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
instance uniform float age = 0.0;      // 0 new .. 1 gone
instance uniform vec4 tint = vec4(0.40, 0.38, 0.38, 0.72);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = vec2(UV.x * 7.0, UV.y * 1.0 - age * 5.0);
	float n = texture(tex_macro, q * vec2(0.5, 0.5)).r * 0.6 + texture(tex_macro, q * vec2(1.7, 1.0) + 0.3).a * 0.4;
	float face = abs(dot(normalize(NORMAL), VIEW));
	float a = pow(face, 1.2) * smoothstep(0.22 + 0.4 * age, 0.75 + 0.25 * age, n + 0.18);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 light = sky_color(vec3(0.0, 1.0, 0.0)) * 0.8 + g_sun_color * smoothstep(-0.03, 0.12, g_sun_dir.y) * (0.35 + 0.4 * max(dot(up, normalize(g_sun_dir)), 0.0));
	light += vec3(0.05, 0.06, 0.09) * g_night;
	ALBEDO = veil(tint.rgb * light, SCREEN_UV, CAMERA_POSITION_WORLD, wp);
	ALPHA = clamp(a * tint.a * smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.6, 1.0, age)), 0.0, 1.0);
}
