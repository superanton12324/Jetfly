shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Cables: strips that face the camera and never get thinner than a pixel; thin ones fade instead of flickering.
// NORMAL: direction, UV.x: side (-1, 1), UV.y: radius.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://settlements/lit.gdshaderinc"
uniform float reach = 2500.0;
varying float fade;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, dir = mat3(MODEL_MATRIX) * NORMAL;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	float d = length(to), least = d * 0.0009;
	float r = max(UV.y, least);
	fade = clamp(UV.y / least * 1.6, 0.0, 1.0) * (1.0 - smoothstep(reach * 0.7, reach, d));
	vec3 s = normalize(cross(dir, to));
	wp += s * r * UV.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * normalize(to / d + vec3(0.0, 0.6, 0.0)));
	v_sun = land_sun(wp); v_bounce = vec3(0.0);
}
void fragment() {
	ALBEDO = vec3(0.085, 0.088, 0.092);
	ROUGHNESS = 0.6; METALLIC = 0.0;
	ALPHA = fade;
	ALPHA_HASH_SCALE = 1.0;
}
