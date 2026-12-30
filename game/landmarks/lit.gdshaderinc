// Sunlight for the landmarks: shadow maps, terrain shadow and cloud shadow, with a plain GGX highlight.
// The including shader fills v_sun in vertex() with land_sun().
varying float v_sun;
varying vec3 v_bounce;       // light from sunlit ground around, as a share of full sun
float land_sun(vec3 p) { return sun_visibility(p) * cloud_shadow(p); }
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 rad = LIGHT_COLOR / PI * ATTENUATION * nl * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0);
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR / PI * v_sun * v_bounce * max(g_sun_dir.y, 0.0);
	vec3 h = normalize(LIGHT + VIEW), f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	float nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.05), a = ROUGHNESS * ROUGHNESS, a2 = max(a * a, 0.0008);
	float den = nh * nh * (a2 - 1.0) + 1.0, k = a * 0.5 + 0.01;
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	DIFFUSE_LIGHT += rad * (1.0 - METALLIC);
	SPECULAR_LIGHT += rad * SPECULAR_AMOUNT * f * a2 / (den * den) * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
}
