shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Water that leaves a pipe (COLOR.r = 1) and the still surface of settling tanks (0).
#include "water_common.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	Light L = light_at(wpos);
	vec3 lit = L.sun * max(g_sun_dir.y, 0.0) + L.sky, V = normalize(CAMERA_POSITION_WORLD - wpos);
	if (COLOR.r > 0.5) {
		float a = texture(foam_tex, vec2(UV.x * 0.13, UV.y * 0.09 - wave_time * 0.55)).r, b = texture(foam_tex, vec2(UV.x * 0.31 + 0.2, UV.y * 0.16 - wave_time * 0.8)).a;
		float cover = (0.45 + 0.6 * a + 0.4 * b) * smoothstep(1.02, 0.7, abs(UV.x));
		if (cover < interleaved(FRAGCOORD.xy, frame_no) * 0.8 + 0.05) discard;
		ALBEDO = mix(vec3(0.17, 0.17, 0.13), vec3(0.60, 0.61, 0.57), a * a * 0.8 + 0.2 * UV.y / 3.0) * (L.sun * 0.6 + L.sky);
	} else {
		float n = texture(foam_tex, UV * 0.4 + wave_time * 0.002).r;
		float F = 0.02 + 0.98 * pow(1.0 - max(V.y, 0.03), 5.0);
		vec3 c = mix(vec3(0.050, 0.046, 0.026), vec3(0.20, 0.18, 0.12), smoothstep(0.80, 0.98, n) * smoothstep(0.2, 0.9, length(UV))) * lit;
		ALBEDO = mix(c, sky_color(reflect(-V, vec3(0.0, 1.0, 0.0))), F);
	}
}
