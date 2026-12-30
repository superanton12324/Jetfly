// Fragment work for every level water surface. Define SEA for the ocean, leave it out for lakes and rivers.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform int debug_view = 0;
// Waves blur what the sea mirrors, so its rays may be shorter than those of still lakes.
#ifdef SEA
const float RAY_STEPS = 22.0, RAY_FAR = 9000.0, RAY_MIN = 0.07;
#else
const float RAY_STEPS = 36.0, RAY_FAR = 14000.0, RAY_MIN = 0.045;
#endif

float eye_depth(vec2 uv, mat4 inv_p) {
	return 1.0 / (textureLod(depth_tex, uv, 0.0).r * inv_p[2].w + inv_p[3].w);
}

// March through the depth buffer in growing steps. Returns uv and distance, or z = -1.
vec3 trace_screen(vec3 vp, vec3 vr, int steps, float reach, float jitter, mat4 proj, mat4 inv_p) {
	float grow = pow(reach, 1.0 / float(steps)), t = (grow - 1.0 + 0.15) * (0.6 + jitter), prev = 0.0;
	vec3 c0 = (proj * vec4(vp, 1.0)).xyw, cd = (proj * vec4(vr, 0.0)).xyw;     // w is the eye depth
	for (int i = 0; i < steps; i++) {
		vec3 c = c0 + cd * t;
		if (c.z < 0.3) break;
		vec2 uv = c.xy / c.z * 0.5 + 0.5;
		if (min(uv.x, uv.y) < 0.0 || max(uv.x, uv.y) > 1.0) break;
		float behind = c.z - eye_depth(uv, inv_p);
		if (behind > 0.0 && behind < (t - prev) * 1.3 + 0.5) {
			float a = prev, b = t;
			for (int k = 0; k < 5; k++) {
				float h = 0.5 * (a + b);
				c = c0 + cd * h;
				uv = c.xy / c.z * 0.5 + 0.5;
				if (c.z > eye_depth(uv, inv_p)) b = h; else a = h;
			}
			if (abs(c.z - eye_depth(uv, inv_p)) < 0.6 + 0.03 * b) return vec3(uv, b);
		}
		prev = t;
		t = (t + 1.0) * grow - 1.0;
	}
	return vec3(0.0, 0.0, -1.0);
}

vec3 reflection(vec3 wp, vec3 R, vec3 vp, vec2 px, float weight, float dist, vec3 open, mat4 view, mat4 proj, mat4 inv_p) {
	if (g_rt_quality <= 0.0 || weight < RAY_MIN) return sky_color(R);
	float j = interleaved(px, frame_no), full = smoothstep(RAY_MIN, 0.25, weight) * (1.0 - 0.4 * smoothstep(2000.0, 6000.0, dist));
	bool high = g_rt_quality > 0.75;
	float t = trace_up(wp, R, high ? RAY_FAR : 7000.0, int((high ? RAY_STEPS : 20.0) * mix(0.55, 1.0, full)), j);
	// Things that are not in the height map (trees, buildings, the jet) matter near the camera only.
	vec3 s = vec3(0.0, 0.0, -1.0);
	if (dist < 2500.0) s = trace_screen(vp, mat3(view) * R, dist > 700.0 || full < 0.4 ? 7 : (high ? 12 : 8), t > 0.0 ? min(t * 1.1, 900.0) : 900.0, j, proj, inv_p);
	float d = t, seen = 0.0;
	vec3 c = vec3(0.0);
	vec2 uv = s.xy;
	if (s.z > 0.0) {
		d = s.z; seen = 1.0;
	} else if (t > 0.0) {
		// Does the camera see the spot the ray hit? Then take its real colour.
		vec4 v = view * vec4(wp + R * t, 1.0), q = proj * v;
		uv = q.xy / q.w * 0.5 + 0.5;
		if (v.z < -1.0 && min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)) > 0.0 && abs(eye_depth(uv, inv_p) + v.z) < 12.0 - v.z * 0.03) seen = 1.0;
	}
	if (seen > 0.0) {
		vec2 e = smoothstep(vec2(0.0), vec2(0.05), min(uv, 1.0 - uv));
		seen = e.x * e.y;
		c = min(textureLod(screen_tex, uv, 0.0).rgb, vec3(12.0));
	}
	if (seen < 0.99) c = mix(t > 0.0 ? ground_color(wp + R * t, t, open) : sky_color(R), c, seen);
	if (d < 0.0) return c;
	vec4 h = haze(wp, wp + R * d);
	return c * (1.0 - h.a) + h.rgb;
}

// slope: surface slope, mss: slope variance too fine to see, depth: water depth from the map, foam: 0..1 cover, bed: colour of the lit bottom (rivers; the sea passes its shade in x, reef and weed in y, light on the sand in z).
vec3 shade_water(vec3 wp, vec3 cam, vec2 slope, float mss, float depth, float foam, vec3 bed, vec3 absorb, vec3 scatter, vec3 open,
		vec2 suv, vec2 px, vec3 vp, mat4 view, mat4 proj, mat4 inv_p, mat4 inv_v) {
	vec3 to = cam - wp;
	float dist = length(to);
	vec3 V = to / dist;
	vec3 N = normalize(vec3(-slope.x, 1.0, -slope.y));
	// Facets that face away are hidden behind others: lean the normal towards the eye.
	float nv = dot(N, V);
	if (nv < 0.03) { N = normalize(N + V * (0.03 - nv)); nv = 0.03; }
	Light L = light_with(wp, open);

	// Below the surface: refracted view of the bottom, absorption and light sent back by the water.
	float down = max(depth, 0.0);
	float cosr = sqrt(1.0 - (1.0 - nv * nv) * 0.5653);        // refracted angle
#ifdef RIVER
	vec3 bottom = bed;
	float path = down / cosr, under = down;
#else
	vec3 vn = mat3(view) * N, vup = mat3(view) * vec3(0.0, 1.0, 0.0);
	vec2 bend = (vn.xy - vup.xy) * min(depth, 4.0) * 0.22 / max(dist, 3.0);
	vec2 uv = clamp(suv + bend, 0.001, 0.999);
	float ed = eye_depth(uv, inv_p);
	if (ed < -vp.z) { uv = suv; ed = eye_depth(uv, inv_p); }
	vec3 bottom = textureLod(screen_tex, uv, 0.0).rgb;
#ifdef SEA
	bottom *= mix(vec3(bed.z), vec3(0.17, 0.20, 0.11), bed.y);     // sand with ripples, reefs and weed
#endif
	float path_near = max(ed + vp.z, 0.0) * dist / max(-vp.z, 0.1);
	float path_map = down / cosr;
	float near = 1.0 - smoothstep(300.0, 1500.0, dist);
	float path = mix(path_map, min(path_near, path_map * 3.0 + 2.0), near);
	float under = mix(down, clamp(path_near * V.y, 0.0, down + 2.0), near);
	vec3 bp = wp - vec3(V.x, 0.0, V.z) * path * 0.5;
	float cs = smoothstep(0.1, 1.2, under) * exp(-under * 0.12) * (1.0 - smoothstep(40.0, 260.0, dist));
	if (cs > 0.01 && quality > 0) {
		float a = texture(foam_tex, bp.xz * 0.13 + wave_time * vec2(0.021, 0.013)).b, b = texture(foam_tex, bp.zx * 0.149 - wave_time * vec2(0.017, 0.019)).b;
		bottom *= 1.0 + cs * L.sun.g / (L.sun.g + L.sky.g + 0.001) * (min(a, b) * 1.9 - 0.28);
	}
#endif
	vec3 T = exp(-absorb * (path + under * 0.9));
	vec3 inside = scatter * (L.sun * (0.35 + 0.65 * g_sun_dir.y) + L.sky) * 2.2;
	vec3 body = bottom * T * 0.97 + inside * (1.0 - T);

	// Mirror part, after Bruneton: rough water reflects less at grazing angles.
	float sig = sqrt(mss);
	float F = 0.02 + 0.98 * pow(1.0 - nv, 5.0 * exp(-2.69 * sig)) / (1.0 + 22.7 * pow(sig, 1.5));
	float j1 = interleaved(px + 17.3, frame_no), j2 = interleaved(px.yx + 41.7, frame_no);
	float rr = sqrt(-log(max(1.0 - j1 * 0.95, 1e-3))) * sig * 0.75 * smoothstep(0.0003, 0.004, mss);
	vec3 Nr = normalize(N + vec3(cos(j2 * 6.2832), 0.0, sin(j2 * 6.2832)) * rr + V * sig * 0.35);
	vec3 R = reflect(-V, Nr);
	R.y = abs(R.y) + 0.004;
	R = normalize(R);
	vec3 refl = reflection(wp + vec3(0.0, 0.3, 0.0), R, vp, px, F, dist, open, view, proj, inv_p);

#ifdef SEA
	refl *= bed.x;     // troughs see less sky
#endif

	// Sun glitter from the slope variance, so it stays put when waves get smaller than a pixel.
	vec3 H = normalize(V + g_sun_dir);
	float a2 = clamp(mss * 1.0 + 0.00006, 0.00006, 0.2), nh = max(dot(N, H), 0.0), nl = max(dot(N, g_sun_dir), 0.0);
	float den = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (den * den);
	float Fh = 0.02 + 0.98 * pow(1.0 - max(dot(V, H), 0.0), 5.0);
	float k = sig * 0.6;
	float G = 1.0 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	vec3 glint = min(L.sun * D * Fh * G * nl * 0.25, vec3(14.0));

	vec3 col = mix(body, refl, F) + glint;
	vec3 white = 0.72 * (L.sun * max(g_sun_dir.y * 0.8 + 0.2, 0.0) + L.sky);
	col = mix(col, white, clamp(foam, 0.0, 1.0));
	if (debug_view == 1) col = refl;
	if (debug_view == 2) col = body;
	if (debug_view == 3) col = N * 0.5 + 0.5;
	if (debug_view == 4) col = vec3(foam);
	return veil(col, suv, cam, wp);
}

// Pull a far surface towards the eye without moving it on screen: far terrain is drawn coarser than the maps.
vec3 pull(vec3 view_pos) { return view_pos * (1.0 - 0.012 * smoothstep(300.0, 4000.0, length(view_pos))); }
