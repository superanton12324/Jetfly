shader_type spatial;
render_mode cull_disabled, unshaded;
// Shadow casters: one card per plant, turned to the sun, with the outline seen from there.
#include "res://core/world.gdshaderinc"
#include "res://vegetation/impostor.gdshaderinc"
void vertex() {
	vec2 q_, g_;
	vec4 s = species[int(INSTANCE_CUSTOM.w + 0.5)];
	impostor_card(transpose(mat3(MODEL_MATRIX)) * g_sun_dir, s, 0.3, VERTEX, q_, g_);
	v_q = q_; v_grid = g_;
	v_layer = INSTANCE_CUSTOM.w;
}
void fragment() {
	vec3 uv; vec2 dx, dy;
	impostor_uv(vec2(0.5), uv, dx, dy);
	if (textureGrad(imp_a, uv, dx, dy).a < 0.5) discard;
}
