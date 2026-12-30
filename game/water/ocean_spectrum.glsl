#[compute]
#version 450
// Start spectrum h0(k) and conj(h0(-k)) for each cascade. Runs only when the wind changes.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict writeonly image2DArray h0_img;
layout(push_constant, std430) uniform P {
	vec4 len;      // tile length per cascade, w = N
	vec4 kmax;     // upper wave number per cascade, w = swell height
	vec2 wind;     // m/s
	float fetch;   // m
	float seed;
	vec4 more;     // x = energy of the wind waves, 1.4 is about nature
} p;
const float PI = 3.14159265;
const float G = 9.81;

uvec3 pcg3(uvec3 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return v;
}
vec2 gauss(ivec3 c) {
	vec2 u = (vec2(pcg3(uvec3(c + 512) + uint(p.seed)).xy) + 0.5) / 4294967296.0;
	return sqrt(-2.0 * log(max(u.x, 1e-9))) * vec2(cos(2.0 * PI * u.y), sin(2.0 * PI * u.y));
}
// JONSWAP energy with a directional spread that widens for short waves.
float energy(vec2 k, float klen) {
	float w = sqrt(G * klen), u = max(length(p.wind), 1.0);
	float wp = 22.0 * pow(G * G / (u * p.fetch), 1.0 / 3.0);
	float alpha = 0.076 * pow(u * u / (p.fetch * G), 0.22);
	float sig = w <= wp ? 0.07 : 0.09;
	float r = exp(-(w - wp) * (w - wp) / (2.0 * sig * sig * wp * wp));
	float s = alpha * G * G / pow(w, 5.0) * exp(-1.25 * pow(wp / w, 4.0)) * pow(3.3, r);
	float th = dot(k / klen, normalize(p.wind));
	float q = w / wp;
	float n = mix(2.5, 14.0, exp(-0.35 * max(q - 1.0, 0.0)));
	float d = pow(max(0.5 + 0.5 * th, 0.0), n) * (0.16 * sqrt(n) + 0.12);
	float e = s * d * p.more.x;
	// Long swell in sets from another direction. kmax.w is its significant height.
	vec2 sd = normalize(vec2(p.wind.x - 0.7 * p.wind.y, p.wind.y + 0.7 * p.wind.x));
	float ks = 2.0 * PI / 185.0;
	float sw = exp(-pow((klen - ks) / (0.18 * ks), 2.0)) * pow(max(dot(k / klen, sd), 0.0), 24.0);
	float dwdk = 0.5 * sqrt(G / klen);
	return e * dwdk / klen + p.kmax.w * p.kmax.w / 16.0 * sw / (0.163 * ks * ks);
}
vec2 h0(ivec2 n, int c) {
	float dk = 2.0 * PI / p.len[c];
	vec2 k = vec2(n) * dk;
	float klen = length(k);
	float lo = c == 0 ? 0.0 : p.kmax[c - 1];
	if (klen < max(lo, dk * 0.5) || klen >= p.kmax[c]) return vec2(0.0);
	return gauss(ivec3(n, c)) * 0.5 * sqrt(max(energy(k, klen), 0.0)) * dk * exp(-klen * klen * 0.00004);
}
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	int N = int(p.len.w);
	ivec2 n = ivec2(id.x < N / 2 ? id.x : id.x - N, id.y < N / 2 ? id.y : id.y - N);
	vec2 a = h0(n, id.z), b = h0(-n, id.z);
	imageStore(h0_img, id, vec4(a, b.x, -b.y));
}
