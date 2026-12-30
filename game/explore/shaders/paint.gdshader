shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Painted things of explore/: colour and surface come from the mesh. COLOR.a: glow at night (0..1). UV2.x: roughness, UV2.y: glow by day too.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform float worn = 0.5;
uniform float glow = 7.0;
uniform float lift = 0.0;        // pull towards the camera, for flat things on the ground
uniform vec4 blink = vec4(0.0);  // x: flashes per second, 0 = steady
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (lift > 0.0) {
		vec3 to = CAMERA_POSITION_WORLD - wp;
		float d = length(to);
		VERTEX += (inverse(MODEL_MATRIX) * vec4(to / max(d, 0.1) * min(d * lift, 60.0), 0.0)).xyz;
	}
	v_sun = land_sun(wp);
	v_bounce = vec3(0.10);
}
void fragment() {
	vec4 m = texture(tex_macro, wp.xz / 19.0 + wp.y / 23.0), m2 = texture(tex_macro, (wp.zx + wp.y) / 5.0);
	vec3 c = pow(COLOR.rgb, vec3(1.3)) * 0.70 * (1.0 - worn * (0.30 * smoothstep(0.35, 0.8, m.r) + 0.18 * m2.g));
	ALBEDO = c * (1.0 - 0.3 * g_wetness);
	ROUGHNESS = mix(UV2.x, 0.2, 0.6 * g_wetness);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float on = blink.x > 0.0 ? step(fract(g_time * blink.x), 0.16) : 1.0;
	EMISSION = COLOR.rgb * COLOR.a * glow * on * max(smoothstep(0.1, 0.6, g_night), UV2.y);
}
