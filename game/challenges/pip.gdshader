shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, ambient_light_disabled, skip_vertex_transform;
// Always the same size on screen: a small ring with a dot.
void vertex() {
	vec4 p = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	p.xy += VERTEX.xy * -p.z * 0.017 / PROJECTION_MATRIX[1][1] * 1.4 * vec2(1.0, sign(PROJECTION_MATRIX[1][1]));
	VERTEX = p.xyz;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float w = fwidth(r) * 1.3;
	float a = 1.0 - smoothstep(0.05, 0.05 + w, abs(r - 0.82));
	a = max(a, 1.0 - smoothstep(0.12, 0.12 + w, r));
	ALBEDO = vec3(1.0, 0.86, 0.62) * 1.6;
	ALPHA = a * 0.95;
}
