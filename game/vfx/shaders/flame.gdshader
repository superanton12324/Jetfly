shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_add, shadows_disabled;
// Afterburner flame, marched through a cylinder behind the nozzle. Local +z points away from the engine.
uniform sampler3D noise : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float power = 1.0;         // 0..1
uniform float air = 0.0;           // 0 at sea level, 1 at 12 km: longer, wider, calmer
uniform float speed = 0.0;         // m/s
global uniform float g_night;
uniform float clock = 0.0;
uniform float radius = 0.42;       // nozzle exit
uniform int steps = 20;
varying vec3 v_p;
const float R = 1.15;

void vertex() { v_p = VERTEX; }

vec3 flame(vec3 p, float len, float cell) {
	float r = length(p.xy) / radius, z = p.z / len;
	if (z > 1.0) return vec3(0.0);
	float n = textureLod(noise, vec3(p.xy * 0.55, p.z * 0.16 - clock * 5.3), 0.0).b * 2.0 - 1.0;
	float f = textureLod(noise, vec3(p.xy * 1.5 + 0.3, p.z * 0.34 - clock * 8.1), 0.0).r;
	r *= 1.0 + n * (0.10 + 0.75 * z) + air * -0.12 * smoothstep(0.0, 0.3, z);
	// The jet swells and pinches once per shock cell; the cells die out along the flame.
	float c = p.z / cell, die = exp(-2.4 * z);
	float wave = cos((c - 0.12) * 6.2832);
	float edge = mix(1.0, 0.62, z) + 0.10 * wave * die;
	float body = 1.0 - smoothstep(edge * 0.30, edge * 1.12, r);
	float sheath = exp(-pow((r - edge * 0.90) / 0.17, 2.0));
	float zz = clamp(z * (1.0 + 0.30 * n), 0.0, 1.0);
	float fade = exp(-2.3 * zz) * (1.0 - zz) * (1.0 - zz) * 1.5 * smoothstep(-0.02, 0.05, p.z);
	// Diamonds: bright double cones, sharp on the side of the engine.
	float k = fract(c - 0.36), i = floor(c - 0.36);
	float cone = k < 0.42 ? k / 0.42 : (1.0 - k) / 0.58;
	float dia = c > 0.36 ? smoothstep(0.0, 0.30, cone * 0.62 - r * 0.92 + 0.02) * exp(-i * 0.52) * (1.0 - smoothstep(0.55, 0.9, z)) : 0.0;
	float core = exp(-r * r * 7.0) * exp(-3.0 * z) * (1.0 - z) * (1.0 - z);
	vec3 blue = vec3(0.16, 0.26, 1.0), violet = vec3(0.62, 0.30, 0.85), orange = vec3(1.0, 0.40, 0.10);
	vec3 tone = mix(blue, violet, smoothstep(0.02, 0.22, z)); tone = mix(tone, orange, smoothstep(0.12, 0.55, z + 0.12 * n));
	vec3 col = tone * body * (0.30 + 0.55 * f) * fade;
	col += mix(blue, orange, smoothstep(0.1, 0.5, z)) * sheath * fade * (0.18 + 0.5 * f);
	col += vec3(1.0, 0.66, 0.42) * dia * 3.0;
	col += vec3(1.0, 0.60, 0.34) * core * 1.1;
	return col;
}

void fragment() {
	mat4 inv = inverse(MODEL_MATRIX);
	vec3 ro = (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, rd = v_p - ro;
	float tmax = 1.0, l = length(rd);   // the ray parameter runs from 0 at the eye to 1 at the back wall
	float a = dot(rd.xy, rd.xy), b = dot(ro.xy, rd.xy), c = dot(ro.xy, ro.xy) - R * R, h = b * b - a * c;
	if (h <= 0.0 || a < 1e-8) { if (c > 0.0) discard; h = 1e8; }
	float t0 = max((-b - sqrt(h)) / max(a, 1e-8), 0.0), t1 = min((-b + sqrt(h)) / max(a, 1e-8), tmax);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (d > 0.0) {
		vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		t1 = min(t1, (q.z / q.w) / VERTEX.z);
	}
	if (t1 <= t0) discard;
	float len = mix(3.6, 9.4, power) * (1.0 + 0.5 * air) * (1.0 + 0.05 * sin(clock * 43.0) + 0.04 * sin(clock * 71.0));
	float cell = mix(0.85, 1.12, power) * (1.0 + 0.45 * air);
	float dt = (t1 - t0) / float(steps), j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + clock * 37.7);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < steps; i++) sum += flame(ro + rd * (t0 + dt * (float(i) + j)), len, cell);
	sum *= dt * l;
	ALBEDO = sum * smoothstep(0.0, 0.25, power) * mix(4.4, 3.4, g_night);
}
