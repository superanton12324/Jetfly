shader_type canvas_item;
render_mode unshaded;
// Draws all lines and rings of the HUD from one MultiMesh. INSTANCE_CUSTOM = end points (or centre and radius).
// Instance colour alpha = kind * 1000 + width in tenths + opacity. Kind: 0 line, 1 ring, 2 dashed line.
#include "res://ui/hud/behind.gdshaderinc"
uniform float halo = 0.0;      // 1 = dark edge pass, 0 = the line itself
uniform float px = 1.0;        // screen pixels per canvas unit
uniform vec4 clip = vec4(0.0); // centre, radius, softness; radius 0 = no clipping
varying vec2 v_p;
varying flat vec4 v_a;         // kind, half width, half length or radius, opacity
varying vec2 v_c;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float e = COLOR.a;
	float kind = floor(e / 1000.0);
	e -= kind * 1000.0;
	float hw = floor(e) * 0.05;
	float pad = mix(1.0, 4.2, halo);
	v_a = vec4(kind, hw, 0.0, fract(e) * 1.01);
	if (kind == 1.0) {
		v_a.z = c.z;
		v_p = VERTEX * (c.z + hw + pad);
		VERTEX = c.xy + v_p;
	} else {
		vec2 d = c.zw - c.xy;
		float l = max(length(d), 0.0001);
		d /= l;
		v_a.z = 0.5 * l;
		v_p = VERTEX * vec2(0.5 * l + hw + pad, hw + pad);
		VERTEX = 0.5 * (c.xy + c.zw) + d * v_p.x + vec2(-d.y, d.x) * v_p.y;
	}
	v_c = VERTEX;
}
void fragment() {
	float d;
	if (v_a.x == 1.0) {
		d = abs(length(v_p) - v_a.z) - v_a.y;
	} else {
		vec2 q = v_p;
		float l = v_a.z;
		if (v_a.x == 2.0) {
			// Whole dashes only, so both ends are solid.
			float n = max(1.0, floor(l * 2.0 / 13.0));
			float step_ = 2.0 * l / (n + 0.6);
			q.x = mod(clamp(q.x + l, 0.0, (n + 0.6) * step_ - 0.001), step_) - step_ * 0.3;
			l = step_ * 0.3;
		}
		if (v_a.y > 2.0) {
			vec2 b = abs(q) - vec2(l, v_a.y);
			d = max(b.x, b.y);
		} else {
			d = length(vec2(max(abs(q.x) - l, 0.0), q.y)) - v_a.y;
		}
	}
	float a;
	if (halo > 0.5) {
		// over a bright picture the edge is darker
		float b = behind(SCREEN_UV, SCREEN_PIXEL_SIZE);
		a = mix(0.40, 0.66, b) * (1.0 - smoothstep(-0.5, mix(3.0, 3.8, b), d));
	} else {
		a = clamp(0.5 - d * px, 0.0, 1.0);
	}
	if (clip.z > 0.0) a *= 1.0 - smoothstep(clip.z - clip.w, clip.z, distance(v_c, clip.xy));
	COLOR = vec4(halo > 0.5 ? vec3(0.02, 0.03, 0.035) : COLOR.rgb, a * v_a.w);
}
