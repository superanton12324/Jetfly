shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Real plant meshes for the two nearest detail levels, and grass.
#include "res://vegetation/plants.gdshaderinc"
uniform float swap = 210.0;
uniform float reach = 5500.0;
uniform sampler2DArray leaf_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray leaf_n : filter_linear_mipmap, repeat_enable;
varying flat float v_layer;
varying float v_ao;
varying flat vec3 v_under;     // ground cover: colour of the ground below
varying flat float v_cover;    // 1 for ground cover
varying float v_own;           // and how much of the plant's own colour shows

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	v_tint = unpack_tint(INSTANCE_CUSTOM.x);
	float far_ = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, base); v_keep = vec2(smoothstep(swap * 0.85, swap, far_), 1.0);
	v_layer = UV2.x < 100.0 ? UV2.x : INSTANCE_CUSTOM.w;
	v_ao = COLOR.r; v_leaf = COLOR.a;
	v_own = 1.0; v_under = vec3(0.0); v_cover = step(100.0, UV2.x);
	if (UV2.x > 100.0) {
		// Grass and crops melt into the painted ground, at the root and with distance.
		vec3 u = vec3(mod(INSTANCE_CUSTOM.y, 256.0), mod(floor(INSTANCE_CUSTOM.y / 256.0), 256.0), floor(INSTANCE_CUSTOM.y / 65536.0)) / 255.0;
		v_under = u * u; v_keep = vec2(0.0, 1.0);
		v_own = mix(0.15, 1.0, COLOR.g * COLOR.g) * (1.0 - 0.85 * smoothstep(0.30, 0.90, INSTANCE_CUSTOM.z)); v_ao = mix(0.92, 1.12, COLOR.g); v_leaf = 0.30;
	}
	if (COLOR.a < 0.5 && v_layer < 35.5) v_tint = vec3(1.0);
	// Wind: gusts roll over the land; plants lean, leaves flutter and show their pale side.
	float speed = length(g_wind), h = VERTEX.y;
	vec2 dir = g_wind / max(speed, 0.1);
	float gust = gust_at(base.xz);
	float lean = COLOR.g * h * 0.0014 * speed * gust * (1.0 + 0.4 * sin(g_time * 1.9 + base.x));
	if (UV2.x > 100.0) lean = COLOR.g * h * 0.035 * min(speed, 14.0) * gust;
	vec3 o = vec3(dir.x, -0.12 * step(100.0, UV2.x), dir.y) * lean;
	o += sin(g_time * vec3(4.1, 5.3, 4.7) + COLOR.b * 40.0 + base.z) * COLOR.g * v_leaf * 0.006 * speed * gust;
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * o) / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	if (v_cover > 0.5) v_ao *= gust_shine(gust, speed, 0.9 * (1.0 - smoothstep(0.4, 1.0, INSTANCE_CUSTOM.z)));      // waves run through the corn
	v_tint *= gust_shine(gust, speed, v_leaf);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_light = terrain_light(wp);
	v_light.x *= cloud_shadow(wp);
	if (v_keep.x >= 1.0) VERTEX = vec3(0.0);
}

void fragment() {
	float g = grain(FRAGCOORD.xy);
	if (g < v_keep.x || g >= v_keep.y) discard;
	vec4 a = texture(leaf_a, vec3(UV, v_layer));
	if (a.a < 0.5) discard;
	vec3 sn = texture(leaf_n, vec3(UV, v_layer)).xyz * 2.0 - 1.0;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 n = v_cover > 0.5 ? normalize(up + 0.25 * (FRONT_FACING ? NORMAL : -NORMAL)) : normalize(FRONT_FACING ? NORMAL : -NORMAL);      // the crown's normal, whichever side of the leaf is seen
	NORMAL = normalize(n + (TANGENT * sn.x + BINORMAL * sn.y) * mix(0.9, 0.55, v_leaf) * (v_cover > 0.5 ? 0.35 : 1.0));
	ALBEDO = mix(v_under, a.rgb * a.rgb * v_tint, v_own) * v_ao;
	if (v_cover > 0.5) ALBEDO *= 1.0 - 0.36 * clamp(g_wetness, 0.0, 1.0);      // the ground darkens in rain as well
	ROUGHNESS = 0.8; SPECULAR = 0.2;
	// The albedo already carries the inner shade; taking it twice made woods black under clouds.
	ALBEDO *= mix(1.0, 1.0 + 0.35 * v_leaf, clamp(1.0 - v_light.x, 0.0, 1.0));
	AO = mix(1.0, v_ao, 0.35) * v_light.y; AO_LIGHT_AFFECT = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += plant_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION * v_light.x, v_leaf);
	else DIFFUSE_LIGHT += plant_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, v_leaf * 0.5);
}
