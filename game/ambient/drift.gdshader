shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, skip_vertex_transform, shadows_disabled;
// Sand and snow running over the ground with the wind: a carpet of streaked patches that follows the camera.
#include "res://vfx/shaders/fx_light.gdshaderinc"
uniform sampler3D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 way = vec2(0.0);      // how far the wind has blown so far; a changing wind must not make jumps
uniform float amount = 0.0;
uniform vec3 tint = vec3(0.8, 0.65, 0.45);
const float BOX = 900.0;
varying vec2 v_uv;
varying float v_alpha;
varying flat vec3 v_light;
void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 dir = normalize(g_wind + vec2(1e-3)), side = vec2(-dir.y, dir.x);
	vec2 seat = MODEL_MATRIX[3].xz + way * (0.8 + 0.4 * INSTANCE_CUSTOM.x);
	vec2 c = cam.xz + (fract((seat - cam.xz) / BOX) - 0.5) * BOX;
	vec2 q = c + dir * VERTEX.x * 46.0 + side * VERTEX.z * 15.0;
	float far = distance(c, cam.xz);
	vec3 p = vec3(q.x, world_height(q) + 0.5 + 0.004 * far, q.y), m = vec3(c.x, p.y, c.y);
	v_alpha = amount * INSTANCE_CUSTOM.y * (1.0 - smoothstep(BOX * 0.36, BOX * 0.48, far)) * smoothstep(6.0, 30.0, distance(p, cam));
	v_uv = VERTEX.xz;
	v_light = tint * (fx_sun(m) * 0.6 + fx_sky(m) * 0.8);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
void fragment() {
	float n = texture(noise, vec3(v_uv.x * 0.35 - g_time * 0.35, v_uv.y * 1.6, g_time * 0.03)).r;
	float m = texture(noise, vec3(v_uv.x * 0.9 - g_time * 0.8, v_uv.y * 3.7, 0.3)).g;
	vec2 e = 1.0 - v_uv * v_uv;
	ALBEDO = v_light;
	ALPHA = v_alpha * e.x * e.y * smoothstep(0.32, 0.75, n * 0.65 + m * 0.35);
}
