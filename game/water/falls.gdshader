shader_type spatial;
// Opaque with dithered edges: falls then get haze like the ground and show up in reflections.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "water_common.gdshaderinc"
varying vec3 wpos;
varying vec3 wn;
varying flat float v_seed;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	v_seed = fract(MODEL_MATRIX[3].x * 0.0137);
}
void fragment() {
	float steep = COLOR.r, w = COLOR.b * 32.0, dist = distance(CAMERA_POSITION_WORLD, wpos);
	float speed = mix(5.0, 17.0, steep);
	vec2 q = vec2(UV.x * w, UV.y);
	// Long streaks, two speeds, that break up on the way down.
	float s1 = texture(foam_tex, vec2(q.x * 0.045, (q.y - wave_time * speed) * 0.0085)).g;
	float s2 = texture(foam_tex, vec2(q.x * 0.12 + 0.3, (q.y - wave_time * speed * 1.35) * 0.018)).r;
	float s3 = texture(foam_tex, vec2(q.x * 0.02 + 0.7, q.y * 0.006 - wave_time * 0.05)).g;
	// The stream parts and joins again.
	float seed = fract(v_seed), off = abs(UV.x + (s3 - 0.5) * 0.8);
	float split = smoothstep(0.45, 0.75, texture(foam_tex, vec2(seed, UV.y * 0.0013)).g), thin = 0.6 + 0.6 * texture(foam_tex, vec2(seed + 0.4, UV.y * 0.0021)).g;
	float body = 1.0 - smoothstep(0.2, 0.95, mix(off, abs(off - 0.52) * 2.1, split) / thin);
	float near = 1.0 - smoothstep(250.0, 900.0, dist), relief = 0.0, strand = 1.0;
	if (near > 0.0) {
		// Close up: clumps of water with a sharp front below and a torn tail above, and fine strands.
		float c1 = texture(foam_tex, vec2(q.x * 0.21 + 0.1, (q.y - wave_time * speed * 1.15) * 0.047)).r, c2 = texture(foam_tex, vec2(q.x * 0.21 + 0.1, (q.y + 0.9 - wave_time * speed * 1.15) * 0.047)).r;
		float fine = texture(foam_tex, vec2(q.x * 0.55, (q.y - wave_time * speed * 0.9) * 0.05)).a;
		relief = clamp((c1 - c2) * 1.6, -1.0, 1.0) * near;
		s2 = mix(s2, c1 * 0.7 + fine * 0.5, near * 0.75);
		// Strands: thin threads that hold together over tens of metres and part again.
		float thread = texture(foam_tex, vec2(q.x * 0.17 + s3 * 0.12, (q.y - wave_time * speed) * 0.0042 + 0.6)).g * 0.6 + texture(foam_tex, vec2(q.x * 0.43 + s1 * 0.05, (q.y - wave_time * speed * 1.2) * 0.009)).g * 0.4;
		strand = mix(1.0, smoothstep(0.24, 0.62, thread), near * 0.9);
	}
	float a = body * (0.55 + 0.9 * s1 + 0.5 * s2) - 0.38;
	a = clamp(a * 2.2, 0.0, 1.0) * COLOR.g * (0.25 + 0.75 * strand);
	a = mix(a, smoothstep(0.1, 0.7, a) * 0.85, smoothstep(400.0, 2500.0, dist));
	float dither = interleaved(FRAGCOORD.xy, frame_no) * 0.96 + 0.02;
	bool film = a < dither;      // thin water on dark, wet rock beside the white strands
	if (film && smoothstep(1.45, 0.75, off / thin) * COLOR.g * 0.75 * (1.0 - smoothstep(600.0, 1800.0, dist)) < dither) discard;
	Light L = light_at(wpos);
	float nl = 0.45 + 0.55 * max(dot(normalize(wn), g_sun_dir), 0.0);
	vec3 white = mix(vec3(0.30, 0.37, 0.39), vec3(0.72, 0.75, 0.76), clamp(s1 * 0.8 + s2 * 0.5, 0.0, 1.0));
	white *= (1.0 + 0.6 * relief) * mix(0.62, 1.0, strand) * mix(1.0, 0.72 + 0.4 * s2, near);
	if (film) white = vec3(0.070, 0.072, 0.070) + 0.10 * s2 * s2;
	ALBEDO = white * (L.sun * nl * 0.8 + L.sky);
}
