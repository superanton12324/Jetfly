shader_type sky;
// The clear sky behind the clouds, sun disc, moon and stars. Clouds are laid over it by the compositor pass.
uniform sampler2D sky_tex : filter_linear, repeat_enable;
uniform sampler2D pano_tex : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_disc = vec3(0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_light = vec3(0.0);
uniform float stars = 0.0;
uniform float turn = 0.0;
uniform float tick = 0.0;    // any change makes Godot renew the reflections

vec2 map(vec3 d) {
	float e = asin(clamp(d.y, -1.0, 1.0)) / 1.5707963;
	return vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, 0.5 - 0.5 * sign(e) * sqrt(abs(e)));
}
vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float vnoise(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		vec3 w = mix(1.0 - f, f, o);
		a += h33(i + o).x * w.x * w.y * w.z;
	}
	return a;
}
vec3 star_field(vec3 d) {
	float c = cos(turn), s = sin(turn);
	// The sky turns around a pole in the north.
	vec3 ax = normalize(vec3(0.0, 0.67, -0.74));
	d = d * c + cross(ax, d) * s + ax * dot(ax, d) * (1.0 - c);
	vec3 col = vec3(0.0);
	for (int l = 0; l < 2; l++) {
		float n = l == 0 ? 55.0 : 130.0;
		vec3 p = d * n, i = floor(p), h = h33(i + float(l) * 17.0);
		vec3 q = normalize(i + 0.25 + 0.5 * h33(i + 91.0));
		float r = length(d - q) * (l == 0 ? 1500.0 : 1900.0);
		float mag = pow(h.x, l == 0 ? 26.0 : 40.0) * 2.6 + (h.x > 0.86 ? 0.05 : 0.0);
		col += mag * exp(-r * r * 0.9) * mix(vec3(1.0, 0.82, 0.65), vec3(0.7, 0.82, 1.0), h.y);
	}
	float band = dot(d, normalize(vec3(0.55, 0.35, 0.75)));
	float m = exp(-band * band * 22.0) * (0.35 + 0.65 * vnoise(d * 5.0)) * smoothstep(0.15, 0.75, vnoise(d * 11.0 + 4.0) * 0.6 + vnoise(d * 26.0) * 0.4);
	return col + vec3(0.62, 0.66, 0.8) * m * 0.05;
}
void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = textureLod(pano_tex, map(EYEDIR), 0.0).rgb + vec3(tick * 0.0);
	} else {
		vec4 s = textureLod(sky_tex, map(EYEDIR), 0.0);
		vec3 c = s.rgb;
		if (EYEDIR.y > -0.12) {
			float a = acos(clamp(dot(EYEDIR, sun_dir), -1.0, 1.0));
			// Drawn 1.6 times its real size, darker towards the rim.
			float x = a / 0.0075;
			if (x < 1.4) c += sun_disc * s.a * smoothstep(1.08, 0.92, x) * (0.4 + 0.6 * sqrt(max(1.0 - x * x, 0.0)));
			float mr = 0.012;
			vec3 mx = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.01))), my = cross(mx, moon_dir);
			vec2 q = vec2(dot(EYEDIR, mx), dot(EYEDIR, my)) / mr;
			float mm = dot(EYEDIR, moon_dir) > 0.0 ? smoothstep(1.03, 0.94, length(q)) : 0.0;
			if (stars > 0.0) c += star_field(EYEDIR) * stars * s.a * (1.0 - mm) * smoothstep(-0.02, 0.12, EYEDIR.y);
			if (mm > 0.0) {
				vec3 n = vec3(q, sqrt(max(1.0 - dot(q, q), 0.0)));
				float spots = smoothstep(0.35, 0.7, vnoise(n * 2.3 + 7.0) * 0.7 + vnoise(n * 6.0) * 0.3);
				float lit = smoothstep(-0.05, 0.35, dot(n, normalize(vec3(-0.55, 0.25, 0.75))));
				c += moon_light * mm * lit * (1.0 - 0.45 * spots) * s.a;
			}
		}
		COLOR = c;
	}
}
