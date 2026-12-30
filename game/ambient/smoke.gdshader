shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, shadows_disabled;
// Smoke from a chimney or a fire as one strip that turns to the camera. VERTEX.y = age 0..1, VERTEX.x = side -1..1.
// What left the chimney at one moment stays together: noise and bends depend on the time of leaving.
// Instance basis: x = (start width, end width, life s), y = (rise m/s, share of the wind, bend), z = (seed, 0, 0). INSTANCE_CUSTOM.x = reach m / 10000.
#include "res://vfx/shaders/fx_light.gdshaderinc"
uniform sampler3D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float gain = 1.0;
varying vec3 v_light;
varying vec3 v_through;
varying vec3 v_added;
varying vec4 v_q;                  // side, age s, seed, width
varying float v_alpha;
varying vec3 v_col;
vec3 place(mat4 m, float t) {
	vec2 w = g_wind * m[1].y;
	float seed = m[2].x, born = g_time - t, calm = 1.0 - exp(-t * 0.5);
	vec3 p = m[3].xyz;
	p.y += m[1].x * (t * 0.65 + 2.6 * calm);
	p.xz += w * (t - 1.8 * (1.0 - exp(-t * 0.55)));
	float a = sin(born * 0.61 + seed * 40.0) + 0.6 * sin(born * 1.37 + seed * 90.0), b = sin(born * 0.83 + seed * 70.0);
	float k = m[1].z * mix(m[0].x, m[0].y, t / m[0].z) * 0.35 * calm;
	return p + vec3(-w.y * a, 0.0, w.x * a) / max(length(w), 0.5) * k + vec3(0.0, b * 0.6 * k, 0.0);
}
void vertex() {
	mat4 m = MODEL_MATRIX;
	float a = VERTEX.y * VERTEX.y * 0.6 + VERTEX.y * 0.4, t = a * m[0].z, side = VERTEX.x;
	vec3 p = place(m, t), d = normalize(place(m, t + 0.3) - p + vec3(0.0, 1e-3, 0.0)), to = CAMERA_POSITION_WORLD - p;
	float dist = length(to), w = mix(m[0].x, m[0].y, pow(a, 0.75)), reach = INSTANCE_CUSTOM.x * 10000.0;
	vec3 r = cross(d, to / dist);
	r /= max(length(r), 0.25);
	float wide = max(w, dist * 0.0012);
	vec3 q = p + r * side * wide * 0.5;
	VERTEX = (VIEW_MATRIX * vec4(q, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	v_light = fx_sun(p) * 0.42 + fx_sky(p) * 0.75;
	v_q = vec4(side, t, m[2].x * 17.0, w);
	v_col = COLOR.rgb;
	v_alpha = COLOR.a * gain * (1.0 - smoothstep(reach * 0.7, reach, dist)) * smoothstep(1.0, 0.35, a) * smoothstep(0.0, 0.02, a) * w / wide * smoothstep(0.2, 1.2, dist / max(w, 2.0));
	vec4 pc = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
	vec3 th, ad;
	fx_veil(pc, CAMERA_POSITION_WORLD, p, th, ad); v_through = th; v_added = ad;
	if (v_alpha < 0.002 && VERTEX.z > -reach * 0.5) v_alpha = 0.0;
}
void fragment() {
	float born = g_time - v_q.y, x = v_q.x;
	float n = texture(noise, vec3(born * 0.16 + v_q.z, x * 0.42 + v_q.z, v_q.y * 0.02)).r;
	float f = texture(noise, vec3(born * 0.47, x * 1.1, v_q.y * 0.045 + v_q.z)).g;
	float body = 1.0 - smoothstep(0.15 + 0.75 * n, 0.45 + 0.65 * n, abs(x) + 0.25 * (f - 0.5));
	float alpha = clamp(v_alpha * body * (1.0 - abs(x) * abs(x)) * (0.45 + 1.1 * f), 0.0, 1.0);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (d > 0.0) {
		vec4 z = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		alpha *= clamp((VERTEX.z - z.z / z.w) / (0.3 + 0.2 * v_q.w), 0.0, 1.0);
	}
	vec3 col = v_col * v_light * (0.75 + 0.5 * f);
	ALBEDO = col * alpha * v_through + v_added * alpha;
	ALPHA = alpha;
}
