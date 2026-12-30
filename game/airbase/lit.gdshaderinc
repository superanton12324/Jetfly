// Sunlight for the base: shadow maps, terrain shadow and cloud shadow, with a plain GGX highlight.
// The including shader fills v_sun in vertex() with base_sun().
varying float v_sun;
float base_sun(vec3 p) { return sun_visibility(p) * cloud_shadow(p); }
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0), reach = ATTENUATION * nl;
	if (reach > 0.0002) {
		vec3 rad = LIGHT_COLOR / PI * reach * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0);
		DIFFUSE_LIGHT += rad * (1.0 - METALLIC);
		// Floodlights leave no visible highlight on dry paving.
		if (LIGHT_IS_DIRECTIONAL || ROUGHNESS < 0.55) {
			vec3 h = normalize(LIGHT + VIEW), f0 = mix(vec3(0.04), ALBEDO, METALLIC);
			float nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.05), a = ROUGHNESS * ROUGHNESS, a2 = max(a * a, 0.0008);
			float den = nh * nh * (a2 - 1.0) + 1.0, k = a * 0.5 + 0.01;
			vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
			SPECULAR_LIGHT += rad * SPECULAR_AMOUNT * f * a2 / (den * den) * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
		}
	}
}
