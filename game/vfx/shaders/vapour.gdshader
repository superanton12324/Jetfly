shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_premul_alpha, shadows_disabled;
// Condensation around the jet, marched in jet space (-z nose): sheets over the wings, the two vortices
// from the wing roots, and the cone near the speed of sound.
#include "fx_light.gdshaderinc"
uniform sampler3D noise : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float wing = 0.0;
uniform float root = 0.0;
uniform float cone = 0.0;
uniform float mach = 0.9;
uniform float clock = 0.0;
uniform int steps = 18;
uniform vec3 box = vec3(6.5, 3.5, 7.5);
uniform vec3 centre = vec3(0.0, 0.6, 2.5);
varying vec3 v_p;
varying flat vec3 v_sun;
varying flat vec3 v_sky;
varying flat vec3 v_dir;

void vertex() {
	v_p = VERTEX + centre;
	VERTEX = v_p;
	v_sun = fx_sun(NODE_POSITION_WORLD); v_sky = fx_sky(NODE_POSITION_WORLD);
	v_dir = normalize((inverse(MODEL_MATRIX) * vec4(g_sun_dir, 0.0)).xyz);
}

float vapour(vec3 p, out float shade) {
	float d = 0.0, ax = abs(p.x);
	shade = 1.0;
	vec3 q = vec3(p.x * 0.42, p.y * 0.5, p.z * 0.13 - clock * 2.6);
	float n = textureLod(noise, q, 0.0).r, f = textureLod(noise, q * 2.7 + 0.37, 0.0).g;
	float rough = 0.62 * n + 0.38 * f;
	if (wing > 0.0) {
		// Starts at the swept leading edge, thickest near the root, thins behind the trailing edge.
		float le = -1.6 + max(ax - 1.0, 0.0) * 0.84, along = p.z - le;
		float span = smoothstep(0.75, 1.3, ax) * (1.0 - smoothstep(4.0, 4.9, ax));
		float lift = 0.10 + 0.10 * clamp(along, 0.0, 4.0), thick = 0.16 + 0.13 * clamp(along, 0.0, 5.0);
		float y = (p.y - lift) / thick;
		float sheet = exp(-y * y) * step(0.0, along) * smoothstep(0.0, 0.35, along) * exp(-max(along - 1.2, 0.0) * mix(0.75, 0.30, wing));
		sheet *= smoothstep(0.02, 0.08, p.y);
		d += clamp(sheet * span * (0.5 + 1.5 * wing) - (1.0 - rough) * 0.95, 0.0, 1.0) * wing * 0.95;
		shade = 0.75 + 0.25 * clamp(y + 0.6, 0.0, 1.0);
	}
	if (root > 0.0) {
		float s = p.z + 3.0;
		if (s > 0.0) {
			vec2 c = vec2(0.95 + 0.085 * s, 0.22 + 0.085 * s + 0.004 * s * s);
			float rr = 0.09 + 0.055 * s, r = length(vec2(ax, p.y) - c) / rr;
			float an = atan(p.y - c.y, ax - c.x);
			float twist = 0.5 + 0.5 * sin(an * 2.0 + s * 2.4 - clock * 31.0);
			float tube = exp(-r * r) * smoothstep(0.0, 0.8, s) * exp(-max(s - 4.5, 0.0) * mix(0.55, 0.22, root));
			d += clamp(tube * (1.1 + 0.4 * twist) - (1.0 - rough) * 0.55 * smoothstep(0.5, 5.0, s), 0.0, 1.0) * root * 2.0;
		}
	}
	if (cone > 0.0) {
		// Grows from the canopy, ends in a sharp flat rim that slides aft with speed.
		float rim = mix(1.2, 4.2, clamp((mach - 0.94) / 0.1, 0.0, 1.0)), start = rim - 3.6;
		float s = (p.z - start) / 3.6, r = length(p.xy * vec2(1.0, 1.15));
		if (s > 0.0 && s < 1.06) {
			float shell = 0.8 + 3.3 * pow(clamp(s, 0.0, 1.0), 0.62);
			float x = (r - shell) / (0.30 + 1.0 * s);
			float skin = x > 0.0 ? exp(-x * x * 9.0) : exp(-x * x * 1.3);
			float streak = textureLod(noise, vec3(atan(p.y, p.x) * 0.9549, r * 0.10, p.z * 0.08 - clock * 0.9), 0.0).b;
			d += clamp(skin * smoothstep(-0.05, 0.35, s) * (1.0 - smoothstep(0.94, 1.05, s)) * (0.55 + 0.6 * s) - (1.0 - streak) * 0.30 - (1.0 - rough) * 0.28, 0.0, 1.0) * cone * 0.62;
		}
	}
	return d;
}

void fragment() {
	vec3 ro = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, rd = v_p - ro;
	float l = length(rd);
	// Without the cone only a flat slab over the wings needs steps.
	vec3 b0 = cone > 0.0 ? centre - box : vec3(-5.2, -0.1, -3.2), b1 = cone > 0.0 ? centre + box : vec3(5.2, 2.6, 9.0);
	vec3 iv = 1.0 / (rd + vec3(1e-6)), a = (b0 - ro) * iv, b = (b1 - ro) * iv, lo = min(a, b), hi = max(a, b);
	float t0 = max(max(max(lo.x, lo.y), lo.z), 0.0), t1 = min(min(min(hi.x, hi.y), hi.z), 1.0);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (d > 0.0) {
		vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		t1 = min(t1, (q.z / q.w) / VERTEX.z);
	}
	if (t1 <= t0) discard;
	float dt = (t1 - t0) / float(steps), ds = dt * l;
	float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + clock * 37.7);
	float through = 1.0, light = 0.0;
	for (int i = 0; i < steps; i++) {
		vec3 p = ro + rd * (t0 + dt * (float(i) + j));
		float sh, den = vapour(p, sh);
		if (den > 0.002) {
			float k = 1.0 - exp(-den * ds * 1.5);
			light += through * k * sh; through *= 1.0 - k;
			if (through < 0.03) break;
		}
	}
	float al = 1.0 - through;
	if (al < 0.004) discard;
	light /= al;
	float cs = dot(rd / l, v_dir), phase = 0.62 + 0.9 * pow(max(cs, 0.0), 8.0) + 0.12 * max(-cs, 0.0);
	ALBEDO = 0.92 * (v_sun * phase * light + v_sky * 0.75) * al;
	ALPHA = al;
}
