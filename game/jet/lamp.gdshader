shader_type spatial;
// White lamps: tail strobe and landing light lens. Brightness is set per part.
uniform vec3 colour : source_color = vec3(1.0, 0.95, 0.86);
instance uniform float energy = 0.3;
void fragment() {
	ALBEDO = vec3(0.6);
	ROUGHNESS = 0.2;
	EMISSION = colour * energy;
}
