shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, skip_vertex_transform, fog_disabled;
#define SEA
#include "water_common.gdshaderinc"
#include "water_surface.gdshaderinc"
uniform float half_cells = 64.0;
uniform sampler2D shore_tex : filter_linear, repeat_disable, hint_default_white;   // metres to the shore, + at sea
uniform sampler2D open_tex : filter_linear, repeat_disable, hint_default_white;    // 0 sheltered .. 1 open sea
uniform float sea_height = 2.0;      // height of the higher waves out at sea, m
uniform float surf_height = 1.2;     // height of the breakers on an open beach, m
varying vec3 wpos;
varying vec2 flat_xz;     // where the water came from before the waves moved it
varying vec2 v_calm;      // share of the long and of the short waves here
varying vec2 v_shore;     // openness, water level that decides what is wet
varying vec3 v_absorb;
varying vec3 v_scatter;
varying vec3 v_open;
varying float v_river;    // share of river water off the mouths
uniform vec4 mouth_line[4];    // tidal reach of each river: from, to
uniform vec4 mouth_out[4];     // direction out to sea, reach, half width

float shore_distance(vec2 xz) {
	vec2 uv = world_uv(xz);
	float out_ = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
	return mix(textureLod(shore_tex, uv, 0.0).r, 600.0, smoothstep(0.495, 0.5, out_));
}
float openness(vec2 xz) {
	vec2 uv = world_uv(xz);
	return mix(textureLod(open_tex, uv, 0.0).r, 1.0, smoothstep(0.48, 0.5, max(abs(uv.x - 0.5), abs(uv.y - 0.5))));
}

// Waves that have turned towards the beach, stand up, break and run in. d = metres from the shore.
// Returns height, slope along d, foam, and how far a wave has broken.
const float SURF_L = 31.0, SURF_T = 7.2;     // 3600 s holds whole periods
vec4 surf(vec2 p, float d, float depth, float open_) {
	float amp = surf_height * open_ * smoothstep(230.0, 70.0, d);
	if (amp < 0.02 || d < -40.0) return vec4(0.0);
	float n = textureLod(foam_tex, p / 850.0, 0.0).g;
	float ph = d / SURF_L + wave_time / SURF_T + n * 1.6, id = floor(ph), x = ph - id;
	// Crests are not equally high along the beach. The front of a crest belongs to the next wave.
	float a0 = amp * (0.30 + 0.95 * textureLod(foam_tex, p / 330.0 + id * 0.371, 0.0).g), a1 = amp * (0.30 + 0.95 * textureLod(foam_tex, p / 330.0 + (id + 1.0) * 0.371, 0.0).g);
	float lim = 0.62 * max(depth, 0.0) + 0.05;
	float b0 = smoothstep(0.7, 1.2, a0 / lim), b1 = smoothstep(0.7, 1.2, a1 / lim);
	a0 = min(a0, lim); a1 = min(a1, lim);
	float back = exp(-4.0 * x), f = clamp((x - 0.84) / 0.16, 0.0, 1.0), front = f * f * (3.0 - 2.0 * f);
	float h = a0 * back + a1 * front;
	float dh = (-4.0 * a0 * back + a1 * 6.0 * f * (1.0 - f) / 0.16) / SURF_L;
	// Most crests break in stretches; the broken water dies away on its way in.
	float worn = mix(0.45, 1.0, smoothstep(0.25, 0.9, depth));
	b0 *= smoothstep(0.42, 0.78, textureLod(foam_tex, p / 210.0 + id * 0.527, 0.0).g + 0.25 * step(d, 26.0));
	b1 *= smoothstep(0.42, 0.78, textureLod(foam_tex, p / 210.0 + (id + 1.0) * 0.527, 0.0).g + 0.25 * step(d, 26.0));
	float foam = (b1 * smoothstep(0.80, 0.93, x) + b0 * exp(-3.2 * x)) * worn;
	return vec4(h, dh, min(foam, 1.0), max(b0, b1));
}
// Level of the swash: runs up fast when a wave arrives and draws back slowly.
vec2 off_shore(vec2 p) {
	return vec2(shore_distance(p + vec2(16.0, 0.0)) - shore_distance(p - vec2(16.0, 0.0)), shore_distance(p + vec2(0.0, 16.0)) - shore_distance(p - vec2(0.0, 16.0)));
}
float swash(vec2 p, float open_) {
	float x = fract(wave_time / SURF_T + textureLod(foam_tex, p / 850.0, 0.0).g * 1.6 + textureLod(foam_tex, p / 95.0, 0.0).g * 0.35);
	float s = x < 0.28 ? sin(x / 0.28 * 1.5708) : pow(max(cos((x - 0.28) / 0.72 * 1.5708), 0.0), 1.4);
	return s * (0.10 + 0.42 * surf_height * open_);
}

void vertex() {
	v_open = open_sky();
	float c = length(MODEL_MATRIX[0].xyz);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 snap = floor(cam.xz / (2.0 * c) + 0.5) * 2.0 * c;
	vec2 p = VERTEX.xz * c + snap, o = abs(p - cam.xz);
	// The outer cells slide onto the next level's grid, so levels meet without gaps.
	p -= fract(VERTEX.xz * 0.5) * 2.0 * c * smoothstep(0.70, 0.94, max(o.x, o.y) / (half_cells * c));
	flat_xz = p;
	vec3 ab, sc; float cm;
	water_kind(p, ab, sc, cm);
	float open_ = openness(p), gale = smoothstep(9.0, 18.0, length(g_wind)), sd = shore_distance(p), ground = world_height(p), depth = -ground;
	// Long waves need open water and die out where the breakers take over; short ones live everywhere.
	float lagoon = mix(1.0, 0.62, textureLod(g_biome_b, world_uv(p), 0.0).r * (1.0 - gale) * smoothstep(-30.0, -8.0, ground));
	float deep = clamp(depth * 0.09, 0.03, 1.0);
	v_calm = vec2(mix(0.07, 1.0, pow(open_, 2.0 - 0.9 * gale)) * mix(0.10, 1.0, max(smoothstep(10.0, 170.0, sd), smoothstep(6.0, 25.0, depth))), mix(mix(0.36, 0.6, gale), 1.0, open_)) * lagoon * deep;
	v_absorb = ab; v_scatter = sc;
	v_river = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 l = mouth_line[i], m = mouth_out[i];
		if (m.z < 1.0 || distance(p, l.zw) > m.z * 1.5 + distance(l.xy, l.zw)) continue;
		vec2 e = l.zw - l.xy, q = p - l.zw;
		float inner = distance(p, l.xy + e * clamp(dot(p - l.xy, e) / max(dot(e, e), 1.0), 0.0, 1.0));
		float along = dot(q, m.xy), wide = m.w * (1.0 + 4.0 * clamp(along / m.z, 0.0, 1.0)), across = abs(dot(q, vec2(-m.y, m.x)));
		v_river = max(v_river, max(smoothstep(m.w * 2.2, m.w * 0.8, inner), smoothstep(1.0, 0.0, max(along, -along * 4.0) / m.z) * smoothstep(1.25, 0.2, across / wide)));
	}
	vec3 w = vec3(p.x, 0.0, p.y);
	float d = length(w - cam), level = 0.0;
	if (c < 90.0) {
		vec3 s = textureLod(disp_tex, vec3(p / LEN.x, 0.0), max(log2(c * 256.0 / LEN.x), 0.0)).xyz * (1.0 - smoothstep(3000.0, 5000.0, d)) * v_calm.x;
		if (c < 12.0) s += textureLod(disp_tex, vec3(p / LEN.y, 1.0), max(log2(c * 256.0 / LEN.y), 0.0)).xyz * (1.0 - smoothstep(320.0, 620.0, d)) * v_calm.y;
		if (c < 1.5) s += textureLod(disp_tex, vec3(p / LEN.z, 2.0), max(log2(c * 256.0 / LEN.z), 0.0)).xyz * (1.0 - smoothstep(25.0, 50.0, d)) * v_calm.y;
		w += s;
	}
	// Beaches in the lee of the wind and the swell get little surf.
	if (sd < 240.0) open_ *= mix(0.35, 1.0, smoothstep(-0.5, 0.45, dot(-off_shore(p) / 32.0, normalize(g_wind + vec2(1e-3)))));
	if (c < 20.0 && sd < 230.0) w.y += surf(p, sd, depth, open_).x * (1.0 - smoothstep(12.0, 20.0, c));
	level = w.y;
	if (c < 5.0 && ground > -2.5 && ground < 1.6 && sd < 90.0) {
		float run = swash(p, open_) * (1.0 - smoothstep(130.0, 230.0, d));
		level += run * smoothstep(-2.5, -0.2, ground);
		w.y = level;
		// The film of water and the wet sand lie on the beach.
		if (level < ground + 0.06 && ground < 0.35 + 0.5 * surf_height * open_) w.y = ground + 0.06;
	}
	v_shore = vec2(open_, level);
	wpos = w;
	VERTEX = pull((VIEW_MATRIX * vec4(w, 1.0)).xyz);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = max(POSITION.z, POSITION.w * 1e-7);   // never cut by the far plane: the sea reaches the horizon
}

float left_over(float lod, int c) {
	float l = clamp(lod, 0.0, 8.0);
	int i = int(l);
	return mix(slope_var[i][c], slope_var[min(i + 1, 8)][c], fract(l));
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float ground = world_height(wpos.xz), level = v_shore.y, depth = level - ground;
	float dist = distance(cam, wpos);
	float aa = max(fwidth(depth), 0.02);
	float edge = clamp(depth / max(aa, 0.05), 0.0, 1.0);
	float shine = 0.0;
	if (edge < 0.98 && dist < 260.0) shine = smoothstep(0.30 + 0.45 * surf_height * v_shore.x, 0.05, ground) * (1.0 - smoothstep(150.0, 260.0, dist));     // sand still wet from the last wave
	if (max(edge, shine) < 0.02) discard;
	if (edge < 0.02) {
		vec3 V = normalize(cam - wpos);
		float F = 0.03 + 0.97 * pow(1.0 - max(V.y, 0.02), 5.0);
		vec3 sand = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
		ALBEDO = mix(sand * 0.52, sky_color(normalize(vec3(-V.x, max(V.y, 0.02), -V.z))), F * 0.8);
		ALPHA = shine * 0.9;
	} else {
		vec2 q = flat_xz;
		float still = -ground, wind = length(g_wind), gale = smoothstep(9.0, 18.0, wind);
		vec2 slope = vec2(0.0);
		float foam = 0.0, mss = 0.0, kl = v_calm.x, ks = v_calm.y;
		float patches = texture(foam_tex, wpos.xz / 5200.0 + g_wind * wave_time * 0.00002).g;     // gusts and slicks
		float gust = mix(0.70, 1.20, smoothstep(0.32, 0.68, patches));
		// ---- long waves
		vec3 g0 = texture(grad_tex, vec3(q / LEN.x, 0.0)).xyz;
		// A turned copy takes over in soft patches far away, which hides the repeats.
		float turn = smoothstep(2500.0, 6000.0, dist);
		if (turn > 0.0) {
			const mat2 m = mat2(vec2(0.777, 0.629), vec2(-0.629, 0.777));
			vec3 g1 = texture(grad_tex, vec3(m * q / (LEN.x * 1.43), 0.0)).xyz;
			g1.xy = g1.xy * m;
			g0 = mix(g0, g1, turn * smoothstep(0.42, 0.58, texture(foam_tex, wpos.zx / 3700.0).g));
		}
		slope += g0.xy * kl * 1.25; foam += g0.z * kl;
		mss += left_over(textureQueryLod(grad_tex, q / LEN.x).x, 0) * kl * kl;
		// ---- wind waves, two turned copies so that no tile shows
		float w1 = 1.0 - smoothstep(1500.0, 5000.0, dist), w2 = 1.0 - smoothstep(60.0, 300.0, dist);
		float v1 = slope_var[0].y, v2 = slope_var[0].z;
		if (w1 > 0.0) {
			vec3 g = texture(grad_tex, vec3(q / LEN.y, 1.0)).xyz;
			const mat2 m = mat2(vec2(0.883, -0.469), vec2(0.469, 0.883));
			float apart = 0.5 * smoothstep(150.0, 600.0, dist);      // near the eye the slopes must match the shape
			if (apart > 0.0) {
				vec3 h = texture(grad_tex, vec3(m * q / (LEN.y * 1.27) + 0.37, 1.0)).xyz;
				g = mix(g, vec3(h.xy * m, h.z), apart) * (1.0 + 0.5 * apart);
			}
			slope += g.xy * 1.3 * gust * w1 * ks; foam += g.z * 0.8 * w1 * ks;
			v1 = mix(v1, left_over(textureQueryLod(grad_tex, q / LEN.y).x, 1), w1);
		}
		if (w2 > 0.0) {
			vec3 g = texture(grad_tex, vec3(q / LEN.z, 2.0)).xyz;
			slope += g.xy * 1.35 * gust * w2 * ks; foam += g.z * 0.25 * w2 * ks;
			v2 = mix(v2, left_over(textureQueryLod(grad_tex, q / LEN.z).x, 2), w2);
		}
		mss += (v1 + v2) * gust * ks * ks + (0.0012 + 0.0009 * wind) * gust * mix(0.4, 1.0, ks);

		// ---- the shore
		float cover = clamp(foam * 0.9, 0.0, 1.0), sd = 600.0, height = wpos.y;
		if (still < 30.0) sd = shore_distance(wpos.xz);
		if (sd < 230.0) {
			vec4 s = surf(wpos.xz, sd, still, v_shore.x);
			float fine = 1.0 - smoothstep(0.25, 0.7, fwidth(sd) / SURF_L);
			vec2 away = off_shore(wpos.xz);
			slope += away / max(length(away), 1.0) * s.y * fine;
			cover = max(cover, mix(s.w * 0.30, s.z * 0.95, fine));
			// The edge of the swash carries a line of foam. On rocks every wave bursts.
			float beat = fract(wave_time / SURF_T + textureLod(foam_tex, wpos.xz / 850.0, 0.0).g * 1.6 + sd / SURF_L);
			float lip = (1.0 - smoothstep(0.02, 0.16 + 0.10 * surf_height, depth)) * mix(0.35, 0.95, v_shore.x);
			float rock = 0.0;
			if (sd < 45.0) {
				vec3 gn = world_normal(wpos.xz, 8.0);
				float steep = sqrt(max(1.0 - gn.y * gn.y, 0.0)) / gn.y, reach = max(still, 0.0) / max(steep, 0.05), burst = exp(-3.0 * beat);
				rock = smoothstep(0.12, 0.35, steep) * smoothstep(4.0 + (4.0 + 9.0 * burst) * surf_height, 0.5, reach) * (0.75 + 0.65 * burst) * mix(0.45, 1.15, v_shore.x);
				rock = max(rock, smoothstep(0.12, 0.35, steep) * smoothstep(45.0, 6.0, sd) * 0.14 * surf_height * v_shore.x);      // worn foam that drifts off the rocks
			}
			cover = max(cover, max(lip, rock));
		}
		float f = 0.0;
		if (gale > 0.0) {
			// A gale draws old foam out into long streaks along the wind.
			vec2 u = g_wind / wind, s = vec2(dot(q, vec2(-u.y, u.x)), dot(q, u));
			float st = texture(foam_tex, vec2(s.x * 0.043, s.y * 0.0075 - wave_time * 0.003)).g * texture(foam_tex, vec2(s.x * 0.0061 + 0.4, s.y * 0.0021)).g * (0.55 + 0.9 * texture(foam_tex, q * 0.13).r);
			f = gale * smoothstep(0.15, 0.95, st) * 0.07 * kl * (1.0 - 0.6 * smoothstep(1500.0, 6000.0, dist));
		}
		cover = clamp(cover, 0.0, 1.0);
		if (cover > 0.01) {
			float lace = mix(texture(foam_tex, q * 0.10 + 0.006 * wave_time * vec2(0.3, 0.2)).r, texture(foam_tex, q * 0.027 - 0.002 * wave_time).r, 0.35);
			f = max(f, mix(cover * smoothstep(1.0 - cover, 1.3 - cover * 0.6, lace), cover * mix(cover, 1.0, gale) * 0.75, smoothstep(250.0, 1800.0, dist)) * 0.92);
		}

		// River water spreads over the sea with a sharp, foamy front.
		vec3 clear = v_scatter, absorb = v_absorb;
		if (v_river > 0.01) {
			float n = texture(foam_tex, wpos.xz / 610.0 - vec2(wave_time * 0.0004)).g * 0.6 + texture(foam_tex, wpos.zx / 170.0 + wave_time * 0.0008).g * 0.4 - 0.5;
			float r = v_river + n * 0.38 * smoothstep(0.0, 0.2, v_river) * smoothstep(1.0, 0.8, v_river), mixed = smoothstep(0.16, 0.42, r) * (0.25 + 0.75 * smoothstep(0.15, 0.85, v_river));
			clear = mix(clear, vec3(0.027, 0.030, 0.015), mixed); absorb = mix(absorb, vec3(1.1, 0.85, 1.2), mixed);
			f = max(f, 0.35 * smoothstep(0.03, 0.0, abs(r - 0.30)) * smoothstep(0.5, 0.8, texture(foam_tex, wpos.xz * 0.05).r) * (1.0 - smoothstep(500.0, 3000.0, dist)));
		}
		// Light that comes through thin crests, and troughs that see less of the sky.
		vec3 V = normalize(cam - wpos);
		float up = height / max(sea_height * 0.5, 0.3), crest = smoothstep(0.15, 1.3, up);
		float against = pow(max(dot(normalize(-V.xz + 1e-4), normalize(g_sun_dir.xz + 1e-4)), 0.0), 3.0) * (1.0 - 0.6 * g_sun_dir.y);
		vec3 sc = clear * (0.72 + 0.35 * clamp(up, -1.0, 1.0)) + (clear * 0.8 + vec3(0.0, 0.020, 0.016)) * crest * (0.10 + 1.6 * against) * clamp(sea_height * 0.35, 0.3, 1.2) + vec3(0.010, 0.026, 0.026) * gale * crest;
		float shade = 1.0 - (0.26 + 0.22 * gale) * smoothstep(0.1, -1.1, up) * smoothstep(0.1, 0.6, kl);

		// Reefs in the warm lagoon, weed and kelp along other coasts, banks and ripples of sand between them.
		vec3 ground_look = vec3(shade, 0.0, 1.0);
		if (still < 24.0 && still > 0.5) {
			vec2 b = flat_xz - V.xz * still * 0.75;
			float warm = textureLod(g_biome_b, world_uv(b), 0.0).r;
			float wide = texture(foam_tex, b / 1450.0 + 0.3).g, mid = texture(foam_tex, b.yx / 310.0).g, small = texture(foam_tex, b / 74.0).g, grain = texture(foam_tex, b / 19.0).a;
			float n = wide * 0.45 + mid * 0.33 + small * 0.22 + (grain - 0.5) * 0.10 * (1.0 - smoothstep(200.0, 1200.0, dist));
			float reef = smoothstep(0.525, 0.580, n) * smoothstep(1.2, 3.0, still) * smoothstep(24.0, 12.0, still);
			float weed = smoothstep(0.47, 0.54, n) * smoothstep(0.7, 2.0, still) * smoothstep(22.0, 9.0, still);
			ground_look.y = mix(weed, reef, warm) * (0.72 + 0.28 * small);
			ground_look.z = 1.0 + 0.45 * (wide + mid - 1.0) + 0.14 * sin(b.x * 1.1 + b.y * 0.5 + 9.0 * small + 14.0 * mid) * (1.0 - smoothstep(40.0, 220.0, dist)) * smoothstep(9.0, 2.0, still);
		}
		ALBEDO = shade_water(wpos, cam, slope, mss, max(depth, 0.0), f, ground_look, absorb, sc, v_open, SCREEN_UV, FRAGCOORD.xy, VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		ALPHA = edge;
	}
}
