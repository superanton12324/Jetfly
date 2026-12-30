shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "water_common.gdshaderinc"
varying vec3 v_light;
varying vec2 v_k;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float life = INSTANCE_CUSTOM.y, s = length(MODEL_MATRIX[0].xyz) * mix(1.6, 7.5, sqrt(life));
	Light L = light_at(c);
	v_light = 0.8 * (L.sun * 0.6 + L.sky);
	v_k = vec2(smoothstep(0.0, 0.06, life) * pow(1.0 - life, 1.6), fract(float(INSTANCE_ID) * 0.618));
	VERTEX = (VIEW_MATRIX * vec4(c, 1.0)).xyz + vec3(VERTEX.xy * s, 0.0);
}
void fragment() {
	float n = texture(foam_tex, UV * 0.3 + v_k.y).g, b = texture(foam_tex, UV * 0.55 + v_k.y * 3.0).a;
	float a = smoothstep(0.5, 0.1, length(UV - 0.5) + (n - 0.5) * 0.5) * mix(1.0, b, 0.5);
	ALBEDO = v_light;
	ALPHA = a * v_k.x * 0.40;
}
