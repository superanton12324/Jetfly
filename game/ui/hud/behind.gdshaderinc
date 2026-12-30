// How bright the picture behind the HUD is, 0 (dark) to 1 (snow, salt, sky by the sun). Decides how strong the dark edge is.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
float behind(vec2 uv, vec2 px) {
	const vec3 W = vec3(0.25, 0.60, 0.15);
	vec2 r = px * 7.0;
	float l = dot(texture(screen, uv).rgb, W) * 2.0;
	l += dot(texture(screen, uv + vec2(r.x, r.y)).rgb, W) + dot(texture(screen, uv + vec2(-r.x, r.y)).rgb, W);
	l += dot(texture(screen, uv + vec2(r.x, -r.y)).rgb, W) + dot(texture(screen, uv - r).rgb, W);
	return smoothstep(0.30, 0.80, l / 6.0);
}
