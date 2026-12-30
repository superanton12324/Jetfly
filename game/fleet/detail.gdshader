shader_type spatial;
// Small parts of the fleet: colour and shade sit in the vertices, roughness and metal in the uv, the kind of light in uv2.
// 0 none, 1 glows with engine heat, 2 cockpit lettering, 3 strobe, 4 landing light, 5 steady lamp, 6 formation strip, 7 cabin light.
uniform float heat = 0.0;
uniform float strobe = 0.0;
uniform float landing = 0.0;
uniform float night = 0.0;
uniform float power = 1.0;
varying float kind;

void vertex() { kind = UV2.x; }

void fragment() {
	ALBEDO = COLOR.rgb;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
	int k = int(round(kind));
	vec3 c = COLOR.rgb;
	if (k == 1) EMISSION = vec3(1.0, 0.24, 0.05) * heat * heat * 3.2;
	else if (k == 2) EMISSION = c * mix(0.12, 0.5, night) * power;
	else if (k == 3) EMISSION = vec3(1.0, 0.95, 0.88) * (0.25 + 45.0 * strobe);
	else if (k == 4) EMISSION = vec3(1.0, 0.94, 0.84) * (0.08 + 13.0 * landing);
	else if (k == 5) EMISSION = c * (0.7 + 5.0 * night) * power;
	else if (k == 6) EMISSION = vec3(0.62, 0.85, 0.30) * 1.5 * night * power;
	else if (k == 7) EMISSION = vec3(1.0, 0.82, 0.58) * (0.02 + 1.3 * night) * power;
}
