// Where a car is. Avenues drive 0..21 s of every 48, streets 24..45, so they never meet. A car goes from its slot to the slot one cycle ahead;
// there it becomes the car of that slot: its colour follows from slot minus cycle.
vec3 traffic_place(mat4 M, vec4 i, float time, out vec4 id) {
	float code = floor(i.z + 0.5), n = mod(code, 32.0), mp = floor(code / 32.0), mode = mod(mp, 4.0), paint = floor(mp / 4.0), t, c;
	if (mode > 1.5) { float a = time * i.w / max(i.y, 1.0); c = floor(a); t = fract(a); }
	else { float a = time / 48.0 + mode * 0.5; c = floor(a); t = clamp((fract(a) * 48.0 - i.w) / 15.5, 0.0, 1.0); t = t * t * (3.0 - 2.0 * t); }
	float who = mod(i.x - c * n, 1024.0), r = hash21(vec2(who, n + 3.0 * mode));
	id = vec4(r, step(0.12, fract(r * 57.0)), paint, t);
	return M[3].xyz + normalize(M[0].xyz) * (i.y * t);
}
