shader_type spatial;
render_mode cull_disabled;
// A lava stream: dark crust that breaks open over glowing rock. UV.x across, UV.y metres down the stream.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://landmarks/lit.gdshaderinc"
uniform sampler2D tex_macro : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float total = 2000.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	VERTEX += to * 0.012;
	v_sun = land_sun(wp);
	v_bounce = vec3(0.0);
}
vec3 heat(float t) { return vec3(1.0, 0.13, 0.010) * t * 0.9 + vec3(1.0, 0.36, 0.04) * t * t * t * 1.1; }
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0, flow = g_time * mix(1.3, 0.25, x * x);
	vec2 p = vec2((UV.x - 0.5) * 24.0, UV.y - flow);
	vec4 a = texture(tex_macro, p / vec2(21.0, 47.0)), b = texture(tex_macro, p.yx / 11.0 + 0.3), far = texture(tex_macro, vec2(UV.x * 0.4, (UV.y - flow * 0.5) / 210.0));
	float down = UV.y / total;
	float crack = 1.0 - smoothstep(0.0, 0.07 + 0.10 * (1.0 - down), abs(a.r - 0.5)) ;
	crack = max(crack, 1.0 - smoothstep(0.0, 0.08, abs(b.a - 0.52)));
	float open_ = smoothstep(0.75, 0.15, x) * smoothstep(0.42, 0.68, far.r + 0.25 * (1.0 - down));
	float t = clamp(crack * (0.35 + 0.5 * (1.0 - x)) + open_ * (0.35 + 0.65 * b.r), 0.0, 1.0) * mix(1.0, 0.55, down) * smoothstep(1.0, 0.8, x + 0.3 * (b.r - 0.5));
	vec4 nm = texture(tex_normal, vec3(p / 8.0, 11.0));
	ALBEDO = mix(vec3(0.022, 0.020, 0.020), vec3(0.05, 0.042, 0.04), b.r);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm.r - 0.5, 0.0, nm.g - 0.5, 0.0)).xyz * 1.2);
	ROUGHNESS = 0.75;
	EMISSION = heat(t);
	ALPHA = smoothstep(1.0, 0.86, x + 0.4 * (a.a - 0.5)) ;
	ALPHA_HASH_SCALE = 1.0;
}
