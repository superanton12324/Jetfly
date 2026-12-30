shader_type spatial;
render_mode cull_disabled;
// Old concrete with a dark, green tide mark near the water.
#include "water_common.gdshaderinc"
varying vec3 wpos;
varying float v_up;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_up = VERTEX.y; }
void fragment() {
	vec2 q = vec2(wpos.x + wpos.z, wpos.y);
	float n = texture(foam_tex, q * 0.11).g, streak = texture(foam_tex, vec2(q.x * 0.31, q.y * 0.03)).g;
	vec3 c = vec3(0.33, 0.32, 0.29) * (0.7 + 0.5 * n) * mix(1.0, 0.65, smoothstep(0.55, 0.9, streak));
	c = mix(c, vec3(0.055, 0.065, 0.032) * (0.7 + 0.6 * n), smoothstep(0.75, 0.15, v_up + (n - 0.5) * 0.5));
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 0.85;
}
