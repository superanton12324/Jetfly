// Light for smoke, vapour and spray. Radiance in scene units (see sky/README.md).
#include "res://core/world.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"

vec3 fx_sun(vec3 p) { return g_sun_color * cloud_shadow(p) * sun_visibility(p); }

// Mean light from the sky dome.
vec3 fx_sky(vec3 p) {
	vec2 a = normalize(g_sun_dir.xz + vec2(1e-3, 0.0));
	vec3 s = sky_color(vec3(0.0, 1.0, 0.0)) * 0.4 + (sky_color(normalize(vec3(a.x, 0.5, a.y))) + sky_color(normalize(vec3(-a.x, 0.5, -a.y)))) * 0.3;
	return s * mix(0.35, 1.0, sky_visibility(p));
}

// Haze between the camera and a transparent thing as (transmittance, added light), for vertex shaders.
void fx_veil(vec4 clip, vec3 cam, vec3 p, out vec3 through, out vec3 added) {
	vec2 suv = clip.xy / max(clip.w, 0.01) * 0.5 + 0.5;
	added = veil(vec3(0.0), suv, cam, p);
	through = veil(vec3(1.0), suv, cam, p) - added;
}
