shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float far = smoothstep(15.0, 60.0, -VERTEX.z);          // never in the way up close
	ALBEDO = mix(vec3(0.45, 0.72, 0.95), vec3(0.95, 1.0, 1.0), f) * 1.3;
	ALPHA = (0.10 + 0.6 * f) * far;
}
