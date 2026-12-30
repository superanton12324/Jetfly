// Everything the sea, lakes, rivers and falls share. World space, metres.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // r lace, g soft noise, b caustic web, a fine bubbles
uniform sampler2DArray disp_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray grad_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 slope_var[9];
uniform float wave_time;
uniform float frame_no;
uniform int quality = 2;
const vec3 LEN = vec3(1024.0, 149.0, 17.0);

struct Light { vec3 sun; vec3 sky; };

float interleaved(vec2 px, float f) { return fract(52.9829189 * fract(dot(px + 5.588238 * mod(f, 64.0), vec2(0.06711056, 0.00583715)))); }

// Light on a level surface at a point: direct sun (already times cosine) and sky.
vec3 open_sky() { return sky_color(vec3(0.0, 1.0, 0.0)) * 0.6 + sky_color(normalize(vec3(-g_sun_dir.x, 0.35, -g_sun_dir.z))) * 0.4; }
Light light_with(vec3 p, vec3 open) {
	vec2 v = terrain_light(p);
	Light l;
	l.sun = g_sun_color * v.x * cloud_shadow(p);
	l.sky = open * v.y;
	return l;
}
Light light_at(vec3 p) { return light_with(p, open_sky()); }

// Fast stand-in for the terrain shader, for traced rays that hit ground the camera does not see.
vec3 ground_color(vec3 p, float t, vec3 open) {
	float e = clamp(t * 0.01, 8.0, 60.0);
	vec3 n = world_normal(p.xz, e);
	vec2 uv = world_uv(p.xz);
	vec4 a = textureLod(g_biome_a, uv, 0.0), b = textureLod(g_biome_b, uv, 0.0), x = textureLod(g_aux, uv, 0.0);
	float rock = smoothstep(0.80, 0.62, n.y);
	vec3 soft = a.r * vec3(0.080, 0.100, 0.038) + a.g * vec3(0.080, 0.088, 0.040) + a.b * vec3(0.340, 0.260, 0.170) + a.a * vec3(0.300, 0.150, 0.090)
		+ b.r * vec3(0.095, 0.110, 0.045) + b.g * vec3(0.060, 0.082, 0.032) + b.b * vec3(0.055, 0.062, 0.030) + b.a * vec3(0.140, 0.108, 0.056);
	vec3 trees = (a.r + b.r) * vec3(0.055, 0.080, 0.026) + (a.g + b.g) * vec3(0.028, 0.048, 0.022) + b.b * vec3(0.042, 0.074, 0.022) + b.a * vec3(0.160, 0.085, 0.032) + (a.b + a.a) * vec3(0.100, 0.085, 0.045);
	vec3 stone = (a.r + b.a) * vec3(0.125, 0.118, 0.105) + a.g * vec3(0.140, 0.136, 0.132) + a.b * vec3(0.200, 0.145, 0.105) + a.a * vec3(0.300, 0.135, 0.075)
		+ b.r * vec3(0.330, 0.310, 0.270) + b.g * vec3(0.110, 0.110, 0.108) + b.b * vec3(0.050, 0.044, 0.042);
	vec3 c = mix(mix(soft, stone, rock), trees, smoothstep(0.25, 0.6, x.a));
	float snow = (a.g * smoothstep(1250.0, 1650.0, p.y) + b.g * smoothstep(950.0, 1250.0, p.y)) * smoothstep(0.5, 0.72, n.y);
	c = mix(c, vec3(0.78, 0.81, 0.86), snow);
	Light l = light_with(p, open);
	return c * (l.sun * max(dot(n, g_sun_dir), 0.0) + l.sky * (0.6 + 0.4 * n.y));
}

// Ray against the terrain, for rays that do not point down. The maximum-height pyramid skips empty air. -1 = no hit.
float trace_up(vec3 ro, vec3 rd, float tmax, int steps, float jitter) {
	float t = 3.0 + 6.0 * jitter, prev = 0.0;
	int m = 4;
	vec2 inv = 1.0 / (rd.xz + vec2(rd.x < 0.0 ? -1e-5 : 1e-5, rd.z < 0.0 ? -1e-5 : 1e-5));
	for (int i = 0; i < steps; i++) {
		vec3 p = ro + rd * t;
		if (t > tmax || p.y > 2620.0) return -1.0;
		vec2 uv = world_uv(p.xz);
		if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.5) return -1.0;
		if (p.y > textureLod(g_height_max, uv, float(m)).r) {
			float cell = 32.0 * float(1 << m);
			vec2 e = (step(vec2(0.0), rd.xz) - fract((p.xz + 0.5 * g_world_size) / cell)) * cell * inv;
			prev = t;
			t += min(e.x, e.y) + 0.3 + t * 0.0005;
			m = min(m + 1, 7);
		} else if (m > 0) {
			m--;
		} else {
			float d = p.y - world_height(p.xz);
			if (d < 0.0) {
				float a = prev, b = t;
				for (int k = 0; k < 5; k++) {
					float h = 0.5 * (a + b);
					vec3 q = ro + rd * h;
					if (q.y < world_height(q.xz)) b = h; else a = h;
				}
				return b;
			}
			prev = t;
			t += max(d * 0.6, 5.0 + t * 0.012);
		}
	}
	return -1.0;
}

// Absorption per metre and the colour the water itself sends back, mixed from the landscape it lies in.
void water_kind(vec2 xz, out vec3 absorb, out vec3 scatter, out float calm) {
	vec2 uv = world_uv(xz);
	vec4 a = textureLod(g_biome_a, uv, 0.0), b = textureLod(g_biome_b, uv, 0.0);
	float far = smoothstep(0.46, 0.54, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));
	a *= 1.0 - far; b *= 1.0 - far;
	float rest = max(1.0 - a.g - b.r - b.g - b.a - b.b, 0.0);
	absorb = rest * vec3(0.34, 0.085, 0.060) + a.g * vec3(0.52, 0.17, 0.17) + b.r * vec3(0.32, 0.060, 0.045) + b.g * vec3(0.48, 0.150, 0.165) + b.b * vec3(0.36, 0.085, 0.065) + b.a * vec3(0.55, 0.38, 0.46);
	scatter = rest * vec3(0.0020, 0.0105, 0.0190) + a.g * vec3(0.0310, 0.0740, 0.0790) + b.r * vec3(0.0060, 0.0400, 0.0540) + b.g * vec3(0.0035, 0.0150, 0.0170) + b.b * vec3(0.0030, 0.0200, 0.0300) + b.a * vec3(0.0080, 0.0130, 0.0110);
	// The rivers and the park lakes of the big city (game/city) carry silt: dark grey-green, the bottom is never seen
	vec2 c = abs(xz - vec2(-4100.0, 12550.0)) - vec2(2300.0, 1900.0);
	float town = 1.0 - smoothstep(-200.0, 900.0, max(c.x, c.y));
	absorb = mix(absorb, vec3(0.95, 0.62, 0.80), town);
	scatter = mix(scatter, vec3(0.0060, 0.0125, 0.0115), town * 0.85);
	calm = 1.0 - 0.62 * b.g - 0.45 * b.r - 0.2 * a.r;
}
