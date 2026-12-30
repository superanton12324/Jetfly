shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Light of a street lamp on the ground below it.
#include "res://core/world.gdshaderinc"
global uniform float g_night;
uniform float reach = 1800.0;
varying flat float v_e;
void vertex() {
	vec3 to = MAIN_CAM_INV_VIEW_MATRIX[3].xyz - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_e = smoothstep(0.12, 0.6, g_night) * (1.0 - smoothstep(reach * 0.6, reach, distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz)));
	VERTEX *= v_e > 0.0 ? 1.0 : 0.0;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (to * 0.008);
}
void fragment() {
	float k = length(UV * 2.0 - 1.0), e = max(1.0 / pow(1.0 + 6.0 * k * k, 1.5) - 0.054, 0.0);
	ALBEDO = vec3(0.115, 0.076, 0.036) * e * v_e;
}
