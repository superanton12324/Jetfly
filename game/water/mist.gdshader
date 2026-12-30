shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "water_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 v_light;
varying vec3 wpos;
varying vec2 v_fade;
varying vec3 v_sun;
varying float v_size;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float size = c.b, life = fract(wave_time * (0.05 + 0.03 * c.r) + c.a);
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 dir = vec2(cos(c.r * 6.2832), sin(c.r * 6.2832));
	centre += vec3(dir.x, 0.0, dir.y) * size * (0.2 + 0.8 * life) * c.g + vec3(g_wind.x, 0.0, g_wind.y) * life * 3.0;
	centre.y += size * (0.15 + 1.1 * life * (0.4 + 0.6 * c.g));
	wpos = centre;
	Light L = light_at(centre);
	v_light = 0.8 * (L.sun * 0.55 + L.sky);
	v_sun = L.sun;
	v_size = size * (0.55 + 1.35 * life) * 0.5;
	v_fade = vec2(smoothstep(0.0, 0.2, life) * (1.0 - smoothstep(0.35, 1.0, life)), c.r);
	vec3 vp = (VIEW_MATRIX * vec4(centre, 1.0)).xyz;
	vp.xy += VERTEX.xy * size * (0.55 + 1.35 * life);
	v_fade.x *= smoothstep(4.0, 40.0, -vp.z);
	VERTEX = vp;
}
void fragment() {
	vec2 d = UV - 0.5;
	float n = texture(foam_tex, UV * 0.35 + v_fade.y + wave_time * 0.006).g;
	float fine = texture(foam_tex, UV * 0.9 + v_fade.yx + vec2(0.0, wave_time * 0.02)).g;
	float a = smoothstep(0.5, 0.0, length(d) + (n - 0.5) * 0.55 + (fine - 0.5) * 0.25) * smoothstep(0.5, 0.30, length(d));
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	a *= clamp((VERTEX.z - v.z / v.w) / 12.0, 0.0, 1.0);
	ALBEDO = veil(v_light, SCREEN_UV, CAMERA_POSITION_WORLD, wpos);
	// A rainbow stands 42 degrees around the point opposite the sun.
	vec3 look = normalize(wpos - CAMERA_POSITION_WORLD + (INV_VIEW_MATRIX * vec4((UV.x - 0.5) * 2.0 * v_size, (0.5 - UV.y) * 2.0 * v_size, 0.0, 0.0)).xyz);
	float bow = (degrees(acos(clamp(dot(look, -g_sun_dir), -1.0, 1.0))) - 42.0) / 1.6;
	vec3 arc = exp(-(bow - vec3(0.55, 0.0, -0.55)) * (bow - vec3(0.55, 0.0, -0.55)) * 3.0);
	ALBEDO += arc * v_sun * 0.30;
	ALPHA = a * v_fade.x * (0.085 + 0.09 * max(arc.g, max(arc.r, arc.b)) * step(0.02, v_sun.g));
}
