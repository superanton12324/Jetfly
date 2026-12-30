shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled, skip_vertex_transform;
uniform vec3 jet;
uniform vec3 jet_dir = vec3(0.0, 0.0, -1.0);
uniform vec3 gate;
uniform vec3 gate_dir = vec3(0.0, 0.0, -1.0);
uniform vec3 after;
varying float along;     // metres from the jet
varying float side;
varying float total;

vec3 bow(vec3 a, vec3 da, vec3 b, vec3 db, float t) {
	float t2 = t * t; float t3 = t2 * t;
	return a * (2.0 * t3 - 3.0 * t2 + 1.0) + da * (t3 - 2.0 * t2 + t) + b * (3.0 * t2 - 2.0 * t3) + db * (t3 - t2);
}

void vertex() {
	vec3 a = jet + jet_dir * 60.0 - vec3(0.0, 5.0, 0.0);
	float len = distance(a, gate);
	float len2 = distance(gate, after);
	float t = VERTEX.x * 1.35;               // the last part runs on past the gate
	vec3 out_dir = gate_dir * min(len2, 900.0) * 0.6;
	vec3 p; vec3 q;
	if (t < 1.0) {
		p = bow(a, jet_dir * len * 0.8, gate, gate_dir * len * 0.8, t);
		q = bow(a, jet_dir * len * 0.8, gate, gate_dir * len * 0.8, t + 0.01);
	} else {
		float u = (t - 1.0) * 2.0;
		p = bow(gate, out_dir, after, normalize(after - gate + 0.001) * len2 * 0.6, u);
		q = bow(gate, out_dir, after, normalize(after - gate + 0.001) * len2 * 0.6, u + 0.02);
	}
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wide = normalize(cross(q - p + vec3(0.0001), cam - p));
	float dist = distance(cam, p);
	p += wide * VERTEX.y * max(0.45, dist * 0.0011);
	along = t * len;
	total = len;
	side = VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float dash = smoothstep(0.35, 0.6, abs(fract((along - TIME * 160.0) / 90.0) - 0.5) * 2.0);
	float soft = 1.0 - side * side;
	float fade = smoothstep(0.0, 160.0, along) * (1.0 - smoothstep(total, total * 1.35, along));
	float a = soft * fade * mix(0.12, 0.50, dash);
	ALBEDO = vec3(1.0, 0.80, 0.52) * 1.25 * a;
	ALPHA = a * 0.6;                         // some cover, or it is lost against snow, salt and bright sky
}
