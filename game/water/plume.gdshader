shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
// Silt that drifts away from an outfall and mixes with the clear water. UV = -1..1 across, 0..1 along.
#include "water_common.gdshaderinc"
varying vec3 wpos;
varying vec3 v_light;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	Light L = light_at(wpos);
	v_light = L.sun * max(g_sun_dir.y, 0.0) + L.sky;
	vec3 vp = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	float d = max(length(vp), 4.0);
	VERTEX = vp * (1.0 - min(1.6 / d, 0.3) - 0.004 - 0.012 * smoothstep(300.0, 4000.0, d));     // stay above the waves
}
void fragment() {
	float n = texture(foam_tex, wpos.xz / 74.0 - vec2(wave_time * 0.002)).g - 0.5, m = texture(foam_tex, wpos.zx / 21.0 + wave_time * 0.004).g - 0.5;
	float wide = 0.10 + 0.80 * sqrt(max(UV.y, 0.0));
	float a = smoothstep(1.0, 0.35, abs(UV.x + n * 0.5 * UV.y) / wide + m * 0.35) * smoothstep(1.0, 0.15, UV.y + n * 0.4) * smoothstep(0.0, 0.02, UV.y);
	if (world_height(wpos.xz) > wpos.y || a < 0.01) discard;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	ALBEDO = veil(vec3(0.115, 0.090, 0.052) * v_light, SCREEN_UV, CAMERA_POSITION_WORLD, wpos);
	ALPHA = a * a * 0.5 * (1.0 - pow(1.0 - max(V.y, 0.0), 4.0));     // at low angles the mirror of the sky covers it
}
