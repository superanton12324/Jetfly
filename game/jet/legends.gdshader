shader_type spatial;
// Small panel legends: painted by day, back-lit at night.
uniform float glow = 0.15;
void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	ROUGHNESS = 0.55;
	EMISSION = COLOR.rgb * glow;
}
