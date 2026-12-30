shader_type spatial;
#include "res://core/world.gdshaderinc"
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.y = world_height(wp.xz) - 0.05;
	VERTEX = wp - MODEL_MATRIX[3].xyz;
}
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec3 wn = world_normal(wp.xz, 10.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float v = 0.5 * n(wp.xz * 0.07) + 0.3 * n(wp.xz * 0.4) + 0.2 * n(wp.xz * 2.3);
	ALBEDO = mix(vec3(0.10, 0.13, 0.05), vec3(0.26, 0.22, 0.12), v) * (0.7 + 0.6 * v);
	ALBEDO = mix(ALBEDO, vec3(0.30, 0.27, 0.24), smoothstep(0.75, 0.55, wn.y));
	ROUGHNESS = 0.95; SPECULAR = 0.2;
}
