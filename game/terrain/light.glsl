#[compute]
#version 450
// All terrain light maps. mode 0: start of the sun sweep, 1: double its reach, 2: write g_sun_vis,
// 3: sky occlusion for some directions, 4: slopes from the height map, 5: next smaller slope mip.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src_a;
layout(set = 0, binding = 1) uniform sampler2D src_b;
layout(set = 0, binding = 2) uniform sampler2D src_c;
layout(set = 0, binding = 3) uniform writeonly image2D dst;
layout(push_constant) uniform P {
	vec2 dir;       // unit vector towards the sun on the map
	vec2 tans;      // tangent of the sun's upper and lower edge
	float reach;    // metres
	float size;     // world size, metres
	int mode;
	int step;
} p;

float H(vec2 uv) { return textureLod(src_a, uv, 0.0).r; }

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(dst);
	if (any(greaterThanEqual(px, sz))) return;
	vec2 uv = (vec2(px) + 0.5) / vec2(sz);
	vec4 o = vec4(0.0);
	if (p.mode <= 1) {
		// Highest shadow edge over this texel: S(x) = max over t of H(x + t) - t * tan. Doubling the reach each pass
		// covers the whole world in 11 passes, one ray per texel, without gaps.
		vec2 q = uv + p.dir * p.reach / p.size;
		bool inside = all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)));
		if (p.mode == 0) {
			o.xy = inside ? vec2(H(q)) - p.reach * p.tans : vec2(-1e4);
		} else {
			o.xy = textureLod(src_a, uv, 0.0).xy;
			if (inside) o.xy = max(o.xy, textureLod(src_a, q, 0.0).xy - p.reach * p.tans);
		}
	} else if (p.mode == 2) {
		vec4 sky = textureLod(src_c, uv, 0.0);
		o = vec4(clamp(vec2(H(uv)) - textureLod(src_b, uv, 0.0).xy, -4000.0, 4000.0), sky.xy);
	} else if (p.mode == 3) {
		// Horizon angles in 3 of 12 directions per call, summed up in src_b.
		vec4 old = p.step == 0 ? vec4(0.0) : textureLod(src_b, uv, 0.0);
		float h0 = H(uv) + 1.0, sum = 0.0;
		for (int i = 0; i < 3; i++) {
			float a = (float(p.step + i * 4) + 0.5) / 12.0 * 6.2831853;
			vec2 d = vec2(cos(a), sin(a)) / p.size;
			float best = 0.0, r = 14.0;
			for (int k = 0; k < 13; k++) {
				best = max(best, (H(uv + d * r) - h0) / r);
				r *= 1.62;
			}
			sum += 1.0 / (1.0 + best * best);
		}
		o.x = old.x + sum / 12.0;
		o.y = old.y;
		if (p.step == 0) {
			float s = 0.0, l = 0.0;
			for (int i = 0; i < 8; i++) {
				vec2 d = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) / p.size;
				s += H(uv + d * 30.0); l += H(uv + d * 140.0);
			}
			o.y = clamp(0.5 + (s / 8.0 - H(uv)) / 16.0 + (l / 8.0 - H(uv)) / 120.0, 0.0, 1.0);
		}
	} else if (p.mode == 4) {
		vec2 e = 1.0 / vec2(sz);
		float m = 2.0 * p.size / float(sz.x);
		o.xy = vec2(H(uv + vec2(e.x, 0.0)) - H(uv - vec2(e.x, 0.0)), H(uv + vec2(0.0, e.y)) - H(uv - vec2(0.0, e.y))) / m;
	} else {
		o = textureLod(src_a, uv, 0.0);
	}
	imageStore(dst, px, o);
}
