// Written by fragment(): how much sun, how much light thrown back by sunlit streets and walls.
varying float v_sun;
varying float v_back;
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float s = LIGHT_IS_DIRECTIONAL ? v_sun : 1.0;
	vec3 e = LIGHT_COLOR * ATTENUATION * nl * s;
	DIFFUSE_LIGHT += e / PI * (1.0 - METALLIC);
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR / PI * v_far * v_back * max(g_sun_dir.y, 0.0);
	vec3 h = normalize(LIGHT + VIEW), f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 0.03), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02), a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0;
	float g = min(0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-3) * a2 / (PI * d * d), 60.0);
	SPECULAR_LIGHT += e * SPECULAR_AMOUNT * g * (f0 + (1.0 - f0) * pow(1.0 - lh, 5.0));
}
