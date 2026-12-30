// Colours by index: rgb linear, a = texture layer for walls and roofs. Filled by settlements.gd.
uniform vec4 wall_pal[40];
uniform vec4 roof_pal[20];
uniform vec4 accent_pal[24];
uniform float lit_share = 0.5;   // share of windows with light: most in the evening, few late at night
// Light of one room, a: 0..1 random. Mostly warm bulbs, some neutral, a few cool screens; most rooms dim, few bright.
vec3 room_light(float a, float b) {
	vec3 c = mix(vec3(1.0, 0.40, 0.11), vec3(1.0, 0.62, 0.30), fract(a * 5.0));
	if (a > 0.80) c = vec3(1.0, 0.80, 0.58);
	if (a > 0.93) c = vec3(0.50, 0.70, 1.0);
	return c * (0.22 + 1.1 * b * b * b);
}
const vec3 ROOM_MEAN = vec3(0.47, 0.28, 0.13);      // average of room_light
float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
