shader_type spatial;
render_mode specular_schlick_ggx;
// Small quiet water: the lake behind the dam, hot pools.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.10, 0.27, 0.28);
uniform float round_edge = 0.0;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_sun = land_sun(wp); v_bounce = vec3(0.0); }
void fragment() {
	vec2 t = g_wind * g_time * 0.03;
	vec2 a = texture(tex_macro, (wp.xz + t) / 19.0).ra + texture(tex_macro, (wp.zx * 1.3 - t.yx) / 7.0).ar - 1.0;
	vec3 n = normalize(vec3(a.x * 0.05, 1.0, a.y * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float r = length(UV - 0.5) * 2.0, rim = round_edge * smoothstep(0.62, 0.92, r + 0.35 * (texture(tex_macro, wp.xz / 13.0).r - 0.5));
	ALBEDO = mix(deep, vec3(0.42, 0.30, 0.17), rim);
	ROUGHNESS = mix(0.05, 0.8, smoothstep(0.7, 1.0, rim));
	SPECULAR = 0.35;
}
