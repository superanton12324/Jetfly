#[compute]
#version 450
// Unpacks the FFT result: displacement, slopes, breaking foam that fades, and curvature.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray f_img;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2DArray disp_img;
layout(rgba16f, set = 0, binding = 2) uniform restrict image2DArray grad_img;
layout(push_constant, std430) uniform P { float choppy; float dt; float foam_bias; float first; } p;
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(f_img, ivec3(id.xy, id.z * 2)), b = imageLoad(f_img, ivec3(id.xy, id.z * 2 + 1));
	float l = p.choppy;
	float jx = 1.0 + l * b.z, jz = 1.0 + l * b.w;
	float J = jx * jz - l * l * a.w * a.w;
	vec2 s = b.xy / max(vec2(jx, jz), 0.35);
	float old = p.first > 0.5 ? 0.0 : imageLoad(grad_img, id).b;
	// The long waves fold only a little, so their limit lies nearer to 1 and is sharper.
	float add = id.z == 0 ? clamp((p.foam_bias + 0.02 - J) * 9.0, 0.0, 1.0) : clamp((p.foam_bias - 0.10 - J) * 3.5, 0.0, 1.0);
	float foam = max(old * exp(-p.dt * 0.55) - p.dt * 0.02, add);
	imageStore(disp_img, id, vec4(l * a.x, a.z, l * a.y, foam));
	imageStore(grad_img, id, vec4(s, foam, b.z + b.w));
}
