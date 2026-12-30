#[compute]
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2DArray src;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2DArray dst;
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	ivec2 q = id.xy * 2;
	imageStore(dst, id, 0.25 * (imageLoad(src, ivec3(q, id.z)) + imageLoad(src, ivec3(q + ivec2(1, 0), id.z))
		+ imageLoad(src, ivec3(q + ivec2(0, 1), id.z)) + imageLoad(src, ivec3(q + ivec2(1, 1), id.z))));
}
