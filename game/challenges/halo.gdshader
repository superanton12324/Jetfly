shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;
// Disc in the ring plane: soft light around the rim and a faint shimmer inside, clear in the middle.
// The quad is 1.5 radii to each side. For frames (rounded boxes) box is the half size in radii.
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.36);
uniform float glow = 1.0;
uniform float pop = 0.0;
uniform vec2 box = vec2(0.0);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 3.0;
	float r = length(p);
	float d = r - 1.0 - pop * 0.35;              // distance to the rim, inside is negative
	float ang = atan(p.y, p.x);
	if (box.x > 0.0) {
		p *= max(box.x, box.y);
		vec2 q = abs(p) - box + 0.25;
		d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.25;
	}
	float rim = exp(-abs(d) * 26.0) * 0.55 + exp(-abs(d) * 8.0) * 0.13;
	// Shimmer: thin ripples that run inwards and die out before the middle.
	float inside = smoothstep(0.02, -0.03, d);
	float n = noise(vec2(ang * 5.0 + TIME * 0.25, d * 9.0 + TIME * 0.7)) * noise(vec2(ang * 13.0 - TIME * 0.4, d * 22.0 + TIME * 1.6));
	float ripple = pow(0.5 + 0.5 * sin(d * 42.0 + TIME * 3.0), 6.0);
	float shimmer = inside * exp(d * 7.0) * (n * 0.30 + ripple * 0.06);
	float edge = smoothstep(1.5, 1.25, r) ;
	if (box.x > 0.0) edge = smoothstep(0.5, 0.42, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	float a = (rim + shimmer + pop * inside * 0.25 * exp(d * 2.0)) * edge * glow * (1.0 - pop);
	ALBEDO = mix(tint, vec3(1.0), 0.15) * a * 1.5;
	ALPHA = clamp(a * 0.45, 0.0, 1.0);           // a little cover keeps it visible on snow and bright sky
}
