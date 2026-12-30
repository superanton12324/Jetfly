shader_type spatial;
// Practice board: worn orange and white rings on the big faces.
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xy) / 5.5;
	float w = fwidth(r) * 1.2 + 0.004;
	float band = abs(fract(r * 2.5) - 0.5) * 2.0;
	float ring = smoothstep(0.5 - w * 2.5, 0.5 + w * 2.5, band);
	vec3 c = mix(vec3(0.72, 0.20, 0.05), vec3(0.80, 0.77, 0.70), ring);
	c = mix(c, vec3(0.80, 0.77, 0.70), smoothstep(1.0 - w, 1.0 + w, r));
	float wear = fract(sin(dot(floor(at.xy * 3.0), vec2(12.99, 78.23))) * 43758.5);
	ALBEDO = c * (0.86 + 0.14 * wear);
	ROUGHNESS = 0.75;
}
