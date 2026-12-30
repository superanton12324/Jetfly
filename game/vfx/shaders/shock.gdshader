shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Thin pressure wave: a bright rim, and a line where it meets the ground.
uniform float strength = 0.0;
uniform vec3 tint = vec3(1.0, 0.86, 0.7);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 5.0);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r, touch = 0.0;
	if (d > 0.0) { vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); touch = exp(-abs(VERTEX.z - q.z / q.w) * 0.7); }
	ALBEDO = tint * strength * (rim * 0.7 + touch * 0.35);
}
