shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
#include "water_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// Waves may stand higher than the track, so test only against solid things.
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	if (v.z / v.w > VERTEX.z + 0.3) discard;
	float age = COLOR.g, x = abs(UV.x), lace = texture(foam_tex, wpos.xz * 0.09).r, soft = texture(foam_tex, wpos.xz * 0.02).g;
	float arms = smoothstep(0.55, 0.8, x) * (1.0 - smoothstep(0.85, 1.0, x)), core = 1.0 - smoothstep(0.0, 0.55 - 0.2 * age, x);
	float c = COLOR.r * max(core, arms * 0.8) * (1.0 - smoothstep(0.15, 1.0, age)) * (0.6 + 0.8 * soft);
	Light L = light_at(wpos);
	ALBEDO = veil(0.62 * (L.sun * (0.2 + 0.8 * g_sun_dir.y) + L.sky), SCREEN_UV, CAMERA_POSITION_WORLD, wpos);
	ALPHA = smoothstep(1.0 - c, 1.3 - 0.8 * c, lace + 0.1) * min(c * 2.0, 0.95);
}
