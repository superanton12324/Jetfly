shader_type spatial;
render_mode cull_disabled;
// Chain-link fence with three strands of barbed wire. UV in metres. Far away the wires become an even dither.
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
#include "res://airbase/lit.gdshaderinc"
void vertex() { v_sun = base_sun((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	vec2 q = UV, w = fwidth(q) + 1e-4; float a = 0.0, fw = max(w.x, w.y);
	float post = 1.0 - smoothstep(0.035, 0.035 + w.x, abs(fract(q.x / 3.0 + 0.5) - 0.5) * 3.0);
	if (q.y < 2.4) {
		vec2 d = vec2(q.x + q.y, q.x - q.y) / 0.085; vec2 l = abs(fract(d) - 0.5) * 0.085;
		float t = max(0.003, 0.0);
		a = max(smoothstep(t + fw, t, 0.0425 - l.x), smoothstep(t + fw, t, 0.0425 - l.y));
		a = mix(a, 0.16, smoothstep(0.02, 0.05, fw));
		a = max(a, 1.0 - smoothstep(0.02, 0.02 + w.y, abs(q.y - 2.36)));
	} else {
		float y = mod(q.y - 2.4, 0.18) - 0.09, barb = step(abs(fract(q.x / 0.15) - 0.5), 0.07) * 0.025;
		a = 1.0 - smoothstep(0.004 + barb, 0.004 + barb + fw, abs(y)); a = mix(a, 0.10, smoothstep(0.02, 0.06, fw));
	}
	a = max(a, post);
	if (a < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)) + g_time * 7.3))) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = vec3(0.20, 0.21, 0.205); METALLIC = 0.4; ROUGHNESS = 0.55;
}
