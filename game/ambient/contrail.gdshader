shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, skip_vertex_transform, shadows_disabled;
// Trail of the distant airliner: a strip along +z that faces the camera. VERTEX.x = side -1..1, VERTEX.y = 0..1 along the trail.
#include "res://vfx/shaders/fx_light.gdshaderinc"
uniform sampler3D noise : filter_linear_mipmap, repeat_enable;
uniform float travelled = 0.0;
uniform float strength = 1.0;
const float LENGTH = 17500.0;
varying vec3 v_light;
varying vec3 v_through;
varying vec3 v_added;
varying vec2 v_q;
void vertex() {
	float z = VERTEX.y * VERTEX.y * LENGTH;
	vec3 p = (MODEL_MATRIX * vec4(0.0, 0.0, z, 1.0)).xyz, dir = normalize(MODEL_MATRIX[2].xyz), to = CAMERA_POSITION_WORLD - p;
	float width = max(9.0 + 75.0 * (1.0 - exp(-z / 7000.0)), length(to) * 0.0016);
	p += normalize(cross(dir, to)) * VERTEX.x * width;
	v_q = vec2(VERTEX.x, z);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	v_light = g_sun_color * 0.45 + sky_color(vec3(0.0, 1.0, 0.0)) * 0.7;
	vec3 th, ad;
	fx_veil(POSITION, CAMERA_POSITION_WORLD, p, th, ad); v_through = th; v_added = ad;
}
void fragment() {
	float x = v_q.x, z = v_q.y, young = exp(-z / 900.0);
	float n = texture(noise, vec3((z - travelled) / 900.0, x * 0.35, 0.4)).r, two = 1.0 - 0.75 * young * exp(-x * x * 14.0);
	float a = (1.0 - smoothstep(0.35 + 0.4 * n, 1.0, abs(x))) * two * smoothstep(40.0, 130.0, z) * exp(-z / 6500.0) * (1.0 - smoothstep(12000.0, 17500.0, z));
	a *= mix(0.35 + 1.1 * n, 1.0, young) * strength;
	ALBEDO = v_light * v_through + v_added;
	ALPHA = clamp(a, 0.0, 0.85);
}
