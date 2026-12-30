uniform vec4 species[48];     // half width, half height, unused, share of leaves
uniform sampler2DArray imp_a : filter_linear_mipmap, repeat_disable;
varying vec2 v_q;
varying flat vec2 v_grid;
varying flat float v_layer;
// to: direction from the plant to the viewer (or the sun) in the plant's own space. Same formulas as build/models.py.
void impostor_card(vec3 to, vec4 s, float back, inout vec3 vertex, out vec2 q, out vec2 grid) {
	vec3 d = normalize(vec3(to.x, max(to.y, 0.0), to.z) + vec3(1e-4, 0.0, 0.0));
	vec3 r = length(d.xz) > 1e-3 ? normalize(vec3(d.z, 0.0, -d.x)) : vec3(1.0, 0.0, 0.0);
	q = vertex.xy;
	float rv = s.y * length(d.xz) + s.x * d.y;
	vertex = vec3(0.0, s.y, 0.0) + r * q.x * s.x + cross(d, r) * q.y * rv - d * back * s.x;
	vec2 p = d.xz / (abs(d.x) + abs(d.y) + abs(d.z));
	grid = clamp(vec2(p.x + p.y, p.x - p.y) * 0.5 + 0.5, 0.0, 1.0) * 7.0;
}
void impostor_uv(vec2 rnd, out vec3 uv, out vec2 dx, out vec2 dy) {
	vec2 cell = min(floor(v_grid) + step(rnd, fract(v_grid)), 7.0);
	uv = vec3((cell + 0.5 + v_q * 0.4925) / 8.0, v_layer);
	dx = dFdx(v_q) * 0.0616; dy = dFdy(v_q) * 0.0616;
	// Never so small a picture that the views run into each other.
	float k = min(1.0, 0.012 / max(max(length(dx), length(dy)), 1e-6));
	dx *= k; dy *= k;
}
