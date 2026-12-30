shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled;
// The burning end wall seen through the nozzle: flame-holder rings and spokes in a glowing chamber.
uniform float heat = 0.0;          // 0 idle, about 0.35 full dry power, 1 afterburner
uniform float clock = 0.0;
uniform sampler3D noise : filter_linear, repeat_enable;
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q), a = atan(q.y, q.x);
	float n = texture(noise, vec3(q * 0.7, clock * 3.1)).r;
	float ring = exp(-pow((r - 0.42) / 0.05, 2.0)) + exp(-pow((r - 0.74) / 0.05, 2.0));
	float spoke = pow(abs(cos(a * 8.0)), 24.0) * smoothstep(0.25, 0.4, r) * 0.6;
	float body = exp(-r * r * 1.6) * (0.5 + 0.8 * n);
	float metal = clamp(ring + spoke, 0.0, 1.0);
	vec3 dull = vec3(1.0, 0.16, 0.03) * (0.25 + 0.5 * metal) * 1.6, bright = vec3(1.0, 0.62, 0.34) * (body * 1.4 + metal * 0.7) * 6.0;
	ALBEDO = mix(dull * heat * 2.0, bright, smoothstep(0.4, 1.0, heat)) * smoothstep(0.02, 0.2, heat) * smoothstep(1.0, 0.86, r);
}
