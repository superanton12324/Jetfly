shader_type spatial;
render_mode cull_disabled;
// Windsock (UV.y = 1 tail) and flag. The mesh hangs along +X; the wind turns and lifts it.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://airbase/lit.gdshaderinc"
uniform bool flag = false;
varying float v_along;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(g_wind), lift = flag ? smoothstep(0.0, 6.0, s) : smoothstep(0.0, 13.0, s);
	float a = atan(g_wind.y, g_wind.x) + 0.12 * sin(g_time * 0.7 + o.x) + 0.06 * sin(g_time * 2.3);
	float x = VERTEX.x, drop = (1.0 - lift) * 1.25 + 0.05 * sin(g_time * 3.1 - x * 1.5) * (0.3 + x * 0.3);
	vec3 p = VERTEX, n = NORMAL;
	float wave = sin(x * (flag ? 2.6 : 2.0) - g_time * (3.0 + s * 0.5)) * (flag ? 0.16 : 0.05) * min(x, 1.5);
	p.z += wave;
	n.x -= cos(x * 2.6 - g_time * (3.0 + s * 0.5)) * (flag ? 0.4 : 0.1);
	float c = cos(drop), q = sin(drop);
	if (flag) { p.y -= x * q * 0.55; p.x *= mix(0.35, 1.0, lift); }
	else p = vec3(p.x * c + p.y * q, p.y * c - p.x * q, p.z);
	mat3 r = mat3(vec3(cos(a), 0.0, sin(a)), vec3(0.0, 1.0, 0.0), vec3(-sin(a), 0.0, cos(a)));
	VERTEX = r * p; NORMAL = normalize(r * n);
	v_along = UV.y;
	v_sun = base_sun(o + vec3(0.0, 6.0, 0.0));
}
void fragment() {
	vec3 c = flag ? mix(vec3(0.05, 0.10, 0.20), vec3(0.55, 0.54, 0.50), step(abs(UV.x - 0.5), 0.1)) : mix(vec3(0.60, 0.17, 0.03), vec3(0.62, 0.61, 0.58), step(0.5, fract(v_along * 2.5)));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c; ROUGHNESS = 0.85; BACKLIGHT = c * 0.4;
	EMISSION = c * 0.25 * g_night;
}
