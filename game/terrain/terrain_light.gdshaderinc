// Light from the terrain, for every shader that stands on, flies over or floats above it.
// Include core/world.gdshaderinc first, then this file.
#ifndef TERRAIN_LIGHT_INC
#define TERRAIN_LIGHT_INC
// r: height of the ground above the full-shadow limit (metres), g: above the full-sun limit, b: open sky 0..1, a: 0.5 flat, >0.5 hollow, <0.5 ridge.
global uniform sampler2D g_sun_vis : filter_linear, repeat_disable;

vec4 terrain_light_raw(vec2 xz) {
	vec2 u = world_uv(xz);
	vec4 s = textureLod(g_sun_vis, u, 0.0);
	vec2 o = abs(u - 0.5);
	return mix(s, vec4(400.0, 400.0, 1.0, 0.5), smoothstep(0.5, 0.52, max(o.x, o.y)));   // open sea outside the map
}
float sun_vis_from(vec4 s, float above) {
	float soft = max(s.r - s.g, 3.0);
	return smoothstep(0.0, 1.0, (above + s.r + 2.0) / soft);
}
float sky_vis_from(vec4 s, float above) { return mix(s.b, 1.0, smoothstep(0.0, 400.0, above)); }

// Metres above the ground, 0 on it.
float height_above_ground(vec3 p) { return max(p.y - world_height(p.xz), 0.0); }

// 1 = the sun is visible from this point, 0 = a mountain is in the way. Any altitude. Two texture reads.
float sun_visibility(vec3 world_pos) {
	return sun_vis_from(terrain_light_raw(world_pos.xz), height_above_ground(world_pos));
}
// Share of the sky that is not hidden by terrain, 0..1. Use it as ambient occlusion.
float sky_visibility(vec3 world_pos) {
	return sky_vis_from(terrain_light_raw(world_pos.xz), height_above_ground(world_pos));
}
// Both at once: x = sun, y = sky.
vec2 terrain_light(vec3 world_pos) {
	vec4 s = terrain_light_raw(world_pos.xz);
	float a = height_above_ground(world_pos);
	return vec2(sun_vis_from(s, a), sky_vis_from(s, a));
}
#endif
