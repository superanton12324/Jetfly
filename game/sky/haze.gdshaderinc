// Light, haze and cloud lookups from the sky module. See sky/README.md.
// Include core/world.gdshaderinc BEFORE this file (it holds g_sun_dir).
// Every function returns a neutral value when the sky module is not loaded.
#ifndef SKY_HAZE_INC
#define SKY_HAZE_INC
global uniform sampler2D g_cloud_shadow : filter_linear, repeat_enable;
global uniform sampler2D g_sky_pano : filter_linear, repeat_enable;
global uniform sampler2D g_veil : filter_linear, repeat_disable;
global uniform sampler3D g_veil_far : filter_linear, repeat_disable;
global uniform vec4 g_sky_a;   // x 0 off, 1 on, up to 2 under closed clouds, y cloud base, z cloud top, w 1 / tile size of the cloud field
global uniform vec4 g_sky_b;   // xy cloud drift in metres, z sun share already in the light energy, w reach of g_veil_far
global uniform vec4 g_haze_a;  // x thin haze per metre, y 1 / its scale height, z mist per metre, w 1 / its scale height
global uniform vec4 g_haze_b;  // rgb air scattering per metre at sea level, w 1 / its scale height
global uniform float g_wetness; // 0..1, slow
global uniform float g_rain;    // 0..1
global uniform float g_night;   // 0 day, 1 night

// Share of direct sunlight that the clouds let through at a point. Multiply the direct light with it.
// Under a closed cloud cover the light itself is already dimmed, so gaps may give more than 1.
float cloud_shadow(vec3 world_pos) {
	if (g_sky_a.x < 0.5) return 1.0;
	vec2 q = world_pos.xz - g_sky_b.xy + g_sun_dir.xz / max(g_sun_dir.y, 0.07) * max(g_sky_a.y - world_pos.y, 0.0);
	float lit = textureLod(g_cloud_shadow, q * g_sky_a.w, 0.0).r;
	lit = mix(lit, 1.0, smoothstep(g_sky_a.y, g_sky_a.z, world_pos.y));
	return lit / g_sky_b.z;
}

// Sky radiance with clouds for any direction, without the sun disc. For reflections and rays that miss.
vec3 sky_color(vec3 dir) {
	if (g_sky_a.x < 0.5) return mix(vec3(0.5, 0.58, 0.65), vec3(0.16, 0.28, 0.5), clamp(dir.y * 2.0, 0.0, 1.0));
	float e = asin(clamp(dir.y, -1.0, 1.0)) / 1.5707963;
	return textureLod(g_sky_pano, vec2(atan(dir.x, -dir.z) / 6.2831853 + 0.5, 0.5 - 0.5 * sign(e) * sqrt(abs(e))), 0.0).rgb;
}

vec3 _haze_depth(float y0, float y1, float d) {
	vec3 k = vec3(g_haze_a.y, g_haze_a.w, g_haze_b.w);
	float dy = y1 - y0;
	vec3 e0 = exp(-max(y0, 0.0) * k), e1 = exp(-max(y1, 0.0) * k);
	vec3 m = abs(dy) < 5.0 ? e0 : (e0 - e1) / (dy * k);
	return vec3(g_haze_a.x * m.x + g_haze_a.z * m.y) * d + g_haze_b.rgb * m.z * d;
}

// Haze between two points for rays that are not camera rays (reflections, traced rays).
// Use: color = color * (1.0 - h.a) + h.rgb
vec4 haze(vec3 from, vec3 to) {
	if (g_sky_a.x < 0.5) return vec4(0.0);
	vec3 v = to - from;
	float d = max(length(v), 0.01);
	vec3 a = 1.0 - exp(-_haze_depth(from.y, to.y, d));
	vec3 dir = v / d;
	return vec4(sky_color(normalize(vec3(dir.x, max(dir.y, 0.02), dir.z))) * a, dot(a, vec3(0.3333)));
}

// Haze and clouds in front of a large transparent surface (water), the same as opaque surfaces get for free.
// Only in the transparent pass, with SCREEN_UV of the main camera. Opaque materials must NOT call it.
vec3 veil(vec3 color, vec2 screen_uv, vec3 cam, vec3 world_pos) {
	if (g_sky_a.x < 0.5) return color;
	vec4 h = textureLod(g_veil_far, vec3(screen_uv, sqrt(clamp(distance(cam, world_pos) / g_sky_b.w, 0.0, 1.0))), 0.0);
	vec4 c = textureLod(g_veil, screen_uv, 0.0);
	color = color * h.a + h.rgb;
	float d = distance(cam, world_pos);
	if (d > 18000.0) {
		// The same as in the compositor: the far sea dissolves in the sky at the horizon.
		vec4 e = textureLod(g_veil_far, vec3(screen_uv, 1.0), 0.0);
		vec3 dir = world_pos - cam;
		vec3 low = mix(sky_color(normalize(vec3(dir.x, 0.004 * length(dir.xz), dir.z))), e.rgb / max(1.0 - e.a, 0.05), g_sky_a.x - 1.0);
		color = mix(color, low, 0.85 * smoothstep(18000.0, 46000.0, d));
	}
	return color * c.a + c.rgb;
}
#endif
