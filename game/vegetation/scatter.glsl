#[compute]
#version 450
// Decides for every cell near the camera what grows there, and writes what can be seen into the draw lists.
// Three passes: trees (8 m cells), small plants and rocks (4 m), ground cover and crops (0.9 m).
// tree_query.gd follows the tree pass on the CPU: change pick_tree and ground_at in both files together.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, std430) restrict writeonly buffer Main { vec4 main_data[]; };
layout(set = 0, binding = 1, std430) restrict writeonly buffer Shadow { vec4 shadow_data[]; };
layout(set = 0, binding = 2, std430) restrict buffer Counts { uint count[128]; };
layout(set = 0, binding = 3, std430) restrict readonly buffer Tiles { ivec2 tiles[]; };
layout(set = 0, binding = 4, std430) restrict readonly buffer Info { vec4 species[48]; vec4 dist; ivec4 first; ivec4 cap; vec4 paved_rect; vec4 no_go[8]; };
layout(set = 0, binding = 5) uniform sampler2D t_height;
layout(set = 0, binding = 6) uniform sampler2D t_water;
layout(set = 0, binding = 7) uniform sampler2D t_ba;
layout(set = 0, binding = 8) uniform sampler2D t_bb;
layout(set = 0, binding = 9) uniform sampler2D t_aux;
layout(set = 0, binding = 10) uniform sampler2D t_noise;
layout(set = 0, binding = 11) uniform sampler2D t_paved;
layout(set = 0, binding = 12) uniform sampler2D t_land_a;
layout(set = 0, binding = 13) uniform sampler2D t_land_b;
layout(push_constant) uniform PC { vec4 cam; vec4 plane[4]; vec4 sun; vec4 pad; ivec4 mode; } pc;  // mode: 0 trees, 1 ground cover, 2 small plants; first tile; tile count
#include "res://terrain/terrain_fields.gdshaderinc"

const float SIZE = 32768.0;
const int N = 38;
const int SPRUCE_A = 0, SPRUCE_B = 1, PINE = 2, OAK = 3, BEECH = 4, BIRCH = 5, MAPLE = 6, OAK_O = 7, BIRCH_G = 8, PALM_A = 9, PALM_B = 10, JUNGLE_A = 11, JUNGLE_B = 12,
	JOSHUA = 13, CACTUS = 14, DEAD = 15, BUSH = 16, SAGE = 17, REED = 18, BOULDER_A = 19, BOULDER_B = 20, SPIRE = 21, OAK_F = 22, SCOTS = 23, WILLOW = 24, POPLAR = 25,
	ALDER = 26, LARCH = 27, EMERGENT = 28, JUNGLE_C = 29, KRUMM = 30, LOG = 31, DRIFT = 32, FRUIT = 33, SAPLING = 34, BEACH = 35, SCREE = 36, SLAB = 37;
// Texture layers of the ground cover.
const int G_FERN = 15, G_GRASS = 16, G_DRY = 17, G_FLOWER_A = 18, G_FLOWER_B = 19, G_HEATHER = 22, G_MAIZE = 23, G_SUN = 24, G_WHEAT = 25, G_YELLOW = 26, G_RUSH = 27, G_MEADOW = 28, G_RAPE = 29, G_BEET = 30, G_HERB = 31;
// Pulls the leaf pictures to the colour the whole tree has from the air (same as the crowns painted on the ground).
const vec3 TONE[N] = vec3[](vec3(1.0, 1.02, 0.95), vec3(1.05, 1.08, 0.9), vec3(1.05, 1.05, 0.9), vec3(1.0, 1.0, 1.0), vec3(1.05, 1.0, 0.9), vec3(0.95, 0.98, 0.9), vec3(0.82, 1.45, 1.5), vec3(0.66, 0.95, 1.5), vec3(0.72, 0.84, 1.5),
	vec3(1.0), vec3(1.0), vec3(1.05), vec3(1.0), vec3(1.0), vec3(1.0), vec3(1.0), vec3(0.95, 0.98, 1.0), vec3(1.0), vec3(1.0), vec3(1.0), vec3(1.0), vec3(1.0),
	vec3(1.05, 1.0, 0.95), vec3(1.0, 1.0, 0.95), vec3(1.0, 1.03, 1.0), vec3(0.78, 0.86, 0.85), vec3(0.72, 0.78, 0.9), vec3(0.38, 0.62, 0.85), vec3(1.05, 1.0, 1.0), vec3(0.98, 0.94, 0.9),
	vec3(0.95, 0.98, 0.9), vec3(1.0), vec3(1.0), vec3(1.15, 1.1, 1.1), vec3(0.9, 0.92, 0.9), vec3(1.15, 1.08, 1.0), vec3(1.0), vec3(1.0));
const vec3 STONE[8] = vec3[](vec3(0.42, 0.40, 0.37), vec3(0.42, 0.41, 0.39), vec3(0.50, 0.38, 0.29), vec3(0.68, 0.34, 0.21), vec3(0.62, 0.59, 0.52), vec3(0.31, 0.30, 0.28), vec3(0.13, 0.115, 0.11), vec3(0.37, 0.355, 0.33));

uint pcg(uint v) { uint s = v * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
float next(inout uint s) { s = pcg(s); return float(s >> 8u) / 16777216.0; }
vec2 uv_of(vec2 p) { return p / SIZE + 0.5; }
float height(vec2 p) { return textureLod(t_height, uv_of(p), 0.0).r; }
vec4 nz(vec2 p, float s) { return textureLod(t_noise, p / s, 0.0); }
float band(float x, float a, float b) { return smoothstep(a, b, x); }
bool seen(vec3 p, float r) {
	for (int i = 0; i < 4; i++) if (dot(pc.plane[i].xyz, p) + pc.plane[i].w < -r) return false;
	return true;
}
float pack_tint(vec3 t) { uvec3 u = uvec3(clamp(t, vec3(0.0), vec3(2.5)) * 100.0 + 0.5); return float(u.x + u.y * 256u + u.z * 65536u); }

struct Ground { float h, slope, st0, awet, track, tree, wet, mid, big, fine, grove, grove2, age, clump, gap, level, town, road, road_w, stream, flow; bool clear; vec2 fall; vec4 ba, bb; };
Ground ground_at(vec2 p) {
	Ground g; g.h = height(p);
	vec2 s = vec2(height(p + vec2(8.0, 0.0)) - height(p - vec2(8.0, 0.0)), height(p + vec2(0.0, 8.0)) - height(p - vec2(0.0, 8.0))) / 16.0;
	g.fall = s; g.st0 = length(s);
	// The same noise as terrain.gdshader, so trees stand where the ground is painted as forest.
	const mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec4 n1 = nz(p, 5300.0), n2 = nz(p.yx, 1130.0), n3 = (nz(p, 211.0) + nz(r * p, 211.0 * 1.618) - 1.0) * 0.75 + 0.5, n4 = nz(p.yx, 37.0);
	g.big = (n1.r - 0.5) * 1.3 + (n2.r - 0.5) * 0.9; g.mid = (n2.g - 0.5) * 1.1 + (n3.r - 0.5) * 1.1; g.fine = (n3.a - 0.5) + (n4.a - 0.5) * 0.8;
	g.slope = length(s) * (1.0 + 0.5 * g.mid) + 0.10 * g.fine;
	vec2 uv = uv_of(p), b = uv + (n2.rg - 0.5) * 0.016 + (n3.rg - 0.5) * 0.004;
	g.ba = textureLod(t_ba, b, 0.0); g.bb = textureLod(t_bb, b, 0.0); g.ba *= g.ba; g.bb *= g.bb;
	float k = 1.0 / max(dot(g.ba, vec4(1.0)) + dot(g.bb, vec4(1.0)), 1e-4); g.ba *= k; g.bb *= k;
	vec4 a = textureLod(t_aux, uv + (n3.gr - 0.5) * 0.0010, 0.0);
	g.tree = smoothstep(0.25, 0.62, a.a + 0.35 * g.mid * step(0.02, a.a) + 0.12 * g.fine);
	g.grove = clamp(0.5 + 1.1 * (n3.g - 0.5) + 2.4 * (n2.r - 0.5), 0.0, 1.0); g.grove2 = n2.g * 0.8 + n3.r * 0.4;
	// Stands of one age, small clearings, and groups of single trees.
	g.age = band(n3.b * 0.65 + n2.b * 0.5, 0.38, 0.72); g.gap = band(n3.a * 0.8 + n4.b * 0.25, 0.665, 0.70); g.clump = band(n3.g * 0.7 + n4.g * 0.45, 0.56, 0.72);
	g.level = max(textureLod(t_water, uv, 0.0).r, 0.0);
	vec4 la = textureLod(t_land_a, uv, 0.0), lb = textureLod(t_land_b, uv, 0.0);
	g.road_w = la.g * 16.0; g.road = la.r > 0.98 ? 99.0 : la.r * 64.0 - g.road_w; g.stream = la.b > 0.98 ? 99.0 : la.b * 64.0 - la.a * 16.0;
	g.town = lb.r; g.flow = lb.b; g.clear = lb.a > 0.3;
	for (int i = 0; i < 8; i++) if (distance(p, no_go[i].xy) < no_go[i].z) g.clear = true;
	g.awet = a.r; g.track = n2.r;
	g.wet = max(a.r, lb.g * 1.05 - 0.05);
	return g;
}
// Keep clear: the base and the air in front of both runway ends.
bool keep_clear(vec2 p) {
	vec2 a = abs(p);
	return (a.x < 1800.0 && a.y < 2500.0) || (a.x < 130.0 + 0.13 * max(a.y - 1500.0, 0.0) && a.y < 4600.0);
}
int biome_of(Ground g, float b) {
	float w[8] = float[](g.ba.r, g.ba.g, g.ba.b, g.ba.a, g.bb.r, g.bb.g, g.bb.b, g.bb.a), acc = 0.0;
	for (int i = 0; i < 8; i++) { acc += w[i]; if (b < acc) return i; }
	return 7;
}
float rock_of(Ground g, int bio) {
	const float lo[8] = float[](0.75, 0.62, 0.36, 0.42, 0.55, 0.80, 0.95, 0.62), hi[8] = float[](1.05, 0.90, 0.60, 0.75, 0.85, 1.15, 1.20, 0.90);
	return band(g.slope, lo[bio], hi[bio]);
}
// Fields and hill paddocks: the rules of terrain.gdshader, see terrain/NOTES.md.
float farm_of(Ground g) { return g.ba.r < 0.45 ? 0.0 : smoothstep(0.17, 0.10, g.st0) * smoothstep(0.75, 0.55, g.awet) * smoothstep(-0.22, -0.05, g.big + 0.12) * smoothstep(0.45, 0.75, g.ba.r) * smoothstep(0.10, 0.04, g.town) * (1.0 - g.tree); }
float pad_of(Ground g) { return g.ba.r < 0.45 || g.town > 0.10 ? 0.0 : smoothstep(0.55, 0.40, g.st0) * smoothstep(-0.30, -0.10, g.big) * (1.0 - g.tree); }
bool striped(vec4 f) { return field_hash(f.xy * 91.7).x > 0.62; }
// A plant that was moved onto a line must not end on a road, a lot or in a ditch.
bool blocked(vec2 p, float road) {
	vec4 a = textureLod(t_land_a, uv_of(p), 0.0);
	return (a.r < 0.98 && a.r * 64.0 - a.g * 16.0 < road) || (a.b < 0.98 && a.b * 64.0 - a.a * 16.0 < 0.5) || textureLod(t_land_b, uv_of(p), 0.0).a > 0.3;
}
// Moves a point onto the line that lies z metres inside the edge of its field.
vec2 to_field_line(vec2 p, float at, float z) {
	vec2 d = vec2(field_at(p + vec2(1.5, 0.0)).z, field_at(p + vec2(0.0, 1.5)).z) - at;
	return p + d / max(length(d), 1e-3) * (z - at);
}
vec2 to_road_side(vec2 p, float at, float z) {
	vec2 u = uv_of(p); float e = 6.0 / SIZE;
	vec2 d = vec2(textureLod(t_land_a, u + vec2(e, 0.0), 0.0).r - textureLod(t_land_a, u - vec2(e, 0.0), 0.0).r, textureLod(t_land_a, u + vec2(0.0, e), 0.0).r - textureLod(t_land_a, u - vec2(0.0, e), 0.0).r);
	return p + d / max(length(d), 1e-4) * (z - at);
}
// Open water within some 18 m.
bool by_water(vec2 p, float h) {
	for (int i = 0; i < 4; i++) {
		vec2 q = p + vec2(i == 0 ? 18.0 : (i == 1 ? -18.0 : 0.0), i == 2 ? 18.0 : (i == 3 ? -18.0 : 0.0));
		float l = textureLod(t_water, uv_of(q), 0.0).r;
		if (l > 1.0 && l > height(q) && h < l + 5.0) return true;
	}
	return false;
}

int pick_tree(inout Ground g, inout vec2 p, inout uint seed, out float scale, out vec3 tint) {
	float b = next(seed), a = next(seed), t = next(seed), v = next(seed);
	int bio = biome_of(g, b);
	float rock = rock_of(g, bio), wood = g.tree * (1.0 - rock);
	tint = vec3(1.0); scale = 0.74 + 0.5 * v;
	if (g.clear || g.road < 3.0 || g.stream < 0.8 || g.h < g.level + 0.4) return -1;
	// Gardens and town trees.
	if (g.town > 0.10) {
		wood *= 1.0 - band(g.town, 0.10, 0.25);
		if (t < 0.13 + 0.10 * g.clump && rock < 0.5) {
			scale *= 0.72;
			if (bio == 2 || bio == 3) return t > 0.12 ? -1 : (a < 0.5 ? PALM_B : (a < 0.8 ? OAK_F : CACTUS));
			if (bio == 4 || bio == 6) return a < 0.45 ? PALM_A : (a < 0.75 ? PALM_B : JUNGLE_B);
			if (bio == 1 || bio == 5) return a < 0.4 ? SPRUCE_B : (a < 0.75 ? BIRCH : ALDER);
			if (bio == 7) return a < 0.4 ? MAPLE : (a < 0.7 ? OAK_O : (a < 0.85 ? BIRCH_G : SPRUCE_B));
			return a < 0.35 ? OAK_F : (a < 0.55 ? BIRCH : (a < 0.75 ? BEECH : (a < 0.80 ? POPLAR : (a < 0.9 ? ALDER : SCOTS))));
		}
	}
	// Water draws its own trees, in stretches rather than an even line.
	bool bank = g.stream < 12.0 || (g.wet > 0.35 && g.h < g.level + 40.0 && by_water(p, g.h));
	if (bank && g.slope < 0.6 && t < (bio == 2 ? 0.12 : (bio == 3 ? 0.25 : 0.62)) * (0.25 + 0.75 * band(g.clump + g.mid, 0.0, 0.5))) {
		if (bio == 0) return a < 0.34 ? ALDER : (a < 0.62 ? WILLOW : (a < 0.66 ? POPLAR : (a < 0.88 ? BIRCH : OAK_F)));
		if (bio == 1 || bio == 5) { scale *= 0.8; return a < 0.45 ? ALDER : (a < 0.8 ? BIRCH : SPRUCE_B); }
		if (bio == 2 || bio == 3) { scale *= 0.62; tint = vec3(1.25, 1.12, 0.85); return a < 0.55 ? OAK_F : (a < 0.8 ? POPLAR : WILLOW); }
		if (bio == 7) { if (a < 0.3) tint = vec3(1.7, 1.15, 0.6); return a < 0.3 ? WILLOW : (a < 0.55 ? ALDER : (a < 0.8 ? BIRCH_G : MAPLE)); }
		if (g.h > 4.0) return a < 0.4 ? JUNGLE_C : (a < 0.7 ? PALM_B : JUNGLE_B);
	}
	// Roads lined with trees, for some hundred metres at a time.
	if ((bio == 0 || bio == 7) && g.road < 9.0 && g.road_w > 2.2 && g.grove > 0.52 && wood < 0.5) {
		if (t > 0.80) return -1;
		p = to_road_side(p, g.road, 4.6); g.h = height(p); if (blocked(p, 3.0)) return -1; scale = 0.82 + 0.22 * v;
		if (bio == 7) return g.grove > 0.75 ? BIRCH_G : MAPLE;
		return g.grove2 > 0.74 ? POPLAR : (g.grove > 0.75 ? BIRCH : BEECH);
	}
	// Woods: young at the edge, stands of one age inside, clearings.
	float inside = band(g.tree, 0.12, 0.85);
	float grown = mix(0.62, 1.12, g.age) * mix(0.55, 1.0, inside);
	wood *= 1.0 - 0.9 * g.gap;
	if (bio == 0) {
		if (t < wood * 0.96) {
			scale *= grown;
			if (g.wet > 0.72 && a < 0.7) return a < 0.45 ? ALDER : BIRCH;
			if (g.grove2 > 0.70) return a < 0.5 ? PINE : (a < 0.74 ? SCOTS : (a < 0.88 ? BIRCH : SPRUCE_A));
			if (g.grove < 0.42) return a < 0.62 ? OAK : (a < 0.78 ? BEECH : (a < 0.92 ? BIRCH : SCOTS));
			return a < 0.64 ? BEECH : (a < 0.80 ? OAK : (a < 0.92 ? BIRCH : SPRUCE_A));
		}
		if (farm_of(g) > 0.35) {
			vec4 f = field_at(p);     // hedge trees, rows of poplars, now and then an old oak in the grass
			if (f.z < 8.0) {
				if (f.y <= 0.4 || f.z < 1.0) return -1;
				bool row = fract(f.y * 7.0) > 0.93;
				if (t > (row ? 0.92 : 0.05 + 0.5 * g.clump)) return -1;
				p = to_field_line(p, f.z, 4.4); g.h = height(p); if (blocked(p, 3.0)) return -1;
				if (row) { scale = 0.72 + 0.2 * v; return POPLAR; }
				scale *= 0.9; return a < 0.45 ? OAK_F : (a < 0.6 ? OAK : (a < 0.8 ? BIRCH : (a < 0.9 ? ALDER : BEECH)));
			}
			return f.x > 0.68 && !striped(f) && t > 0.9965 ? OAK_F : -1;
		}
		if (pad_of(g) > 0.3) {      // hill paddocks: trees along the walls and fences
			vec4 f = field_at(p);
			if (f.z < 6.0 && f.y > 0.3) {
				if (t > 0.04 + 0.42 * g.clump) return -1;
				p = to_field_line(p, f.z, 2.2); g.h = height(p); if (blocked(p, 3.0)) return -1;
				scale *= 0.8; return a < 0.4 ? OAK_F : (a < 0.65 ? OAK : (a < 0.85 ? BIRCH : ALDER));
			}
		}
		if (t > 0.996 - 0.075 * g.clump && rock < 0.4) { if (a > 0.5) scale *= 0.7; return a < 0.5 ? OAK_F : (a < 0.66 ? BIRCH : (a < 0.8 ? OAK : (a < 0.92 ? SCOTS : BEECH))); }
		return -1;
	}
	if (bio == 1 || bio == 5) {
		float top = bio == 1 ? smoothstep(1250.0, 1050.0, g.h + 120.0 * g.mid) : smoothstep(720.0, 560.0, g.h);
		wood *= top; scale *= mix(0.42, 1.0, top) * grown;
		if (bio == 5) scale *= 0.88;
		if (t < wood * 0.97) {
			if (a < 0.02 + 0.25 * g.gap) return DEAD;
			if (bio == 1 && g.h < 330.0 && g.grove < 0.5 && a > 0.4) return a < 0.75 ? BEECH : BIRCH;
			if (bio == 1 && a > 0.12 && a < band(g.grove + 0.3 * (1.0 - top), 0.62, 0.80) * 0.85) { tint = mix(vec3(1.0), vec3(1.45, 1.12, 0.9), v); return LARCH; }
			if (g.grove2 > 0.72) return a < 0.45 ? PINE : (a < 0.65 ? SCOTS : SPRUCE_A);
			if (bio == 5 && g.grove > 0.55 && a > 0.35) return BIRCH;
			return a < 0.62 ? SPRUCE_A : SPRUCE_B;
		}
		if (top > 0.5 && rock < 0.3 && t > 0.992 - 0.05 * g.clump) { scale *= 0.8; return a < 0.45 ? SPRUCE_A : (a < 0.7 ? LARCH : (a < 0.9 ? BIRCH : DEAD)); }
		return -1;
	}
	if (bio == 2) {
		if (g.h < 60.0 || rock > 0.5) return -1;
		if (g.h > 210.0 && t < 0.02 + 0.10 * g.clump) return JOSHUA;
		return t > 0.997 - 0.02 * g.flow && g.h > 90.0 ? CACTUS : -1;
	}
	if (bio == 3) {
		if (t < wood * 0.7) { scale *= 0.55; return a < 0.5 ? PINE : (a < 0.8 ? SCOTS : DEAD); }
		if (rock > 0.6) return -1;
		if (t > 0.985 - 0.05 * g.clump) return a < 0.6 ? CACTUS : JOSHUA;
		if (t > 0.9840 - 0.05 * g.clump && g.slope < 0.35) { tint = STONE[3]; scale = 0.7 + 0.9 * v; return SPIRE; }
		return -1;
	}
	if (bio == 4) {
		if (g.h < 2.4) return -1;
		if (g.h < 14.0 && rock < 0.5) return t < 0.06 + 0.22 * g.clump + 0.55 * wood ? (a < 0.62 ? PALM_A : PALM_B) : -1;
		if (t < wood * 0.95) {
			scale *= mix(0.8, 1.15, g.age) * mix(0.65, 1.0, inside);
			if (a < 0.03 * inside) { scale = 0.72 + 0.25 * v; return EMERGENT; }
			return a < 0.15 ? PALM_A : (a < 0.45 ? JUNGLE_A : (a < 0.82 ? JUNGLE_B : JUNGLE_C));
		}
		return t > 0.985 && rock < 0.8 ? PALM_B : -1;
	}
	if (bio == 6) {
		float cone = band(g.h + 260.0 * g.mid, 620.0, 1050.0); wood *= 1.0 - cone;
		if (g.h < 3.5) return -1;
		if (t < wood * 0.96) {
			if (cone > 0.25 && a < cone) { tint = vec3(0.8); scale *= 0.9; return DEAD; }      // killed by ash
			scale *= mix(0.75, 1.18, g.age) * mix(0.62, 1.0, inside);
			if (g.h < 16.0 && a < 0.5) return PALM_A;
			// A mixed roof: fresh yellow-green crowns, bluish ones, now and then a tree in flower.
			tint = fract(a * 37.0) > 0.975 ? vec3(2.2, 1.25, 0.8) : mix(vec3(0.72, 0.82, 0.95), vec3(1.42, 1.22, 0.85), fract(a * 37.0) * fract(a * 37.0));
			if (a < 0.085 * inside * (1.0 - cone)) { scale = 0.74 + 0.3 * v; return EMERGENT; }
			return a < 0.13 ? PALM_B : (a < 0.48 ? JUNGLE_A : (a < 0.78 ? JUNGLE_B : JUNGLE_C));
		}
		return t > 0.992 && cone < 0.1 && rock < 0.6 ? (a < 0.5 ? PALM_B : JUNGLE_B) : -1;
	}
	if (t < wood * 0.97) {
		scale *= grown;
		if (g.grove2 > 0.62 && a < 0.7) return a < 0.36 ? SPRUCE_A : (a < 0.55 ? PINE : SCOTS);
		if (a < 0.015 + 0.15 * g.gap) return DEAD;
		float k = g.grove + (a - 0.5) * 0.55;
		if (k > 0.86) { tint = vec3(2.2, 1.45, 0.85); return LARCH; }
		return k < 0.36 ? MAPLE : (k < 0.62 ? OAK_O : BIRCH_G);
	}
	if (t > 0.994 - 0.04 * g.clump && rock < 0.5) { scale *= 0.75; return a < 0.3 ? MAPLE : (a < 0.55 ? BIRCH_G : (a < 0.8 ? SCOTS : OAK_O)); }
	return -1;
}

// Bushes, young trees, hedges, reeds, rocks, fallen trunks. close: only worth drawing nearby.
int pick_small(inout Ground g, inout vec2 p, inout uint seed, out float scale, out vec3 tint, out bool close) {
	float b = next(seed), a = next(seed), t = next(seed), v = next(seed);
	int bio = biome_of(g, b);
	float rock = rock_of(g, bio), wood = g.tree * (1.0 - rock);
	scale = 0.7 + 0.6 * v; tint = vec3(1.0); close = false;
	if (g.clear || g.road < 1.2 || g.stream < -0.4) return -1;
	bool green = bio != 2 && bio != 3;
	// Shores: reeds stand in the shallows, rushes along ditches.
	if (g.level > 1.0 && g.h < g.level + 0.6) return g.h > g.level - 0.9 && g.slope < 0.4 && t < (green ? 0.85 : 0.4) * band(g.clump + 1.4 * g.mid, -0.15, 0.25) ? REED : -1;
	if (g.stream < 1.6) { scale *= 0.7; return t < (green ? 0.6 : 0.3) ? (a < 0.75 ? REED : BUSH) : -1; }
	if (g.stream < 7.0 && t < 0.22) return a < 0.6 ? BUSH : SAPLING;
	if (g.h < 0.6) return -1;
	if ((bio == 4 || bio == 5 || bio == 6) && g.h < 3.0) {
		if (t < 0.012) { tint = mix(vec3(0.62, 0.57, 0.49), vec3(0.36, 0.31, 0.26), v); return DRIFT; }
		if (bio == 4 || t < 0.97) return -1;
	}
	// Broken rock below cliffs: how steep is it uphill from here?
	float s = length(g.fall);
	if (s > 0.22 && s < 0.9 && bio != 0 && bio != 4) {
		vec2 up = g.fall / s;
		float rise = (height(p + up * 60.0) - height(p + up * 20.0)) / 40.0;
		float fallen = band(rise, 0.85, 1.35) * (1.0 - 0.8 * wood);
		if (t < 0.5 * fallen) {
			tint = STONE[bio];
			if (a < 0.62) { scale = 0.8 + 0.7 * v; return SCREE; }
			scale = 0.35 + 2.6 * v * v * v; return a < 0.75 ? BOULDER_A : (a < 0.87 ? BOULDER_B : SLAB);
		}
	}
	if (g.town > 0.10 && t < 0.16 && green && rock < 0.4) { scale *= 0.7; return bio == 4 || bio == 6 ? BEACH : (a < 0.75 ? BUSH : FRUIT); }
	if (bio == 0) {
		float farm = farm_of(g);
		if (farm > 0.35) {
			vec4 f = field_at(p);
			if (f.z < 7.0) {      // the hedge itself
				if (f.y <= 0.4 || f.z < 1.6 || t > 0.95 - 0.5 * g.gap || g.fine > 0.40) return -1;
				p = to_field_line(p, f.z, 4.3 + 1.0 * (a - 0.5)); g.h = height(p); scale = 0.62 + 0.42 * v;
				if (blocked(p, 1.8)) return -1;
				tint = mix(vec3(0.95, 1.0, 1.0), vec3(1.15, 1.05, 0.9), fract(a * 7.0)); return a < 0.82 ? BUSH : SAPLING;
			}
			// Orchards: rows of fruit trees in some grass fields, more often near farms.
			if (f.x > 0.68 && f.z > 9.0 && !striped(f) && fract(f.y * 91.0) > (g.town > 0.02 ? 0.55 : 0.90)) {
				float c = cos(f.w), k = sin(f.w);
				vec2 cell = floor(p / 4.0), o = (cell + 0.5) * 4.0, q = vec2(c * o.x + k * o.y, -k * o.x + c * o.y), st = vec2(5.7, 6.6), l = (floor(q / st) + 0.5) * st;
				vec2 w = vec2(c * l.x - k * l.y, k * l.x + c * l.y);
				if (floor(w / 4.0) != cell) return -1;
				p = w; g.h = height(p); if (blocked(p, 2.5)) return -1; scale = 0.85 + 0.25 * v; return FRUIT;
			}
			return -1;
		}
		if (pad_of(g) > 0.3) {
			vec4 f = field_at(p);
			if (f.z < 4.0 && f.y > 0.3 && t < 0.75 * band(g.clump + g.mid, -0.1, 0.3)) {
				p = to_field_line(p, f.z, 1.4 + a); g.h = height(p); if (blocked(p, 1.8)) return -1;
				scale = 0.55 + 0.45 * v; return a < 0.8 ? BUSH : SAPLING;
			}
		}
	}
	// Edges of woods: a belt of bushes and young trees. Inside: undergrowth, seen only from close by.
	if (bio != 2) {
		float belt = band(g.tree, 0.02, 0.18) * band(g.tree, 0.75, 0.35) * (1.0 - rock);
		bool conif = bio == 1 || bio == 5 || (bio == 7 && g.grove2 > 0.62) || (bio == 0 && g.grove2 > 0.70);
		float line = bio == 1 ? smoothstep(1250.0, 1100.0, g.h) : (bio == 5 ? smoothstep(720.0, 600.0, g.h) : 1.0);
		if (bio == 4 || bio == 6) {
			if (g.h > 3.5 && t < 0.5 * belt + 0.3 * wood * g.gap) { if (a > 0.8) scale = 0.35 + 0.2 * v; return a < 0.5 ? BEACH : (a < 0.8 ? BUSH : PALM_B); }
		} else if (bio != 3 && line > 0.4) {
			if (t < 0.55 * belt + 0.5 * wood * g.gap) {
				if (conif) { scale = a < 0.6 ? 0.22 + 0.30 * v : 0.6 + 0.45 * v; return a < 0.45 ? SPRUCE_B : (a < 0.6 ? SPRUCE_A : (a < 0.8 ? SAPLING : BUSH)); }
				if (bio == 7) tint = a < 0.5 ? vec3(2.2, 0.75, 0.45) : vec3(2.3, 1.35, 0.5);
				return a < 0.55 ? BUSH : SAPLING;
			}
			if (wood > 0.5) {
				if (t > (g.gap > 0.4 ? 0.90 : 0.988)) return LOG;
				close = true;
				if (t < 0.22) { scale = 0.2 + 0.35 * v; if (conif) return SPRUCE_B; scale = 0.5 + 0.5 * v; if (bio == 7) tint = vec3(2.0, 1.1, 0.5); return a < 0.5 ? BUSH : SAPLING; }
				return -1;
			}
		}
		if (wood > 0.5) return -1;
	}
	if (bio == 0) {
		if (t < 0.10 * g.clump * g.clump && rock < 0.5) return a < 0.75 ? BUSH : SAPLING;
		tint = STONE[0]; if (t > 0.9985 - 0.03 * rock) { scale = 0.3 + 0.7 * v * v; return a < 0.6 ? BOULDER_A : SLAB; }
		return -1;
	}
	if (bio == 1 || bio == 5) {
		float lo = bio == 1 ? 1020.0 : 560.0, e = g.h + 110.0 * g.mid;
		float belt = band(e, lo, lo + 90.0) * band(e, lo + 380.0, lo + 200.0) * (1.0 - rock);
		if (t < 0.34 * belt * (0.3 + 0.7 * g.clump)) { scale = 0.6 + 0.6 * v; return KRUMM; }
		if (t < 0.06 * g.clump && e < lo && rock < 0.3) return BUSH;
		if (t > 0.988 - 0.05 * rock * band(g.slope, 1.3, 0.8) && g.h < 1500.0) { tint = STONE[bio]; scale = 0.35 + 1.9 * v * v * v; return a < 0.4 ? BOULDER_A : (a < 0.7 ? BOULDER_B : SLAB); }
		return -1;
	}
	if (bio == 2) {
		if (g.h < 38.0) return -1;
		tint = STONE[2]; scale = 0.3 + 1.5 * v * v * v;
		if (rock > 0.5) return t < 0.012 ? BOULDER_A : -1;
		if (t > 0.992) return a < 0.4 ? BOULDER_A : (a < 0.7 ? SLAB : BOULDER_B);
		scale = 0.6 + 0.7 * v; tint = mix(vec3(0.95, 0.92, 0.80), vec3(0.75, 0.90, 0.60), a);
		return t < 0.045 + 0.16 * band(g.mid + 0.15, 0.0, 0.3) + 0.35 * band(g.flow, 0.25, 0.6) ? SAGE : -1;
	}
	if (bio == 3) {
		if (rock > 0.6) return -1;
		tint = STONE[3];
		if (t > 0.988 - 0.03 * rock) { scale = 0.35 + 1.9 * v * v * v; return a < 0.35 ? BOULDER_A : (a < 0.65 ? BOULDER_B : SLAB); }
		if (t > 0.965 - 0.10 * wood) { tint = vec3(0.70, 0.76, 0.70); scale = 0.8 + 0.5 * v; return BUSH; }      // juniper
		tint = mix(vec3(1.0, 0.98, 0.95), vec3(0.85, 0.95, 0.65), a);
		return t < 0.12 + 0.20 * g.clump + 0.3 * band(g.flow, 0.25, 0.6) ? SAGE : -1;
	}
	if (bio == 4) {
		if (g.h < 11.0) return rock < 0.6 && t < 0.03 + 0.30 * g.clump ? BEACH : -1;
		if (rock > 0.4) return t < 0.10 * (1.3 - g.slope) ? (a < 0.6 ? BUSH : BEACH) : -1;      // green ledges on the karst
		return t < 0.05 + 0.15 * g.clump ? (a < 0.6 ? BUSH : BEACH) : -1;
	}
	if (bio == 6) {
		if (t > 0.985) { tint = STONE[6]; scale = 0.4 + 1.6 * v * v * v; return a < 0.5 ? BOULDER_A : SLAB; }
		return g.h < 560.0 && rock < 0.6 && t < 0.04 + 0.12 * g.clump ? (a < 0.5 ? BUSH : BEACH) : -1;
	}
	if (t > 0.993 - 0.03 * rock) { tint = STONE[7]; scale = 0.35 + 1.5 * v * v * v; return a < 0.4 ? BOULDER_A : (a < 0.7 ? BOULDER_B : SLAB); }
	tint = vec3(1.7, 1.05, 0.6);
	return t < 0.03 + 0.12 * g.clump && rock < 0.5 ? BUSH : -1;
}

void put(uint list, uint start, uint limit, bool shadow, mat3 m, vec3 p, vec4 custom) {
	uint k = atomicAdd(count[list], 1u);
	if (k >= limit) return;
	k = (start + k) * 4u;
	vec4 r0 = vec4(m[0].x, m[1].x, m[2].x, p.x), r1 = vec4(m[0].y, m[1].y, m[2].y, p.y), r2 = vec4(m[0].z, m[1].z, m[2].z, p.z);
	if (shadow) { shadow_data[k] = r0; shadow_data[k + 1u] = r1; shadow_data[k + 2u] = r2; shadow_data[k + 3u] = custom; }
	else { main_data[k] = r0; main_data[k + 1u] = r1; main_data[k + 2u] = r2; main_data[k + 3u] = custom; }
}
mat3 turned(float yaw, vec3 s) { float c = cos(yaw), k = sin(yaw); return mat3(vec3(c, 0.0, -k) * s.x, vec3(0.0, 1.0, 0.0) * s.y, vec3(k, 0.0, c) * s.z); }

void plants(ivec2 cell, bool small) {
	uint seed = uint(cell.x + 40000) * 73856093u ^ uint(cell.y + 40000) * 19349663u;
	if (small) seed ^= 0x5bd1e995u;
	float w = small ? 4.0 : 8.0;
	vec2 p = (vec2(cell) + 0.5) * w; p.x += (next(seed) - 0.5) * w * 0.86; p.y += (next(seed) - 0.5) * w * 0.86;
	if (max(abs(p.x), abs(p.y)) > SIZE * 0.5 - 60.0) return;
	float flat_d = distance(p, pc.cam.xz), stay = next(seed);
	// Beyond dist.x fewer and fewer remain; the ground turns into a canopy there.
	float reach = small ? pc.pad.y * (0.72 + 0.28 * stay) : mix(dist.x, dist.y, stay * stay);
	if (flat_d > reach) return;
	if (keep_clear(p)) return;
	Ground g = ground_at(p);
	float scale; vec3 tint; bool close = false;
	int sp = small ? pick_small(g, p, seed, scale, tint, close) : pick_tree(g, p, seed, scale, tint);
	if (sp < 0) return;
	if (close) reach = min(reach, 260.0);
	// The ground mesh rounds off sharp crests: stand lower there, and not at all on needles.
	float around = 0.25 * (height(p + vec2(20.0, 0.0)) + height(p - vec2(20.0, 0.0)) + height(p + vec2(0.0, 20.0)) + height(p - vec2(0.0, 20.0)));
	float crest = max(g.h - around, 0.0);
	if (crest > 4.5) return;
	vec4 s = species[sp];
	float yaw = next(seed) * 6.2831853, c0 = next(seed), c1 = next(seed);
	bool is_rock = sp == BOULDER_A || sp == BOULDER_B || sp == SPIRE || sp == SCREE || sp == SLAB;
	bool bare = is_rock || sp == DRIFT || sp == LOG || sp == DEAD;
	vec3 pos = vec3(p.x, g.h - 0.8 * crest - 0.12 - min(g.slope, 1.2) * (sp == SCREE || sp == LOG || sp == DRIFT ? 0.1 : (is_rock ? 0.9 : 0.35)) * scale, p.y);
	vec3 centre = pos + vec3(0.0, s.y * scale, 0.0);
	float r = length(s.xy) * scale;
	float d = distance(centre, pc.cam.xyz);
	float big = clamp(s.y * 2.0 * min(scale, 1.2) / 17.0, is_rock ? 0.30 : 0.12, 1.3);
	reach = min(reach, s.z * dist.w * clamp(scale, 0.6, 1.6));
	if (d > reach) return;
	if (!bare) {
		// Every tree its own green: some yellower, some bluer, whole stands lighter or darker.
		tint *= TONE[sp] * mix(vec3(0.80, 0.90, 0.95), vec3(1.26, 1.08, 0.86), c0) * (0.80 + 0.36 * c1) * (0.98 + 0.35 * g.mid + 0.18 * (g.grove - 0.5));
	} else tint *= 0.82 + 0.36 * c0;
	mat3 m = turned(yaw, scale * (is_rock ? vec3(0.8 + 0.4 * c0, 0.75 + 0.5 * c1, 1.0) : vec3(1.0, 0.90 + 0.24 * c1, 1.0)));
	if (sp == LOG || sp == DRIFT || sp == SCREE) {      // lies along the slope
		vec3 up = normalize(vec3(-g.fall.x, 1.0, -g.fall.y)), x = normalize(m[0] - up * dot(m[0], up));
		m = mat3(x, up, cross(x, up)) * scale;
	}
	float code = pack_tint(tint);
	if (seen(centre, r)) {
		float n0 = dist.z * 0.27 * big, f0 = n0 * 1.35, n1 = dist.z * big, f1 = n1 * 1.3;
		float a = 1.0 - band(d, n0, f0), b = 1.0 - band(d, n1, f1), e = 1.0 - band(d, reach * 0.80, reach);
		if (a > 0.0) put(uint(sp), uint(sp * first.x), uint(first.x), false, m, pos, vec4(code, 0.0, a, 0.0));
		if (b > a) put(uint(sp + N), uint(first.y + sp * cap.x), uint(cap.x), false, m, pos, vec4(code, a, b, 0.0));
		if (e > b) put(uint(2 * N), uint(first.z), uint(cap.y), false, m, pos, vec4(code, b, e, float(sp)));
	}
	if (pc.sun.w > 0.0 && d < min(pc.sun.w, 420.0 * big + 60.0)) {
		float len = min(2.0 * s.y * scale / max(pc.sun.y, 0.08), 160.0) * 0.5;
		if (seen(centre - pc.sun.xyz * len, r + len)) put(uint(2 * N + 1), 0u, uint(cap.z), true, m, pos, vec4(0.0, 0.0, 1.0, float(sp)));
	}
}

float pack_colour(vec3 c) { uvec3 u = uvec3(sqrt(clamp(c, vec3(0.0), vec3(1.0))) * 255.0 + 0.5); return float(u.x + u.y * 256u + u.z * 65536u); }
// The colour terrain.gdshader paints on open ground here, so that the cover can melt into it.
vec3 ground_colour(Ground g, int bio, bool wood) {
	float m = clamp(0.5 + g.mid, 0.0, 1.0), wet = g.wet;
	if (wood) return bio == 7 ? vec3(0.085, 0.060, 0.030) : vec3(0.046, 0.056, 0.024);
	if (bio == 0) return mix(mix(vec3(0.048, 0.080, 0.022), vec3(0.098, 0.128, 0.038), g.clump * (1.0 - 0.7 * wet)), mix(vec3(0.112, 0.126, 0.042), vec3(0.200, 0.180, 0.082), m), clamp(0.40 + 0.9 * g.mid + 0.5 * g.big - 0.4 * wet, 0.0, 1.0));
	if (bio == 1) return mix(mix(mix(vec3(0.046, 0.078, 0.022), vec3(0.092, 0.116, 0.036), m), vec3(0.140, 0.136, 0.060), clamp(0.55 - wet + 0.7 * g.mid, 0.0, 0.7)), vec3(0.110, 0.100, 0.055), band(g.h + 220.0 * g.mid, 1050.0, 1600.0));
	if (bio == 2) return mix(vec3(0.150, 0.115, 0.085), vec3(0.290, 0.225, 0.155), m);
	if (bio == 3) return mix(vec3(0.265, 0.125, 0.074), vec3(0.340, 0.205, 0.130), m);
	if (bio == 4) return g.h < 5.0 ? vec3(0.45, 0.40, 0.30) : mix(vec3(0.056, 0.092, 0.026), vec3(0.128, 0.138, 0.054), clamp(0.9 + g.mid - wet, 0.0, 1.0));
	if (bio == 5) return mix(mix(vec3(0.040, 0.074, 0.020), vec3(0.080, 0.112, 0.034), m), vec3(0.088, 0.084, 0.044), band(g.h + 200.0 * g.mid, 480.0, 820.0));
	if (bio == 6) return mix(vec3(0.024, 0.044, 0.014), vec3(0.054, 0.074, 0.025), m);
	return mix(vec3(0.150, 0.132, 0.060), vec3(0.115, 0.095, 0.048), band(g.mid + 0.3 * g.big + 0.2, 0.0, 0.3));
}
// Average colours of the pictures G_FERN .. G_DRY and G_WHEAT, G_RUSH, G_BEET, G_HERB: dividing by them gives a tuft exactly the wished colour.
vec3 picture(int l) {
	if (l == G_FERN) return vec3(0.054, 0.103, 0.022); if (l == G_DRY) return vec3(0.170, 0.132, 0.060); if (l == G_WHEAT) return vec3(0.192, 0.144, 0.061);
	if (l == G_RUSH) return vec3(0.044, 0.055, 0.021); if (l == G_BEET) return vec3(0.051, 0.091, 0.025); if (l == G_RAPE) return vec3(0.232, 0.214, 0.030);
	return vec3(0.058, 0.084, 0.024);
}

void grass(ivec2 cell) {
	uint seed = uint(cell.x + 400000) * 73856093u ^ uint(cell.y + 400000) * 19349663u;
	vec2 p = (vec2(cell) + 0.5) * 0.9; p.x += (next(seed) - 0.5) * 0.9; p.y += (next(seed) - 0.5) * 0.9;
	float reach = pc.pad.x * (0.40 + 0.60 * next(seed)), d = distance(vec3(p.x, height(p), p.y), pc.cam.xyz);
	if (d > reach) return;
	if (!seen(vec3(p.x, height(p), p.y), 3.0)) return;
	Ground g = ground_at(p);
	if (g.h < g.level + 0.25 || g.slope > 0.8 || g.road < 0.5 || g.stream < 0.1) return;
	if (all(greaterThan(p, paved_rect.xy)) && all(lessThan(p, paved_rect.xy + paved_rect.zw)) && (textureLod(t_paved, (p - paved_rect.xy) / paved_rect.zw, 0.0).r - 0.5) * 24.0 < 0.7) return;
	if (abs(p.x) < 30.0 && abs(p.y) < 1530.0) return;
	float t = next(seed), a = next(seed), v = next(seed);
	bool base = abs(p.x) < 1700.0 && abs(p.y) < 2400.0;
	if (g.clear && !base) return;
	int bio = biome_of(g, next(seed)), layer = G_GRASS;
	float fade = 1.0 - band(d, reach * 0.8, reach), size = (0.55 + 0.4 * v) * (base ? 0.62 : 1.0), yaw = a * 40.0;
	bool wood = g.tree > 0.5;
	vec3 shape = vec3(1.25, 1.0, 1.25), under = ground_colour(g, bio, wood) * (1.0 + 0.18 * g.big + 0.14 * g.mid), wish = under;
	float own = 0.0;      // 1: the picture keeps its own colours (flowers)
	if (bio == 0 && !base && !wood && farm_of(g) > 0.35) {
		vec4 f = field_at(p); vec2 id = f.xy, fh = field_hash(f.xy * 91.7);
		float c = cos(f.w), k = sin(f.w), across = dot(p, vec2(-k, c));
		if (fh.x > 0.62) {      // several crops side by side
			float sw = 48.0 + 24.0 * floor(fh.y * 4.0), i = floor(across / sw), e = across - i * sw;
			f.xy = field_hash(vec2(i, fh.y * 311.0));
			if (min(e, sw - e) < 0.9) f.x = 0.99;
		}
		bool head = f.z < 15.0;
		float wetc = band(clamp(textureLod(t_land_b, uv_of(p), 0.0).g + 0.22 * g.mid, 0.0, 1.0), 0.62, 0.86);      // where water stands in spring
		if (f.z < 6.0) {      // the verge: long grass, nettles, cow parsley; a farm track on some borders
			bool track = f.z < 2.6 && g.track > 0.51;
			if (track && abs(f.z - 0.95) < 0.6) return;
			layer = a < 0.42 ? G_GRASS : (a < 0.80 ? G_HERB : (a < 0.92 ? G_MEADOW : G_DRY)); size *= track ? 0.4 : 1.1; own = layer == G_MEADOW ? 0.8 : 0.0;
			under = mix(vec3(0.105, 0.115, 0.042), vec3(0.055, 0.085, 0.024), g.wet); wish = layer == G_DRY ? under * vec3(1.7, 1.5, 1.4) : under;
		} else if (f.x < 0.48) {
			if (g.stream < 4.0 || g.h < g.level + 0.8) return;
			// Tramlines, where the tractor drives.
			if (head ? abs(abs(f.z - 12.0) - 1.0) < 0.5 : abs(abs(fract(across / 24.0) - 0.5) * 24.0 - 1.1) < 0.5) return;
			shape = vec3(1.5, 1.0, 1.5);
			if (f.x < 0.30) {
				bool barley = f.x < 0.13; layer = G_WHEAT; size = (barley ? 0.80 : 0.96) + 0.16 * v;
				under = barley ? mix(vec3(0.330, 0.262, 0.130), vec3(0.285, 0.215, 0.092), f.y) : mix(vec3(0.255, 0.205, 0.080), vec3(0.110, 0.140, 0.044), f.y * f.y); under = mix(under, vec3(0.130, 0.140, 0.045), 0.35 * wetc) * vec3(1.06, 1.18, 1.20); wish = under * 1.05;
			} else if (f.x < 0.37) { layer = G_RAPE; size = 1.3 + 0.2 * v; under = mix(vec3(0.400, 0.345, 0.030), vec3(0.290, 0.290, 0.040), f.y); under = mix(under, vec3(0.085, 0.120, 0.030), 0.12 * wetc); wish = under * 1.2; }
			else {
				if (!head) p += vec2(-k, c) * ((floor(across / 0.9) + 0.5) * 0.9 - across);
				yaw = -f.w + (head ? 1.5708 : 0.0); under = mix(vec3(0.040, 0.078, 0.020), vec3(0.074, 0.112, 0.030), f.y) * 1.45; wish = under * 1.1;
				if (f.y < 0.45) { layer = G_MAIZE; size = 2.5 + 0.35 * v; shape = vec3(1.25 / size, 1.0, 0.45 / size); own = 0.4; }
				else if (f.y < 0.58) { layer = G_SUN; size = 1.9 + 0.3 * v; shape = vec3(1.25 / size, 1.0, 0.5 / size); own = 0.75; }
				else { layer = G_BEET; size = 0.55 + 0.12 * v; shape = vec3(1.6, 1.0, 1.1); }
			}
		} else if (f.x < 0.60) return;
		else if (f.x < 0.68) { layer = G_DRY; size *= 0.38; under = wish = mix(vec3(0.270, 0.222, 0.118), vec3(0.215, 0.188, 0.095), f.y); }
		else {
			size *= f.y > 0.70 ? 0.45 : 0.58; under = mix(vec3(0.052, 0.090, 0.024), vec3(0.094, 0.126, 0.036), f.y);
			if (f.y > 0.70) { under = mix(under, vec3(0.150, 0.158, 0.062), fract(across / 12.0) > 0.5 ? 0.75 : 0.3); if (fract(across / 12.0) > 0.5) layer = G_DRY; }
			wish = under;
			if (a > 0.90) layer = G_HERB; else if (a > 0.82 && fract(id.y * 23.0) > 0.6) { layer = G_MEADOW; own = 0.8; }
		}
	} else if (bio == 2 || bio == 3) {
		// Bunch grass, and carpets of yellow flowers where a wash or a shower left water.
		float bloom = band(g.mid + 0.5 * g.flow + 0.15 * g.fine, 0.20, 0.34);
		if (bio == 2 && g.h < 45.0) return;
		if (t > 0.05 + 0.10 * g.clump + 0.34 * bloom || g.slope > 0.45) return;
		if (a < bloom * 0.8) { layer = G_YELLOW; size *= 1.05; own = 1.0; } else { layer = G_DRY; size *= 0.9; wish = vec3(0.200, 0.165, 0.085); }
	} else {
		float green = bio == 1 ? band(g.h, 1500.0, 1150.0) : (bio == 4 ? band(g.h, 2.6, 5.5) : (bio == 5 ? band(g.h, 1000.0, 700.0) : (bio == 6 ? 0.45 * band(g.h, 700.0, 400.0) * band(g.h, 3.0, 7.0) : 1.0)));
		if (t > green * (wood ? 0.45 : 1.0)) return;
		float moor = bio == 7 ? band(g.mid + 0.3 * g.big + 0.2, 0.0, 0.3) : (bio == 1 ? band(g.h + 220.0 * g.mid, 900.0, 1300.0) : (bio == 5 ? band(g.h + 200.0 * g.mid, 380.0, 700.0) : 0.0));
		if (wood) { layer = a < 0.55 ? G_FERN : (a < 0.8 ? G_HERB : G_GRASS); wish = bio == 7 ? vec3(0.170, 0.120, 0.035) : vec3(0.056, 0.090, 0.024); }
		else if (a < moor * 0.7) { layer = G_HEATHER; size *= 0.85; own = 0.9; }
		else if (g.stream < 2.0 || (g.wet > 0.80 && g.fine + 0.5 * g.mid > 0.14)) { layer = a < (g.stream < 2.0 ? 0.6 : 0.3) ? G_RUSH : (a < 0.65 ? G_HERB : G_GRASS); wish = mix(under, vec3(0.056, 0.080, 0.026), 0.4); }
		else {
			layer = a < clamp(0.25 + 0.9 * g.mid, 0.05, base ? 0.3 : 0.6) || (bio == 4 && g.h < 6.5) ? G_DRY : G_GRASS;
			if (layer == G_DRY) wish = mix(under, vec3(0.175, 0.150, 0.066), 0.5);
			// Flowers in drifts, thin among the grass.
			float drift = band(g.fine + 0.6 * g.mid, 0.02, 0.22);
			if (!base && a > 1.0 - 0.22 * drift) { layer = g.grove2 > 0.66 ? G_FLOWER_B : (g.grove > 0.5 ? G_MEADOW : G_FLOWER_A); own = layer == G_FLOWER_B ? 0.6 : 0.8; }
			else if (!base && a > 0.78 - 0.3 * g.wet) layer = G_HERB;
			if (g.road < 4.0) size *= 0.75;      // cut verges
		}
	}
	vec3 tint = mix(wish / picture(layer) * 1.12, vec3(1.15), own) * mix(vec3(0.88, 0.92, 0.92), vec3(1.12, 1.08, 1.02), v);
	vec3 pos = vec3(p.x, height(p) - 0.03, p.y);
	put(uint(2 * N + 2), uint(first.w), uint(cap.w), false, turned(yaw, shape * size * fade), pos, vec4(pack_tint(tint), pack_colour(under), d / pc.pad.x, float(layer)));
}

void main() {
	uint id = gl_WorkGroupID.x + uint(pc.mode.y);
	if (id >= uint(pc.mode.y + pc.mode.z)) return;
	float cell = pc.mode.x == 0 ? 8.0 : (pc.mode.x == 1 ? 0.9 : 4.0);
	ivec2 tile = tiles[id] + ivec2(floor(pc.cam.xz / (cell * 8.0)));
	vec2 mid_tile = (vec2(tile) + 0.5) * cell * 8.0;
	float h = height(mid_tile);
	if (!seen(vec3(mid_tile.x, h, mid_tile.y), pc.mode.x == 0 ? 121.0 : (pc.mode.x == 1 ? 12.0 : 48.0))) {
		// Plants behind the camera can still throw shadows into the picture.
		if (pc.mode.x == 1 || distance(mid_tile, pc.cam.xz) > (pc.mode.x == 0 ? 260.0 : 90.0)) return;
	}
	ivec2 c = tile * 8 + ivec2(gl_LocalInvocationID.xy);
	if (pc.mode.x == 1) grass(c); else plants(c, pc.mode.x == 2);
}
