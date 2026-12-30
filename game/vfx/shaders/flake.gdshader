shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, skip_vertex_transform, shadows_disabled;
// Leaves and grass torn loose: small tumbling pieces.
#include "fx_light.gdshaderinc"
#include "motion.gdshaderinc"
varying flat vec4 v_col;
varying vec3 v_light;
void vertex() {
	mat4 m = MODEL_MATRIX;
	float a = mo_age(m), t = a * m[1].z, s = m[2].y;
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (a >= 0.0 && a < 1.0) {
		vec3 p = mo_position(m, t, INSTANCE_CUSTOM.x, g_wind * INSTANCE_CUSTOM.w);
		p += vec3(sin(t * 3.1 + s * 40.0), 0.6 * sin(t * 4.3 + s * 90.0), cos(t * 2.7 + s * 70.0)) * 0.5 * a;
		p.y = max(p.y, world_height(p.xz) + 0.05);
		float w1 = t * (4.0 + 7.0 * fract(s * 5.1)) + s * 50.0, w2 = t * (3.0 + 5.0 * fract(s * 9.7)) + s * 31.0;
		vec3 r = vec3(cos(w1), sin(w1) * sin(w2), sin(w1) * cos(w2));
		vec3 u = normalize(cross(r, vec3(sin(w2), 0.3, cos(w2))));
		vec3 n = cross(r, u);
		float dist = distance(p, CAMERA_POSITION_WORLD), size = max(m[1].x, dist * 0.0014);
		vec4 vp = VIEW_MATRIX * vec4(p + (r * VERTEX.x * INSTANCE_CUSTOM.y + u * VERTEX.y) * size * 0.5, 1.0);
		VERTEX = vp.xyz; POSITION = PROJECTION_MATRIX * vp;
		v_light = fx_sun(p) * (0.35 + 0.65 * abs(dot(n, g_sun_dir))) + fx_sky(p) * 0.8;
		v_col = vec4(COLOR.rgb, COLOR.a * smoothstep(1.0, 0.7, a) * min(1.0, m[1].x / size * 1.4));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float leaf = 1.0 - smoothstep(0.75, 1.0, length(vec2(q.x * (1.0 + 0.8 * q.y * q.y), q.y)));
	ALBEDO = v_col.rgb * v_light * (0.85 + 0.3 * smoothstep(0.0, 0.12, abs(q.x)));
	ALPHA = leaf * v_col.a;
}
