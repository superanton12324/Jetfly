shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint = vec3(1.0);
uniform float k = 0.0;             // 0..1 over the life
void fragment() {
	float r = length(UV * 2.0 - 1.0), w = 0.012 + 0.05 * k;
	float line = exp(-pow((r - 0.86) / w, 2.0)) + 0.22 * smoothstep(0.35, 0.86, r) * step(r, 0.86);
	ALBEDO = tint * line * 1.5 * (1.0 - k) * (1.0 - k) * smoothstep(1.0, 0.95, r);
}
