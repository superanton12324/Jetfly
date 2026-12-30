// Shared by all plant shaders: which pixels are drawn, and how leaves take light.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform float frame = 0.0;
varying flat vec3 v_tint;
varying flat vec2 v_keep;    // drawn where low <= noise < high, so two detail levels share the pixels exactly
varying vec2 v_light;        // x = sun, y = sky
varying flat float v_leaf_light;
varying float v_leaf;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// 0.3 in a lull, about 1.5 in a gust. The pattern travels with the wind.
float gust_at(vec2 xz) {
	vec2 q = xz - g_wind * g_time * 1.4;
	float n = textureLod(noise_tex, q / 330.0, 0.0).r * 0.65 + textureLod(noise_tex, q.yx / 97.0, 0.0).g * 0.35;
	return 0.3 + 1.2 * smoothstep(0.36, 0.64, n);
}
float gust_shine(float gust, float speed, float leaf) { return 1.0 + leaf * (gust - 0.85) * 0.16 * clamp(speed / 9.0, 0.0, 1.3); }

float grain(vec2 p) { p += 5.588238 * frame; return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
vec3 unpack_tint(float f) { return vec3(mod(f, 256.0), mod(floor(f / 256.0), 256.0), floor(f / 65536.0)) / 100.0; }
// Leaves are thin: light wraps around the soft crown and shines through against the sun.
vec3 plant_light(vec3 n, vec3 l, vec3 v, vec3 color, float shade, float leaf) {
	float w = mix(0.05, 0.32, leaf);
	float d = clamp((dot(n, l) + w) / (1.0 + w), 0.0, 1.0);
	float through = leaf * (0.10 + 0.55 * pow(clamp(dot(v, -l), 0.0, 1.0), 4.0)) * (1.0 - 0.6 * d);
	return color / PI * shade * (d * mix(1.0, 0.94, leaf) + through * vec3(1.25, 1.15, 0.45));
}
