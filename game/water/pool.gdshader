shader_type spatial;
// Foam that spreads from the foot of a fall.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "water_common.gdshaderinc"
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vp = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(vp * (1.0 - 0.014 * smoothstep(200.0, 4000.0, length(vp)) - min(2.0 / length(vp), 0.1)), 1.0);
}
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d), near = clamp(1.15 - r * 1.15, 0.0, 1.0);
	vec2 u = normalize(d + 1e-4);
	float t = wave_time * 0.25, a = fract(t), b = fract(t + 0.5);
	float fa = texture(foam_tex, wpos.xz * 0.032 - u * a * 0.22).r, fb = texture(foam_tex, wpos.xz * 0.032 + 0.37 - u * b * 0.22).r;
	float lace = mix(fa, fb, abs(a * 2.0 - 1.0));
	float f = smoothstep(1.0 - near, 1.35 - near * 0.8, lace);
	Light L = light_at(wpos);
	ALBEDO = veil(0.62 * (L.sun * (0.2 + 0.8 * g_sun_dir.y) + L.sky), SCREEN_UV, CAMERA_POSITION_WORLD, wpos);
	ALPHA = f * near * 0.95 * smoothstep(0.0, 0.3, wpos.y - world_height(wpos.xz));
}
