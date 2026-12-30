shader_type canvas_item;
// Moving map: shaded relief around the jet, nose up. Dark, so the symbols on top stay readable.
global uniform sampler2D g_height : filter_linear, repeat_disable;
global uniform sampler2D g_water : filter_nearest, repeat_disable;
global uniform float g_world_size;
uniform vec2 centre = vec2(0.0);     // world x, z
uniform float turn = 0.0;            // heading, radians
uniform float span = 12000.0;        // metres across
uniform float alt = 1000.0;          // jet altitude: ground near or above it turns red

float h(vec2 p) { return textureLod(g_height, p / g_world_size + 0.5, 0.0).r; }

void fragment() {
	vec2 q = (UV - vec2(0.5, 0.64)) * span;
	float c = cos(turn), s = sin(turn);
	vec2 p = centre + vec2(c * q.x - s * q.y, s * q.x + c * q.y);
	float e = span / 260.0, z = h(p);
	vec2 g = vec2(h(p + vec2(e, 0.0)) - z, h(p + vec2(0.0, e)) - z) / e;
	float shade = clamp(0.62 + dot(g, vec2(0.75, 0.75)) * -0.9, 0.18, 1.25);
	vec3 land = mix(vec3(0.075, 0.105, 0.070), vec3(0.20, 0.17, 0.12), smoothstep(80.0, 700.0, z));
	land = mix(land, vec3(0.42, 0.44, 0.46), smoothstep(1000.0, 1900.0, z));
	land *= shade;
	float contour = abs(fract(z / 200.0 + 0.5) - 0.5) / max(length(g) * e / 200.0 * 0.35, 1e-4);
	land *= mix(0.72, 1.0, clamp(contour, 0.0, 1.0));
	land = mix(land, vec3(0.42, 0.05, 0.03) * (0.5 + 0.5 * shade), 0.75 * smoothstep(alt - 120.0, alt - 20.0, z));
	float w = textureLod(g_water, p / g_world_size + 0.5, 0.0).r;
	vec3 col = w > z ? vec3(0.030, 0.095, 0.15) : land;
	if (max(abs(p.x), abs(p.y)) > g_world_size * 0.5) col = vec3(0.03, 0.05, 0.065);
	COLOR = vec4(col * 1.35, 1.0);
}
