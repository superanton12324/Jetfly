// Particles without simulation: everything follows from the launch values, so a trail is exact at any speed.
// Instance basis: x = velocity, y = (start size, end size, life), z = (birth, seed, drag). See pool.gd.
uniform float now = 0.0;

float mo_age(mat4 m) { return (now - m[2].x) / max(m[1].z, 0.001); }

vec3 mo_velocity(mat4 m, float t, float rise) { return m[0].xyz * exp(-m[2].z * t) + vec3(0.0, rise, 0.0); }

vec3 mo_position(mat4 m, float t, float rise, vec2 drift) {
	float k = max(m[2].z, 0.01);
	return m[3].xyz + m[0].xyz * (1.0 - exp(-k * t)) / k + vec3(drift.x, rise, drift.y) * t;
}
