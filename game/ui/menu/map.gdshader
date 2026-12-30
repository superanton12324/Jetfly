shader_type canvas_item;
// Shaded relief of the world maps. Baked once for the whole map, drawn live for close crops.
global uniform sampler2D g_height : filter_linear, repeat_disable;
global uniform sampler2D g_biome_a : filter_linear, repeat_disable;
global uniform sampler2D g_biome_b : filter_linear, repeat_disable;
global uniform sampler2D g_aux : filter_linear, repeat_disable;
global uniform sampler2D g_water : filter_nearest, repeat_disable;
uniform vec4 area = vec4(-16384.0, -16384.0, 32768.0, 32768.0); // x, z, width, height in metres
uniform sampler2D city : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;      // city/data/map.res, lit by itself
const float SIZE = 32768.0;
const vec3 SUN = vec3(-0.56, 0.60, -0.57);

float hgt(vec2 p) { return textureLod(g_height, p / SIZE + 0.5, 0.0).r; }
vec3 c(float r, float g, float b) { return pow(vec3(r, g, b) / 255.0, vec3(2.2)); }

void fragment() {
	vec2 p = area.xy + UV * area.zw;
	vec2 uv = p / SIZE + 0.5;
	float h = hgt(p);
	float e = max(8.0, area.z * 0.0005);
	vec2 g = vec2(hgt(p + vec2(e, 0.0)) - hgt(p - vec2(e, 0.0)), hgt(p + vec2(0.0, e)) - hgt(p - vec2(0.0, e))) / (2.0 * e);
	float slope = length(g);
	vec3 n = normalize(vec3(-g.x * 1.3, 1.0, -g.y * 1.3));
	vec4 a = texture(g_biome_a, uv), b = texture(g_biome_b, uv);
	float tree = texture(g_aux, uv).a;

	vec3 grass = mix(c(134.0, 134.0, 82.0), c(66.0, 84.0, 50.0), tree);
	vec3 alp = mix(c(96.0, 108.0, 78.0), c(132.0, 128.0, 122.0), smoothstep(500.0, 1100.0, h + slope * 300.0));
	alp = mix(alp, c(232.0, 236.0, 238.0), smoothstep(1000.0, 1500.0, h) * (1.0 - smoothstep(0.9, 1.7, slope)));
	vec3 desert = mix(c(232.0, 222.0, 204.0), c(208.0, 170.0, 118.0), smoothstep(17.0, 40.0, h));
	desert = mix(desert, c(150.0, 108.0, 82.0), smoothstep(200.0, 700.0, h + slope * 200.0));
	vec3 canyon = mix(c(188.0, 108.0, 70.0), c(150.0, 74.0, 50.0), 0.5 + 0.5 * sin(h * 0.09));
	vec3 coast = mix(c(226.0, 208.0, 164.0), c(98.0, 122.0, 72.0), smoothstep(3.0, 12.0, h));
	vec3 fjord = mix(c(86.0, 106.0, 76.0), c(130.0, 130.0, 124.0), smoothstep(0.5, 1.3, slope));
	vec3 volc = mix(c(78.0, 98.0, 62.0), c(66.0, 60.0, 58.0), smoothstep(100.0, 600.0, h + slope * 300.0));
	vec3 aut = mix(c(164.0, 134.0, 78.0), c(170.0, 88.0, 44.0), tree);
	float sum = dot(a, vec4(1.0)) + dot(b, vec4(1.0));
	vec3 col = (grass * a.r + alp * a.g + desert * a.b + canyon * a.a + coast * b.r + fjord * b.g + volc * b.b + aut * b.a) / max(sum, 0.01);

	// Sun and cast shadow, marched through the height map.
	float lit = 1.0, t = e * 2.0;
	for (int i = 0; i < 40; i++) {
		float d = h + 3.0 + SUN.y * t - hgt(p + SUN.xz * t);
		lit = min(lit, 0.5 + 0.5 * d / (0.05 * t));
		if (lit <= 0.0) break;
		t += max(e, t * 0.12);
	}
	lit = smoothstep(0.0, 1.0, lit);
	float dif = max(dot(n, normalize(SUN)), 0.0);
	vec3 light = vec3(1.55, 1.42, 1.22) * dif * lit + vec3(0.30, 0.36, 0.44) * (0.55 + 0.45 * n.y);

	float level = texture(g_water, uv).r;
	if (level > h) {
		float d = level - h;
		col = mix(c(116.0, 178.0, 166.0), c(38.0, 88.0, 104.0), smoothstep(0.0, 22.0, d));
		col = mix(col, c(18.0, 44.0, 60.0), smoothstep(15.0, 120.0, d));
		light = vec3(1.05, 1.02, 0.96) * mix(0.8, 1.0, lit);
	} else {
		// Height curves every 100 m, stronger every 500 m.
		float px = fwidth(h) + 0.001;
		float l1 = 1.0 - smoothstep(0.0, 1.2, abs(fract(h / 100.0 - 0.5) - 0.5) * 100.0 / px);
		float l5 = 1.0 - smoothstep(0.0, 1.6, abs(fract(h / 500.0 - 0.5) - 0.5) * 500.0 / px);
		col *= 1.0 - (0.10 * l1 + 0.16 * l5) * (1.0 - smoothstep(25.0, 60.0, px));
	}
	col *= light;
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.86) * 0.82;
	vec2 cu = (p - vec2(-6144.0, 9984.0)) / vec2(6144.0, 4864.0); vec4 town = texture(city, cu);
	if (all(greaterThan(cu, vec2(0.0))) && all(lessThan(cu, vec2(1.0)))) col = mix(col, town.rgb, town.a);
	COLOR = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
