shader_type spatial;
// Canopy: thin tinted shell. Clear straight on, reflective at the edges, faintly gold.
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
uniform vec3 gold : source_color = vec3(0.80, 0.62, 0.30);
uniform float coat = 0.085;      // tint seen from outside
uniform float inside = 0.35;     // reflections kept when seen from the seat

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float f = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 5.0);
	float k = FRONT_FACING ? 1.0 : inside;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	ROUGHNESS = 0.03;
	SPECULAR = 0.55 * k;
	float a = mix(0.02, coat, FRONT_FACING ? 1.0 : 0.25) + 0.30 * f * k;
	EMISSION = vec3(0.0);
	ALPHA = clamp(a, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = 1.0;
	ALBEDO = gold * coat * 0.55 * k;
}
