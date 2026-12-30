shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Light seen from far away or shining up through water. kind 0: round lamp that faces the camera, 1: flat patch on the water.
global uniform float g_night;
global uniform float g_time;
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.35);
uniform float energy = 6.0;
uniform float flash = 0.0;           // flashes per second, 0 = steady
instance uniform float level = 1.0;
varying float v_far;
void vertex() {
	if (kind == 0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float d = distance(o, CAMERA_POSITION_WORLD);
		float s = length(MODEL_MATRIX[0].xyz) * clamp(d / 500.0, 1.0, 7.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(o + normalize(CAMERA_POSITION_WORLD - o) * min(d * 0.02, 6.0), 1.0));
		v_far = 1.0 - smoothstep(9000.0, 15000.0, d);
	} else v_far = 1.0;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = kind == 0 ? 0.035 * (1.0 - smoothstep(0.3, 1.0, r)) / (0.02 + r * r) : exp(-r * r * 5.0) * smoothstep(1.0, 0.6, r);
	if (kind == 1) {
		vec2 p = (UV - 0.5) * 5.0;
		float w = texture(tex_macro, p * 0.4 + g_time * 0.012).r * texture(tex_macro, p.yx * 0.55 - g_time * 0.015).a;
		a *= 0.65 + 0.9 * smoothstep(0.0, 0.7, w);
	}
	float on = flash > 0.0 ? smoothstep(0.0, 0.05, fract(g_time * flash)) * (1.0 - smoothstep(0.12, 0.24, fract(g_time * flash))) : 1.0;
	ALBEDO = color * energy;
	ALPHA = clamp(a * smoothstep(0.15, 0.6, g_night) * level * on * v_far, 0.0, 1.0);
}
