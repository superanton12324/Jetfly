shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;
// Small things in the air close to the camera: pollen and insects, leaves, sand, snow. The box wraps around the camera.
// Cut out, not see-through, and with the clock in the node basis (x = 1, time, wind path x; y = wind path z, 1, 0),
// so that they get motion vectors and the temporal upscaler keeps them.
#include "res://vfx/shaders/fx_light.gdshaderinc"
uniform vec4 mix4 = vec4(0.0);     // share of all pieces that are pollen, leaves, sand, snow
varying flat vec4 v_col;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	vec3 cam = CAMERA_POSITION_WORLD, way = vec3(MODEL_MATRIX[0].z, 0.0, MODEL_MATRIX[1].x);
	float t = MODEL_MATRIX[0].y;
	int kind = c.w < mix4.x ? 0 : c.w < mix4.x + mix4.y ? 1 : c.w < mix4.x + mix4.y + mix4.z ? 2 : c.w < dot(mix4, vec4(1.0)) ? 3 : -1;
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (kind >= 0) {
		float box = kind == 1 ? 80.0 : 36.0;
		vec3 v = kind == 0 ? way * 0.12 : kind == 1 ? way * 0.55 + vec3(0.0, -1.3 * t, 0.0) : kind == 2 ? way * 1.3 : way * 0.9 + vec3(0.0, -0.8 * t, 0.0);
		vec3 s = c.xyz * box + v * (0.8 + 0.4 * c.y);
		s += vec3(sin(t * 1.3 + c.x * 60.0), 0.7 * sin(t * 1.9 + c.y * 60.0), cos(t * 1.1 + c.z * 60.0)) * (kind == 1 ? 1.1 : 0.5);
		vec3 p = cam + (fract((s - cam) / box) - 0.5) * box;
		float dist = distance(p, cam), over = p.y - world_height(p.xz), size = kind == 1 ? 0.20 + 0.18 * c.x : kind == 0 ? 0.012 + 0.010 * c.x : 0.014;
		// They shrink away at the edge of the box and near the ground; never thinner than a pixel or so.
		size = max(size, dist * (kind == 1 ? 0.0013 : 0.0011)) * smoothstep(0.5, 0.4, dist / box) * smoothstep(0.0, 0.3, over) * (kind == 1 ? 1.0 - smoothstep(18.0, 32.0, over) : 1.0);
		float a1 = t * (3.0 + 4.0 * c.x) + c.y * 50.0, a2 = t * (2.0 + 4.0 * c.z) + c.x * 50.0;
		vec3 to = normalize(cam - p), r = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(1e-5, 0.0, 0.0)), u = cross(to, r);
		if (kind == 1) { r = vec3(cos(a1), sin(a1) * sin(a2), sin(a1) * cos(a2)); u = normalize(cross(r, vec3(sin(a2), 0.3, cos(a2)))) * 0.7; }
		VERTEX = (VIEW_MATRIX * vec4(p + (r * VERTEX.x + u * VERTEX.y) * size, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
		float back = pow(max(dot(-to, g_sun_dir), 0.0), 6.0);
		vec3 col = kind == 0 ? vec3(0.95, 0.88, 0.6) : kind == 1 ? mix(vec3(0.50, 0.20, 0.05), vec3(0.66, 0.44, 0.10), c.z) : kind == 2 ? vec3(0.8, 0.62, 0.42) : vec3(0.95);
		vec3 lit = fx_sun(p) * (0.4 + (kind == 1 ? 0.6 : 4.0) * back) + fx_sky(p);
		v_col = vec4(col * lit, 1.0);
	}
}
void fragment() {
	if (length(UV * 2.0 - 1.0) > 0.9) discard;
	ALBEDO = v_col.rgb;
}
