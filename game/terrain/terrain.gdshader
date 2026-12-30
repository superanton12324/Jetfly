shader_type spatial;
render_mode skip_vertex_transform, cull_back;
// Which regions this copy of the shader knows, one bit each in the order of g_biome_a and g_biome_b. terrain.gd makes a few
// copies and gives every tile the smallest one that fits: code that never runs costs up to 1 ms in a shader this long.
#define REGIONS 255
#define FAR (REGIONS >= 256)      // for the outer grids, never closer than 900 m
#define HAS(bits) ((REGIONS & (bits)) != 0)
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
#include "res://terrain/terrain_fields.gdshaderinc"
#include "res://sky/haze.gdshaderinc"
global uniform sampler2D g_land_a : filter_linear, repeat_disable;   // roads and streams, see BRIEF.md
global uniform sampler2D g_land_b : filter_linear, repeat_disable;   // settlement, moisture, water flow, keep clear

uniform sampler2DArray det_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray det_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D slope_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D height_soft : filter_linear_mipmap, repeat_disable;   // averaged heights, from half the map's resolution
uniform vec4 cam;          // camera position, w = height above ground as a distance
uniform vec4 base_rect;    // centre xz, half size xz
uniform float half_cells = 128.0;
uniform int quality = 2;
uniform int debug_view = 0;

const float SEA_FLOOR = -70.0;
const float MAIN_HW = 3.37, TRACK_HW = 2.1;      // half widths that part main road, country road and track
varying vec3 wp;
varying float v_sun;
varying float v_bounce;
varying float v_thin;      // light that passes through leaves and snow

// Past the world edge the sea floor goes on. out_m = metres outside.
vec2 clamp_xz(vec2 p, out float out_m) {
	float h = g_world_size * 0.5 - 8.0;
	vec2 q = clamp(p, vec2(-h), vec2(h));
	out_m = length(p - q);
	return q;
}
float edge_fade(float out_m) { return smoothstep(0.0, 1500.0, out_m); }

// Ground height for a grid of the given cell width. Flat ground near the camera is exactly World.height_at;
// steep ground and wide cells are averaged, or diagonal crests would turn into saw teeth.
float ground(vec2 xz, float d, float cell) {
	float o;
	vec2 q = clamp_xz(xz, o), uv = world_uv(q);
	float st = length(textureLod(slope_tex, uv, 0.0).xy);
	float e = 0.3 * max(cell - 4.0, 0.0) + 5.0 * smoothstep(0.35, 1.0, st), h;
	float lod = log2(1.0 + e / 6.5);
	if (lod >= 1.0) {
		h = textureLod(height_soft, uv, lod - 1.0).r;
	} else {
		h = world_height(q);
		if (lod > 0.01) h = mix(h, textureLod(height_soft, uv, 0.0).r, lod);
	}
	if (d < 260.0) {
		// Small rock relief on steep ground, close by only.
		float n = textureLod(noise_tex, q / 97.0, 1.0).a + 0.6 * textureLod(noise_tex, q / 31.0, 1.0).a - 0.8;
		h += n * 4.0 * smoothstep(0.7, 1.3, st) * smoothstep(250.0, 120.0, d);
	}
	if (d > 1500.0) h += 11.0 * smoothstep(0.35, 0.8, textureLod(g_aux, uv, 0.0).a) * smoothstep(1500.0, 3500.0, d);
	return mix(h, SEA_FLOOR, edge_fade(o));
}

void vertex() {
	float cell = length(MODEL_MATRIX[0].xyz);
	vec2 g = VERTEX.xz;
	vec2 xz = (floor(cam.xz / (2.0 * cell) + 0.5) * 2.0 + g) * cell;
	vec2 a = abs(xz - cam.xz);
	float d = max(max(a.x, a.y), cam.w);
	// Vertices that the next level lacks slide in height onto that level's triangles before the border.
	float m = smoothstep(0.62, 1.0 - 5.0 / half_cells, d / (half_cells * cell));
	float w = cell * (1.0 + m);      // the filter reaches the next level's width at the border too
	float h = ground(xz, d, w);
	vec2 odd = mod(abs(g), 2.0);
	if (m > 0.0 && odd.x + odd.y > 0.5) {
		vec2 e = odd * cell;
		h = mix(h, 0.5 * (ground(xz - e, d, w) + ground(xz + e, d, w)), m);
	}
	vec2 b = abs(xz - base_rect.xy) - base_rect.zw;
	h -= clamp((distance(vec3(xz.x, h, xz.y), cam.xyz) - 20.0) * 0.0004, 0.0, 3.0) * smoothstep(60.0, 0.0, max(b.x, b.y));
	wp = vec3(xz.x, h, xz.y);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

// Layers of the texture arrays.
const int GRASS = 0, MEADOW = 1, LITTER = 2, CANOPY = 3, CONIFER = 4, SOIL = 5, CROP = 6, ROCK = 7, SCREE = 8, SNOW = 9, SALT = 10, SAND = 11, PAVE = 12, STRATA = 13, KARST = 14, LAVA = 15, ICE = 16, HEATH = 17, CLIFF = 18, GULLY = 19;
const float TILE[18] = float[](3.5, 4.5, 4.0, 110.0, 90.0, 5.0, 6.0, 13.0, 5.0, 11.0, 14.0, 4.5, 4.5, 17.0, 11.0, 14.0, 24.0, 7.0);
const float HUGE_TILE[18] = float[](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 270.0, 390.0, 0.0, 380.0, 0.0, 0.0, 410.0, 0.0);
const float FAR_TILE[18] = float[](41.0, 47.0, 43.0, 310.0, 270.0, 45.0, 0.0, 67.0, 39.0, 97.0, 61.0, 0.0, 43.0, 89.0, 79.0, 91.0, 137.0, 53.0);
#define OV(c, w) lay(over, c, w)
void lay(inout vec4 o, vec3 c, float w) { o = vec4(mix(o.rgb, c, w), o.a * (1.0 - w)); }
#define ADD(m, w, c) add_mat(m, w, c, mats, second, top, all)
// Keeps the strongest material with its own colour, the name of the second, and the mean of everything.
// The whole shader is as slow as its size and its number of live values: keep this function small.
void add_mat(int m, float w, vec3 c, inout ivec2 id, inout float second, inout vec4 top, inout vec4 all) {
	vec4 v = vec4(c * w, w);
	all += v;
	bool same = m == id.x, first = !same && w > top.w, next = !same && w > second;
	id.y = first ? id.x : (next ? m : id.y); second = first ? top.w : (next ? w : second);
	id.x = first ? m : id.x; top = same ? top + v : (first ? v : top);      // no branches: they cost more than the sums
}

float band(float x, float a, float b) { return smoothstep(a, b, x); }
// Derivatives are never carried along: the values alone cost 0.7 ms in registers. SHARP does what scaling them by 0.72 would.
const float SHARP = -0.47;
vec4 nz(vec2 p, float scale) { return texture(noise_tex, p / scale, SHARP); }
vec4 nzl(vec2 p, float scale, float foot) { return textureLod(noise_tex, p / scale, log2(1024.0 * foot / scale)); }      // inside branches

// Two turned copies with unrelated sizes, so no grid shows from the air.
vec4 octave(vec2 p, float scale) {
	const mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	return (nz(p, scale) + nz(r * p, scale * 1.618) - 1.0) * 0.75 + 0.5;
}

// Walls are projected from the nearest of eight compass directions, so nothing stretches. The eightfold snap is from Terrain3D (MIT),
// projection.glsl. A dither turns the direction a little, which hides the seams between two of them.
struct Wall { vec2 side; vec2 p; };      // side = horizontal axis along the wall; p = metres along it and up
Wall make_wall(vec3 p, vec2 n, float dith) {
	n = normalize(n + vec2(1e-5, 0.0)); n = normalize(n + (dith - 0.5) * 0.14 * vec2(-n.y, n.x));
	vec2 d = round(n * 1.3065629648763765);
	d *= abs(d.x) + abs(d.y) > 1.5 ? 0.7071067811865475 : 1.0;
	Wall w; w.side = vec2(-d.y, d.x);
	w.p = vec2(dot(p.xz, w.side), p.y);
	return w;
}

// The plane that a pixel's textures lie in: the ground from above, or a wall from the side.
struct Plane { vec2 p; vec3 t; vec3 b; };
// One material at one scale. Adds to the world normal offset.
void sample_mat(int m, float tile, Plane g, vec2 jump, inout vec4 a, inout vec4 b, inout vec3 dn) {
	float k = 1.0 / tile;
	vec3 u = vec3(g.p * k + jump, float(m));
	a = texture(det_a, u, SHARP);
	b = texture(det_b, u, SHARP);
	dn = g.t * (b.x * 2.0 - 1.0) + g.b * (b.y * 2.0 - 1.0);
}

// Dark streaks where water runs down a wall.
float wall_streaks(Wall w, float bend, float foot) {
	float a = w.p.x + 22.0 * bend, y = w.p.y;
	return 0.55 * nzl(vec2(a, y * 0.07), 87.0, foot).r
		+ 0.45 * nzl(vec2(a + y * 0.06, y * 0.03 + 71.0), 331.0, foot).g;
}

// Distance to a centre line from the four texels around. The map has no sign, so a plain lookup loses the line itself:
// find the signs that fit a straight line best, then interpolate. dir = across the line.
float line_dist(vec4 g, vec2 f, float texel, float plain, out vec2 dir, out float sure) {      // g in the order of textureGather
	float best = 1e9, d = 0.0; dir = vec2(1.0, 0.0);
	for (int i = 0; i < 8; i++) {
		float a = g.w, b = (i & 1) == 0 ? g.z : -g.z, c = (i & 2) == 0 ? g.x : -g.x, e = (i & 4) == 0 ? g.y : -g.y;
		vec2 gr = 0.5 * vec2(b - a + e - c, c - a + e - b) / texel;
		float l = length(gr), err = abs(a + e - b - c) + 3.0 * abs(l - 1.0);
		if (err < best) { best = err; d = mix(mix(a, b, f.x), mix(c, e, f.x), f.y); dir = gr / max(l, 1e-3); }
	}
	sure = smoothstep(1.7, 0.8, best);      // two roads side by side or a junction fit no line: use the plain distance
	return mix(plain, abs(d), sure);
}

// Metres to the fence road of the airfield, below 0 inside.
float airfield(vec2 q) {
	vec2 d = abs(q - vec2(286.0, 0.0)) - vec2(1205.0, 2319.0);
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Rock layers by height: a repeatable column of bands, thick and thin.
vec2 layers(float y, float seed) {
	vec2 n = textureLod(noise_tex, vec2(y / 310.0, seed), 1.0).ra;
	float f = textureLod(noise_tex, vec2(y / 67.0, seed + 0.37), 1.0).a;
	return vec2(clamp((n.x - 0.5) * 2.6 + 0.5 + (f - 0.5) * 0.9, 0.0, 1.0), f);
}

void fragment() {
	float o;
	vec2 q = clamp_xz(wp.xz, o);
	float dist = distance(wp, cam.xyz);
	float sharp = quality > 0 ? 0.72 : 1.0;     // the upscaler wants a little sharper textures
	float foot = sharp * max(length(dFdx(wp.xz)), length(dFdy(wp.xz)));      // metres of ground under one pixel
	vec2 uv = world_uv(q);
	v_sun = mix(sun_vis_from(textureLod(g_sun_vis, uv, 0.0), 0.0), 1.0, edge_fade(o)) * cloud_shadow(wp);
	if (!FAR && quality >= 2 && dist < 900.0 && v_sun > 0.02 && g_sun_dir.y > 0.02) {
		// Short, exact ray for shadows of small forms.
		float r = 1.0, t = 7.0;
		vec3 p0 = vec3(q.x, world_height(q) + 0.4, q.y), rd = g_sun_dir;
		for (int i = 0; i < 6; i++) {
			vec3 p = p0 + rd * t;
			r = min(r, 0.5 + (p.y - world_height(p.xz)) / (0.4 + 0.05 * t));
			t *= 1.55;
		}
		v_sun *= mix(clamp(r, 0.0, 1.0), 1.0, band(dist, 600.0, 900.0));
	}
	vec2 sl = texture(slope_tex, uv).xy * (1.0 - step(0.5, o));

	vec4 n1 = nz(q, 5300.0), n2 = nz(q.yx, 1130.0), n3 = octave(q, 211.0), n4 = nz(q.yx, 37.0);
	n3 = mix(vec4(0.5), n3, 1.0 - 0.7 * smoothstep(4000.0, 14000.0, dist));
	float big = (n1.r - 0.5) * 1.3 + (n2.r - 0.5) * 0.9, mid = (n2.g - 0.5) * 1.1 + (n3.r - 0.5) * 1.1, fine = (n3.a - 0.5) + (n4.a - 0.5) * 0.8;
	// Medium-size relief that the 8 m height map cannot hold.
	float st0 = length(sl);
	float alt = wp.y;
	float st = st0 * (1.0 + 0.5 * mid) + 0.10 * fine;
	// Fields, roads, shores and towns are worked out first in a scope of their own. With everything alive at once the GPU runs out of
	// registers and the whole shader gets a third slower, so the maps are simply read again afterwards.
	float rot = 0.0, farm_s = 0.0, pad = 0.0, seam = 0.0, pad_dry = 0.0, pool = 0.0;
	float glossy = 0.0, calm = 1.0, loose = 1.0; vec4 over = vec4(0.0, 0.0, 0.0, 1.0);      // colour laid over the ground, and what still shows of it
	vec3 fcol = vec3(0.0), fsh = vec3(0.0); int fkind = GRASS;      // fsh = shares of crop, bare lane, grass verge
	{
		float hollow = textureLod(g_sun_vis, uv, 0.0).a - 0.5;                   // > 0 in gullies, < 0 on ridges
		vec4 lb = textureLod(g_land_b, uv, 0.0);
		float moist = clamp(lb.g + 0.8 * hollow + 0.22 * mid, 0.0, 1.0), flow = lb.b;

		vec2 buv = uv + (n2.rg - 0.5) * 0.016 + (n3.rg - 0.5) * 0.004;
		vec4 ba = textureLod(g_biome_a, buv, 0.0), bb = textureLod(g_biome_b, buv, 0.0);
		ba *= ba; bb *= bb;
		float bs = 1.0 / max(dot(ba, vec4(1.0)) + dot(bb, vec4(1.0)), 1e-4);
		ba *= bs; bb *= bs;
		vec4 aux = textureLod(g_aux, uv + (n3.gr - 0.5) * 0.0010, 0.0);
		float wet = aux.r, sed = aux.g;
		float tree = smoothstep(0.25, 0.62, aux.a + 0.35 * mid * step(0.02, aux.a) + 0.12 * fine);
		float edge_af = airfield(q);
		float in_base = smoothstep(14.0, 0.0, edge_af);
		// What people do with the open land, worked out first so that little has to be kept meanwhile.
		// farm_s: fields; pad: paddocks on the hills, with the same borders. Vegetation follows the same rule, see NOTES.md.
		if (HAS(1) && ba.r > 0.02) {
			farm_s = (1.0 - in_base) * smoothstep(0.17, 0.10, st0) * smoothstep(0.75, 0.55, wet) * smoothstep(-0.22, -0.05, big + 0.12) * smoothstep(0.45, 0.75, ba.r) * smoothstep(0.10, 0.04, lb.r);
			pad = farm_s > 0.01 ? 0.0 : (1.0 - in_base) * smoothstep(0.55, 0.40, st0) * smoothstep(-0.30, -0.10, big) * (1.0 - tree);
			if (max(farm_s, pad) > 0.01) {
				vec4 f = field_at(q);
				if (farm_s > 0.01) {
					float px_m = foot + 0.01;
					// The field edge: a farm track here, a grass balk with a ditch there, a hedge on some.
					float edge_kind = band(n2.r, 0.49, 0.53);
					float lane = smoothstep(2.6 + px_m, 1.2, f.z) * min(1.0, 3.0 / px_m), hedge = smoothstep(6.0 + px_m, 3.5, f.z) * (1.0 - lane);
					vec2 row = vec2(cos(f.w), sin(f.w));
					float across = dot(q, vec2(-row.y, row.x)), along = dot(q, row), balk = 0.0;
					vec2 fh = field_hash(f.xy * 91.7);
					if (fh.x > 0.62) {      // several crops side by side in one field
						float sw = 48.0 + 24.0 * floor(fh.y * 4.0), i = floor(across / sw), e = across - i * sw;
						f.xy = field_hash(vec2(i, fh.y * 311.0));
						balk = smoothstep(1.4 + px_m, 0.4, min(e, sw - e)) * min(1.0, 1.2 / px_m);
					}
					bool head = f.z < 15.0;      // the headland, worked along the edge
					rot = -f.w + (head ? 1.5708 : 0.0);
					float ac = head ? f.z - 3.0 : across;
					// Tramlines that the tractor leaves, every 24 m.
					float fine_px = clamp(1.6 - px_m, 0.0, 1.0);
					float tram = head ? smoothstep(0.9, 0.3, abs(abs(f.z - 12.0) - 1.0)) * fine_px : smoothstep(0.9, 0.3, abs(abs(fract(across / 24.0) - 0.5) * 24.0 - 1.1)) * fine_px;
					float swath = mix(0.0, sign(fract(ac / 12.0) - 0.5), clamp(1.5 - px_m / 8.0, 0.0, 1.0));
					float t = 0.90 + 0.20 * n3.r + 0.6 * (n2.a - 0.5) + 0.12 * (n4.a - 0.5);
					float wetc = band(moist + 0.5 * (n3.b - 0.5), 0.62, 0.86);      // where water stands in spring
					if (f.x < 0.30) {
						fkind = CROP; fcol = f.x < 0.13 ? mix(vec3(0.330, 0.262, 0.130), vec3(0.285, 0.215, 0.092), f.y) : mix(vec3(0.255, 0.205, 0.080), vec3(0.110, 0.140, 0.044), f.y * f.y);
						fcol = mix(fcol, vec3(0.130, 0.140, 0.045), 0.7 * wetc);
					} else if (f.x < 0.37) { fkind = MEADOW; fcol = mix(vec3(0.400, 0.345, 0.030), vec3(0.290, 0.290, 0.040), f.y); fcol = mix(fcol, vec3(0.085, 0.120, 0.030), 0.6 * wetc); tram *= 1.6; }
					else if (f.x < 0.48) { fkind = CROP; fcol = mix(vec3(0.040, 0.078, 0.020), vec3(0.074, 0.112, 0.030), f.y); fcol = mix(fcol, vec3(0.095, 0.082, 0.050), 0.35 * band(n3.r + 0.4 * (n4.r - 0.5), 0.58, 0.72)); }
					else if (f.x < 0.60) { fkind = head ? SOIL : CROP; fcol = mix(vec3(0.088, 0.071, 0.042), vec3(0.142, 0.118, 0.073), f.y); fcol *= 1.0 + 0.05 * swath - 0.35 * wetc; tram = 0.0; }
					else if (f.x < 0.68) { fkind = MEADOW; fcol = mix(vec3(0.270, 0.222, 0.118), vec3(0.215, 0.188, 0.095), f.y) * (1.0 + 0.10 * swath); tram *= 0.4; }
					else {
						fkind = GRASS; fcol = mix(vec3(0.052, 0.090, 0.024), vec3(0.094, 0.126, 0.036), f.y);
						if (f.y > 0.70) fcol = mix(fcol, vec3(0.150, 0.158, 0.062), 0.5 + 0.4 * swath);      // hay lies in rows
						else fcol = mix(fcol, vec3(0.135, 0.135, 0.052), 0.55 * band(n3.a + mid * 0.6 - 0.5 * moist, 0.20, 0.55));      // grazed down
						fcol = mix(fcol, vec3(0.034, 0.060, 0.018), 0.6 * wetc); tram = 0.0;
					}
					fcol *= t * (1.0 - 0.38 * tram);
					vec3 verge = mix(vec3(0.105, 0.115, 0.042), vec3(0.055, 0.085, 0.024), moist);
					fsh.x = (1.0 - lane) * (1.0 - hedge) * (1.0 - balk);
					float ruts = mix(0.55, smoothstep(0.5, 0.15, abs(f.z - 0.95)), fine_px);      // two wheel tracks with grass between
					fsh.y = lane * edge_kind * ruts; fsh.z = 1.0 - fsh.x - fsh.y;
					if (fsh.z > max(fsh.x, fsh.y)) { fcol = verge * (1.0 - 0.55 * lane * (1.0 - edge_kind)); fkind = GRASS; fsh.x += fsh.z; }
				} else {
					fcol = f.x < 0.30 ? vec3(0.088, 0.122, 0.036) : (f.x < 0.55 ? vec3(0.066, 0.098, 0.028) : (f.x < 0.72 ? vec3(0.140, 0.148, 0.058) : vec3(0.108, 0.118, 0.040)));
					if (f.x > 0.55 && f.x < 0.72) fcol *= 1.0 + 0.06 * sign(fract(dot(q, vec2(-sin(f.w), cos(f.w))) / 9.0) - 0.5) * clamp(1.4 - foot, 0.0, 1.0);      // hay, cut in rows
					pad_dry = (f.x < 0.55 ? -0.38 : 0.05) + 0.25 * (f.y - 0.5);
					seam = pad * smoothstep(1.6 + foot, 0.6, f.z) * min(1.0, 1.5 / (foot + 0.3));
				}
			}
		}
		// Everything that lies on top: shores, banks, towns, streams, roads. Also done early, for the same reason.
		// Shores. By the sea in steps of height: wet sand, a line of seaweed, pebbles; on rock a dark band.
		if (alt < 9.0 && alt > -12.0 && aux.r > 0.05) {
			float up = alt + 1.1 * (n4.r - 0.5) + 1.6 * (n3.g - 0.5), s_rock = max(band(st, 0.5, 0.8), 0.9 * bb.g);
			float wetband = smoothstep(1.5, 0.5, up);
			over *= 1.0 - 0.45 * wetband * (1.0 - s_rock); glossy = 0.8 * wetband * step(-0.5, alt);
			float weed = smoothstep(0.35, 0.12, abs(up - 2.1)) * band(n4.a + 0.4 * (n3.r - 0.5), 0.42, 0.60) * clamp(3.0 / (foot + 1.0), 0.0, 1.0);
			OV(vec3(0.060, 0.050, 0.028), 0.75 * weed * (1.0 - s_rock));
			float peb = band(n3.b + 0.5 * (n2.g - 0.5), 0.50, 0.62) * smoothstep(1.6, 2.8, up) * smoothstep(5.5, 4.0, up) * (1.0 - s_rock);
			OV(vec3(0.260, 0.240, 0.210) * (0.6 + 0.8 * n4.a), 0.6 * peb);
			OV(vec3(0.022, 0.026, 0.020), 0.85 * s_rock * smoothstep(3.0, 1.6, up));      // algae
			OV(vec3(0.20, 0.195, 0.175), 0.5 * s_rock * smoothstep(2.6, 3.2, up) * smoothstep(5.0, 3.6, up));      // barnacles
		}
		float arid = clamp(ba.b + ba.a, 0.0, 1.0), rocks = clamp(ba.g + bb.g + bb.b, 0.0, 1.0);
		// Banks of rivers and lakes: gravel and mud at the water, then a green fringe.
		if (aux.b > 0.01 && alt > 9.0) {
			float bank = band(aux.b + 0.25 * fine, 0.10, 0.34), g = band(n3.b + 0.5 * (n4.a - 0.5), 0.40, 0.58);
			vec3 stone = mix(vec3(0.090, 0.078, 0.056), mix(vec3(0.210, 0.198, 0.172), vec3(0.330, 0.235, 0.160), arid), g);
			OV(stone * (0.65 + 0.7 * n4.a), 0.9 * bank); glossy = max(glossy, 0.75 * bank * band(aux.b, 0.25, 0.5)); loose *= 1.0 - bank;
		}
		vec4 la = texture(g_land_a, uv) * vec4(64.0, 16.0, 64.0, 16.0);      // road: distance, half width; stream: the same
		float near_road = la.y + 10.0 + 0.5 * foot, near_stream = la.w + 26.0 + 0.5 * foot;
		if (lb.r > 0.02 || la.x < near_road || la.z < near_stream) {
			vec4 g1 = nzl(q, 9.1, foot), g2 = nzl(q.yx, 2.3, foot);
			float grain = g1.a - 0.5 + 0.8 * (g2.a - 0.5), aa = max(foot, 0.35), texels = float(textureSize(g_land_a, 0).x);
			vec2 tp = uv * texels - 0.5, dir; float sure = 0.0; vec2 tf = fract(tp + 1.0 / 512.0);
			bool exact = !FAR && foot < 7.0;
			// Town ground: lawns, beds, yards and pavement, a new patch every garden.
			if (lb.r > 0.02) {
				float town = band(lb.r + 0.35 * (n4.r - 0.5) + 0.15 * fine, 0.10, 0.34) * (1.0 - tree) * smoothstep(0.5, 0.3, st0);
				// Plots stand along the nearest street: one axis is the distance to it, the other runs with it (in 16 directions).
				const float TE = 10.0 / 32768.0;
				vec2 sd = vec2(texture(g_land_a, uv + vec2(TE, 0.0)).r - texture(g_land_a, uv - vec2(TE, 0.0)).r, texture(g_land_a, uv + vec2(0.0, TE)).r - texture(g_land_a, uv - vec2(0.0, TE)).r);
				float ang = floor(atan(sd.y, sd.x) * 2.5465 + 0.5) / 2.5465;
				float road_m = texture(g_land_a, uv).r * 64.0, row_i = floor((road_m - 4.0) / 27.0), at = dot(q, vec2(-sin(ang), cos(ang)));
				vec2 h = field_hash(vec2(floor(at / 71.0), ang * 5.0 + row_i)); float wide = 71.0 / (2.0 + floor(h.x * 3.0));
				vec2 gi = vec2(floor(at / wide), row_i + ang * 9.0), gf = vec2(abs(fract(at / wide) - 0.5) * wide, abs(fract((road_m - 4.0) / 27.0) - 0.5) * 27.0);
				float plot_edge = min(0.5 * wide - gf.x, 13.5 - gf.y); h = field_hash(gi + 9.0);
				bool bed = fract(h.x * 37.0) < 0.35 && fract((road_m - 4.0) / 27.0) > 0.62;      // a kitchen garden at the back
				vec3 lawn = mix(vec3(0.056, 0.090, 0.025), vec3(0.090, 0.116, 0.038), h.y);
				vec3 yard = mix(vec3(0.150, 0.140, 0.105), vec3(0.122, 0.120, 0.104), h.y), hard = vec3(0.155, 0.152, 0.146) * (0.85 + 0.3 * h.y);
				vec3 plot = h.x < 0.80 ? (bed ? vec3(0.085, 0.074, 0.046) : lawn) : yard;
				plot = mix(plot, vec3(0.032, 0.052, 0.018), smoothstep(1.3, 0.6, plot_edge) * step(h.y, 0.6) * clamp(2.0 - foot, 0.0, 1.0));      // garden hedges
				vec3 even = mix(vec3(0.075, 0.108, 0.032), yard, 0.25);
				plot = mix(plot, even, max(max(band(foot, 4.0, 12.0), band(road_m, 29.0, 33.0)), 1.0 - band(length(sd) * 3.2, 0.72, 0.92)));
				plot = mix(plot, hard, band(lb.r + 0.3 * (n3.r - 0.5), 0.62, 0.82));
				plot = mix(plot, vec3(0.300, 0.220, 0.155), arid); town *= 1.0 - 0.4 * max(arid, rocks);      // trodden earth in dry country
				OV(plot * (1.0 + 0.5 * grain), 0.85 * town); calm *= 1.0 - 0.5 * town;
			}
			// Streams and ditches: green belt, dark wet banks, gravel bed. The water module draws the water.
			if (la.z < near_stream) {
				float d = la.z; dir = vec2(1.0, 0.0);
				if (exact && d < 14.0) d = line_dist(textureGather(g_land_a, uv, 2) * 64.0, tf, 8.0, d, dir, sure);
				d += 1.6 * (n4.r - 0.5) + 1.2 * grain;
				float hw = la.w, thin = min(1.0, 2.0 * hw / aa);
				float belt = smoothstep(hw + 20.0, hw + 5.0, d + 14.0 * (n3.g - 0.5)) * (1.0 - tree), mud = clamp((hw + 2.6 - d) / aa + 0.5, 0.0, 1.0) * thin, bed = clamp((hw + 0.6 - d) / aa + 0.5, 0.0, 1.0) * thin;
				vec3 fresh = mix(vec3(0.034, 0.068, 0.016), vec3(0.075, 0.112, 0.030), clamp(0.5 + 1.6 * grain, 0.0, 1.0));
				OV(mix(fresh, vec3(0.120, 0.135, 0.055), arid), (0.85 - 0.60 * arid) * belt * smoothstep(1.1, 0.7, st0));
				vec3 bank = mix(vec3(0.070, 0.056, 0.038), vec3(0.330, 0.250, 0.170), arid), gravel = mix(vec3(0.150, 0.142, 0.124), vec3(0.420, 0.335, 0.235), arid);
				OV(bank * (1.0 + 0.6 * grain), 0.9 * mud); OV(gravel * (0.75 + 1.3 * grain), 0.9 * bed);
				glossy = max(glossy, 0.7 * mud * (1.0 - arid)); calm *= 1.0 - 0.6 * mud;
			}
			// Roads. The half width tells the kind: asphalt main road, gravel country road, two ruts.
			if (la.x < near_road && la.y > 0.3) {
				float d = la.x; dir = vec2(1.0, 0.0); sure = 0.0;
				if (exact && d < 14.0) d = line_dist(textureGather(g_land_a, uv, 0) * 64.0, tf, 8.0, d, dir, sure);
				float hw = la.y, main = band(hw, MAIN_HW - 0.06, MAIN_HW + 0.06), track = 1.0 - band(hw, TRACK_HW - 0.2, TRACK_HW + 0.2);
				float tarmac = max(main, band(lb.r, 0.12, 0.25) * (1.0 - track) * (1.0 - arid));
				float thin = min(1.0, 2.0 * hw / aa), rough_edge = (1.0 - 0.7 * tarmac) * 0.9 * grain + 0.25 * tarmac * (n4.a - 0.5);
				float on = clamp((hw - d - rough_edge) / aa + 0.5, 0.0, 1.0) * thin;
				float verge = clamp((hw + 2.4 - d + 1.2 * grain) / aa + 0.5, 0.0, 1.0) * thin;
				// Verge: gravel shoulder, then rough grass with a shallow ditch.
				vec3 dust = mix(mix(vec3(0.185, 0.165, 0.130), vec3(0.330, 0.250, 0.175), arid), vec3(0.120, 0.114, 0.105), rocks);
				float edge = smoothstep(hw + 7.0, hw + 2.0, d) * (1.0 - arid) * (1.0 - track) * step(foot, 12.0);
				OV(vec3(0.076, 0.096, 0.030) * (1.0 + 0.8 * grain), 0.55 * edge * (1.0 - band(lb.r, 0.1, 0.3)));
				OV(dust * (0.85 + 0.6 * grain), 0.8 * verge * (1.0 - track));
				// Surface.
				float worn = clamp(1.4 - foot, 0.0, 1.0);
				float wheel = smoothstep(0.55, 0.2, abs(abs(abs(d) - hw * 0.5) - 0.85));
				vec3 tar = mix(vec3(0.082, 0.082, 0.083), vec3(0.128, 0.125, 0.119), clamp(0.5 + 2.2 * (n3.r - 0.5) + 0.8 * (n4.g - 0.5), 0.0, 1.0)) * (1.0 + 0.25 * grain - 0.14 * wheel * worn);
				tar *= 1.0 - 0.35 * worn * smoothstep(0.02, 0.0, abs(g1.b - 0.93)) ;      // tar in the cracks
				vec3 way = dust * (1.0 + 0.5 * grain) * (1.0 - 0.16 * worn * smoothstep(0.7, 0.2, abs(d - 0.9)));
				float ruts = mix(0.55, smoothstep(0.55, 0.25, abs(d - 0.85) + 0.3 * grain), worn);
				vec3 col = mix(way, tar, tarmac); on *= 1.0 - track * (1.0 - ruts);
				if (main > 0.5 && sure > 0.0) {      // dashes and edge lines, by the map axis nearest to the road's direction
					float len = abs(dir.x) > abs(dir.y) ? q.y : q.x, lw = max(foot, 0.16);
					float dash = smoothstep(0.0, 0.05, abs(fract(len / 12.0) - 0.5) - 0.17);
					float mark = clamp((0.09 - d) / lw + 0.5, 0.0, 1.0) * mix(dash, 0.6, band(foot, 1.0, 3.0)) + clamp((0.08 - abs(d - hw + 0.35)) / lw + 0.5, 0.0, 1.0);
					col = mix(col, vec3(0.52, 0.51, 0.48), 0.8 * sure * mark * min(1.0, 0.3 / lw) * smoothstep(-0.35, 0.1, grain + 0.2) * smoothstep(7.0, 2.0, foot));
				}
				OV(col, on); calm *= 1.0 - 0.85 * on * (1.0 - 0.5 * track); glossy = mix(glossy, 0.25 * tarmac, on); loose *= 1.0 - on;
			}
		}
		// Traces of water off the streams: bare rills on slopes, darker and greener lines in grass.
		if (flow > 0.25 && arid < 0.9) {
			float rill = band(flow + 0.25 * fine, 0.42, 0.75) * (1.0 - arid) * (1.0 - tree) * step(alt, 1250.0);
			OV(mix(vec3(0.046, 0.076, 0.020), vec3(0.150, 0.132, 0.100), band(st0, 0.35, 0.65)), 0.45 * rill * band(la.x, la.y, la.y + 4.0));
		}
		// Puddles gather in some places only. Too small for a pixel they become an even, slight shine.
		if (g_wetness > 0.0) pool = g_wetness * smoothstep(0.05, 0.02, st0) * band(n3.b + 0.6 * (n2.a - 0.5), 0.50, 0.62) * mix(band(n4.r + 0.3 * mid, 0.56, 0.62), 0.10, band(foot, 0.5, 2.2));
	}

	if (fkind != CROP || farm_s <= 0.5) rot = -99.0;
	uvec4 kept = uvec4(packHalf2x16(over.rg), packHalf2x16(over.ba), packHalf2x16(vec2(glossy, calm)), packHalf2x16(vec2(loose, pool)));      // half the registers
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	float hollow = texture(g_sun_vis, uv).a - 0.5;                   // > 0 in gullies, < 0 on ridges
	vec4 lb = texture(g_land_b, uv);
	float moist = clamp(lb.g + 0.8 * hollow + 0.22 * mid, 0.0, 1.0), flow = lb.b;
	// Tiles jump to another part of their picture from place to place; the seams dissolve in a dither.
	// It is the same for each block of 2 x 2 pixels, so that the textures find the right mip level.
	float dith = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy * 0.5) + 5.588 * floor(mod(TIME * 60.0, 64.0)), vec2(0.06711056, 0.00583715))));

	vec2 buv = uv + (n2.rg - 0.5) * 0.016 + (n3.rg - 0.5) * 0.004;
	vec4 ba = texture(g_biome_a, buv), bb = texture(g_biome_b, buv);
	ba *= ba; bb *= bb;
	float bs = 1.0 / max(dot(ba, vec4(1.0)) + dot(bb, vec4(1.0)), 1e-4);
	ba *= bs; bb *= bs;
	vec4 aux = texture(g_aux, uv + (n3.gr - 0.5) * 0.0010);
	float wet = aux.r, sed = aux.g;
	float tree = smoothstep(0.25, 0.62, aux.a + 0.35 * mid * step(0.02, aux.a) + 0.12 * fine);
	float moss = clamp(band(n3.b + 0.7 * (n4.a - 0.5), 0.42, 0.62) * (0.4 + moist), 0.0, 1.0);      // green forest floor
	float far_wood = band(dist, 1500.0, 3000.0);   // forest floor nearby, crowns far away
	float edge_af = airfield(q);
	float in_base = smoothstep(14.0, 0.0, edge_af);

	Wall wl = make_wall(vec3(q.x, alt, q.y), n.xz, dith);
	// Gullies and ribs on every mountainside.
	uvec2 gk = uvec2(0u, packHalf2x16(vec2(1.0))); float ledge = 0.0;      // the gully map's tilt, brightness and open sky, packed
	float rocky = 0.0, rib = 0.0, steep = band(st0, 0.30, 0.55) * smoothstep(0.1, 0.4, ba.g + ba.b + ba.a + bb.g + bb.b);
	if (HAS(2 | 4 | 8 | 32 | 64) && steep > 0.0) {
		vec4 ga = texture(det_a, vec3(wl.p / 420.0, float(GULLY)), SHARP), gb = texture(det_b, vec3(wl.p / 420.0, float(GULLY)), SHARP);
		rib = (ga.a - 0.5) * 2.0 * steep; gk = uvec2(packHalf2x16(gb.xy * 2.0 - 1.0), packHalf2x16(vec2(ga.g * 2.0, gb.a))); ledge = (gb.y * 2.0 - 1.0) * steep;      // rib: -1 gully, 1 rib
	}

	ivec2 mats = ivec2(0); float second = 0.0; vec4 top = vec4(0.0), all = vec4(0.0);
	if (HAS(1) && ba.r > 0.02) {   // grassland, fields, broadleaf woods
		float w = ba.r;
		float rock = band(st, 0.85, 1.10), earth = band(st + 0.35 * fine, 0.68, 0.88) * (1.0 - rock);
		float wood = tree * (1.0 - rock);
		vec3 crown = mix(vec3(0.036, 0.062, 0.018), vec3(0.066, 0.094, 0.026), clamp(n3.g * 1.4 - 0.2 + mid, 0.0, 1.0));
		ADD(LITTER, w * wood * (1.0 - far_wood), mix(vec3(0.060, 0.052, 0.030), vec3(0.042, 0.062, 0.020), moss)); ADD(CANOPY, w * wood * far_wood, crown);
		float open = w * (1.0 - wood) * (1.0 - rock) * (1.0 - earth);
		float farm = open * farm_s; open -= farm;
		ADD(fkind, farm * fsh.x, fcol); ADD(SOIL, farm * fsh.y, vec3(0.175, 0.145, 0.100));
		// Meadows: green in the hollows, straw on the crests, with patches of young grass, clover and thin turf.
		float patch_a = band(n2.a + 0.5 * (n3.g - 0.5), 0.42, 0.62), patch_b = band(n2.b + 0.6 * (n3.b - 0.5), 0.48, 0.66), small = n4.r + 0.5 * (n3.a - 0.5);
		float dry = clamp(0.58 - 0.95 * (moist - 0.25) + 0.75 * mid + 0.65 * big - 0.4 * wet + 0.5 * (small - 0.5) + 0.6 * (n2.a - 0.5), 0.0, 1.0);
		// Paddocks on the hills: the same parcels as the fields, each used in its own way, parted by a fence or a wall.
		vec3 lush = mix(mix(vec3(0.036, 0.066, 0.018), vec3(0.060, 0.092, 0.026), patch_a), vec3(0.098, 0.128, 0.038), patch_b * (1.0 - 0.7 * moist));
		vec3 straw = mix(vec3(0.112, 0.126, 0.042), vec3(0.200, 0.180, 0.082), clamp(0.25 + 0.55 * patch_b + 0.7 * (dry - 0.5), 0.0, 1.0));
		lush = mix(lush, vec3(0.120, 0.138, 0.070), 0.45 * band(small + 0.3 * (patch_a - 0.5), 0.62, 0.74));      // clover in flower
		if (pad > 0.0) {
			dry = mix(dry, clamp(dry + pad_dry, 0.0, 1.0), pad);
			lush = mix(lush, fcol * (0.85 + 0.3 * n4.a), 0.6 * pad);
			lush = mix(lush, vec3(0.050, 0.070, 0.024), 0.7 * seam); straw = mix(straw, vec3(0.085, 0.090, 0.038), 0.7 * seam);
		}
		// Rushes in wet hollows, dark and tufted.
		float rush = band(moist + 0.5 * (n4.a - 0.5) + 0.4 * hollow, 0.72, 0.90) * band(n3.a, 0.40, 0.55);
		lush = mix(lush, vec3(0.044, 0.054, 0.022), 0.6 * rush);
		float worn = band(small + 0.45 * (dry - 0.5) - 0.25 * (n3.r - 0.5), 0.78, 0.90) * 0.6;
		if (!FAR && dist < 900.0 && edge_af > 10.0) {
			// Trodden paths wind through the grass; close by, mole hills.
			vec2 e = vec2(4.0, 0.0);
			float p0 = textureLod(noise_tex, q / 1307.0, 4.0).g, p1 = textureLod(noise_tex, (q + e) / 1307.0, 4.0).g, p2 = textureLod(noise_tex, (q + e.yx) / 1307.0, 4.0).g;
			float line = abs(p0 - 0.5) * 4.0 / max(length(vec2(p1 - p0, p2 - p0)), 2e-4);
			worn = max(worn, 0.8 * smoothstep(900.0, 600.0, dist) * smoothstep(0.55 + 0.6 * foot, 0.25, line + 0.5 * (n4.a - 0.5)) * min(1.0, 0.8 / (foot + 0.2)));
			if (foot < 0.35) {
				vec2 c = floor(q / 2.6), h = field_hash(c), v = q - (c + 0.2 + 0.6 * h) * 2.6;
				worn = max(worn, step(0.60, n3.b) * step(0.62, fract(h.x * 57.0)) * smoothstep(0.34, 0.20, length(v)));
			}
		}
		if (edge_af < 60.0) {
			// The airfield: mown strips along the runway, long grass farther off.
			float mown = in_base * smoothstep(420.0, 330.0, abs(q.x - 60.0) + 60.0 * mid) * smoothstep(1960.0, 1900.0, abs(q.y));
			float strip = clamp((abs(fract(q.x / 44.0) - 0.5) - 0.25) * 44.0 / (1.0 + foot) + 0.5, 0.0, 1.0);
			lush = mix(lush, mix(vec3(0.062, 0.092, 0.027), vec3(0.082, 0.112, 0.036), strip), 0.85 * mown);
			dry = mix(dry, 0.30 * dry, mown); worn *= 1.0 - mown;
			dry *= 1.0 - 0.6 * in_base;
		}
		ADD(GRASS, open * (1.0 - dry) * (1.0 - worn), lush); ADD(MEADOW, open * dry * (1.0 - worn), straw);
		ADD(SOIL, w * (1.0 - wood) * max(earth, worn * open / max(w, 0.01)), vec3(0.150, 0.124, 0.080)); ADD(ROCK, w * rock, vec3(0.170, 0.163, 0.148));
	}
	if (HAS(2) && ba.g > 0.02) {   // high mountains
		float w = ba.g;
		float line = 1180.0 + 300.0 * mid + 220.0 * big - 170.0 * clamp(-n.z * 2.0, -1.0, 1.0) - 520.0 * hollow + 330.0 * rib;
		// Snow stays in gullies and on ledges; ribs and walls shed it.
		float hold = st - 0.9 * hollow - 0.45 * band(alt, 1500.0, 2300.0) + 0.42 * rib - 0.5 * ledge + 0.4 * fine;
		float snow = band(alt, line - 60.0, line + 190.0) * smoothstep(1.38, 1.12, hold);
		float ice = band(alt, 1050.0, 1500.0) * smoothstep(0.50, 0.24, st0) * band(hollow + 0.25 * (sed - 0.5), 0.03, 0.12) * (1.0 - 0.75 * band(alt, 1900.0, 2300.0));
		snow *= 1.0 - 0.8 * ice;
		float bare = w * (1.0 - snow) * (1.0 - ice), low = 1.0 - band(alt + 260.0 * mid, 900.0, 1500.0);
		// Turf climbs the ribs that are gentle enough, stones fill the gullies below the walls.
		float up = 0.30 * low + 0.22 * low * rib;
		float rock = band(st - up, 0.66, 0.86);
		float scree = max(band(alt, 1000.0, 1500.0) * band(st, 0.20, 0.46), band(st - up, 0.46, 0.60)) * (1.0 - rock);
		scree = max(scree, band(-rib, 0.25, 0.6) * band(st, 0.55, 0.75) * smoothstep(1.25, 0.95, st) * 0.9);
		rock *= 1.0 - scree;
		float wood = tree * smoothstep(1250.0, 1050.0, alt + 120.0 * mid) * (1.0 - band(st, 0.66, 0.94));
		ADD(LITTER, bare * wood * (1.0 - far_wood), mix(vec3(0.050, 0.043, 0.027), vec3(0.036, 0.056, 0.018), moss)); ADD(CONIFER, bare * wood * far_wood, vec3(0.024, 0.042, 0.020));
		bare *= 1.0 - wood;
		vec2 ly = layers(0.22 * alt + 0.1 * dot(q, vec2(0.22, 0.31)) + 30.0 * mid, 0.13);
		vec3 stone = mix(vec3(0.072, 0.072, 0.076), vec3(0.176, 0.166, 0.152), smoothstep(0.15, 0.85, mix(0.5, ly.x, 0.6 * band(st, 0.7, 1.2)) + 0.6 * mid)) * (1.0 - 0.6 * hollow);
		stone *= 1.0 - 0.45 * band(-rib + 0.6 * fine, 0.30, 0.75) * band(st, 0.9, 1.3);                     // wet, dark gully floors
		stone = mix(stone, vec3(0.098, 0.104, 0.052), 0.5 * low * band(fine + 0.5 * mid, 0.02, 0.26));   // lichen and tufts
		ADD(ROCK, bare * rock, stone); ADD(SCREE, bare * scree, vec3(0.160, 0.152, 0.138) * (0.80 + 0.8 * n3.r * n2.g));
		float turf = bare * (1.0 - rock) * (1.0 - scree), high = band(alt + 220.0 * mid, 950.0, 1550.0), shrub = band(n3.a + 0.4 * (n4.r - 0.5) + 0.2 * (moist - 0.5), 0.50, 0.62) * band(alt, 500.0, 900.0);
		ADD(GRASS, turf * (1.0 - high) * (1.0 - shrub), mix(mix(vec3(0.046, 0.078, 0.022), vec3(0.092, 0.116, 0.036), clamp(0.5 + mid, 0.0, 1.0)), vec3(0.140, 0.136, 0.060), clamp(0.55 - 1.0 * moist + 0.7 * mid, 0.0, 0.7)) * (1.0 - 0.45 * band(st0, 0.45, 0.8)));
		ADD(HEATH, turf * max(high, shrub), mix(vec3(0.050, 0.066, 0.024), vec3(0.118, 0.106, 0.058), clamp(high + 0.6 * mid, 0.0, 1.0)));
		ADD(SNOW, w * snow, mix(vec3(0.80, 0.83, 0.87), vec3(0.74, 0.74, 0.74), clamp(0.3 * st0 + 0.2 * fine, 0.0, 1.0)));
		ADD(ICE, w * ice, mix(vec3(0.34, 0.49, 0.57), vec3(0.68, 0.74, 0.78), clamp(0.55 + 1.3 * mid, 0.0, 1.0)));
		rocky += w * steep * (1.0 - 0.65 * snow) * (1.0 - wood) * mix(0.45, 1.0, rock);
	}
	if (HAS(4) && ba.b > 0.02) {   // Death Valley
		float w = ba.b;
		float salt = smoothstep(34.0, 19.0, alt + 5.0 * mid) * smoothstep(0.09, 0.03, st0);
		float bad = band(st, 0.20, 0.34) * smoothstep(620.0, 330.0, alt + 260.0 * big), rock = band(st, 0.36, 0.60) * (1.0 - bad);
		float dune = smoothstep(0.52, 0.72, sed + 0.35 * big) * (1.0 - salt) * (1.0 - rock) * smoothstep(260.0, 140.0, alt) * band(n1.g + 0.35 * (n2.r - 0.5) + 0.1 * mid, 0.47, 0.54);      // dune fields, with stony plains between
		vec2 ly = layers(alt * 1.15 + 16.0 * mid + 26.0 * big, 0.31);
		vec3 stripe = mix(mix(vec3(0.215, 0.135, 0.092), vec3(0.355, 0.265, 0.170), band(ly.x, 0.32, 0.42)), vec3(0.440, 0.395, 0.310), band(ly.x, 0.66, 0.74));
		stripe = mix(stripe, vec3(0.215, 0.215, 0.175), band(ly.y, 0.67, 0.71) * 0.8);
		// Mud in the wet middle, clean salt outside, brown silt at the edge.
		vec3 crust = mix(vec3(0.46, 0.42, 0.36), vec3(0.66, 0.645, 0.61), clamp(0.75 + 1.2 * mid + 0.5 * big - 0.6 * wet, 0.0, 1.0));
		crust = mix(crust, vec3(0.33, 0.275, 0.21), 0.75 * band(n2.a + 0.5 * (n3.g - 0.5) + 0.02 * (alt - 18.0), 0.54, 0.70));
		ADD(SALT, w * salt, crust);
		float left = w * (1.0 - salt);
		ADD(SAND, left * dune, mix(vec3(0.340, 0.245, 0.145), vec3(0.430, 0.325, 0.205), clamp(0.5 + mid - 0.6 * hollow, 0.0, 1.0)));
		left *= 1.0 - dune;
		ADD(SOIL, left * bad, stripe * (1.0 - 0.8 * hollow));
		vec3 stone = mix(vec3(0.118, 0.086, 0.066), vec3(0.262, 0.192, 0.138), clamp(ly.x * 0.7 + 0.8 * mid + 0.1, 0.0, 1.0));
		ADD(ROCK, left * rock, mix(stone, vec3(0.265, 0.205, 0.150), 0.6 * band(-rib, 0.2, 0.7)));      // pale rubble in the gullies
		// Fans: dark varnished stones on the old surface, pale braided channels where floods run.
		float fan = band(st0, 0.012, 0.04) * band(alt, 20.0, 34.0);
		vec2 down = textureLod(slope_tex, uv, 4.0).xy; down /= max(length(down), 1e-3);
		float runs = 0.5;      // noise averaged down the slope: channels that follow it
		if (fan > 0.02) { runs = 0.0; for (int i = 0; i < 5; i++) runs += 0.2 * nzl(q + down * (float(i) - 2.0) * 31.0, 170.0, foot).a; }
		float braid = band(runs + 0.25 * (flow - 0.2) + 0.25 * hollow + 0.08 * (n4.a - 0.5), 0.52, 0.58);
		vec3 pave = mix(vec3(0.150, 0.112, 0.082), vec3(0.275, 0.212, 0.148), clamp(0.45 + 1.2 * mid + 1.2 * (n2.a - 0.5) + 0.5 * (sed - 0.5), 0.0, 1.0));
		pave = mix(pave, vec3(0.350, 0.285, 0.205), max(braid * fan, band(flow, 0.35, 0.6)) * 0.85);
		pave = mix(pave, vec3(0.135, 0.130, 0.082), 0.5 * band(n4.a + 0.5 * (moist - 0.5) + 0.3 * flow, 0.60, 0.72));      // creosote and saltbush
		if (!FAR && foot < 5.0) {      // shrubs stand apart, each on its own ground
			vec2 c = floor(q / 7.0), h = field_hash(c), v = q - (c + 0.15 + 0.7 * h) * 7.0;
			float r = 0.5 + 0.9 * fract(h.x * 71.0), some = step(fract(h.y * 43.0), 0.25 + 0.5 * moist + 0.5 * band(n3.r, 0.4, 0.6));
			pave = mix(pave, vec3(0.092, 0.095, 0.050), 0.85 * some * smoothstep(r + 0.7 * foot, r * 0.6, length(v)) * min(1.0, r / (foot + 0.2)));
		}
		ADD(PAVE, left * (1.0 - bad) * (1.0 - rock), pave);
		rocky += w * steep * mix(0.6, 1.0, rock) * (1.0 - dune);
	}
	if (HAS(8) && ba.a > 0.02) {   // red canyon
		float w = ba.a;
		vec2 ly = layers(alt + 5.0 * mid, 0.57);
		vec3 red = mix(mix(vec3(0.205, 0.080, 0.045), vec3(0.335, 0.150, 0.080), band(ly.x, 0.34, 0.42)), vec3(0.440, 0.290, 0.185), band(ly.x, 0.66, 0.73));
		red = mix(red, vec3(0.150, 0.066, 0.045), 0.6 * band(ly.y, 0.68, 0.71));      // thin dark beds
		if (st > 0.8) {      // desert varnish and water stains hang down from the edges
			float str = wall_streaks(wl, n3.r - 0.5, foot);
			red *= 1.0 - 0.62 * band(str, 0.52, 0.61) * band(st, 0.8, 1.3) * band(n2.a + 0.4 * (n3.g - 0.5), 0.38, 0.56);
			red = mix(red, vec3(0.46, 0.34, 0.25), 0.35 * band(0.5 - str, 0.04, 0.12) * band(st, 0.8, 1.3));
		}
		float wall = band(st, 0.42, 0.75), talus = band(st, 0.18, 0.38) * (1.0 - wall);
		ADD(STRATA, w * wall, red);
		ADD(SCREE, w * talus, mix(vec3(0.245, 0.120, 0.074), red, 0.4) * (0.72 + 0.6 * n3.g));
		float flat_ = w * (1.0 - wall) * (1.0 - talus), scrub = smoothstep(0.50, 0.70, n3.a + 0.25 * mid + 0.35 * moist) * 0.75, bush = max(tree * 0.8, 0.0);
		ADD(LITTER, flat_ * bush, vec3(0.110, 0.088, 0.050));
		flat_ *= 1.0 - bush;
		// Bare slickrock, pale sand sheets and dark crusted soil share the flats.
		float slick = band(n2.a + 0.45 * (n3.r - 0.5) - 0.3 * hollow, 0.56, 0.62) * (1.0 - band(flow, 0.2, 0.4)), crusted = band(n2.b + 0.5 * (n3.g - 0.5), 0.52, 0.64);
		ADD(STRATA, flat_ * slick, mix(vec3(0.300, 0.150, 0.092), vec3(0.430, 0.285, 0.195), clamp(0.5 + 1.2 * (n3.b - 0.5) + mid, 0.0, 1.0)));
		flat_ *= 1.0 - slick;
		float wash = max(max(sed, band(flow, 0.3, 0.6)), 0.8 * band(n1.b + 0.5 * (n2.r - 0.5), 0.52, 0.60) * (1.0 - crusted));
		ADD(HEATH, flat_ * scrub, mix(vec3(0.140, 0.122, 0.074), vec3(0.085, 0.100, 0.045), band(moist, 0.6, 0.9)));
		ADD(SAND, flat_ * (1.0 - scrub) * wash, mix(vec3(0.335, 0.185, 0.115), vec3(0.400, 0.270, 0.185), band(flow, 0.4, 0.8))); ADD(SOIL, flat_ * (1.0 - scrub) * (1.0 - wash), mix(vec3(0.265, 0.125, 0.074), vec3(0.340, 0.205, 0.130), clamp(0.5 + mid, 0.0, 1.0)) * (1.0 - 0.38 * crusted));
		rocky += 0.45 * w * steep;
	}
	if (HAS(16) && bb.r > 0.02) {   // tropical coast
		float w = bb.r;
		float beach = smoothstep(9.0, 4.5, alt + 3.0 * mid) * smoothstep(0.55, 0.30, st), rock = band(st, 0.55, 0.85) * (1.0 - beach);
		float left = w * (1.0 - beach) * (1.0 - rock), wood = max(tree, 0.0);
		ADD(SAND, w * beach, mix(vec3(0.50, 0.44, 0.34), vec3(0.62, 0.575, 0.48), clamp(0.6 + mid - 0.5 * band(alt, 2.0, -6.0), 0.0, 1.0)));
		vec3 stone = mix(vec3(0.215, 0.205, 0.180), vec3(0.410, 0.390, 0.340), clamp(0.55 + 1.2 * mid - hollow + 0.25 * rib, 0.0, 1.0));
		if (st > 0.8) {      // black algae runs, rust stains
			float str = wall_streaks(wl, n3.r - 0.5, foot);
			stone *= 1.0 - 0.55 * band(str, 0.50, 0.62) * band(st, 0.8, 1.4);
			stone = mix(stone, vec3(0.350, 0.240, 0.140), 0.35 * band(0.5 - str, 0.05, 0.14));
		}
		stone = mix(stone, vec3(0.050, 0.078, 0.024), 0.85 * band(fine + 0.7 * mid - 0.5 * (st - 0.9) + 0.25 * rib, 0.08, 0.26));      // shrubs in the cracks
		ADD(KARST, w * rock, stone);
		ADD(LITTER, left * wood * (1.0 - far_wood), mix(vec3(0.078, 0.062, 0.038), vec3(0.044, 0.066, 0.022), moss)); ADD(CANOPY, left * wood * far_wood, mix(vec3(0.032, 0.066, 0.018), vec3(0.058, 0.094, 0.026), n3.g));
		ADD(GRASS, left * (1.0 - wood), mix(vec3(0.056, 0.092, 0.026), vec3(0.128, 0.138, 0.054), clamp(0.9 + mid - moist, 0.0, 1.0)));
		rocky += w * steep * rock;
	}
	if (HAS(32) && bb.g > 0.02) {   // fjord
		float w = bb.g;
		float up = 0.16 * rib + 0.10 * (1.0 - band(alt, 300.0, 900.0));
		float rock = max(band(st - up, 0.92, 1.22), smoothstep(6.0, 3.0, alt + 2.5 * mid) * band(n2.b + 0.4 * (n3.r - 0.5), 0.36, 0.48)), snow = band(alt + 420.0 * mid + 160.0 * fine + 420.0 * hollow - 300.0 * rib, 1060.0, 1290.0) * smoothstep(0.95, 0.6, st + 0.25 * rib);
		float wood = tree * (1.0 - rock) * smoothstep(720.0, 560.0, alt);
		vec2 ly = layers(alt * 0.2 + 0.12 * dot(q, vec2(0.35, -0.18)) + 25.0 * mid, 0.71);
		vec3 stone = mix(vec3(0.052, 0.053, 0.056), vec3(0.128, 0.122, 0.113), clamp(mix(0.5, ly.x, 0.6 * band(st, 0.8, 1.3)) + 0.7 * mid, 0.0, 1.0));
		stone = mix(stone, vec3(0.058, 0.074, 0.030), 0.8 * band(fine + 0.8 * mid - 0.30 * (st - 1.15) + 0.3 * hollow + 0.12 * rib, -0.06, 0.20));   // moss and lichen
		if (st > 0.9) {
			float str = wall_streaks(wl, n3.r - 0.5, foot);
			stone *= 1.0 - 0.6 * band(str, 0.51, 0.62) * band(st, 0.9, 1.4) * band(n2.a, 0.35, 0.6);
			stone = mix(stone, vec3(0.185, 0.178, 0.165), 0.4 * band(0.5 - str, 0.05, 0.12) * band(st, 1.1, 1.6));      // fresh breaks
		}
		stone *= 1.0 - 0.4 * band(-rib, 0.3, 0.8);
		ADD(SNOW, w * snow, vec3(0.79, 0.82, 0.86));
		w *= 1.0 - snow;
		ADD(ROCK, w * rock, stone); ADD(LITTER, w * wood * (1.0 - far_wood), mix(vec3(0.050, 0.043, 0.027), vec3(0.036, 0.056, 0.018), moss)); ADD(CONIFER, w * wood * far_wood, vec3(0.024, 0.042, 0.020));
		float left = w * (1.0 - rock) * (1.0 - wood), high = band(alt + 200.0 * mid, 480.0, 820.0), scree = band(-rib + 0.5 * fine, 0.2, 0.55) * band(st, 0.5, 0.75);
		ADD(SCREE, left * scree, vec3(0.120, 0.117, 0.108)); left *= 1.0 - scree;
		ADD(GRASS, left * (1.0 - high), mix(vec3(0.040, 0.074, 0.020), vec3(0.080, 0.112, 0.034), clamp(0.5 + mid, 0.0, 1.0)) * (1.0 - 0.4 * band(st0, 0.5, 0.9))); ADD(HEATH, left * high, vec3(0.088, 0.084, 0.044));
		rocky += w * steep * mix(0.35, 1.0, rock) * (1.0 - wood);
	}
	if (HAS(64) && bb.b > 0.02) {   // volcano
		float w = bb.b;
		vec2 vq = q - vec2(-11000.0, 11000.0); float vr = length(vq);
		float beach = smoothstep(7.0, 3.5, alt + 3.0 * mid) * smoothstep(0.5, 0.3, st), rock = band(st, 0.42, 0.72);
		float cone = band(alt + 260.0 * mid - 140.0 * rib, 560.0, 1050.0), wood = tree * (1.0 - cone) * (1.0 - band(st, 0.95, 1.2));
		// Lava tongues that ran down from the crater and got wider below.
		float tongue = textureLod(noise_tex, vec2(atan(vq.y, vq.x) * 0.47746 + 0.10 * (n2.r - 0.5) + 0.05 * (n3.r - 0.5), vr / 9000.0), 1.0).r;
		float lava = band(tongue + 0.05 * fine, 0.585, 0.605) * band(vr, 330.0, 600.0);
		float young = lava * band(tongue, 0.62, 0.68);
		wood *= 1.0 - lava;
		ADD(SAND, w * beach, vec3(0.034, 0.033, 0.034));
		w *= 1.0 - beach;
		ADD(LITTER, w * wood * (1.0 - far_wood), mix(vec3(0.050, 0.040, 0.027), vec3(0.036, 0.056, 0.018), moss)); ADD(CANOPY, w * wood * far_wood, mix(vec3(0.026, 0.056, 0.015), vec3(0.046, 0.082, 0.022), n3.g));
		w *= 1.0 - wood;
		float ash = (1.0 - rock) * band(cone + 0.8 * mid - 0.3 * rib, 0.35, 0.7) * (1.0 - lava);
		// Green climbs the ribs up to some 800 m.
		float green = (1.0 - lava) * (1.0 - ash) * band(1.0 - cone + 0.7 * mid + 0.25 * rib - 0.35 * band(st, 0.7, 1.1), 0.42, 0.72);
		vec3 black = mix(mix(vec3(0.036, 0.034, 0.034), vec3(0.095, 0.076, 0.066), clamp(0.35 + 1.4 * mid, 0.0, 1.0)), vec3(0.022, 0.022, 0.024), young);
		ADD(LAVA, w * max(mix(rock, 1.0, 0.4 * (1.0 - ash)), lava) * (1.0 - green), black);
		vec3 cinder = mix(vec3(0.066, 0.056, 0.052), vec3(0.150, 0.078, 0.052), band(big + mid, -0.05, 0.35));
		cinder = mix(cinder, vec3(0.105, 0.098, 0.092), 0.6 * band(-rib, 0.1, 0.6));      // grey ash in the gullies
		cinder = mix(cinder, vec3(0.420, 0.370, 0.090), 0.75 * band(n3.a + 0.6 * (n4.a - 0.5), 0.56, 0.68) * smoothstep(620.0, 380.0, vr) * band(alt, 1180.0, 1300.0));      // sulphur at the rim
		ADD(PAVE, w * ash, cinder);
		ADD(GRASS, w * green, mix(vec3(0.024, 0.044, 0.014), vec3(0.054, 0.074, 0.025), clamp(0.5 + mid + 0.3 * rib, 0.0, 1.0)));
		rocky += 0.9 * w * steep * (1.0 - 0.6 * lava);
	}
	if (HAS(128) && bb.a > 0.02) {   // autumn highland
		float w = bb.a;
		float rock = band(st, 0.68, 0.94), wood = tree * (1.0 - rock);
		float g = clamp(0.5 + 1.1 * (n3.g - 0.5) + 2.4 * (n2.r - 0.5), 0.0, 1.0);
		vec3 crown = g < 0.5 ? mix(vec3(0.125, 0.056, 0.016), vec3(0.150, 0.088, 0.020), g * 2.0) : mix(vec3(0.150, 0.088, 0.020), vec3(0.178, 0.138, 0.034), g * 2.0 - 1.0);
		crown = mix(crown, vec3(0.034, 0.052, 0.022), 0.8 * band(n2.g * 0.8 + n3.r * 0.4, 0.60, 0.72));   // some conifers
		ADD(ROCK, w * rock, mix(vec3(0.112, 0.107, 0.098), vec3(0.082, 0.086, 0.046), 0.7 * band(fine + mid, 0.0, 0.25)));
		ADD(LITTER, w * wood * (1.0 - far_wood), mix(mix(crown, vec3(0.095, 0.062, 0.034), 0.6), vec3(0.046, 0.060, 0.022), 0.6 * moss)); ADD(CANOPY, w * wood * far_wood, crown);
		float left = w * (1.0 - rock) * (1.0 - wood), moor = band(mid + 0.3 * big + 0.2 + 0.4 * (0.5 - moist), 0.0, 0.3), bog = band(moist + 0.4 * (n3.b - 0.5), 0.66, 0.84);
		ADD(HEATH, left * moor, mix(vec3(0.098, 0.078, 0.042), vec3(0.150, 0.126, 0.056), n3.r)); ADD(MEADOW, left * (1.0 - moor), mix(vec3(0.165, 0.142, 0.064), vec3(0.082, 0.092, 0.034), bog));
		rocky += 0.7 * w * steep * mix(0.4, 1.0, rock) * (1.0 - wood);
	}
	// Deep sea floor and the open sea past the edge, for views without water on top.
	float deep = band(alt, -4.0, -45.0);

	float side = 1.0 - n.y * n.y, up3 = n.y * n.y; side *= side * side; up3 *= up3 * up3;
	side = clamp((side / (side + up3) - 0.08) / 0.84, 0.0, 1.0);      // skips a projection that hardly shows
	vec2 jump = fract(vec2(0.7549, 0.5698) * floor(9.0 * n3.g + 7.0 * n2.b + 0.15 * dith));
	// One of the two planes per pixel: the dither mixes them where the slope is in between.
	bool from_side = band(side, 0.25, 0.75) > fract(dith * 7.0 + 0.37);
	Plane pl = Plane(q, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0));
	Wall wl2 = make_wall(vec3(q.x, wp.y + 0.001, q.y), n.xz * 1.001, dith);      // worked out again: cheaper than keeping it
	if (from_side) { pl = Plane(wl2.p, vec3(wl2.side.x, 0.0, wl2.side.y), vec3(0.0, 1.0, 0.0)); jump.y = 0.0; }
	else if (rot > -90.0) {      // turned with the rows of a crop
		float rc = cos(rot), rs = sin(rot); mat2 rm = mat2(vec2(rc, rs), vec2(-rs, rc)); jump = vec2(0.0);
		pl = Plane(rm * q, vec3(rm[0].x, 0.0, rm[1].x), vec3(rm[0].y, 0.0, rm[1].y));
	}
	// One material per pixel. Where two meet the dither shares the pixels between them, and the upscaler blends them over time.
	float near_w = FAR ? 0.0 : 1.0 - band(dist, 300.0, 750.0), far_w = 1.0 - band(dist, 5000.0, 9000.0);
	vec4 rest = max(all - top, vec4(0.0));
	bool other = band(second / max(top.a + second, 1e-4), 0.12, 0.88) > fract(dith * 5.0 + 0.71);
	int m = other ? mats.y : mats.x;
	vec3 col = other ? rest.rgb / max(rest.a, 1e-4) : top.rgb / max(top.a, 1e-4);
	col = mix(all.rgb / max(all.a, 1e-4), col, 0.35 + 0.65 * near_w);
	bool crowns = m == CANOPY || m == CONIFER;
	float nw = crowns ? 1.0 - band(dist, 6000.0, 12000.0) : near_w, fw = crowns ? far_w : far_w * 0.8;
	vec4 a = vec4(0.5), b = vec4(0.5, 0.5, 0.85, 0.85); vec3 dn = vec3(0.0);
	if (nw > 0.0 && (!FAR || crowns)) {
		vec4 a1, b1; vec3 d1; sample_mat(m, TILE[m], pl, jump, a1, b1, d1);
		a = mix(a, a1, nw); b = mix(b, b1, nw); dn = d1 * nw;
	}
	if (fw > 0.0 && FAR_TILE[m] > 0.0) {
		vec4 a2, b2; vec3 d2; sample_mat(m == ROCK ? CLIFF : m, FAR_TILE[m], pl, jump, a2, b2, d2);
		a.rgb *= mix(vec3(1.0), a2.rgb * 2.0, fw * (m == GRASS || m == MEADOW ? 0.45 : 0.75));      // grass shows its tiles first
		b.a *= mix(1.0, b2.a, fw * 0.8);
		dn += d2 * fw * (m == ROCK || m == KARST || m == STRATA ? 1.3 : 0.8);
	}
	if (HUGE_TILE[m] > 0.0 && dist > 700.0) {
		float gw = band(dist, 700.0, 2000.0) * (1.0 - band(dist, 14000.0, 24000.0));
		vec4 a3, b3; vec3 d3; sample_mat(m, HUGE_TILE[m], pl, vec2(0.0), a3, b3, d3);
		a.rgb *= mix(vec3(1.0), a3.rgb * 2.0, gw * 0.7);
		b.a *= mix(1.0, b3.a, gw); dn += d3 * gw * 0.9;
	}
	vec3 alb = col * a.rgb * 2.0;
	float rough = b.b, occ = b.a;

	over = vec4(unpackHalf2x16(kept.x), unpackHalf2x16(kept.y)); vec2 k1 = unpackHalf2x16(kept.z), k2 = unpackHalf2x16(kept.w);
	glossy = k1.x; calm = k1.y; loose = k2.x; pool = k2.y;
	vec2 gt = unpackHalf2x16(gk.x), gs = unpackHalf2x16(gk.y); vec3 gn = vec3(wl2.side.x * gt.x, gt.y, wl2.side.y * gt.x);
	rocky *= loose * (1.0 - band(dist, 16000.0, 30000.0));
	alb *= mix(1.0, gs.x, 0.8 * rocky); dn += gn * rocky; occ *= mix(1.0, gs.y, 0.9 * rocky);
	alb *= 1.0 + 0.18 * big + 0.14 * mid;
	alb = alb * over.a + over.rgb; dn *= calm;
	// Wet ground: rain, and the shine of wet sand and mud.
	float damp = g_wetness * (0.75 + 0.5 * hollow);
	rough = mix(rough, 0.30, glossy);
	float bright = max(alb.r, max(alb.g, alb.b));
	damp *= 1.0 - 0.8 * band(bright, 0.45, 0.7);
	alb *= mix(1.0, 0.55, damp);
	rough = mix(rough, 0.42, damp * 0.7);
	rough = mix(rough, 0.06, pool); dn *= 1.0 - pool; alb *= 1.0 - 0.4 * pool;
	alb = mix(alb, vec3(0.020, 0.045, 0.055), deep);

	vec3 wn = normalize(n + dn * mix(1.0, 0.75, near_w));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = 0.35;
	vec4 L = textureLod(g_sun_vis, uv, 0.0);
	AO = L.b * occ;
	AO_LIGHT_AFFECT = 0.0;

	// Light thrown back by sunlit ground around: more on slopes and in valleys, tinted by the ground itself.
	float around = clamp((L.r + 90.0) / 180.0, 0.0, 1.0);
	v_bounce = around * (0.55 * (1.0 - L.b) + 0.5 * (1.0 - wn.y)) * occ;
	v_thin = 0.12;
	if (debug_view == 1) { ALBEDO = vec3(0.0); EMISSION = vec3(sun_vis_from(L, 0.0)); }
	if (debug_view == 2) { ALBEDO = vec3(0.0); EMISSION = vec3(L.b); }
	if (debug_view == 3) { ALBEDO = vec3(0.0); EMISSION = wn * 0.5 + 0.5; }
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 rad = LIGHT_COLOR / PI;
	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade *= v_sun;
		DIFFUSE_LIGHT += rad * ALBEDO * v_bounce * max(dot(LIGHT, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0) * 1.4;
	}
	// Rough ground is flatter lit than a perfect matte ball.
	float lit = max(nl, 0.0);
	lit = mix(lit, clamp((nl + v_thin) / (1.0 + v_thin), 0.0, 1.0), 0.8);
	DIFFUSE_LIGHT += rad * lit * shade;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.05), a = ROUGHNESS * ROUGHNESS, a2 = max(a * a, 0.002);
	float den = nh * nh * (a2 - 1.0) + 1.0, k = a * 0.5 + 0.01;
	float f = 0.028 + 0.97 * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	SPECULAR_LIGHT += rad * max(nl, 0.0) * shade * SPECULAR_AMOUNT * f * a2 / (den * den) * 0.25 / ((max(nl, 0.0) * (1.0 - k) + k) * (nv * (1.0 - k) + k));
}
