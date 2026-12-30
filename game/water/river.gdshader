shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, skip_vertex_transform, fog_disabled;
#define RIVER
#include "water_common.gdshaderinc"
#include "water_surface.gdshaderinc"
// Rivers. UV = steepness and -1..1 across, UV2 = flow in m/s, COLOR = colour of the water and how silty it is,
// CUSTOM0 = metres along, bend (+ turns towards +across), half width, fade at lakes. CUSTOM1.rgb = colour of gravel and sand.
// The map only knows a plain trough. Bars, pools and riffles are made here and lie in the plane of the water.
varying vec3 wpos;
varying vec4 v_run;
varying vec3 v_bar;
varying vec3 v_open;
varying vec4 v_tint;

void vertex() {
	v_open = open_sky();
	wpos = VERTEX;
	v_run = CUSTOM0;
	v_bar = CUSTOM1.rgb;
	v_tint = COLOR;
	VERTEX = pull((VIEW_MATRIX * vec4(wpos, 1.0)).xyz);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float hw = v_run.z, s = UV.y, along = v_run.x, fall = UV.x, bend = clamp(v_run.y, -1.0, 1.0);
	float truth = wpos.y - world_height(wpos.xz);
	float edge = clamp(truth / max(fwidth(truth), 0.10), 0.0, 1.0) * smoothstep(0.08, 0.5, wpos.y) * v_run.w;
	if (edge < 0.02) discard;
	float dist = distance(cam, wpos), speed = max(length(UV2), 0.3);
	vec2 u = UV2 / speed;
	vec2 rc = vec2(s * hw, along);     // ribbon coordinates in metres
	float steep = smoothstep(0.025, 0.08, fall);

	// ---- the bed
	float n1 = texture(foam_tex, wpos.xz / (hw * 13.0)).g - 0.5, n2 = texture(foam_tex, wpos.zx / (hw * 3.7) + 0.31).g - 0.5, n3 = texture(foam_tex, wpos.xz / 9.0).g - 0.5;
	float phase = along / (hw * 13.0) + n1 * 0.9;
	float pool = 0.5 + 0.5 * sin(phase * 6.2832);
	float deep = mix(0.55, 2.7, pool) * mix(1.0, 0.7, steep);
	float narrow = 1.0 - (0.02 + 0.50 * (1.0 - pool) * smoothstep(-0.35, 0.35, n1 + n2 * 0.4)) * (1.0 - steep) - 0.42 * steep * (0.75 + n1 + 0.8 * n2);
	float side = s * sign(bend), turn = smoothstep(0.08, 0.7, abs(bend));
	// A torrent swings from side to side in its bed of gravel.
	float swing = steep * 0.26 * (sin(along / 61.0 + n1 * 5.0) + 0.5 * sin(along / 23.0));
	float x = abs(s + n2 * 0.10 + swing) / narrow;
	float d = deep * (1.0 - x * x * x);
	d *= 1.0 + 0.5 * turn * smoothstep(0.1, -0.7, side);                                  // the current digs at the outer bank
	d -= turn * smoothstep(0.05, 0.95, side + n2 * 0.35) * (deep + 0.75) * (1.0 - steep);    // and drops its gravel at the inner one
	float isle = smoothstep(0.24, 0.40, n1 + 0.30 * (1.0 - pool) - 0.12) * smoothstep(0.75, 0.2, abs(s + n2 * 0.5));
	d -= isle * (deep + 0.45) * (1.0 - steep) * (1.0 - turn);
	d += n2 * 0.55 * (1.0 - 0.5 * steep) + n3 * 0.10;
	// Boulders break the water of the steep reaches.
	float stone = steep * smoothstep(0.70, 0.86, texture(foam_tex, rc * vec2(0.034, 0.026)).a * 0.62 + 0.40 * (n3 + 0.5) + 0.12 * x);
	d -= stone * 2.2;
	d = min(d, truth * 2.5 + 0.05);

	Light L = light_with(wpos, v_open);
	vec3 lit = L.sun * max(g_sun_dir.y, 0.0) + L.sky;
	float cob = texture(foam_tex, wpos.xz * 0.23).a, cob2 = texture(foam_tex, wpos.xz * 0.045 + 0.2).r;
	vec3 gravel = v_bar * (0.72 + 0.32 * cob + 0.25 * (cob2 - 0.5) + 0.5 * n2);
	float aa = max(fwidth(d), 0.03);
	float wet = smoothstep(-aa, aa, d);
	float dry = smoothstep(0.03, 0.22, -d);
	// High parts of a bar are grown over: let the ground of the map show.
	float grown = smoothstep(0.18, 0.55, -d + n3 * 0.35 + n2 * 0.3) * 0.9 * (1.0 - stone);
	gravel = mix(gravel, v_bar * 0.55 * (0.6 + cob), stone);
	vec3 bar = gravel * mix(0.42, 1.0, dry) * lit;
	if (wet < 0.01) {
		ALBEDO = veil(bar, SCREEN_UV, cam, wpos);
		ALPHA = edge * (1.0 - grown);
	} else {
		// ---- the surface: ripples drawn out along the current, two phases that take turns
		d = max(d, 0.0);
		float riffle = max(steep, smoothstep(0.75, 0.15, d) * smoothstep(0.6, 0.1, pool) * 0.8);
		float t = wave_time * 0.35, a = fract(t), b = fract(t + 0.5), w = abs(a * 2.0 - 1.0), carry = speed / 0.35;
		vec2 p1 = rc - vec2(0.0, (a - 0.5) * carry), p2 = rc + vec2(5.3, 17.1) - vec2(0.0, (b - 0.5) * carry);
		const vec2 LONG = vec2(1.0, 0.45);
		vec3 g1 = mix(texture(grad_tex, vec3(p1 * LONG / LEN.z, 2.0)).xyz, texture(grad_tex, vec3(p2 * LONG / LEN.z, 2.0)).xyz, w);
		vec3 g2 = texture(grad_tex, vec3((rc - vec2(0.0, wave_time * 0.6)) * vec2(1.0, 0.3) / 47.0, 1.0)).xyz;
		// Eddies and boils: calm and lively patches beside each other.
		float stir = texture(foam_tex, vec2(rc.x / 46.0, (rc.y - wave_time * 0.9) / 150.0)).g;
		float rough = mix(0.10, 0.42, stir * stir) + 0.55 * riffle + 1.5 * steep;
		vec2 local = (g1.xy * LONG + g2.xy * 0.45) * rough;
		vec2 slope = vec2(-u.y, u.x) * local.x + u * local.y;
		int li = clamp(int(textureQueryLod(grad_tex, rc / LEN.z).x), 0, 8);
		float mss = 0.00025 + (slope_var[li].z * 0.6 + slope_var[clamp(li - 2, 0, 8)].y * 0.2) * rough * rough;

		// ---- foam: riffles, rapids, the seam of the outer bank, things that stand in the water
		float lane = turn * smoothstep(0.35, 0.0, abs(-side - 0.62 + n2 * 0.2)) * 0.30;
		float step_ = texture(foam_tex, vec2(rc.x / 90.0, along / 60.0)).g;     // steps and pools: white water comes in stretches
		// Standing waves: the water rushes through them, they stay in place. White on their lower side.
		float roll = along / 6.5 + rc.x * rc.x / 160.0 + n3 * 4.0 + n2 * 5.0, comb = 0.5 + 0.5 * sin(roll), back = 0.5 + 0.5 * sin(roll - 1.1);
		float cover = max(max(lane, riffle * (0.18 + 0.4 * back * back)), steep * (0.10 + 1.0 * back * back) * mix(0.3, 1.0, smoothstep(0.3, 0.7, step_)) * mix(0.75, 1.2, smoothstep(0.06, 0.25, fall)));
		slope += u * cos(roll) * 0.30 * max(steep, riffle * 0.35) * (1.0 - smoothstep(250.0, 900.0, dist));
		cover = clamp(cover, 0.0, 1.0);
		cover = max(cover, (1.0 - smoothstep(0.0, 0.12, d)) * (0.15 + 0.35 * riffle));
		float a1 = texture(foam_tex, vec2(p1.x * 0.075, p1.y * 0.022)).r, a2 = texture(foam_tex, vec2(p2.x * 0.075, p2.y * 0.022)).r, big = texture(foam_tex, vec2(rc.x * 0.031 + 0.4, (rc.y - wave_time * 2.0) * 0.007)).g;
		float lace = mix(a1, a2, w) * 0.65 + big * 0.35;
		if (dist < 700.0) {
			float ed = (eye_depth(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z) * dist / -VERTEX.z;
			cover = max(cover, smoothstep(1.3, 0.2, ed) * step(1.0, truth) * 0.85 * clamp(speed * 0.4, 0.0, 1.0));
		}
		float f = cover * mix(smoothstep(1.0 - cover, 1.2 - cover * 0.6, lace), cover * 0.7, smoothstep(500.0, 2500.0, dist)) * 0.85;

		vec3 bed = bar * (0.8 + 0.4 * cob2);
		float silt = v_tint.a;
		vec3 absorb = mix(vec3(0.80, 0.55, 0.95), vec3(3.2, 3.0, 3.4), silt) * (1.0 - v_tint.rgb * 1.2);
		vec3 c = shade_water(wpos, cam, slope, mss, d, f, bed, absorb, v_tint.rgb, v_open, SCREEN_UV, FRAGCOORD.xy, VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		ALBEDO = mix(veil(bar, SCREEN_UV, cam, wpos), c, wet);
		ALPHA = edge;
	}
}
