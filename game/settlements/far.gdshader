shader_type spatial;
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
// Houses from afar: unit shapes stretched to size, windows drawn by the shader.
// Mesh: VERTEX.y 0 foot, 1 eaves, 2 ridge. UV.x: 0 wall along z, 1 wall along x, 2 roof, 3 leaves. Matrix: width, height of the eaves, length.
// INSTANCE_CUSTOM: wall (+64: hardly any windows), roof, ridge height / eaves height, seed.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://settlements/palette.gdshaderinc"
uniform float start = 900.0;
uniform float reach = 9000.0;
varying flat vec3 v_n;
varying flat vec3 v_col;
varying flat vec2 v_kind;      // face, seed
varying flat float v_blind;
varying vec2 v_uv;
varying float v_sun;
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0]), length(MODEL_MATRIX[1]), length(MODEL_MATRIX[2]));
	mat3 rot = mat3(MODEL_MATRIX[0].xyz / s.x, MODEL_MATRIX[1].xyz / s.y, MODEL_MATRIX[2].xyz / s.z);
	float face = UV.x, rise = (INSTANCE_CUSTOM.z - 1.0) * s.y;
	v_kind = vec2(face, INSTANCE_CUSTOM.w);
	v_blind = step(63.5, INSTANCE_CUSTOM.x);
	vec3 n = NORMAL;
	if (face == 2.0 && rise > 0.05) n = normalize(vec3(n.x * rise / (s.x * 0.5), 1.0, n.z * rise / (s.z * 0.5)));
	v_n = rot * n;
	if (face > 2.5) v_n = normalize(v_n + vec3(0.0, 0.35, 0.0));
	int wi = int(INSTANCE_CUSTOM.x - 64.0 * v_blind + 0.5);
	float slot = face < 1.5 ? 1.0 : 2.0, vary = 0.88 + 0.24 * fract(v_kind.y * 17.3 + slot * 0.37);
	v_col = (face < 1.5 ? wall_pal[wi].rgb : roof_pal[int(INSTANCE_CUSTOM.y + 0.5)].rgb) * vary;
	if (face > 2.5) v_col = accent_pal[wi].rgb * (0.75 + 0.5 * fract(v_kind.y * 5.0));
	if (face == 2.0 && rise <= 0.05) v_col = vec3(0.17, 0.17, 0.165);
	float y = VERTEX.y < 0.5 ? -4.0 / s.y : VERTEX.y < 1.5 ? 1.0 : INSTANCE_CUSTOM.z;
	if (face > 2.5) y = VERTEX.y;
	v_uv = vec2(face == 0.0 ? (VERTEX.z + 0.5) * s.z : (VERTEX.x + 0.5) * s.x, y * s.y);
	VERTEX.y = y;
	float d = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	VERTEX *= d < start * 0.9 ? 0.0 : 1.0 - smoothstep(reach * 0.85, reach, d);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_sun = 1.0;
	if (d >= start * 0.9 && d < reach) v_sun = sun_visibility(w) * cloud_shadow(w);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(v_n, 0.0)).xyz);
	vec3 c = v_col;
	ROUGHNESS = 0.8;
	if (v_kind.x < 1.5) {
		vec2 g = v_uv / 2.9, q = abs(fract(g) - vec2(0.5, 0.52)), px = fwidth(g) + 1e-4;
		vec2 h = vec2(0.21, 0.24), m = clamp((h - q) / px + 0.5, 0.0, 1.0);
		float win = mix(m.x * m.y, 4.0 * h.x * h.y, clamp(max(px.x, px.y) * 1.4 - 0.4, 0.0, 1.0)) * step(0.0, v_uv.y);
		win *= v_blind > 0.5 ? 0.1 : 1.0;
		vec2 id = floor(g) + floor(v_kind.y * 71.0);
		float small = clamp(max(px.x, px.y) * 1.6 - 0.5, 0.0, 1.0);
		vec3 lit = room_light(hash21(id + 9.0), hash21(id + 3.0)) * step(1.0 - lit_share, hash21(id));
		if (hash21(vec2(id.x, 41.0)) < 0.05) lit = vec3(0.62, 0.55, 0.40);
		// where several windows share a pixel only their average is right
		lit = mix(lit, ROOM_MEAN * lit_share, small);
		c = mix(c, vec3(0.035, 0.045, 0.055), win);
		EMISSION = win * lit * 1.1 * smoothstep(0.15, 0.7, g_night);
	} else if (v_kind.x > 2.5) ROUGHNESS = 1.0;
	ALBEDO = c * (1.0 - 0.3 * g_wetness);
	SPECULAR = 0.3;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0);
}
