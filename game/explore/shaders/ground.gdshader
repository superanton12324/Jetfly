shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, alpha_to_coverage;
// Drawings laid on the ground: flattened crops, stamped snow, faded paint. UV2.x: metres inside the edge.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0;      // below 1 it turns into dots
uniform float ragged = 1.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	float d = length(to);
	VERTEX += to / max(d, 0.1) * min(d * 0.008, d * 0.5);
	v_sun = land_sun(wp);
	v_bounce = vec3(0.0);
}
void fragment() {
	vec4 m = texture(tex_macro, wp.xz / 11.0), m2 = texture(tex_macro, wp.zx / 3.0);
	float d = UV2.x - ragged * (m.r * 0.7 + m2.r * 0.3);
	float px = max(fwidth(UV2.x), 0.05);
	ALBEDO = pow(COLOR.rgb, vec3(1.25)) * 0.75 * (0.80 + 0.40 * m.a) * (1.0 - 0.35 * g_wetness);
	ROUGHNESS = 0.9;
	ALPHA = strength * smoothstep(-px, px, d);
	ALPHA_HASH_SCALE = 1.0;
}
