#[compute]
#version 450
// One 256-point inverse FFT per row or column, radix 4, all inside one work group.
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2DArray f_img;
layout(push_constant, std430) uniform P { int vertical; int a, b, c; } p;
shared vec4 buf[256];
vec4 cm(vec4 v, vec2 w) { return vec4(v.x * w.x - v.y * w.y, v.x * w.y + v.y * w.x, v.z * w.x - v.w * w.y, v.z * w.y + v.w * w.x); }
vec4 im(vec4 v) { return vec4(-v.y, v.x, -v.w, v.z); }
ivec3 at(uint i) {
	int row = int(gl_WorkGroupID.x), l = int(gl_WorkGroupID.y);
	return p.vertical == 1 ? ivec3(row, int(i), l) : ivec3(int(i), row, l);
}
void main() {
	uint j = gl_LocalInvocationIndex;
	for (uint i = 0u; i < 4u; i++) buf[j + i * 64u] = imageLoad(f_img, at(j + i * 64u));
	barrier();
	for (uint ns = 1u; ns < 256u; ns *= 4u) {
		uint m = j % ns;
		float a = 6.2831853 * float(m) / float(ns * 4u);
		vec4 v0 = buf[j];
		vec4 v1 = cm(buf[j + 64u], vec2(cos(a), sin(a)));
		vec4 v2 = cm(buf[j + 128u], vec2(cos(2.0 * a), sin(2.0 * a)));
		vec4 v3 = cm(buf[j + 192u], vec2(cos(3.0 * a), sin(3.0 * a)));
		barrier();
		vec4 s02 = v0 + v2, d02 = v0 - v2, s13 = v1 + v3, d13 = im(v1 - v3);
		uint o = (j / ns) * ns * 4u + m;
		buf[o] = s02 + s13;
		buf[o + ns] = d02 + d13;
		buf[o + 2u * ns] = s02 - s13;
		buf[o + 3u * ns] = d02 - d13;
		barrier();
	}
	for (uint i = 0u; i < 4u; i++) imageStore(f_img, at(j + i * 64u), buf[j + i * 64u]);
}
