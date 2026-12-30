shader_type spatial;
#include "water_common.gdshaderinc"
varying vec3 wpos;
varying vec3 wn;
varying vec3 v_tone;
varying float v_low;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_tone = INSTANCE_CUSTOM.rgb;
	v_low = VERTEX.y;
}
void fragment() {
	float n = texture(foam_tex, wpos.xz * 0.19 + wpos.y * 0.07).g, g = texture(foam_tex, wpos.zy * 0.45 + wpos.x * 0.2).a;
	vec3 c = v_tone * (0.50 + 0.55 * n) * (0.8 + 0.35 * g);
	float wet = smoothstep(0.55, 0.15, v_low + (n - 0.5) * 0.4);
	c = mix(c, vec3(0.10, 0.12, 0.05) * (0.5 + n), 0.5 * smoothstep(0.6, 0.9, wn.y) * smoothstep(0.55, 0.8, n));     // moss on top
	ALBEDO = c * mix(1.0, 0.38, wet);
	ROUGHNESS = mix(0.9, 0.35, wet);
}
