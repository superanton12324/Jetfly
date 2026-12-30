shader_type spatial;
render_mode specular_schlick_ggx;
// Paint schemes over the jet's own textures. The pattern lives in the jet's space: x right, y up, z back (nose -8.5, tail +6.4).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform int scheme = 0;
uniform mat4 to_jet;              // part -> jet, at rest
uniform float glow = 0.0;
global uniform float g_night;
varying vec3 p;
varying vec3 nj;
void vertex() { p = (to_jet * vec4(VERTEX, 1.0)).xyz; nj = normalize(mat3(to_jet) * NORMAL); }
float band(float x, float a, float b) { float w = fwidth(x); return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }
void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float l = dot(t, vec3(0.3, 0.6, 0.1));
	float wear = clamp(l / 0.17, 0.45, 1.5);      // panel lines, soot and stains stay
	vec3 c = vec3(0.3); float r = 0.42; float e = 0.0;
	float span = abs(p.x);
	if (scheme == 1) {           // Air Mail: paper with slanted edge stripes, navy and yellow
		c = vec3(0.70, 0.67, 0.58);
		float s = fract((p.z + span * 0.9) / 1.5);
		vec3 stripe = s < 0.30 ? vec3(0.035, 0.07, 0.17) : s < 0.5 ? vec3(0.70, 0.67, 0.58) : s < 0.80 ? vec3(0.78, 0.42, 0.03) : vec3(0.70, 0.67, 0.58);
		float edge = max(step(3.35, span), max(step(1.75, p.y), band(p.z, -7.2, -5.6)));
		c = mix(c, stripe, edge);
	} else if (scheme == 2) {    // Glacier: broken ice, white to deep blue
		vec2 q = p.xz * 0.8 + p.y * 0.6; float best = 9.0, id = 0.0;
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
			vec2 g = floor(q) + vec2(float(i), float(j));
			vec2 h = fract(sin(vec2(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)))) * 43758.5);
			float d = abs(q.x - g.x - h.x) + abs(q.y - g.y - h.y);
			if (d < best) { best = d; id = h.x; }
		}
		c = mix(vec3(0.72, 0.80, 0.84), vec3(0.05, 0.22, 0.36), step(0.45, id) * 0.6 + step(0.75, id) * 0.4); r = 0.22;
	} else if (scheme == 3) {    // Ceiling Street: the underside is the top. Red roof tiles above, blue sky and clouds below
		vec2 q = vec2(p.x * 1.7 + 0.5 * mod(floor(p.z * 1.5), 2.0), p.z * 1.5);
		vec2 f = fract(q); float tile = smoothstep(0.0, 0.12, f.y) * smoothstep(0.0, 0.08, f.x);
		vec3 top = mix(vec3(0.16, 0.03, 0.015), vec3(0.46, 0.085, 0.04), tile);
		float cl = sin(p.z * 1.1 + 1.0) * sin(p.x * 1.3 + p.z * 0.4) + 0.4 * sin(p.z * 2.7 + p.x * 2.0);
		vec3 under = mix(vec3(0.10, 0.32, 0.60), vec3(0.82), smoothstep(0.35, 0.5, cl));
		c = mix(under, top, step(-0.15, nj.y));
	} else if (scheme == 4) {    // Tea and Brass: dark leaf green, brass lines
		c = vec3(0.02, 0.075, 0.045); r = 0.25;
		float line = max(max(band(span, 1.02, 1.10), band(span, 3.6, 3.75)), max(band(p.z, -6.5, -6.38), band(p.z, 4.0, 4.14)));
		line = max(line, band(p.y, 2.45, 2.58));
		c = mix(c, vec3(0.55, 0.34, 0.09), line); orm.b = max(orm.b, line * 0.9);
	} else if (scheme == 5) {    // Sunny Side Up: egg white with yolks on wings and back
		c = vec3(0.72, 0.70, 0.64); r = 0.28;
		vec2 a = vec2(span - 2.9, p.z - 1.3); float w = length(a) + 0.08 * sin(atan(a.y, a.x) * 5.0);
		c = mix(vec3(0.62, 0.34, 0.12), c, smoothstep(1.35, 1.65, w) * 0.0 + smoothstep(0.95, 1.0, w) * 1.0);
		c = mix(vec3(0.92, 0.38, 0.01), c, smoothstep(0.86, 0.9, w));
		c = mix(c, vec3(0.92, 0.38, 0.01), max(step(p.z, -7.1), step(2.2, p.y)));
		if (nj.y < -0.3) c = vec3(0.045, 0.045, 0.05);
	} else if (scheme == 6) {    // Night Post: midnight blue, small windows of light
		c = vec3(0.012, 0.022, 0.06); r = 0.3;
		vec2 q = vec2(p.x, p.z) * 1.25; vec2 g = floor(q); vec2 h = fract(sin(vec2(dot(g, vec2(12.9, 78.2)), dot(g, vec2(39.3, 11.1)))) * 43758.5);
		float d = length(fract(q) - 0.25 - 0.5 * h); float on = step(0.45, h.x) * (1.0 - smoothstep(0.05, 0.09, d));
		c = mix(c, vec3(1.0, 0.62, 0.22), on); e = on;
	} else if (scheme == 7) {    // Dandelion: the mail line's own yellow, navy nose, tips and fin
		c = vec3(0.80, 0.47, 0.03); r = 0.33;
		float navy = max(max(step(p.z, -6.3), step(3.9, span)), max(step(1.9, p.y), band(p.z, 3.6, 4.2)));
		c = mix(c, vec3(0.02, 0.045, 0.11), navy);
		c = mix(c, vec3(0.75, 0.72, 0.64), max(band(p.z, -6.3, -6.05), band(span, 3.7, 3.9)));
	} else if (scheme == 8) {    // Prize Turnip: purple above, cream below, leaf green fin and wing tips
		c = mix(vec3(0.62, 0.57, 0.46), vec3(0.17, 0.022, 0.115), smoothstep(-0.02, 0.02, p.y - 0.12 + 0.16 * sin(p.z * 1.3) + 0.3 * step(1.4, span) * sign(nj.y))); r = 0.3;
		c = mix(c, vec3(0.07, 0.15, 0.025), max(step(1.55, p.y), step(4.1, span)));
		c = mix(c, vec3(0.62, 0.57, 0.46), max(band(p.y, 1.42, 1.55), band(span, 3.95, 4.1)));
	}
	ALBEDO = c * mix(1.0, wear, 0.65);
	AO = orm.r; ROUGHNESS = mix(orm.g, r, 0.6); METALLIC = orm.b * 0.6;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	EMISSION = c * e * (0.4 + 5.0 * g_night) + c * glow;
}
