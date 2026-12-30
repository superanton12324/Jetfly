shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, shadows_disabled;
// A trail through fixed world points, always turned towards the camera. ribbon.gd fills the points.
#include "fx_light.gdshaderinc"
uniform float now = 0.0;
uniform sampler2D points : filter_nearest, repeat_disable;   // row 0: xyz, birth; row 1: strength, distance flown
uniform int size = 128;
uniform int head = 0;              // slot of the newest stored point
uniform int count = 0;
uniform vec4 tip;                  // the live end at the jet: xyz, birth
uniform vec4 tip_b;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 albedo = vec3(0.9);
uniform float opacity = 0.8;
uniform float life = 60.0;
uniform float width0 = 0.5;
uniform float width1 = 20.0;
uniform float spread_time = 20.0;  // seconds to reach most of width1
uniform float appear = 0.0;        // seconds before it shows
uniform float lump = 8.0;          // metres per lump
uniform float erosion = 0.6;
uniform float near_fade = 6.0;     // metres from the camera
uniform float sway = 0.0;          // metres of slow waviness when old
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec4 v_q;                  // side, distance, age, opacity
varying float v_w;
varying vec3 v_sun;
varying vec3 v_sky;
varying float v_front;             // how much of the sun comes from the camera side
varying float v_across;            // the sun along the ribbon's side axis

vec4 pt(int i, out vec2 s) {
	if (i <= 0) { s = tip_b.xy; return tip; }
	int k = (head - (min(i, count) - 1) + size * 2) % size;
	s = texelFetch(points, ivec2(k, 1), 0).xy;
	return texelFetch(points, ivec2(k, 0), 0);
}

void vertex() {
	int i = int(VERTEX.x + 0.5);
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (i <= count) {
		vec2 s, sp, sn;
		vec4 p = pt(i, s), a = pt(i - 1, sp), b = pt(i + 1, sn);
		float age = max(now - p.w, 0.0);
		vec3 t = a.xyz - b.xyz; float tl = length(t);
		t = tl > 1e-3 ? t / tl : vec3(0.0, 0.0, 1.0);
		vec3 wp = p.xyz;
		float grown = 1.0 - exp(-age / spread_time);
		if (sway > 0.0) {
			vec3 n = textureLod(noise, vec3(s.y / 900.0, 0.3, age * 0.002), 0.0).bgr + textureLod(noise, vec3(s.y / 260.0, 0.7, age * 0.003), 0.0).bgr * 0.4 - 0.7;
			wp += (n - t * dot(n, t)) * sway * grown;
		}
		vec3 to = CAMERA_POSITION_WORLD - wp; float dist = length(to); to /= max(dist, 0.01);
		vec3 side = cross(t, to); float sl = length(side); side /= max(sl, 1e-3);
		float w = mix(width0, width1, grown), ww = max(w, dist * 0.0016);
		vec4 vp = VIEW_MATRIX * vec4(wp + side * VERTEX.y * ww * 0.5, 1.0);
		VERTEX = vp.xyz; POSITION = PROJECTION_MATRIX * vp;
		float o = s.x * opacity * smoothstep(appear, appear * 3.0 + 0.02, age) * (1.0 - smoothstep(life * 0.45, life, age));
		o *= smoothstep(near_fade * 0.3, near_fade, dist) * smoothstep(0.03, 0.2, sl) * w / ww;
		v_q = vec4(UV.x * 2.0 - 1.0, s.y, age, o);
		v_w = ww;
		v_sun = fx_sun(wp); v_sky = fx_sky(wp);
		vec3 f = normalize(cross(side, t)); if (dot(f, to) < 0.0) f = -f;
		v_front = dot(g_sun_dir, f); v_across = dot(g_sun_dir, side);
	}
}

void fragment() {
	float x = v_q.x, y = x * v_w * 0.5;
	float n = texture(noise, vec3(v_q.y / lump, y / lump, v_q.z * 0.02)).r;
	float n2 = texture(noise, vec3(v_q.y / lump * 3.1, y / lump * 3.1 + 0.4, v_q.z * 0.05)).g;
	float body = 1.0 - x * x;
	float den = clamp(body * 1.6 - erosion * (1.0 - (0.68 * n + 0.32 * n2)) * 1.5, 0.0, 1.0);
	den *= smoothstep(0.0, 0.25, body);
	float a = clamp(den * v_q.w, 0.0, 1.0);
	if (a < 0.003) discard;
	float round_ = sqrt(max(body, 0.0));
	float ndl = v_across * x + v_front * round_;
	// Thin droplets shine when the sun stands behind them.
	float glow = pow(clamp(dot(normalize(VERTEX), normalize((VIEW_MATRIX * vec4(g_sun_dir, 0.0)).xyz)), 0.0, 1.0), 12.0);
	vec3 col = albedo * (v_sun * (0.42 + 0.40 * ndl + 0.9 * glow * (1.0 - 0.5 * den)) + v_sky * 0.8);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (d > 0.0) {
		vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		a *= clamp((VERTEX.z - q.z / q.w) / max(v_w * 0.3, 0.05), 0.0, 1.0);
	}
	ALBEDO = col * a;
	ALPHA = a;
}
