// Shared world lookups and ray tracing against the terrain. World space, metres.
global uniform sampler2D g_height : filter_linear, repeat_disable;
global uniform sampler2D g_height_max : filter_nearest_mipmap, repeat_disable;
global uniform sampler2D g_biome_a : filter_linear, repeat_disable;
global uniform sampler2D g_biome_b : filter_linear, repeat_disable;
global uniform sampler2D g_aux : filter_linear, repeat_disable;
global uniform sampler2D g_water : filter_nearest, repeat_disable;
global uniform float g_world_size;
global uniform float g_time;
global uniform vec3 g_sun_dir;     // points towards the sun
global uniform vec3 g_sun_color;
global uniform vec2 g_wind;        // m/s, x and z
global uniform float g_rt_quality; // 0 off, 0.5 medium, 1 high

vec2 world_uv(vec2 xz) { return xz / g_world_size + 0.5; }
float world_height(vec2 xz) { return textureLod(g_height, world_uv(xz), 0.0).r; }

vec3 world_normal(vec2 xz, float e) {
	return normalize(vec3(world_height(xz - vec2(e, 0.0)) - world_height(xz + vec2(e, 0.0)), 2.0 * e,
		world_height(xz - vec2(0.0, e)) - world_height(xz + vec2(0.0, e))));
}

// Distance to the terrain along the ray, or -1 when it hits nothing.
// Steps grow with distance and clearance, then the hit is refined by bisection.
float trace_terrain(vec3 ro, vec3 rd, float tmax, int steps, float jitter) {
	float t = 2.0 + 6.0 * jitter, prev = 0.0;
	for (int i = 0; i < steps; i++) {
		vec3 p = ro + rd * t;
		if (t > tmax || (p.y > 3200.0 && rd.y > 0.0)) return -1.0;
		float d = p.y - world_height(p.xz);
		if (d < 0.0) {
			float a = prev, b = t;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (a + b);
				vec3 q = ro + rd * m;
				if (q.y < world_height(q.xz)) b = m; else a = m;
			}
			return b;
		}
		prev = t;
		t += max(d * 0.55, 4.0 + t * 0.012);
	}
	return -1.0;
}

// Soft sun shadow from terrain: 1 = lit, 0 = in shadow.
float trace_sun(vec3 ro, int steps, float jitter) {
	if (g_rt_quality <= 0.0 || g_sun_dir.y <= 0.0) return 1.0;
	float res = 1.0, t = 12.0 + 20.0 * jitter;
	for (int i = 0; i < steps; i++) {
		vec3 p = ro + g_sun_dir * t;
		if (p.y > 3000.0) break;
		float d = p.y - world_height(p.xz);
		res = min(res, 0.5 + 0.5 * d / (0.012 * t + 0.5));
		if (res <= 0.0) return 0.0;
		t += clamp(d * 0.6, 12.0, 600.0);
	}
	return smoothstep(0.0, 1.0, res);
}
