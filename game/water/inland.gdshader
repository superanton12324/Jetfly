shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, skip_vertex_transform, fog_disabled;
#include "water_common.gdshaderinc"
#include "water_surface.gdshaderinc"
// Lakes and rivers. UV2 = flow in m/s (zero in lakes), UV.x = steepness, UV.y = -1..1 across a river.
uniform float ripple = 0.3;
varying vec3 wpos;
varying vec3 v_absorb;
varying vec3 v_scatter;
varying vec3 v_open;

void vertex() {
	v_open = open_sky();
	wpos = VERTEX;
	float calm;
	vec3 ab, sc;
	water_kind(wpos.xz, ab, sc, calm);
	float river = clamp(length(UV2), 0.0, 1.0);
	v_absorb = mix(ab, max(ab, vec3(0.55, 0.24, 0.36)), river);
	v_scatter = mix(sc, sc * 0.45 + vec3(0.010, 0.026, 0.016), river);
	VERTEX = pull((VIEW_MATRIX * vec4(wpos, 1.0)).xyz);
}

vec4 ripples(vec2 p) {
	vec3 a = texture(grad_tex, vec3(p / LEN.z, 2.0)).xyz, b = texture(grad_tex, vec3(p.yx / 71.0, 1.0)).xyz;
	return vec4(a.xy + b.yx * 0.6, 0.0, texture(foam_tex, p * 0.09).r);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float depth = wpos.y - world_height(wpos.xz);
	float edge = clamp(depth / max(fwidth(depth), 0.10), 0.0, 1.0) * (UV2 == vec2(0.0) ? 1.0 : smoothstep(0.08, 0.5, wpos.y));
	if (edge < 0.02) discard;
	float speed = length(UV2);
	float touch = 1.0, storm = 0.0, crest = 0.0;
	vec4 r;
	if (speed < 0.05) {
		r = ripples(wpos.xz);
		// Slicks lie like glass between areas touched by the wind; gusts run over them as dark cat's paws.
		float blow = length(g_wind);
		vec2 u = g_wind / max(blow, 0.1), q = vec2(dot(wpos.xz, vec2(-u.y, u.x)), dot(wpos.xz, u) - wave_time * blow * 0.55);
		float slick = smoothstep(0.42, 0.66, texture(foam_tex, wpos.xz / 1900.0 + wave_time * 0.0004).g + 0.5 * smoothstep(8.0, 16.0, blow));
		float paw = smoothstep(0.52, 0.80, texture(foam_tex, q / vec2(620.0, 410.0)).g) * smoothstep(0.35, 0.65, texture(foam_tex, q / vec2(170.0, 95.0) + 0.3).g);
		// The last metres by the shore, among the reeds, stay calm.
		touch = max(mix(0.35, 1.7, slick), paw * 4.5) * mix(0.25, 1.0, smoothstep(0.3, 2.5, depth)) * mix(0.8, 6.0, smoothstep(5.0, 18.0, blow)) * min(1.0, 0.16 / ripple + 0.35);
		r.xy *= ripple * touch;
		// Fresh wind raises real waves on a lake, with white crests in a gale.
		storm = smoothstep(7.0, 18.0, blow) * smoothstep(0.3, 3.0, depth);
		if (storm > 0.0) {
			vec3 g = texture(grad_tex, vec3(wpos.xz / LEN.y, 1.0)).xyz, h = texture(grad_tex, vec3(wpos.zx / 97.0 + 0.4, 1.0)).xyz;
			r.xy += (g.xy + h.yx * 0.5) * storm * 0.75;
			crest = clamp((g.z + h.z * 0.6) * storm, 0.0, 0.9);
		}
	} else {
		float t = wave_time * 0.4, a = fract(t), b = fract(t + 0.5);
		vec4 ra = ripples(wpos.xz - UV2 * (a - 0.5) * 2.5), rb = ripples(wpos.xz + 31.7 - UV2 * (b - 0.5) * 2.5);
		r = mix(ra, rb, abs(a * 2.0 - 1.0));
		r.xy *= 0.35 + 2.0 * smoothstep(0.02, 0.2, UV.x);
	}
	float lod = textureQueryLod(grad_tex, wpos.xz / LEN.z).x;
	int li = clamp(int(lod), 0, 8);
	float scale = speed < 0.05 ? ripple * touch : 0.4 + 2.0 * smoothstep(0.02, 0.2, UV.x);
	float mss = 0.0002 + (slope_var[li].z + slope_var[clamp(li - 2, 0, 8)].y * 0.3) * scale * scale * 0.8;
	float rapid = 0.8 * smoothstep(0.03, 0.30, UV.x) * (1.0 - 0.5 * smoothstep(0.8, 1.1, abs(UV.y)));
	float bank = (1.0 - smoothstep(0.02, 0.22, depth)) * (speed > 0.05 ? 0.6 : 0.25);
	mss += (slope_var[li].y * 0.6 + slope_var[0].z * 0.5) * storm * storm;
	float cover = clamp(max(max(rapid, bank), crest), 0.0, 1.0);
	float dist = distance(cam, wpos);
	if (speed > 0.05 && rapid > 0.01) {
		// Foam in the rapids is drawn out along the current.
		vec2 u = UV2 / speed, c = vec2(dot(wpos.xz, vec2(-u.y, u.x)), dot(wpos.xz, u));
		float a = texture(foam_tex, vec2(c.x * 0.075, (c.y - wave_time * speed) * 0.020)).r, b = texture(foam_tex, vec2(c.x * 0.031 + 0.4, (c.y - wave_time * speed * 0.7) * 0.009)).g;
		r.w = mix(r.w, a * 0.65 + b * 0.35, rapid);
	}
	float f = cover * mix(smoothstep(1.0 - cover, 1.2 - cover * 0.6, r.w), cover * 0.6, smoothstep(400.0, 2500.0, dist));
	ALBEDO = shade_water(wpos, cam, r.xy, mss, depth, f * 0.9, vec3(0.0), v_absorb, v_scatter, v_open, SCREEN_UV, FRAGCOORD.xy, VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	ALPHA = edge;
}
