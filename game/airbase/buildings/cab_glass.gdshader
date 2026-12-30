shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// Tinted, see-through glass of the control tower cab.
void fragment() {
	float f = 0.04 + 0.96 * pow(1.0 - abs(dot(VIEW, NORMAL)), 5.0);
	ALBEDO = vec3(0.05, 0.085, 0.085);
	ALPHA = mix(0.42, 0.95, f);
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
