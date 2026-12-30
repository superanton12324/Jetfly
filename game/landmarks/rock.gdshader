shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Natural rock: arches, balancing stones, sea stacks, standing stones. Same detail textures and red layers as the terrain, so they grow out of it.
// COLOR.r: open sky (baked), COLOR.g: hollow. UV2 is not used.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2DArray det_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray det_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;       // 0 red canyon, 1 limestone, 2 grey stone
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_sun = sun_visibility(wp) * cloud_shadow(wp);
}
vec2 layers(float y, float seed) {
	vec2 n = textureLod(noise_tex, vec2(y / 310.0, seed), 1.0).ra;
	float f = textureLod(noise_tex, vec2(y / 67.0, seed + 0.37), 1.0).a;
	return vec2(clamp((n.x - 0.5) * 2.6 + 0.5 + (f - 0.5) * 0.9, 0.0, 1.0), f);
}
void tri(float layer, float tile, vec3 w, float amount, inout vec3 a, inout float cav, inout float rough, inout vec3 dn) {
	vec3 p = wp / tile;
	vec3 u0 = vec3(p.zy, layer), u1 = vec3(p.xz, layer), u2 = vec3(p.xy, layer);
	vec4 c = texture(det_a, u0) * w.x + texture(det_a, u1) * w.y + texture(det_a, u2) * w.z;
	vec4 x = texture(det_b, u0), y = texture(det_b, u1), z = texture(det_b, u2);
	a *= mix(vec3(1.0), c.rgb * 2.0, amount);
	vec4 m = x * w.x + y * w.y + z * w.z;
	rough = m.b; cav *= mix(1.0, m.a, amount);
	dn += amount * (w.x * vec3(0.0, x.y * 2.0 - 1.0, x.x * 2.0 - 1.0) + w.y * vec3(y.x * 2.0 - 1.0, 0.0, y.y * 2.0 - 1.0) + w.z * vec3(z.x * 2.0 - 1.0, z.y * 2.0 - 1.0, 0.0));
}
void fragment() {
	vec3 n = normalize(wn), w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	float mid = texture(noise_tex, wp.xz / 37.0 + wp.y / 51.0).r - 0.5, big = texture(noise_tex, wp.zx / 211.0 + wp.y / 300.0).g - 0.5;
	vec3 c = vec3(1.0), dn = vec3(0.0); float cav = 1.0, rough = 0.9;
	float layer = kind == 0 ? 13.0 : (kind == 1 ? 14.0 : 7.0);
	tri(layer, kind == 2 ? 6.0 : 17.0, w, 1.0, c, cav, rough, dn);
	if (kind != 2) tri(layer, 89.0, w, 0.7, c, cav, rough, dn);
	vec3 base;
	if (kind == 0) {
		vec2 ly = layers(wp.y + 5.0 * mid, 0.57);
		base = mix(mix(vec3(0.225, 0.092, 0.050), vec3(0.330, 0.150, 0.082), smoothstep(0.2, 0.55, ly.x)), vec3(0.420, 0.270, 0.170), smoothstep(0.64, 0.80, ly.x));
		float streak = smoothstep(0.54, 0.70, texture(noise_tex, vec2(wp.x + wp.z, wp.y * 0.10) / 47.0).r);
		base *= 1.0 - 0.5 * streak * (1.0 - smoothstep(0.3, 0.7, abs(n.y)));
		base = mix(base, vec3(0.335, 0.185, 0.115), smoothstep(0.75, 0.95, n.y) * 0.7);
	} else if (kind == 1) {
		base = mix(vec3(0.235, 0.225, 0.200), vec3(0.420, 0.400, 0.350), clamp(0.55 + 1.2 * mid, 0.0, 1.0));
		base = mix(base, vec3(0.10, 0.095, 0.075), 0.75 * smoothstep(4.0, 1.0, wp.y + 3.0 * mid));   // tide mark
		base = mix(base, mix(vec3(0.045, 0.080, 0.024), vec3(0.090, 0.110, 0.040), 0.5 + mid), smoothstep(0.55, 0.8, n.y + 0.5 * mid) * smoothstep(9.0, 16.0, wp.y));
	} else {
		base = mix(vec3(0.150, 0.146, 0.136), vec3(0.230, 0.222, 0.200), clamp(0.5 + 1.6 * mid, 0.0, 1.0));
		base = mix(base, vec3(0.066, 0.080, 0.036), 0.7 * smoothstep(0.05, 0.25, mid + 0.25 * n.y));
	}
	base *= 1.0 + 0.5 * big;
	float ao = COLOR.r * mix(1.0, 0.55, COLOR.g);
	ALBEDO = base * c * mix(0.75, 1.0, cav) * (1.0 - 0.4 * g_wetness);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + dn * 0.9), 0.0)).xyz);
	ROUGHNESS = mix(clamp(rough, 0.5, 1.0), 0.35, g_wetness);
	AO = ao * cav;
	AO_LIGHT_AFFECT = 0.15;
	// sunlit ground around throws warm light into the shade
	v_bounce = (kind == 0 ? vec3(0.34, 0.21, 0.14) : vec3(0.20, 0.20, 0.18)) * (0.75 - 0.6 * n.y) * ao * cav;
}
