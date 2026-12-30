shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, alpha_to_coverage;
// Yards, lawns, drives, a football pitch: patches that follow the terrain, pulled a little towards the camera so that they never sink in.
// UV: metres from the middle. UV2: half size. COLOR.r: kind / 8, COLOR.g: seed, COLOR.b: height in a stack of patches.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://settlements/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float reach = 4500.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	float d = length(to);
	VERTEX += to / d * min(d * 0.006, d * 0.5) * (1.0 + 0.3 * COLOR.b);
	v_sun = land_sun(wp);
}
float line(float x, float half_w, float px) { return smoothstep(half_w + px, half_w - px * 0.2, abs(x)) * min(1.0, half_w / max(px, 1e-4)); }
void fragment() {
	int kind = int(COLOR.r * 8.0 + 0.5);
	float dist = length(VERTEX);
	vec4 m = texture(tex_macro, wp.xz / 23.0), m2 = texture(tex_macro, wp.zx / 6.0);
	vec4 a = texture(tex_albedo, vec3(wp.xz / 6.0, kind == 1 || kind == 5 ? 13.0 : 14.0));
	vec2 e2 = UV2 - abs(UV);
	float px = max(fwidth(UV.x), fwidth(UV.y)) * 0.7, edge = min(e2.x, e2.y) - 0.4 * m2.r * (kind == 0 || kind == 4 || kind == 7 ? 0.3 : 1.6);
	float alpha = smoothstep(0.0, 0.25 + px, edge), rough = 0.9;
	vec3 c;
	if (kind == 0) c = vec3(0.085, 0.085, 0.087) * (0.75 + 0.5 * m.r);                      // asphalt
	else if (kind == 1) c = vec3(0.24, 0.215, 0.17) * (0.8 + 0.4 * m.r);                    // gravel
	else if (kind == 2) {                                                                  // mown lawn
		c = mix(vec3(0.048, 0.078, 0.022), vec3(0.080, 0.100, 0.034), 0.6 * m.r + 0.4 * COLOR.g) * (0.85 + 0.10 * sign(fract(UV.x / 2.2) - 0.5) * smoothstep(0.6, 0.0, px) + 0.2 * m2.a);
		alpha *= 0.86;
	} else if (kind == 3) {                                                                // football pitch, 68 x 105
		float x = abs(UV.x), l = abs(UV.y), in_ = step(x, 34.1) * step(l, 52.6), w = 0.07;
		c = mix(vec3(0.050, 0.085, 0.026), vec3(0.066, 0.105, 0.032), step(0.5, fract(UV.y / 10.5))) * (0.85 + 0.3 * m.r);
		float k = line(x - 34.0, w, px) + line(l - 52.5, w, px) + line(UV.y, w, px) + line(length(UV) - 9.15, w, px);
		k += line(x - 20.15, w, px) * step(36.0, l) + line(l - 36.0, w, px) * step(x, 20.15) + line(x - 9.15, w, px) * step(47.0, l) + line(l - 47.0, w, px) * step(x, 9.15);
		c = mix(c, vec3(0.6), clamp(k, 0.0, 1.0) * in_ * 0.9);
	} else if (kind == 4) {                                                                // paving slabs
		vec2 s = abs(fract(UV / 0.6) - 0.5);
		c = vec3(0.27, 0.255, 0.23) * (0.8 + 0.4 * m.r) * (1.0 - 0.35 * step(0.46, max(s.x, s.y)) * smoothstep(0.25, 0.05, px));
	} else if (kind == 5) {                                                                // trodden dirt: paddocks, desert yards
		c = vec3(0.27, 0.20, 0.135) * (0.8 + 0.4 * m.r); alpha *= smoothstep(0.2, 0.55, m2.a + 0.1 * edge) * 0.85;
	} else if (kind == 6) {                                                                // grazed pasture
		c = mix(vec3(0.062, 0.085, 0.026), vec3(0.105, 0.105, 0.045), m.r); alpha *= 0.55;
	} else {                                                                               // car park with bays
		c = vec3(0.085, 0.085, 0.087) * (0.75 + 0.5 * m.r);
		c = mix(c, vec3(0.5), line(fract(UV.y / 2.6 + 0.5) * 2.6 - 1.3, 0.05, px) * step(2.0, abs(UV.x)) * step(1.0, edge) * 0.8);
	}
	if (kind != 2 && kind != 3 && kind != 6) c *= mix(vec3(1.0), a.rgb * 2.0, 0.7);
	ALBEDO = c * (1.0 - 0.45 * g_wetness);
	ROUGHNESS = mix(rough, 0.25, g_wetness * (kind == 0 || kind == 7 ? 0.8 : 0.3));
	ALPHA = alpha * (1.0 - smoothstep(reach * 0.75, reach, dist));
	ALPHA_HASH_SCALE = 1.0;
}
