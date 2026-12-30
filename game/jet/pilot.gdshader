shader_type spatial;
// Pilot body: vertex colour R and G say how much a point follows the left and right hand.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec3 hand_left = vec3(0.0);
instance uniform vec3 hand_right = vec3(0.0);

void vertex() {
	VERTEX += hand_left * COLOR.r + hand_right * COLOR.g;
}

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
	AO = orm.r; ROUGHNESS = orm.g; METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
