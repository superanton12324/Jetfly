shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// The space a radar watches: a quiet shell with fine rings and a sweep that goes round.
#include "res://core/world.gdshaderinc"
uniform float size = 1500.0;
uniform float alarm = 0.0;
varying vec3 dir;
varying vec3 wpos;

void vertex() {
	dir = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(dir);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float shell = pow(1.0 - face, 3.0) * 0.34 + 0.025;
	float lat = asin(clamp(d.y, -1.0, 1.0)) * 12.0;
	float w = max(fwidth(lat), 0.0001);
	float lines = (1.0 - smoothstep(w, w * 2.2, abs(fract(lat) - 0.5) * 2.0)) * 0.10;
	float turn = fract(atan(d.z, d.x) / TAU + TIME * 0.255);
	float sweep = pow(turn, 14.0) * 0.16;
	float above = wpos.y - world_height(wpos.xz);
	float foot = exp(-max(above, 0.0) / 14.0) * 0.55;      // a bright seam where it meets the ground
	vec3 calm = vec3(0.55, 0.80, 0.92); vec3 hot = vec3(1.0, 0.36, 0.22);
	ALBEDO = mix(calm, hot, alarm);
	ALPHA = clamp((shell + lines + sweep + foot) * (0.8 + 0.7 * alarm), 0.0, 0.8);
}
