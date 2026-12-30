shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, skip_vertex_transform, shadows_disabled;
// Glowing streaks, stretched along their own motion.
#include "motion.gdshaderinc"
uniform float gravity = 9.8;
uniform float stretch = 0.03;      // seconds of motion shown in one streak
varying flat vec4 v_col;
void vertex() {
	mat4 m = MODEL_MATRIX;
	float a = mo_age(m), t = a * m[1].z;
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (a >= 0.0 && a < 1.0) {
		vec3 p = mo_position(m, t, 0.0, vec2(0.0)) - vec3(0.0, 0.5 * gravity * t * t, 0.0);
		vec3 v = mo_velocity(m, t, -gravity * t);
		vec3 to = CAMERA_POSITION_WORLD - p; float dist = length(to); to /= max(dist, 0.01);
		float w = mix(m[1].x, m[1].y, a), ww = max(w, dist * 0.0013);
		vec3 along = v * stretch * INSTANCE_CUSTOM.x;
		float l = length(along);
		vec3 dir = l > 1e-3 ? along / l : vec3(0.0, 1.0, 0.0);
		vec3 side = normalize(cross(dir, to) + vec3(1e-5));
		vec3 q = p + side * VERTEX.x * ww * 0.5 + dir * VERTEX.y * 0.5 * (l + ww);
		vec4 vp = VIEW_MATRIX * vec4(q, 1.0);
		VERTEX = vp.xyz; POSITION = PROJECTION_MATRIX * vp;
		float hot = (1.0 - a) * (1.0 - a);
		v_col = vec4(COLOR.rgb * mix(vec3(1.0, 0.45, 0.25), vec3(1.0), hot), COLOR.a * smoothstep(1.0, 0.55, a) * smoothstep(0.0, 0.02, a) * w / ww * smoothstep(1.0, 6.0, dist));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float s = exp(-q.x * q.x * 5.0) * (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	ALBEDO = v_col.rgb * v_col.a * s;
}
