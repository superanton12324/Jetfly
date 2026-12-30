// Points of light at night: street lamps, windows, vehicles. Never smaller than about a pixel, so a town twinkles from far away.
// INSTANCE_CUSTOM: rgb colour, a = size in metres. Vehicles: UV.x -1 head light, 1 tail light, VERTEX = its place on the vehicle.
#include "res://core/world.gdshaderinc"
global uniform float g_night;
#include "res://settlements/path.gdshaderinc"
uniform float reach = 9000.0;
uniform sampler2D paths : filter_nearest, repeat_disable;
varying flat vec3 v_c;
varying vec2 v_q;
void vertex() {
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz, p = MODEL_MATRIX[3].xyz;
	float night = smoothstep(0.12, 0.6, g_night), size = INSTANCE_CUSTOM.a, face = 1.0;
	v_c = INSTANCE_CUSTOM.rgb;
#ifdef MOVING
	mat3 b;
	float fade_ = path_place(MODEL_MATRIX, paths, TIME, p, b);
	p += b * VERTEX;
	face = clamp(dot(normalize(cam - p), b * vec3(0.0, 0.0, UV.x)) * 1.4 + 0.4, 0.0, 1.0);
	face *= face;
	v_c = UV.x < 0.0 ? vec3(1.0, 0.92, 0.78) : vec3(0.5, 0.02, 0.012);
	size = UV.x < 0.0 ? 0.5 : 0.35;
	v_c *= fade_;
#endif
	float d = distance(cam, p);
	// negative size: a window, only needed where the real window is too small to see
	if (size < 0.0) { size = -size; night *= smoothstep(350.0, 800.0, d); }
	float r = max(size, d * 0.00105);
	// energy falls with the true size, but slowly: that is how bright points look to the eye
	float e = pow(size / r, INSTANCE_CUSTOM.a < 0.0 ? 1.05 : 0.8) * (1.0 - smoothstep(reach * 0.7, reach, d)) * exp(-d / 9000.0) * night * face;
	v_c *= e;
	v_q = UV2 * 2.0 - 1.0;
	vec3 view = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	view += normalize(-view) * min(1.0, d * 0.1);
	VERTEX = e < 0.002 ? vec3(0.0, 0.0, 10.0) : view + vec3(v_q * r * 2.2, 0.0);
}
void fragment() {
	float k = dot(v_q, v_q);
	ALBEDO = v_c * (exp(-k * 9.0) * 2.4 + 0.3 * exp(-k * 2.5)) * (1.0 - smoothstep(0.6, 1.0, k));
}
