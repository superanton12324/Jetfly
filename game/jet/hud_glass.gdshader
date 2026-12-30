shader_type spatial;
// Head-up glass. The symbols sit at infinity: a pixel shows the symbol in its viewing direction, wherever the eye is.
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D symbols : filter_linear, repeat_disable, hint_default_transparent;
uniform vec3 colour = vec3(0.16, 1.0, 0.30);
uniform float energy = 1.6;
uniform float half_angle = 0.2269;   // texture edge, radians from the nose

void fragment() {
	vec3 d = normalize(transpose(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX) * VERTEX);
	vec2 a = vec2(atan(d.x, -d.z), -atan(d.y, length(d.xz))) / half_angle;
	float s = 0.0;
	if (max(abs(a.x), abs(a.y)) < 1.0) s = texture(symbols, a * 0.5 + 0.5).a;
	s *= 1.0 - smoothstep(1.2, 2.2, length(VERTEX));
	ALBEDO = colour * energy * s + vec3(0.003, 0.006, 0.004);
	ALPHA = clamp(0.03 + 0.75 * s, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = 1.0;
}
