shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform;
// Head and tail lights of the traffic as points, so the streets glow from far away. UV2.x: 1 head, -1 tail.
#include "res://core/world.gdshaderinc"
global uniform float g_night;
uniform float reach = 7000.0;
float hash21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
#include "res://city/traffic.gdshaderinc"
varying flat vec3 v_c;
varying vec2 v_q;
void vertex() {
	vec4 id; vec3 p = traffic_place(MODEL_MATRIX, INSTANCE_CUSTOM, TIME, id), x = normalize(MODEL_MATRIX[0].xyz), cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	p += x * (UV2.x * 2.4) + vec3(0.0, 0.75, 0.0); float d = distance(cam, p), size = UV2.x > 0.0 ? 0.42 : 0.32, r = max(size, d * 0.00085);
	float face = clamp(dot(normalize(cam - p), x) * UV2.x * 1.1 + 0.42, 0.0, 1.0), e = pow(size / r, 0.8) * face * face * (1.0 - smoothstep(reach * 0.7, reach, d)) * exp(-d / 6000.0) * max(smoothstep(0.12, 0.6, g_night), 0.8 * smoothstep(0.17, 0.03, g_sun_dir.y)) * id.y;
	v_c = (UV2.x > 0.0 ? vec3(1.0, 0.90, 0.72) : vec3(0.62, 0.02, 0.01)) * e; v_q = UV * 2.0 - 1.0; vec3 view = (VIEW_MATRIX * vec4(p, 1.0)).xyz; view += normalize(-view) * min(0.8, d * 0.1);
	VERTEX = e < 0.003 ? vec3(0.0, 0.0, 10.0) : view + vec3(v_q * r * 2.2, 0.0);
}
void fragment() { float k = dot(v_q, v_q); ALBEDO = v_c * (exp(-k * 9.0) * 2.4 + 0.3 * exp(-k * 2.5)) * (1.0 - smoothstep(0.6, 1.0, k)); }
