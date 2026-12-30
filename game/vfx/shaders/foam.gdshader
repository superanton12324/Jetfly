shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Rings of foam on the water after an impact.
#include "fx_light.gdshaderinc"
uniform sampler3D noise : filter_linear, repeat_enable;
uniform float age = 0.0;           // seconds
uniform float life = 26.0;
varying vec3 v_light;
void vertex() { v_light = fx_sun(NODE_POSITION_WORLD) * max(g_sun_dir.y, 0.1) + fx_sky(NODE_POSITION_WORLD); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q);
	float front = 1.0 - exp(-age * 0.55);
	float n = texture(noise, vec3(q * 2.2, age * 0.02)).r * 0.6 + texture(noise, vec3(q * 6.5, age * 0.03)).g * 0.4;
	float ring = exp(-pow((r - front * 0.86) / (0.05 + 0.05 * front), 2.0)) + 0.6 * exp(-pow((r - front * 0.55) / 0.08, 2.0));
	float pool = smoothstep(front * 0.75, 0.0, r) * exp(-age * 0.10);
	float a = clamp((ring * exp(-age * 0.22) + pool * 1.2) - (1.0 - n) * (0.75 + 0.02 * age), 0.0, 1.0);
	ALBEDO = vec3(0.86, 0.90, 0.92) * v_light;
	ALPHA = a * 0.85 * smoothstep(0.0, 0.3, age) * smoothstep(life, life * 0.5, age) * smoothstep(1.0, 0.9, r);
}
