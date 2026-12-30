shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Far plants: one card that shows the picture taken from nearly the same direction (8 x 8 views of the upper half sphere).
#include "res://vegetation/plants.gdshaderinc"
#include "res://vegetation/impostor.gdshaderinc"
uniform float swap = 210.0;
uniform float reach = 5500.0;
uniform sampler2DArray imp_n : filter_linear_mipmap, repeat_disable;
varying flat vec3 v_x;
varying flat vec3 v_z;

void vertex() {
	vec2 q_, g_;
	vec4 s = species[int(INSTANCE_CUSTOM.w + 0.5)];
	vec3 c = (MODEL_MATRIX * vec4(0.0, s.y, 0.0, 1.0)).xyz;
	impostor_card(transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - c), s, 0.0, VERTEX, q_, g_);
	v_q = q_; v_grid = g_;
	v_layer = INSTANCE_CUSTOM.w;
	v_tint = unpack_tint(INSTANCE_CUSTOM.x);
	float far_ = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz); v_keep = vec2(0.0, smoothstep(swap * 0.85, swap, far_) * (1.0 - smoothstep(reach * 0.8, reach, far_)));
	v_leaf = s.w;
	// The far trees sway and shimmer in the same gusts.
	float speed = length(g_wind), gust = gust_at(MODEL_MATRIX[3].xz);
	v_tint *= gust_shine(gust, speed, v_leaf);
	VERTEX.xz += (g_wind * mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz)) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz) * v_leaf * max(VERTEX.y, 0.0) * 0.0009 * gust;
	v_x = normalize(MODEL_MATRIX[0].xyz); v_z = normalize(MODEL_MATRIX[2].xyz);
	v_light = terrain_light(c);
	v_light.x *= cloud_shadow(c);
	if (v_keep.y <= 0.0) VERTEX = vec3(0.0);
}

void fragment() {
	float g = grain(FRAGCOORD.xy);
	if (g < v_keep.x || g >= v_keep.y) discard;
	vec3 uv; vec2 dx, dy;
	impostor_uv(vec2(fract(g * 7.31 + 0.37), grain(FRAGCOORD.yx + 17.0)), uv, dx, dy);
	vec4 a = textureGrad(imp_a, uv, dx, dy);
	if (a.a < 0.5) discard;
	vec3 n = textureGrad(imp_n, uv, dx, dy).xyz * 2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_x * n.x + vec3(0.0, n.y, 0.0) + v_z * n.z, 0.0)).xyz);
	ALBEDO = a.rgb * a.rgb * v_tint;
	ROUGHNESS = 0.8; SPECULAR = 0.2;
	ALBEDO *= mix(1.0, 1.0 + 0.35 * v_leaf, clamp(1.0 - v_light.x, 0.0, 1.0));
	AO = (0.78 + 0.22 * clamp(v_q.y * 0.5 + 0.7, 0.0, 1.0)) * v_light.y; AO_LIGHT_AFFECT = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += plant_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION * v_light.x, v_leaf);
	else DIFFUSE_LIGHT += plant_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, v_leaf * 0.5);
}
