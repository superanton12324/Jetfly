shader_type canvas_item;
// Dark glass. Vertex colour = tint, its alpha = how dark. Only a light softening of what is behind.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 3.0;
	vec3 c = textureLod(screen, SCREEN_UV, 2.0).rgb * 0.4;
	c += textureLod(screen, SCREEN_UV + vec2(px.x, px.y), 2.0).rgb * 0.15;
	c += textureLod(screen, SCREEN_UV + vec2(-px.x, px.y), 2.0).rgb * 0.15;
	c += textureLod(screen, SCREEN_UV + vec2(px.x, -px.y), 2.0).rgb * 0.15;
	c += textureLod(screen, SCREEN_UV - px, 2.0).rgb * 0.15;
	COLOR = vec4(mix(c, COLOR.rgb, COLOR.a), smoothstep(0.0, 0.25, COLOR.a));
}
