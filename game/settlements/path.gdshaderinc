// A vehicle on its closed path. Matrix columns are data: m[0] = first texel, texel count, start (share of the path); m[1].x = speed / spacing (points per second).
vec4 path_point(sampler2D t, float first, float count, float i) {
	int k = int(first + mod(i, count) + 0.5);
	return texelFetch(t, ivec2(k & 1023, k >> 10), 0);
}
// Returns how visible the vehicle is: it fades out at the end of a route and in again on the other side.
float path_place(mat4 m, sampler2D t, float time, out vec3 pos, out mat3 b) {
	float first = m[0].x, count = m[0].y, s = mod(m[0].z * count + time * m[1].x, count);
	float i = floor(s), f = s - i;
	vec4 q0 = path_point(t, first, count, i), q1 = path_point(t, first, count, i + 1.0), q2 = path_point(t, first, count, i + 2.0);
	vec3 p0 = q0.xyz, p1 = q1.xyz, p2 = q2.xyz;
	// quadratic spline through the middles: smooth place and heading
	vec3 a = 0.5 * (p0 + p1), c = 0.5 * (p1 + p2);
	pos = mix(mix(a, p1, f), mix(p1, c, f), f);
	vec3 d = normalize(mix(p1 - a, c - p1, f) + vec3(1e-4, 0.0, 0.0));
	vec3 r = normalize(cross(d, vec3(0.0, 1.0, 0.0)));
	b = mat3(r, cross(r, d), -d);
	return mix(min(q0.w, q1.w), min(q1.w, q2.w), f);
}
