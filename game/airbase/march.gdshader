shader_type spatial;
// prop.gdshader with legs and arms that swing: people who march or run. INSTANCE_CUSTOM: x phase of the step, y how far the legs swing.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://airbase/lit.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 v_obj;
varying vec3 v_n;
varying vec4 v_c;
varying vec4 v_m;
instance uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	float side = sign(VERTEX.x), swing = sin(INSTANCE_CUSTOM.x * TAU) * side * INSTANCE_CUSTOM.y;
	if (VERTEX.y < 0.87) VERTEX.yz = vec2(0.87, 0.0) + mat2(vec2(cos(swing), sin(swing)), vec2(-sin(swing), cos(swing))) * (VERTEX.yz - vec2(0.87, 0.0));
	else if (abs(VERTEX.x) > 0.185 && VERTEX.y < 1.45) { float q = -swing * 0.9; VERTEX.yz = vec2(1.42, 0.0) + mat2(vec2(cos(q), sin(q)), vec2(-sin(q), cos(q))) * (VERTEX.yz - vec2(1.42, 0.0)); }
	VERTEX.y += 0.03 * abs(cos(INSTANCE_CUSTOM.x * TAU));
	v_obj = VERTEX; v_n = NORMAL; v_c = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	v_sun = base_sun(o + vec3(0.0, 1.0, 0.0));
	// White car paint (marked by lamp value 0.5) gets a colour of its own for each instance.
	float h = fract(sin(dot(floor(o.xz * 2.0), vec2(12.99, 78.23))) * 4375.5);
	v_m = vec4(UV, UV2.x, h);
	if (abs(UV2.x - 0.5) < 0.1) {
		vec3 k = h < 0.3 ? vec3(0.42, 0.43, 0.44) : (h < 0.5 ? vec3(0.035, 0.037, 0.042) : (h < 0.65 ? vec3(0.16, 0.17, 0.18) : (h < 0.78 ? vec3(0.05, 0.085, 0.15) : (h < 0.9 ? vec3(0.17, 0.035, 0.03) : vec3(0.10, 0.12, 0.085)))));
		v_c.rgb = k;
	}
}

void fragment() {
	vec3 w = abs(v_n); w /= w.x + w.y + w.z;
	vec4 a = texture(noise_tex, v_obj.zy * 0.21) * w.x + texture(noise_tex, v_obj.xz * 0.21) * w.y + texture(noise_tex, v_obj.xy * 0.21) * w.z;
	vec4 b = texture(noise_tex, v_obj.zy * 1.3) * w.x + texture(noise_tex, v_obj.xz * 1.3) * w.y + texture(noise_tex, v_obj.xy * 1.3) * w.z;
	float dirt = smoothstep(0.42, 0.75, a.b * 0.6 + b.b * 0.4 + 0.25 * (1.0 - v_c.a));
	vec3 col = v_c.rgb * tint.rgb * (0.86 + 0.28 * a.r) * (0.93 + 0.14 * b.b);
	col = mix(col, col * 0.45 + vec3(0.012, 0.010, 0.007), dirt * 0.45 * step(0.12, v_m.x));
	float wet = g_wetness * smoothstep(0.2, 0.8, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = col * (1.0 - 0.3 * wet);
	ROUGHNESS = mix(clamp(v_m.x + (b.b - 0.5) * 0.18 + dirt * 0.12, 0.04, 1.0), 0.12, wet * 0.7);
	METALLIC = v_m.y;
	AO = v_c.a;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = v_c.rgb * step(0.8, v_m.z) * 4.0 * g_night;
}
