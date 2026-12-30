// Fast helpers for land.py (compiled by it with clang): drainage, least-cost roads, distance to lines.
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
typedef struct { float k; int32_t c; } It;
typedef struct { It *a; int n, cap; } Heap;
static void push(Heap *q, float k, int c) {
	if (q->n == q->cap) { q->cap = q->cap ? q->cap * 2 : 1 << 16; q->a = realloc(q->a, sizeof(It) * q->cap); }
	int i = q->n++;
	while (i) { int p = (i - 1) >> 1; if (q->a[p].k <= k) break; q->a[i] = q->a[p]; i = p; }
	q->a[i] = (It){k, c};
}
static It pop(Heap *q) {
	It r = q->a[0], l = q->a[--q->n]; int i = 0;
	for (;;) { int c = 2 * i + 1; if (c >= q->n) break; if (c + 1 < q->n && q->a[c + 1].k < q->a[c].k) c++; if (q->a[c].k >= l.k) break; q->a[i] = q->a[c]; i = c; }
	q->a[i] = l; return r;
}
static const int DX[8] = {1, -1, 0, 0, 1, 1, -1, -1}, DZ[8] = {0, 0, 1, -1, 1, -1, 1, -1};

// h: ground (raised to the pass height of closed basins on return); sink: 1 = open water. acc: rain in, drained rain out.
// rec: next cell downhill (-1 in sinks); order: cells from low to high.
// Flats and basins drain along the cheapest way through "rough", which gives a branching net.
void drain(int n, float *h, const uint8_t *sink, const float *rough, float *acc, int32_t *rec, int32_t *order) {
	int N = n * n, m = 0; Heap q = {0}; uint8_t *seen = calloc(N, 1); int32_t *par = malloc(4L * N);
	for (int c = 0; c < N; c++) { int x = c % n, z = c / n; if (sink[c] || !x || !z || x == n - 1 || z == n - 1) { seen[c] = 1; par[c] = -1; push(&q, h[c], c); } }
	while (q.n) {
		It t = pop(&q); int c = t.c, x = c % n, z = c / n; order[m++] = c;
		for (int d = 0; d < 8; d++) {
			int a = x + DX[d], b = z + DZ[d]; if (a < 0 || b < 0 || a >= n || b >= n) continue;
			int e = b * n + a; if (seen[e]) continue;
			seen[e] = 1; par[e] = c; { float up = h[c] + rough[e] * (d < 4 ? 1.f : 1.4142f); if (h[e] < up) { h[e] = up; seen[e] = 2; } } push(&q, h[e], e);
		}
	}
	for (int c = 0; c < N; c++) {
		if (par[c] < 0) { rec[c] = -1; continue; }
		int x = c % n, z = c / n, best = par[c]; float s = seen[c] == 2 ? 1e9f : 1e-6f;
		for (int d = 0; d < 8; d++) { int e = (z + DZ[d]) * n + x + DX[d]; float g = (h[c] - h[e]) / (d < 4 ? 1.f : 1.41421356f); if (g > s) { s = g; best = e; } }
		rec[c] = best;
	}
	for (int i = m - 1; i >= 0; i--) { int c = order[i]; if (rec[c] >= 0) acc[rec[c]] += acc[c]; }
	free(seen); free(par); free(q.a);
}

// Height above the channel that a cell drains to. chan: 1 = channel or water.
void hand(int n, const float *h, const uint8_t *chan, const int32_t *rec, const int32_t *order, float *out) {
	for (int i = 0; i < n * n; i++) { int c = order[i]; out[c] = chan[c] || rec[c] < 0 ? 0 : fmaxf(out[rec[c]] + h[c] - h[rec[c]], 0); }
}

// Cheapest way from src to any cell with goal = 1. mult: cost per metre, below 0 = closed. Returns the number of cells in path (goal first).
int route(int n, float cell, const float *h, const float *mult, int src, const uint8_t *goal, float g0, float gmax, float limit, int32_t *path, int maxlen) {
	static int SX[64], SZ[64], SK[64], ns = 0; static float SL[64];
	if (!ns) for (int b = -4; b <= 4; b++) for (int a = -4; a <= 4; a++) {
		int p = abs(a), q = abs(b), k = p > q ? p : q, g = p; for (int r = q; r;) { int t = g % r; g = r; r = t; }
		if (!k || g != 1 || (k == 4 && p + q != 5)) continue;       // 40 directions: 0, 14, 18, 27, 34, 45 degrees ...
		SX[ns] = a; SZ[ns] = b; SK[ns] = k; SL[ns++] = sqrtf(a * a + b * b);
	}
	int N = n * n, end = -1, k = 0; float *D = malloc(4L * N); int32_t *P = malloc(4L * N); Heap q = {0};
	for (int i = 0; i < N; i++) D[i] = 1e30f;
	D[src] = 0; P[src] = -1; push(&q, 0, src);
	while (q.n) {
		It t = pop(&q); int c = t.c; if (t.k > D[c]) continue; if (goal[c]) { end = c; break; } if (t.k > limit) break;
		int x = c % n, z = c / n;
		for (int d = 0; d < ns; d++) {
			int a = x + SX[d], b = z + SZ[d]; if (a < 0 || b < 0 || a >= n || b >= n) continue;
			int e = b * n + a, s = SK[d]; float m = mult[e]; if (m < 0) continue; m = .5f * (m + fabsf(mult[c])); float l = SL[d] * cell, g = fabsf(h[e] - h[c]) / l; if (g > gmax) continue;
			int ok = 1; float dev = 0;
			for (int i = 1; i < s && ok; i++) { int u = z + (int)lrintf(SZ[d] * (float)i / s), v = x + (int)lrintf(SX[d] * (float)i / s); float mm = mult[u * n + v]; if (mm < 0) ok = 0; m += mm; float y = h[u * n + v] - h[c] - (h[e] - h[c]) * i / s; dev = fmaxf(dev, fabsf(y)); }
			if (!ok || dev > 10) continue;
			m /= s; float w = D[c] + l * (m * (1 + (g / g0) * (g / g0)) + dev * .4f); if (w < D[e]) { D[e] = w; P[e] = c; push(&q, w, e); }
		}
	}
	for (int c = end; c >= 0 && k < maxlen; c = P[c]) path[k++] = c;
	free(D); free(P); free(q.a); return k;
}

// Running water cuts gullies: steps of implicit stream power with the drainage of the moment. K: strength per cell (0 = stays).
void gully(int n, float cell, float *h, const uint8_t *sink, const float *rough, const float *K, float m, float amax, int steps) {
	int N = n * n; float *f = malloc(4L * N), *acc = malloc(4L * N); int32_t *rec = malloc(4L * N), *order = malloc(4L * N);
	for (int s = 0; s < steps; s++) {
		memcpy(f, h, 4L * N); for (int c = 0; c < N; c++) acc[c] = cell * cell;
		drain(n, f, sink, rough, acc, rec, order);
		for (int i = 0; i < N; i++) { int c = order[i], r = rec[c]; if (r < 0 || K[c] <= 0 || h[r] >= h[c]) continue; float dx = (abs(c - r) == 1 || abs(c - r) == n) ? cell : cell * 1.41421356f, k = K[c] * powf(fminf(acc[c], amax), m) / dx; h[c] = (h[c] + k * h[r]) / (1 + k); }
	}
	free(f); free(acc); free(rec); free(order);
}

// Distance to the nearest of m lines (x0 z0 x1 z1 w0 w1, w = half width), counted from the edge. D and W keep earlier lines.
void lines(int n, float size, const float *s, int m, float reach, float *D, float *W) {
	float cell = size / n;
	for (int k = 0; k < m; k++, s += 6) {
		int i0 = fmaxf((fminf(s[0], s[2]) - reach + size / 2) / cell, 0), i1 = fminf((fmaxf(s[0], s[2]) + reach + size / 2) / cell, n - 1), j0 = fmaxf((fminf(s[1], s[3]) - reach + size / 2) / cell, 0), j1 = fminf((fmaxf(s[1], s[3]) + reach + size / 2) / cell, n - 1);
		float dx = s[2] - s[0], dz = s[3] - s[1], l = dx * dx + dz * dz + 1e-9f;
		for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) {
			float x = (i + .5f) * cell - size / 2 - s[0], z = (j + .5f) * cell - size / 2 - s[1], t = (x * dx + z * dz) / l; t = t < 0 ? 0 : t > 1 ? 1 : t;
			float d = sqrtf((x - t * dx) * (x - t * dx) + (z - t * dz) * (z - t * dz)), w = s[4] + (s[5] - s[4]) * t; int c = j * n + i;
			if (d < reach && d - w < D[c] - W[c]) { D[c] = d; W[c] = w; }
		}
	}
}

// The same, but keeps the height along the line of the nearest point (x0 z0 x1 z1 y0 y1), for cutting beds and roads.
void levels(int n, float size, const float *s, int m, float reach, float *D, float *Y) {
	float cell = size / n;
	for (int k = 0; k < m; k++, s += 6) {
		int i0 = fmaxf((fminf(s[0], s[2]) - reach + size / 2) / cell, 0), i1 = fminf((fmaxf(s[0], s[2]) + reach + size / 2) / cell, n - 1), j0 = fmaxf((fminf(s[1], s[3]) - reach + size / 2) / cell, 0), j1 = fminf((fmaxf(s[1], s[3]) + reach + size / 2) / cell, n - 1);
		float dx = s[2] - s[0], dz = s[3] - s[1], l = dx * dx + dz * dz + 1e-9f;
		for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) {
			float x = (i + .5f) * cell - size / 2 - s[0], z = (j + .5f) * cell - size / 2 - s[1], t = (x * dx + z * dz) / l; t = t < 0 ? 0 : t > 1 ? 1 : t;
			float d = sqrtf((x - t * dx) * (x - t * dx) + (z - t * dz) * (z - t * dz)); int c = j * n + i;
			if (d < reach && d < D[c]) { D[c] = d; Y[c] = s[4] + (s[5] - s[4]) * t; }
		}
	}
}
