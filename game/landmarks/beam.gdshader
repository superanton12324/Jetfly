shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lighthouse beam: bright near the lamp, soft at the sides.
global uniform float g_night;
varying float along;
void vertex() { along = 1.0 - UV.y; along = clamp(VERTEX.y / 1500.0 + 0.5, 0.0, 1.0); }
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	ALBEDO = vec3(1.0, 0.92, 0.75) * 0.2 * rim * pow(1.0 - along, 2.2) * g_night;
}
