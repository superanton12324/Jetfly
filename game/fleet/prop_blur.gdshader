shader_type spatial;
// A turning propeller: a thin disc with soft blades that seem to stand or creep, as a camera shows it.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float speed = 0.0;        // 0 standing, 1 full turns
uniform float blades = 3.0;
uniform float phase = 0.0;
uniform vec3 blade : source_color = vec3(0.05, 0.05, 0.055);
uniform vec3 tip : source_color = vec3(0.80, 0.62, 0.05);
varying vec2 p;

void vertex() { p = UV * 2.0 - 1.0; }

void fragment() {
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + phase;
	float b = abs(fract(a * blades) - 0.5) * 2.0;
	float ghost = smoothstep(0.62, 1.0, b);
	float edge = smoothstep(0.12, 0.2, r) * (1.0 - smoothstep(0.985, 1.0, r));
	float t = smoothstep(0.915, 0.925, r) * (1.0 - smoothstep(0.972, 0.98, r));
	ALBEDO = mix(blade, tip, t);
	ROUGHNESS = 0.35;
	ALPHA = edge * smoothstep(0.25, 0.6, speed) * (0.10 + 0.16 * ghost + 0.15 * t) * mix(1.25, 0.8, r);
}
