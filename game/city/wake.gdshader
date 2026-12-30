shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
// Foam behind a boat: a churned middle and two arms. The mesh points forward with +x; UV.x 0 at the far end.
#include "res://core/world.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
varying vec3 v_w;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = 1.0 - UV.x, y = abs(UV.y - 0.5) * 2.0;      // age, distance from the middle
	float n = texture(tex_macro, v_w.xz / 11.0).r * 0.6 + texture(tex_macro, v_w.xz / 4.3).a * 0.4;
	float mid = (1.0 - smoothstep(0.10, 0.34 + 0.1 * a, y)) * exp(-a * 2.2), arm = exp(-pow((y - 0.18 - 0.75 * a) / 0.09, 2.0)) * exp(-a * 1.7);
	ALPHA = clamp((mid + 0.8 * arm) * smoothstep(0.32, 0.68, n + 0.22 * (1.0 - a)) * smoothstep(0.0, 0.06, a), 0.0, 0.85);
	ALBEDO = vec3(0.72, 0.76, 0.78); ROUGHNESS = 0.8;
}
