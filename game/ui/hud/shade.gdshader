shader_type canvas_item;
render_mode unshaded;
// Soft dark patch behind a group of readings. Invisible over a dark picture, stronger over sky, snow and salt.
// Drawn with draw_rect: COLOR.rg = size / 4096, COLOR.b = least opacity, COLOR.a = share of the full strength.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
varying flat float v_dark;

void vertex() {
	vec2 v_size = COLOR.rg * 4096.0;
	vec2 o = VERTEX - UV * v_size;
	mat4 m = SCREEN_MATRIX * CANVAS_MATRIX * MODEL_MATRIX;
	float sum = 0.0;
	for (int i = 0; i < 30; i++) {
		vec2 p = o + v_size * vec2((float(i % 5) + 0.5) / 5.0, (float(i / 5) + 0.5) / 6.0);
		vec2 uv = (m * vec4(p, 0.0, 1.0)).xy * 0.5 + 0.5;
		sum += dot(textureLod(screen, uv, 0.0).rgb, vec3(0.25, 0.60, 0.15));
	}
	v_dark = max(COLOR.b, COLOR.a * smoothstep(0.25, 0.80, sum / 30.0) * 0.46);
}
void fragment() {
	// falls off all the way from the middle, so no edge can be seen
	vec2 q = UV * 2.0 - 1.0;
	vec2 k = 1.0 - q * q;
	k *= k;
	COLOR = vec4(0.030, 0.045, 0.060, v_dark * k.x * k.y);
}
