shader_type spatial;
render_mode cull_disabled;
// Heliostats: every mirror turns itself so that it throws the sun on the receiver. At night they lie flat.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform vec3 receiver;
varying vec3 wn;
varying flat float glass;
varying flat vec3 seed;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float up = smoothstep(0.02, 0.12, g_sun_dir.y);
	seed = fract(sin(vec3(o.x * 0.913 + o.z * 0.377, o.x * 0.271 - o.z * 0.739, o.x * 0.531 + o.z)) * 437.58) - 0.5;
	vec3 n = normalize(mix(vec3(0.02, 1.0, 0.01), normalize(g_sun_dir) + normalize(receiver - o), up) + seed * 0.006);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), n)), y = cross(n, x);
	glass = step(15.5, UV2.x);
	vec3 w = o + x * VERTEX.x + y * VERTEX.y + n * VERTEX.z;
	wn = mat3(x, y, n) * NORMAL;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * wn);
	v_sun = land_sun(w);
}
void fragment() {
	vec3 n = normalize(FRONT_FACING ? wn : -wn);
	if (glass > 0.5) {
		vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, r = reflect(-v, n);
		vec3 sky = r.y > 0.0 ? sky_color(r) : mix(sky_color(vec3(r.x, 0.02, r.z)), vec3(0.34, 0.31, 0.27) * max(g_sun_dir.y, 0.0), smoothstep(0.0, 0.08, -r.y));
		ALBEDO = vec3(0.0);
		EMISSION = sky * vec3(0.86, 0.9, 0.92);
		// The image of the sun, a little wider than real so that single mirrors flash as you pass.
		float s = dot(r, normalize(g_sun_dir));
		EMISSION += g_sun_color * v_sun * (60.0 * smoothstep(0.9994, 0.99985, s) + 1.2 * pow(max(s, 0.0), 700.0)) * smoothstep(0.0, 0.1, g_sun_dir.y);
		ROUGHNESS = 1.0; SPECULAR = 0.0;
	} else {
		ALBEDO = vec3(0.24, 0.25, 0.26); ROUGHNESS = 0.6;
	}
}
