shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, shadows_disabled;
// Lit flip-book smoke, fire and water. Light from six sides was baked by bake/fluid.cpp.
#include "fx_light.gdshaderinc"
#include "motion.gdshaderinc"
uniform sampler2D tex_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_m : filter_linear, repeat_disable;
uniform bool has_motion = true;
uniform bool upright = false;      // stands on the ground: anchored at its foot, never rolled
uniform bool baked_fade = false;   // the pictures fade out by themselves
uniform float contrast = 1.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec3 v_l;             // sun direction in the picture's own axes
varying flat vec3 v_sun;
varying flat vec3 v_sky;
varying flat vec3 v_through;
varying flat vec3 v_added;
varying flat vec4 v_a;             // frame, opacity, heat, softness in metres
varying flat vec3 v_col;

void vertex() {
	mat4 m = MODEL_MATRIX;
	float a = mo_age(m), t = a * m[1].z, seed = m[2].y;
	vec4 c = INSTANCE_CUSTOM;      // rise, heat, first frame, share of the wind
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
	if (a >= 0.0 && a < 1.0) {
		vec3 p = mo_position(m, t, c.x, g_wind * c.w);
		float size = mix(m[1].x, m[1].y, 1.0 - (1.0 - a) * (1.0 - a));
		vec3 to = CAMERA_POSITION_WORLD - p;
		float dist = length(to); to /= max(dist, 0.01);
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(1e-5, 0.0, 0.0));
		vec3 u = cross(to, r);
		vec2 q = VERTEX.xy;        // -1..1
		float mirror = fract(seed * 7.13) < 0.5 ? -1.0 : 1.0;
		if (upright) {
			u = normalize(mix(vec3(0.0, 1.0, 0.0), u, 0.35 + 0.5 * smoothstep(0.5, 1.0, abs(to.y))));
			q.y += 0.94;
		} else {
			float s = seed * 6.2832 + (fract(seed * 3.7) - 0.5) * 0.9 * a, cs = cos(s), sn = sin(s);
			vec3 r2 = r * cs + u * sn; u = u * cs - r * sn; r = r2;
		}
		r *= mirror;
		vec3 wp = p + (r * q.x + u * q.y) * size * 0.5;
		// Pull it a little towards the eye so that it does not cut the thing it belongs to.
		vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
		VERTEX = vp.xyz;
		POSITION = PROJECTION_MATRIX * vp;
		vec3 f = normalize(cross(r, u)) * mirror;
		v_l = normalize(vec3(dot(g_sun_dir, r), dot(g_sun_dir, u), dot(g_sun_dir, f)));
		vec3 lp = p + vec3(0.0, size * 0.25, 0.0);
		v_sun = fx_sun(lp); v_sky = fx_sky(lp);
		vec4 pc = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(lp, 1.0));
		vec3 th, ad;
		fx_veil(pc, CAMERA_POSITION_WORLD, lp, th, ad); v_through = th; v_added = ad;
		float fade = baked_fade ? 1.0 : smoothstep(0.0, 0.05, a) * (1.0 - smoothstep(0.35, 1.0, a));
		fade *= smoothstep(0.25, 0.9, dist / max(size, 0.5) + 0.15);
		v_a = vec4(min(mix(c.z, 1.0, a) * 63.0, 62.999), COLOR.a * fade, c.y, clamp(size * 0.12, 0.15, 4.0));
		v_col = COLOR.rgb;
			}
}

vec2 cell(float f, vec2 uv) {
	vec2 h = vec2(0.5 / 256.0);
	return (vec2(mod(f, 8.0), floor(f / 8.0)) + clamp(uv, h, 1.0 - h)) / 8.0;
}

void fragment() {
	float f0 = floor(v_a.x), k = v_a.x - f0, f1 = min(f0 + 1.0, 63.0);
	vec2 u0 = UV, u1 = UV;
	if (has_motion) {
		u0 -= (textureLod(tex_m, cell(f0, UV), 0.0).xy - 0.502) * 0.5 * k;
		u1 += (textureLod(tex_m, cell(f1, UV), 0.0).xy - 0.502) * 0.5 * (1.0 - k);
	}
	vec2 gx = dFdx(UV) / 8.0, gy = dFdy(UV) / 8.0;
	vec4 a = mix(textureGrad(tex_a, cell(f0, u0), gx, gy), textureGrad(tex_a, cell(f1, u1), gx, gy), k);
	if (a.a * v_a.y < 0.004) discard;
	vec4 b = mix(textureGrad(tex_b, cell(f0, u0), gx, gy), textureGrad(tex_b, cell(f1, u1), gx, gy), k);
	vec3 w = v_l * v_l;
	float lit = w.x * (v_l.x > 0.0 ? a.r : b.r) + w.y * (v_l.y > 0.0 ? a.g : b.g) + w.z * (v_l.z > 0.0 ? a.b : b.b * 1.35);
	lit = pow(lit, contrast);
	vec3 col = v_col * (v_sun * lit + v_sky * (0.55 * a.g + 0.3 * a.b + 0.15 * b.g));
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	float alpha = a.a * v_a.y;
	float behind = 1e5;
	if (d > 0.0) {
		vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		behind = VERTEX.z - q.z / q.w;
	}
	float soft = clamp(behind / v_a.w, 0.0, 1.0);
	alpha *= soft;
	float h = b.a * v_a.z;
	vec3 fire = vec3(1.0, 0.22, 0.03) * h * h * 3.4 + vec3(1.0, 0.24, 0.03) * h * 0.35 + vec3(1.0, 0.50, 0.12) * h * h * h * h * 5.0;
	ALBEDO = col * alpha * v_through + v_added * alpha + fire * v_a.y * soft * v_through;
	ALPHA = alpha;
}
