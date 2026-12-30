shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, shadows_disabled;
// Endless smoke, dust and mist at fixed places. Each puff works out its own place from the clock, so nothing runs on the CPU.
// Instance basis: x = (start size, end size, life s), y = (rise m/s, share of the wind, spread m), z = (seed, sway, height m).
// COLOR = colour and opacity. INSTANCE_CUSTOM = (kind, phase 0..1, picture, reach m / 10000).
// Kinds: 1 dust devil, 3 cloud that hangs still, others rise and drift. Smoke (0) and snow off ridges (2) use smoke.gdshader.
#include "res://vfx/shaders/fx_light.gdshaderinc"
uniform sampler2D tex_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 gain = vec4(1.0);     // strength of each kind now
varying flat vec3 v_l;
varying flat vec3 v_sun;
varying flat vec3 v_sky;
varying flat vec3 v_through;
varying flat vec3 v_added;
varying flat vec4 v_col;
varying flat vec2 v_a;             // picture, softness

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec4 c = INSTANCE_CUSTOM;
	vec3 o = m[3].xyz, p = o;
	int kind = int(c.x + 0.5);
	float seed = m[2].x, life = m[0].z, clock = g_time / life + c.y, a = fract(clock), t = a * life;
	float h1 = fract(sin(seed * 91.7 + floor(clock) * 12.9898) * 43758.5), h2 = fract(h1 * 57.31);
	float size = mix(m[0].x, m[0].y, 1.0 - (1.0 - a) * (1.0 - a)), alpha = COLOR.a * gain[kind];
	float grow = smoothstep(0.0, 0.08, a), end = 1.0 - smoothstep(0.45, 1.0, a);
	vec2 wind = g_wind * m[1].y;
	if (kind == 1) {
		// The whole devil wanders; its puffs climb and circle, wider with the height.
		float w = seed * 40.0, s = g_time * 2.3 + c.y * 97.0;
		o.xz += vec2(sin(g_time * 0.0126 + w), cos(g_time * 0.0091 + w * 1.7)) * 260.0;
		o.y = world_height(o.xz);
		p = o + vec3(cos(s), 0.0, sin(s)) * (1.5 + m[1].z * pow(a, 1.4)) + vec3(g_wind.x, 0.0, g_wind.y) * a * a * 1.6 + vec3(0.0, a * m[2].z, 0.0);
		alpha *= smoothstep(-0.1, 0.5, sin(g_time * 0.021 + w * 2.3));
	} else if (kind == 3) {
		p.xz += g_wind * (a - 0.5) * m[1].y * life;
		size = m[0].x; grow = smoothstep(0.0, 0.3, a); end = 1.0 - smoothstep(0.7, 1.0, a);
	} else {
		p.y += m[1].x * (t + 1.6 * (1.0 - exp(-t * 0.6)));
		p.xz += wind * (t - 1.5 * (1.0 - exp(-t * 0.65)));
		p += (vec3(h1, h2, fract(h2 * 31.7)) - 0.5) * m[1].z * (0.15 + a) * vec3(1.0, 0.6, 1.0);
		p.xz += vec2(-wind.y, wind.x) * 0.06 * m[2].y * sin(g_time * 0.21 - t * 0.35 + seed) * t;
	}
	alpha *= grow * end;
	vec3 to = CAMERA_POSITION_WORLD - p;
	float dist = length(to); to /= max(dist, 0.01);
	float reach = c.w * 10000.0;
	alpha *= (1.0 - smoothstep(reach * 0.75, reach, dist)) * smoothstep(0.3, 1.1, dist / size);
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (alpha > 0.004) {
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(1e-5, 0.0, 0.0)), u = cross(to, r);
		float s = kind == 3 ? 0.0 : seed * 6.2832 + h1 * 6.2832 + 0.6 * a, cs = cos(s), sn = sin(s);
		vec3 r2 = r * cs + u * sn; u = u * cs - r * sn; r = r2;
		v_l = normalize(vec3(dot(g_sun_dir, r), dot(g_sun_dir, u), dot(g_sun_dir, to)));
		if (kind == 3) { r *= 1.7; u *= 0.6; }
		vec4 vp = VIEW_MATRIX * vec4(p + (r * VERTEX.x + u * VERTEX.y) * size * 0.5, 1.0);
		VERTEX = vp.xyz; POSITION = PROJECTION_MATRIX * vp;
		v_sun = fx_sun(p); v_sky = fx_sky(p);
		vec4 pc = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
		vec3 th, ad;
		fx_veil(pc, CAMERA_POSITION_WORLD, p, th, ad); v_through = th; v_added = ad;
		v_col = vec4(COLOR.rgb, alpha);
		v_a = vec2(floor(clamp(c.z + 0.35 * a, 0.0, 0.98) * 64.0), size * 0.16);
	}
}
void fragment() {
	vec2 h = vec2(0.5 / 256.0), q = (vec2(mod(v_a.x, 8.0), floor(v_a.x / 8.0)) + clamp(UV, h, 1.0 - h)) / 8.0;
	vec2 gx = dFdx(UV) / 8.0, gy = dFdy(UV) / 8.0;
	vec4 a = textureGrad(tex_a, q, gx, gy);
	if (a.a * v_col.a < 0.004) discard;
	vec4 b = textureGrad(tex_b, q, gx, gy);
	vec3 w = v_l * v_l;
	float lit = w.x * (v_l.x > 0.0 ? a.r : b.r) + w.y * (v_l.y > 0.0 ? a.g : b.g) + w.z * (v_l.z > 0.0 ? a.b : b.b * 1.35);
	vec3 col = v_col.rgb * (v_sun * lit + v_sky * (0.55 * a.g + 0.3 * a.b + 0.15 * b.g));
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r, soft = 1.0;
	if (d > 0.0) {
		vec4 z = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		soft = clamp((VERTEX.z - z.z / z.w) / v_a.y, 0.0, 1.0);
	}
	float alpha = a.a * v_col.a * soft;
	ALBEDO = col * alpha * v_through + v_added * alpha;
	ALPHA = alpha;
}
