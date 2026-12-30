shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
// White water. kind 0: wake behind a boat (UV.y 0 at the boat, 1 at the end), 1: water falling down the dam.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform int kind = 0;
uniform float speed = 6.0;
uniform float length_m = 120.0;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_sun = land_sun(wp); v_bounce = vec3(0.0); }
void fragment() {
	float a;
	if (kind == 0) {
		float x = abs(UV.x - 0.5) * 2.0, y = UV.y;
		float n = texture(tex_macro, wp.xz / 9.0).a * 0.6 + texture(tex_macro, wp.zx / 3.7).r * 0.4;
		float arm = smoothstep(0.10 + 0.16 * y, 0.0, abs(x - (0.10 + 0.85 * y))) * (1.0 - y), mid = smoothstep(0.10 + 0.12 * y, 0.0, x) * (1.0 - 0.75 * y);
		a = clamp(arm * 0.4 + mid * 0.75, 0.0, 1.0) * smoothstep(0.42, 0.72, n + 0.24 * (1.0 - y) * (1.0 - y)) * smoothstep(1.0, 0.7, y);
	} else {
		float n = texture(tex_macro, vec2(UV.x * 1.4, UV.y * 1.1 - g_time * 0.35)).r * 0.6 + texture(tex_macro, vec2(UV.x * 4.0, UV.y * 2.0 - g_time * 0.6)).a * 0.5;
		a = smoothstep(0.32, 0.62, n) * smoothstep(0.5, 0.36, abs(UV.x - 0.5)) * 0.9;
	}
	ALBEDO = vec3(0.72, 0.76, 0.78);
	ALPHA = a * 0.8;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ROUGHNESS = 1.0;
}
