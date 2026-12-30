shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
// Spray that a gale tears off breaking crests. Every card looks up the wave below it and shows only where one breaks.
#include "water_common.gdshaderinc"
uniform sampler2D open_tex : filter_linear, repeat_disable, hint_default_white;
const float AREA = 640.0;
varying vec3 v_light;
varying vec2 v_k;
varying vec3 wpos;
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float wind = length(g_wind), gale = smoothstep(11.0, 18.0, wind), life = fract(wave_time * (0.45 + 0.25 * r.z) + r.w), turn = floor(wave_time * (0.45 + 0.25 * r.z) + r.w);
	vec2 cam = CAMERA_POSITION_WORLD.xz, seat = fract(r.xy + vec2(0.37, 0.61) * turn) * AREA;
	vec2 p = cam + mod(seat - cam + AREA * 0.5, AREA) - AREA * 0.5;
	vec4 a = textureLod(disp_tex, vec3(p / LEN.x, 0.0), 1.0), b = textureLod(disp_tex, vec3(p / LEN.y, 1.0), 2.0);
	vec2 uv = world_uv(p);
	float open_ = textureLod(open_tex, uv, 0.0).r * smoothstep(-6.0, -14.0, world_height(p)), far = distance(p, cam);
	float show = gale * open_ * smoothstep(0.12, 0.5, max(a.w, b.w * 0.6)) * smoothstep(AREA * 0.5, AREA * 0.36, far);
	vec2 u = g_wind / max(wind, 0.1);
	vec3 c = vec3(p.x + a.x, a.y + 0.6 + 2.2 * life, p.y + a.z) + vec3(u.x, 0.0, u.y) * wind * 0.8 * life / 0.55;
	wpos = c;
	Light L = light_at(c);
	v_light = 0.8 * (L.sun * 0.6 + L.sky);
	v_k = vec2(show * smoothstep(0.0, 0.15, life) * (1.0 - life), r.z);
	vec3 vp = (VIEW_MATRIX * vec4(c, 1.0)).xyz;
	vec2 along = (mat3(VIEW_MATRIX) * vec3(u.x, 0.0, u.y)).xy;
	float reach = length(along);
	along = reach > 0.05 ? along / reach : vec2(1.0, 0.0);
	vec2 q = VERTEX.xy * vec2(mix(3.0, 11.0, reach), 2.6) * (0.7 + 1.1 * life);
	vp.xy += along * q.x + vec2(-along.y, along.x) * q.y;
	VERTEX = show < 0.02 ? vec3(0.0, 0.0, 10.0) : vp;
}
void fragment() {
	float n = texture(foam_tex, UV * vec2(0.22, 0.10) + v_k.y * 7.0).g, m = texture(foam_tex, UV * vec2(0.5, 0.35) + v_k.y * 3.0).a;
	float a = smoothstep(0.5, 0.05, length(UV - 0.5) + (n - 0.5) * 0.45) * (0.5 + 0.7 * m);
	ALBEDO = veil(v_light, SCREEN_UV, CAMERA_POSITION_WORLD, wpos);
	ALPHA = a * v_k.x * 0.55 * smoothstep(3.0, 14.0, -VERTEX.z);
}
