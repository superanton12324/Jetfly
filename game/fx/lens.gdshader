shader_type canvas_item;
// The film side of the picture at full window size: sun flare, darker corners, effects of high g, grain.
// Everything is laid on with one premultiplied blend, so the picture never has to be copied.
render_mode unshaded, blend_premul_alpha;
uniform sampler2D sun_free : filter_nearest;
uniform vec2 sun_uv = vec2(0.5);
uniform vec3 sun_tint = vec3(1.0);
uniform float flare = 0.0;
uniform float aspect = 1.78;
uniform float corners = 0.16;
uniform float black_out = 0.0;     // 0..1, tunnel view at high g
uniform float red_out = 0.0;       // 0..1, negative g
uniform float flash = 0.0;         // sound barrier
uniform float grain = 0.016;
uniform float tick = 0.0;
uniform float px = 1.0;
float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float disc(vec2 p, vec2 c, float r, float soft) { return smoothstep(r, r * (1.0 - soft), length(p - c)); }
void fragment() {
	vec2 a = vec2(aspect, 1.0), p = (UV - 0.5) * a;
	vec3 add = vec3(0.0);
	float dark = 0.0;
	float s = flare > 0.0 ? texelFetch(sun_free, ivec2(0), 0).r * flare : 0.0;
	if (s > 0.002) {
		vec2 c = (sun_uv - 0.5) * a, q = p - c;
		float d = length(q), edge = 1.0 - smoothstep(0.35, 0.75, max(abs(sun_uv.x - 0.5), abs(sun_uv.y - 0.5)));
		float ang = atan(q.y, q.x);
		vec3 f = sun_tint * (0.07 * exp(-d * 5.5) + 0.20 * exp(-d * 26.0));
		f += sun_tint * 0.035 * exp(-d * 8.0) * pow(0.5 + 0.5 * cos(ang * 6.0 + 0.6), 24.0);
		f += vec3(0.75, 0.88, 1.0) * 0.045 * exp(-abs(q.y) * 170.0 - abs(q.x) * 3.2);
		// Ghosts on the line through the middle of the picture.
		f += vec3(0.95, 0.62, 0.36) * 0.022 * disc(p, -c * 0.38, 0.055, 0.35);
		f += vec3(0.42, 0.72, 0.62) * 0.018 * disc(p, -c * 0.72, 0.10, 0.25);
		f += vec3(0.45, 0.55, 0.95) * 0.016 * disc(p, -c * 1.25, 0.17, 0.2);
		f += vec3(0.95, 0.75, 0.45) * 0.030 * disc(p, c * 0.45, 0.022, 0.5);
		add += f * s * edge;
	}
	float r = length(p) / length(a * 0.5);
	dark = corners * smoothstep(0.45, 1.1, r);
	float hole = mix(1.25, 0.12, black_out);
	dark = 1.0 - (1.0 - dark) * (1.0 - black_out * smoothstep(hole - 0.45 * (1.0 - black_out * 0.4), hole + 0.1, r));
	vec3 col = add * (1.0 - dark);
	float red = red_out * (0.25 + 0.55 * smoothstep(0.2, 1.0, r));
	col = mix(col, vec3(0.32, 0.015, 0.01), red); dark = 1.0 - (1.0 - dark) * (1.0 - red);
	col += vec3(0.9, 0.95, 1.0) * flash * 0.16 * smoothstep(0.2, 1.0, r);
	float n = hash(vec3(floor(FRAGCOORD.xy / px), tick)) + hash(vec3(floor(FRAGCOORD.xy / px) + 57.0, tick)) - 1.0;
	float ga = abs(n) * grain;
	COLOR = vec4(col * (1.0 - ga) + max(n, 0.0) * grain, 1.0 - (1.0 - dark) * (1.0 - ga));
}
