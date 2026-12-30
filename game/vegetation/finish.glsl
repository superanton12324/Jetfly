#[compute]
#version 450
// Turns the counters into draw commands (5 numbers per surface; the second is the instance count, the fifth the first instance).
layout(local_size_x = 1) in;
layout(set = 0, binding = 0, std430) restrict buffer Counts { uint count[128]; };
layout(set = 0, binding = 1, std430) restrict readonly buffer Limits { uvec4 limit[128]; };   // capacity, first instance
layout(set = 0, binding = 2, std430) restrict buffer A { uint main_cmd[]; };
layout(set = 0, binding = 3, std430) restrict buffer B { uint shadow_cmd[]; };
layout(push_constant) uniform PC { ivec4 n; } pc;   // surfaces of the main mesh, list of the shadow, grass list
void main() {
	for (int i = 0; i < pc.n.x; i++) {
		int l = i == pc.n.x - 1 ? pc.n.z : i;
		main_cmd[i * 5 + 1] = min(count[l], limit[l].x); main_cmd[i * 5 + 4] = limit[l].y;
	}
	shadow_cmd[1] = min(count[pc.n.y], limit[pc.n.y].x); shadow_cmd[4] = 0u;
}
