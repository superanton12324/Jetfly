shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// A flock of birds or a herd: every animal finds its own place around the node. Mesh UV.x = hinge weight (wing or leg), UV.y = colour.
// INSTANCE_CUSTOM: random numbers, w = index. 
// The clocks sit in the node basis: the engine keeps the basis of the last frame, so the motion vectors are right.
// Without that the temporal upscaler wipes out everything that flies past a still background.
// basis x = (1, way round the circle, wing or leg phase), y = (metres fled, 1, 0).
#include "res://core/world.gdshaderinc"
uniform float glide = 0.0;         // share of time with still wings
uniform float ring = 40.0;         // radius of the flock, m
uniform float rise = 10.0;         // spread in height, m
uniform float scale = 1.0;
uniform vec2 away = vec2(1.0, 0.0);
uniform vec2 heading = vec2(0.0);  // not zero: all fly this way
uniform bool vee = false;
uniform bool ground = false;
uniform vec3 body = vec3(0.9);
uniform vec3 wing = vec3(0.6);
varying vec3 v_col;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	vec3 base = MODEL_MATRIX[3].xyz, o; vec2 dir;
	float id = c.w, bank = 0.0, clock = MODEL_MATRIX[0].y, beat = MODEL_MATRIX[0].z, scatter = MODEL_MATRIX[1].x;
	if (vee) {
		float side = mod(id, 2.0) * 2.0 - 1.0, row = floor((id + 1.0) * 0.5);
		vec2 back = -heading * row * 2.2 * scale, wide = vec2(-heading.y, heading.x) * side * row * 1.7 * scale;
		o = vec3(back.x + wide.x, 0.0, back.y + wide.y) + (c.xyz - 0.5) * 0.8 + vec3(0.0, sin(beat * 0.05 + id) * 0.5, 0.0);
		dir = heading;
	} else if (ground) {
		float r = ring * sqrt(c.x), a = c.y * 6.2832;
		o = vec3(cos(a) * r, 0.0, sin(a) * r);
		dir = vec2(cos(c.z * 6.2832), sin(c.z * 6.2832));
	} else {
		float r = ring * (0.25 + 0.75 * sqrt(c.x)), a = clock * mix(1.35, 0.8, c.x) + c.y * 6.2832;
		o = vec3(cos(a) * r, (c.z - 0.5) * rise + sin(a * 1.7 + c.y * 9.0) * rise * 0.25, sin(a) * r * 0.75);
		dir = normalize(vec2(-sin(a), cos(a) * 0.75) + heading * 1.5 + 1e-4);
		bank = 0.35 * (1.0 - min(length(heading), 1.0));
	}
	float flee = smoothstep(0.0, 14.0, scatter);
	vec2 run = normalize(away + (c.xy - 0.5) * 1.3);
	dir = normalize(mix(dir, run, flee) + 1e-4);
	o.xz += run * scatter * (0.6 + 0.8 * c.z);
	if (!ground) o.y += scatter * (0.12 + 0.35 * c.x);
	vec3 p = base + o;
	float gy = world_height(p.xz);
	p.y = ground ? gy : max(p.y, gy + 2.0);
	vec3 f = vec3(dir.x, 0.0, dir.y), r = vec3(-dir.y, 0.0, dir.x), u = vec3(0.0, 1.0, 0.0);
	vec3 v = VERTEX, n = NORMAL;
	float ph = beat * (0.85 + 0.3 * c.z) + c.y * 40.0;
	if (ground) {
		// Legs swing while running, heads go down to graze when all is calm.
		v.z += UV.x * 0.35 * sin(ph + v.x * 6.0 + v.z * 2.5) * flee;
		v.y += abs(sin(ph * 0.5)) * 0.18 * flee;
		float head = smoothstep(0.42, 0.8, -v.z);
		v.y -= head * 1.0 * (1.0 - flee) * smoothstep(-0.2, 0.3, sin(g_time * 0.13 + c.x * 40.0));
		p.y -= 0.03;
	} else {
		float still = glide * smoothstep(-0.3, 0.3, sin(ph * 0.09 + c.x * 20.0)) * (1.0 - flee);
		float s = mix(sin(ph), 0.25, still), b = UV.x;
		v.y += b * s * 0.42 + b * b * 0.2 * mix(sin(ph - 1.1), 0.2, still);
		v.x *= 1.0 - 0.18 * b * abs(s);
		n = normalize(n + vec3(-sign(v.x) * s * 0.6 * b, 0.0, 0.0));
		r = normalize(r + u * bank); u = normalize(cross(r, f));
	}
	mat3 b3 = mat3(r, u, -f);
	float k = scale * (0.85 + 0.3 * c.x);
	// Never thinner than about a pixel far away, or the flock would flicker.
	if (!ground) k = max(k, distance(p, CAMERA_POSITION_WORLD) * 0.0042);
	VERTEX = (VIEW_MATRIX * vec4(p + b3 * v * k, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (b3 * n));
	v_col = pow(mix(body, wing, UV.y), vec3(2.2));
}
void fragment() {
	ALBEDO = v_col; ROUGHNESS = 0.9; SPECULAR = 0.2;
	if (!ground) BACKLIGHT = v_col * 0.35;
}
