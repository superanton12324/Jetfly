// Shared by all shaders of the city: sun shadows from the height picture of the city, open sky, neighbours in the glass, light.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
uniform sampler2D city_sun : filter_linear, repeat_disable;      // below r a point is dark, above g it sees the whole sun
uniform sampler2D city_height : filter_linear_mipmap, repeat_disable;      // tops, averages in the smaller sizes
uniform float sun_ready = 0.0;
uniform float lit_share = 0.3;
const vec2 C_AT = vec2(-6144.0, 9984.0), C_SIZE = vec2(6144.0, 4864.0);
const float LEVEL = 6.0;
const vec3 STREET_LIGHT = vec3(1.0, 0.62, 0.30);
varying float v_far;      // terrain and clouds in front of the sun
varying vec3 v_w;
float hash21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float hash11(float p) { return hash21(vec2(p, p * 0.37 + 3.1)); }
// Lamps and rooms: they are on well before it is dark.
float lamps_on() { return max(smoothstep(0.12, 0.6, g_night), 0.75 * smoothstep(0.17, 0.03, g_sun_dir.y)); }
float in_city(vec2 u) { vec2 o = abs(u - 0.5); return 1.0 - smoothstep(0.49, 0.5, max(o.x, o.y)); }
float sun_in_city(vec3 p, vec3 n) {
	if (sun_ready < 0.5) return 1.0;
	vec2 u = (p.xz + n.xz * 2.6 - C_AT) / C_SIZE;
	vec2 s = textureLod(city_sun, u, 0.0).rg;
	return mix(1.0, smoothstep(s.r - 0.6, max(s.g, s.r + 1.5) + 0.6, p.y + 1.0 + 1.5 * n.y), in_city(u));
}
// Share of the sky a point sees between its neighbours.
float open_sky(vec3 p, vec3 n) {
	vec2 u = (p.xz + n.xz * 9.0 - C_AT) / C_SIZE;
	float a = max(textureLod(city_height, u, 3.5).r - p.y, 0.0) / 24.0, b = max(textureLod(city_height, u, 5.2).r - p.y, 0.0) / 60.0;
	return mix(1.0, 1.0 / (1.0 + 0.55 * a + 0.75 * b), in_city(u));
}
// What a mirror sees: sky, or the house opposite.
vec3 mirror(vec3 p, vec3 r, float sky, bool trace) {
	vec3 c = sky_color(vec3(r.x, max(r.y, 0.01), r.z));
	float day = max(g_sun_dir.y, 0.0);
	vec3 town = g_sun_color * day * 0.055 + sky_color(vec3(0.0, 1.0, 0.0)) * 0.16 + STREET_LIGHT * 0.05 * g_night;
	if (r.y < 0.0) c = mix(c, town * 0.8, smoothstep(0.0, 0.12, -r.y));
	if (!trace) return mix(town, c, mix(0.45, 1.0, sky));
	float t = 14.0, hit = 0.0;
	for (int i = 0; i < 7; i++) {
		vec3 q = p + r * t; vec2 u = (q.xz - C_AT) / C_SIZE;
		float h = textureLod(city_height, u, min(float(i) * 0.4, 2.5)).r;
		hit = max(hit, smoothstep(-3.0, 5.0 + t * 0.05, h - q.y));
		t *= 1.62;
	}
	return mix(c, town * (0.7 + 0.6 * clamp(sun_in_city(p + r * 60.0, vec3(0.0)), 0.0, 1.0)), hit);
}
float city_far(vec3 w) { return sun_visibility(w) * cloud_shadow(w); }
