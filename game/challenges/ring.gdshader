shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;
// Thin glowing tube. NORMAL points out from the tube centre, so the centre line is VERTEX - NORMAL * tube.
// The tube never gets thinner on screen than about a pixel and a half, which keeps far rings readable.
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.36);
uniform float glow = 1.0;      // 0 = off, 1 = next ring
uniform float tube = 0.55;     // metres, as built
uniform float width = 1.0;     // scales the tube
uniform float pop = 0.0;       // 0..1 after the pass: grows and fades
varying float run;

void vertex() {
	vec3 centre = VERTEX - NORMAL * tube;
	centre *= 1.0 + pop * 0.35;
	float dist = length((MODELVIEW_MATRIX * vec4(centre, 1.0)).xyz);
	float pixel = dist * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float r = max(tube * width, abs(pixel) * 1.5) * (1.0 - pop * 0.7);
	VERTEX = centre + NORMAL * r;
	run = UV.x;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = smoothstep(0.15, 0.95, facing);
	// A slow glint travels round the ring.
	float glint = pow(0.5 + 0.5 * cos((run - TIME * 0.12) * TAU), 24.0);
	vec3 light = mix(tint * 1.4, mix(tint, vec3(1.0), 0.6) * 3.2, core) + tint * glint * 3.0;
	float a = mix(0.55, 1.0, core) * glow * (1.0 - pop);
	ALBEDO = light * a;
	ALPHA = clamp(a * 0.9, 0.0, 1.0);
}
