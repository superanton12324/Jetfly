shader_type spatial;
// Exhaust nozzle: the petals swing by one angle, and the inside glows with heat.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
instance uniform float open = 0.0;        // radius change at the exit, metres
instance uniform float heat = 0.0;        // 0..1 glow of the inner petals
uniform float hinge = 13.885;
varying vec3 pos;

void vertex() {
	float t = clamp((VERTEX.z - hinge) / 0.915, 0.0, 1.1);
	float r = length(VERTEX.xy);
	VERTEX.xy *= (r + open * t) / max(r, 0.001);
	NORMAL = normalize(NORMAL - vec3(0.0, 0.0, open * 1.1 * dot(NORMAL.xy, VERTEX.xy) / max(r, 0.001)));
	pos = VERTEX;
}

void fragment() {
	vec4 a = texture(albedo_tex, UV) * tint;
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = a.rgb;
	AO = orm.r; ROUGHNESS = orm.g; METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 n = (inverse(MODEL_MATRIX) * vec4((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, 0.0)).xyz;
	float inside = smoothstep(0.1, 0.6, -dot(normalize(n.xy + 1e-5), normalize(pos.xy)));
	float depth = clamp((14.8 - pos.z) / 0.9, 0.0, 1.0);
	EMISSION = vec3(1.0, 0.22, 0.045) * inside * heat * heat * mix(0.25, 5.0, depth * depth) * (0.6 + 0.4 * a.g * 3.0);
}
