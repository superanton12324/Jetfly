shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform;
// Points of light: lamps, red lights on towers (a > 0 blinks). INSTANCE_CUSTOM rgb; size = scale of the instance. Never smaller than about a pixel.
#include "res://core/world.gdshaderinc"
global uniform float g_night;
uniform float reach = 15000.0;
varying flat vec3 v_c;
varying vec2 v_q;
void vertex() {
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz, p = MODEL_MATRIX[3].xyz; float size = length(MODEL_MATRIX[0].xyz), d = distance(cam, p), a = INSTANCE_CUSTOM.a;
	float on = max(smoothstep(0.12, 0.6, g_night), 0.7 * smoothstep(0.15, 0.03, g_sun_dir.y)); v_c = INSTANCE_CUSTOM.rgb;
	if (a > 0.1 && a < 0.5) on *= smoothstep(500.0, 1300.0, d);      // stands for a screen that is too small to see
	if (a > 0.5) { float s = fract(p.x * 0.0137 + p.z * 0.0091); on = mix(0.35, 1.0, on) * (0.15 + 0.85 * smoothstep(-0.2, 0.7, sin(TIME * (1.9 + s) + s * 40.0))) * 1.6; }
	float r = max(size, d * 0.00095), e = pow(size / r, 0.85) * (1.0 - smoothstep(reach * 0.7, reach, d)) * exp(-d / 10000.0) * on;
	v_c *= e; v_q = UV * 2.0 - 1.0; vec3 view = (VIEW_MATRIX * vec4(p, 1.0)).xyz; view += normalize(-view) * min(1.5, d * 0.1);
	VERTEX = e < 0.003 ? vec3(0.0, 0.0, 10.0) : view + vec3(v_q * r * 2.2, 0.0);
}
void fragment() { float k = dot(v_q, v_q); ALBEDO = v_c * (exp(-k * 9.0) * 2.4 + 0.3 * exp(-k * 2.5)) * (1.0 - smoothstep(0.6, 1.0, k)); }
