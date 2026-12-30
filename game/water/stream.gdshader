shader_type spatial;
// Opaque with dithered edges: cheap, gets haze like the ground and shows up in reflections.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "water_common.gdshaderinc"
// UV = metres across and along. COLOR = half the steepness, wadi, ditch, heading. CUSTOM0 = water colour and half width, CUSTOM1 = gravel.
uniform float reach = 5000.0;
varying vec3 wpos;
varying vec4 v_water;
varying vec3 v_bar;
varying vec3 v_sun;
varying vec3 v_sky;
varying vec3 v_wood;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_water = CUSTOM0; v_bar = CUSTOM1.rgb;
	Light L = light_at(wpos);
	float trees = textureLod(g_aux, world_uv(wpos.xz), 0.0).a;
	v_sun = L.sun * (1.0 - 0.7 * trees); v_sky = L.sky * (1.0 - 0.45 * trees);
	v_wood = mix(vec3(0.075, 0.085, 0.04), vec3(0.030, 0.045, 0.018), trees);
	vec3 vp = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	float d = length(vp);
	// Towards the eye, so nothing moves on screen: over rough rock where it is steep, over coarse terrain far away.
	VERTEX = vp * (1.0 - min((0.4 + 9.0 * min(COLOR.r * 2.0, 1.0)) / max(d, 1.0), 0.25) - 0.011 * smoothstep(250.0, 3500.0, d));
}
void fragment() {
	float dist = distance(CAMERA_POSITION_WORLD, wpos), fall = COLOR.r * 2.0, dry = COLOR.g, ditch = COLOR.b, w = v_water.w;
	float dither = interleaved(FRAGCOORD.xy, frame_no) * 0.96 + 0.02;
	if (smoothstep(reach, reach * 0.72, dist) < dither) discard;
	vec2 rc = UV;
	float n1 = texture(foam_tex, wpos.xz / 61.0).g - 0.5, n2 = texture(foam_tex, wpos.zx / 13.0).g - 0.5;
	// The water wanders in its bed and changes width; a ditch keeps straight sides.
	float free = 1.0 - ditch, off = (n1 * 1.1 * free * w + rc.x) / (w * (1.0 + free * (0.7 * n1 + 0.5 * n2)));
	float d = 1.0 - off * off;
	d = mix(d, d - 1.15 + 1.5 * smoothstep(0.30, 0.46, n1), dry);          // a wadi keeps a few pools
	float aa = fwidth(d);
	float water = smoothstep(-0.5 * aa - 0.02, 0.5 * aa + 0.02, d);
	float margin = smoothstep(w * 1.5 + 0.9, w * mix(1.02, 1.0, ditch), abs(rc.x) + n2 * 0.9 * (1.0 - ditch));
	// Thin from afar: cover instead of flicker.
	float thin = clamp(w * 2.0 / max(fwidth(rc.x), 0.001), 0.25, 1.0);
	if (max(water, margin * mix(0.9, 0.55, ditch)) * thin < dither) discard;
	float grit = texture(foam_tex, wpos.xz * 0.31).a;
	vec3 lit = v_sun * max(g_sun_dir.y, 0.0) + v_sky;
	vec3 bed = mix(v_bar, vec3(0.055, 0.045, 0.028), ditch * 0.85) * (0.65 + 0.5 * grit + 0.4 * n2);
	vec3 shore = bed * mix(1.0, 0.45, smoothstep(-0.7, 0.0, d) * (1.0 - 0.8 * dry)) * lit;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float head = (COLOR.a - 0.5) * 6.2832;
	vec2 u = vec2(cos(head), sin(head));
	// Whole numbers of waves drift with one speed for the whole stream, so nothing shears.
	float near = 1.0 - smoothstep(150.0, 900.0, dist), white = smoothstep(0.05, 0.32, fall) * (1.0 - ditch) * (1.0 - dry);
	vec3 g = texture(grad_tex, vec3((rc - vec2(0.0, wave_time * 1.3 * (1.0 - ditch))) * vec2(1.0, 0.5) / 7.0, 2.0)).xyz;
	vec2 local = g.xy * mix(0.55 + 1.6 * white, 0.03, max(ditch, dry)) * (0.25 + 0.75 * near);
	vec2 slope = vec2(-u.y, u.x) * local.x + u * local.y + u * min(fall, 1.0) * 0.7;
	vec3 N = normalize(vec3(-slope.x + u.x * fall * 0.3, 1.0, -slope.y + u.y * fall * 0.3));
	float nv = max(dot(N, V), 0.03);
	vec3 R = reflect(-V, N); R.y = abs(R.y) + 0.02; R = normalize(R);
	float F = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	// Banks and trees stand close to a stream, so low rays meet them and not the sky.
	vec3 refl = mix(v_wood * lit, sky_color(R), smoothstep(0.10, 0.45, R.y));
	float deep = clamp(d, 0.0, 1.0) * min(0.25 + w * 0.22, 1.6);
	vec3 T = exp(-mix(vec3(1.3, 1.0, 1.6), vec3(3.0, 2.8, 3.4), ditch) * deep * 2.0);
	vec3 body = bed * 0.45 * lit * T + mix(v_water.rgb, vec3(0.010, 0.011, 0.006), ditch) * 2.2 * lit * (1.0 - T);
	// Sparkle: small facets that flash one by one.
	vec3 H = normalize(V + g_sun_dir);
	float nh = max(dot(N, H), 0.0), a2 = mix(0.012, 0.0009, max(ditch, dry)), den = nh * nh * (a2 - 1.0) + 1.0;
	vec3 glint = min(v_sun * a2 / (den * den) * 0.02 * 0.25 * (0.3 + 1.7 * step(0.72, texture(foam_tex, (rc - vec2(0.0, wave_time * 1.3)) * 0.35).a)), vec3(5.0));
	vec3 c = mix(body, refl, F) + glint * water;
	if (white > 0.0 || fall > 0.02) {
		float s = texture(foam_tex, vec2(rc.x * 0.16, (rc.y - wave_time * 3.0) * 0.035)).r, big = texture(foam_tex, vec2(rc.y / 38.0, 0.3)).g;
		float cover = clamp(white * (0.25 + 0.9 * big) + 0.12 * smoothstep(0.015, 0.05, fall), 0.0, 0.9);
		float f = mix(smoothstep(1.0 - cover, 1.45 - cover * 0.6, s) * 0.85, cover * 0.5, 1.0 - near);
		c = mix(c, 0.68 * (v_sun * 0.75 + v_sky), f);
	}
	ALBEDO = mix(shore, c, water);
}
