shader_type spatial;
// Every lamp on the field as one sprite that never gets smaller than about a pixel, so it is steady from far away.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://core/world.gdshaderinc"
global uniform float g_night;
varying vec3 v_col;
varying float v_core;

float lobe(vec3 to_cam, vec2 dir, float tight) { return pow(max(dot(normalize(to_cam.xz + 1e-3), dir), 0.0), tight); }

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz, to = CAMERA_POSITION_WORLD - c;
	float d = length(to), px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	int kind = int(INSTANCE_CUSTOM.x * 32.0 + 0.5);
	float ph = INSTANCE_CUSTOM.y;
	vec2 dir = INSTANCE_CUSTOM.zw * 2.0 - 1.0;
	float r = 0.10, day = 0.12, b = 1.0;   // lamp radius, strength by day, strength
	vec3 col = vec3(1.0, 0.80, 0.55);
	float up = to.y / max(d, 1.0);
	if (kind == 0) { r = 0.11; day = 0.16; }
	else if (kind == 1) { col = vec3(0.10, 1.0, 0.42); b = lobe(to, dir, 1.0) * 1.3; day = 0.3; }
	else if (kind == 2) { col = vec3(1.0, 0.05, 0.02); b = lobe(to, dir, 1.0) * 1.2; day = 0.25; }
	else if (kind == 3) { r = 0.05; b = 0.45; day = 0.06; float z = abs(c.z) ; if (z > (c.x < -200.0 ? 900.0 : 1200.0) && to.z * c.z < 0.0) col = vec3(1.0, 0.06, 0.03); }
	else if (kind == 12) { r = 0.05; b = 0.55 * lobe(to, dir, 2.0); day = 0.08; }
	else if (kind == 4) { r = 0.13; b = 1.5 * lobe(to, dir, 3.0); day = 0.7; }
	else if (kind == 5) { r = 0.22; col = vec3(0.80, 0.90, 1.0); float t = fract(g_time * 0.9) * 1.25 - (1.0 - ph); b = 9.0 * lobe(to, dir, 2.0) * smoothstep(0.045, 0.0, abs(t)); day = 0.6; }
	else if (kind == 6) {
		float a = degrees(atan(to.y, length(to.xz)));
		col = mix(vec3(1.0, 0.03, 0.015), vec3(1.0, 0.93, 0.82), smoothstep(-0.03, 0.03, a - (3.5 - ph * 4.0 * 0.333)));
		r = 0.20; b = 2.6 * lobe(to, dir, 4.0) * smoothstep(-0.2, 0.3, a); day = 1.0;
	}
	else if (kind == 7) { r = 0.07; col = vec3(0.03, 0.12, 1.0); b = 0.9; day = 0.05; }
	else if (kind == 8) { r = 0.55; col = vec3(1.0, 0.88, 0.70); b = 1.6 * (0.35 + 0.65 * lobe(to, dir, 1.0)); day = 0.0; }
	else if (kind == 9) { r = 0.16; col = vec3(1.0, 0.04, 0.02); b = 0.9 + 0.5 * sin(g_time * 3.0); day = 0.1; }
	else if (kind == 10) {
		float a = g_time * 1.05; r = 0.4;
		vec2 s = vec2(cos(a), sin(a)); float q = dot(normalize(to.xz), s);
		col = q > 0.0 ? vec3(1.0, 0.95, 0.85) : vec3(0.1, 1.0, 0.45); b = 0.2 + 12.0 * pow(abs(q), 220.0); day = 0.15;
	}
	else if (kind == 11) { r = 0.17; col = vec3(1.0, 0.70, 0.38); b = 0.9; day = 0.0; }
	// Switched on well before it is dark.
	b *= mix(day, 1.0, max(g_night, 0.6 * smoothstep(0.14, 0.02, g_sun_dir.y)));
	// A lamp smaller than a pixel keeps its pixel and loses strength slowly, as the eye sees it.
	float core = max(r, px * 1.05);
	b *= pow(min(1.0, 700.0 / max(d, 1.0)), 0.4) * smoothstep(26000.0, 9000.0, d);
	float halo = core * (2.6 + 8.0 * clamp(b * 0.4, 0.0, 1.0) * g_night) + px * 1.0;
	v_core = core / halo;
	v_col = col * b * 7.0;
	vec3 w = c + normalize(to) * min(0.35, d * 0.3);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.xy += VERTEX.xy * halo;
	VERTEX = v.xyz;
	POSITION = b < 0.004 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float q = r / v_core;
	float i = exp(-q * q * 0.9) + 0.07 * exp(-r * 3.5) * (1.0 - r);
	ALBEDO = v_col * i * step(r, 1.0);
}
