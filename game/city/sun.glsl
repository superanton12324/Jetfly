#[compute]
#version 450
// Shadow height of the city. mode 0: tops one texel towards the sun, 1: double the reach.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1, rg16f) uniform writeonly image2D dst;
layout(push_constant) uniform P { vec2 dir; vec2 tans; float reach; int mode; vec2 size; } p;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(dst);
	if (any(greaterThanEqual(px, sz))) return;
	vec2 uv = (vec2(px) + 0.5) / vec2(sz), q = uv + p.dir * p.reach / p.size, o; bool inside = all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)));
	if (p.mode == 0) o = inside ? vec2(textureLod(src, q, 0.0).r) - p.reach * p.tans : vec2(-1000.0);
	else { o = textureLod(src, uv, 0.0).rg; if (inside) o = max(o, textureLod(src, q, 0.0).rg - p.reach * p.tans); }
	imageStore(dst, px, vec4(o, 0.0, 0.0));
}
