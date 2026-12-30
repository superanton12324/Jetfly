// Farm fields. The parcel under a point: x, y = random numbers of the field, z = metres to its edge, w = row direction (radians).
#ifndef TERRAIN_FIELDS_INC
#define TERRAIN_FIELDS_INC
vec2 field_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
vec4 field_at(vec2 xz) {
	// Slow bends so that lanes follow the land, then rows of blocks, each split once or twice.
	xz += vec2(sin(xz.y * 0.0011) + 0.5 * sin(xz.y * 0.0031 + 1.7), sin(xz.x * 0.0013 + 0.6) + 0.5 * sin(xz.x * 0.0027)) * 70.0;
	const float a = 0.35;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * xz;
	float row = floor(p.y / 420.0);
	vec2 r = field_hash(vec2(row, 7.0));
	float w = 380.0 + 260.0 * r.y;
	float x = p.x + r.x * 600.0, col = floor(x / w);
	vec2 lo = vec2(col * w, row * 420.0), q = vec2(x, p.y), size = vec2(w, 420.0), id = vec2(col, row);
	float edge = min(min(q.x - lo.x, lo.x + size.x - q.x), min(q.y - lo.y, lo.y + size.y - q.y));
	for (int i = 0; i < 2; i++) {
		vec2 h = field_hash(id + float(i) * 17.3);
		if (h.x < 0.22 * float(i)) break;
		vec2 ax = size.x > size.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		float part = 0.35 + 0.3 * h.y, along = dot(q - lo, ax) - dot(size, ax) * part, side = step(0.0, along);
		edge = min(edge, abs(along));
		lo += ax * size * part * side;
		size *= mix(vec2(1.0), vec2(mix(part, 1.0 - part, side)), ax);
		id = id * 2.0 + vec2(side, 31.0 + float(i));
	}
	vec2 h = field_hash(id + 3.1);
	return vec4(h, edge, a + (size.x > size.y ? 0.0 : 1.5708));
}
#endif
