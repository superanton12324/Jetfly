#[compute]
#version 450
// Moves the spectrum in time and packs eight real fields into four complex ones.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray h0_img;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray f_img;
layout(push_constant, std430) uniform P { vec4 len; float time; float a, b, c; } p;
const float TAU = 6.2831853;
vec2 mul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 im(vec2 a) { return vec2(-a.y, a.x); }
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	int N = int(p.len.w);
	vec2 n = vec2(id.x < N / 2 ? id.x : id.x - N, id.y < N / 2 ? id.y : id.y - N);
	vec2 k = n * TAU / p.len[id.z];
	float kl = max(length(k), 1e-5);
	const float w0 = TAU / 3600.0;  // whole periods per hour, so the clock can wrap
	float w = floor(sqrt(9.81 * kl) / w0) * w0;
	vec4 h0 = imageLoad(h0_img, id);
	float ph = mod(w * p.time, TAU);
	vec2 e = vec2(cos(ph), sin(ph));
	vec2 h = mul(h0.xy, e) + mul(h0.zw, vec2(e.x, -e.y));
	vec2 ih = im(h);
	vec2 u = k / kl;
	vec2 dx = ih * u.x, dz = ih * u.y;         // horizontal displacement
	vec2 dxx = -h * k.x * u.x, dzz = -h * k.y * u.y, dxz = -h * k.x * u.y;
	vec2 sx = ih * k.x, sz = ih * k.y;         // slopes
	imageStore(f_img, ivec3(id.xy, id.z * 2), vec4(dx + im(dz), h + im(dxz)));
	imageStore(f_img, ivec3(id.xy, id.z * 2 + 1), vec4(sx + im(sz), dxx + im(dzz)));
}
