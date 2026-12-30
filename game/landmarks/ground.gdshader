shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, alpha_to_coverage;
// Things painted on the ground: roads, tracks, a pitch. The mesh follows the terrain and is pulled a little towards the camera, so that it never sinks in.
// UV: x across (0..1), y metres along. COLOR.r: kind / 8. COLOR.g: width / 100 m.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	float d = length(to);
	VERTEX += to / d * min(d * 0.006, d * 0.5);
	v_sun = land_sun(wp);
}
float line(float x, float at, float half_w, float px) { return smoothstep(half_w + px, half_w - px * 0.2, abs(x - at)) * min(1.0, half_w / max(px, 1e-4)); }
void fragment() {
	int kind = int(COLOR.r * 8.0 + 0.5);
	float w = COLOR.g * 100.0, x = (UV.x - 0.5) * w, y = UV.y;
	float px = fwidth(x) * 0.7, py = fwidth(y) * 0.7, dist = length(VERTEX);
	vec4 m = texture(tex_macro, wp.xz / 23.0), m2 = texture(tex_macro, wp.zx / 7.0);
	vec3 uv = vec3(wp.xz / 6.0, 14.0);
	vec4 a = texture(tex_albedo, uv), nm = texture(tex_normal, uv);
	float edge = w * 0.5 - abs(x) - 0.5 * m2.r;
	float alpha = smoothstep(0.0, 0.5 + px, edge);
	vec3 c = vec3(0.07); float rough = nm.b;
	if (kind == 0) {            // asphalt country road
		c = vec3(0.075, 0.075, 0.078) * (0.8 + 0.4 * m.r);
		c = mix(c, vec3(0.42), line(x, 0.0, 0.06, px) * step(fract(y / 9.0), 0.45) + 0.8 * line(abs(x), w * 0.5 - 0.75, 0.05, px));
		c = mix(c, vec3(0.14, 0.12, 0.085), smoothstep(0.7, 0.2, edge));
	} else if (kind == 1) {     // dirt road with two wheel tracks
		float tr = line(abs(x), 0.95, 0.35, px + 0.25);
		c = mix(vec3(0.30, 0.235, 0.165), vec3(0.385, 0.315, 0.235), tr) * (0.8 + 0.4 * m.r);
		alpha *= mix(0.55 + 0.45 * smoothstep(0.35, 0.6, m2.a), 1.0, tr);
	} else if (kind == 2) {     // football pitch, 68 x 105 inside
		float l = y - 57.5;
		c = mix(vec3(0.050, 0.085, 0.026), vec3(0.066, 0.105, 0.032), step(0.5, fract(l / 10.5))) * (0.85 + 0.3 * m.r);
		float ax = abs(x), al = abs(l), p = max(px, py), in_ = step(ax, 34.1) * step(al, 52.6);
		float k = line(ax, 34.0, 0.06, p) + line(al, 52.5, 0.06, p) + line(l, 0.0, 0.06, p) + line(length(vec2(x, l)), 9.15, 0.06, p);
		k += line(ax, 20.15, 0.06, p) * step(36.0, al) + line(al, 36.0, 0.06, p) * step(ax, 20.15) + line(ax, 9.15, 0.06, p) * step(47.0, al) + line(al, 47.0, 0.06, p) * step(ax, 9.15);
		c = mix(c, vec3(0.6), clamp(k, 0.0, 1.0) * in_ * 0.9);
		rough = 0.9;
	} else if (kind == 3) {     // salt track: swept strip with dark guide lines
		c = vec3(0.60, 0.585, 0.55) * (0.88 + 0.24 * m.r);
		c = mix(c, vec3(0.05, 0.055, 0.07), 0.85 * line(x, 0.0, 0.25, px) + 0.8 * line(abs(x), 18.0, 0.15, px));
		c *= 1.0 - 0.14 * smoothstep(0.55, 0.8, texture(tex_macro, vec2(x / 11.0, y / 260.0)).r);
		alpha = smoothstep(0.0, 9.0, edge) * 0.8;
		rough = 0.6;
	} else {                    // trodden gravel yard
		c = vec3(0.23, 0.20, 0.155) * (0.8 + 0.4 * m.r);
		alpha *= smoothstep(0.25, 0.5, m2.a + 0.12 * edge);
	}
	if (kind != 2) c *= mix(vec3(1.0), a.rgb * 2.0, 0.7);
	ALBEDO = c * (1.0 - 0.45 * g_wetness);
	ROUGHNESS = mix(rough, 0.25, g_wetness * 0.8);
	ALPHA = alpha * (1.0 - smoothstep(5000.0, 7000.0, dist));
	ALPHA_HASH_SCALE = 1.0;
}
