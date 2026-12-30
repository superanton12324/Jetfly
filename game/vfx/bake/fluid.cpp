// Smoke, fire and water flip-books for the effects. A small 3D fluid solver plus a six-direction light bake.
//   clang++ -O3 -ffast-math -std=c++20 fluid.cpp -o fluid && ./fluid <explosion|puff|column|spray|noise|scorch> <outdir> [grid]
// Each frame is stored as seen from +z: A = light from right, top, front + opacity; B = light from left, bottom, back + heat.
// C holds the projected motion between frames, so the shader can blend frames without ghosting.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cstring>
#include <vector>
#include <string>
#include <algorithm>
#include <dispatch/dispatch.h>
using std::vector; using std::max; using std::min;
typedef vector<float> F;
static int N = 128;
static inline size_t id(int x, int y, int z) { return (size_t(z) * N + y) * N + x; }
template <class T> void par(int n, T f) {
	dispatch_apply(n, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^(size_t i) { f(int(i)); });
}
static float clampf(float x, float a, float b) { return x < a ? a : (x > b ? b : x); }
static float mixf(float a, float b, float t) { return a + (b - a) * t; }
static float sstep(float a, float b, float x) { float t = clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }

static uint32_t hashu(int x, int y, int z, int s) {
	uint32_t h = x * 374761393u + y * 668265263u + z * 2147483647u + s * 1274126177u;
	h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16; h *= 2246822519u; return h ^ (h >> 13);
}
static float rnd(int x, int y, int z, int s) { return (hashu(x, y, z, s) & 0xffffff) / 16777215.f; }
static int wrap(int a, int p) { return p ? ((a % p) + p) % p : a; }
static float vnoise(float x, float y, float z, int s, int p = 0) {
	int ix = floorf(x), iy = floorf(y), iz = floorf(z);
	float fx = x - ix, fy = y - iy, fz = z - iz;
	auto q = [](float t) { return t * t * t * (t * (t * 6 - 15) + 10); };
	float u = q(fx), v = q(fy), w = q(fz), r = 0;
	for (int k = 0; k < 8; k++) {
		int a = k & 1, b = (k >> 1) & 1, c = k >> 2;
		uint32_t h = hashu(wrap(ix + a, p), wrap(iy + b, p), wrap(iz + c, p), s);
		float gx = ((h & 255) / 127.5f - 1), gy = (((h >> 8) & 255) / 127.5f - 1), gz = (((h >> 16) & 255) / 127.5f - 1);
		r += (a ? u : 1 - u) * (b ? v : 1 - v) * (c ? w : 1 - w) * (gx * (fx - a) + gy * (fy - b) + gz * (fz - c));
	}
	return r;
}
static float fbm(float x, float y, float z, int s, int oct) {
	float a = 1, r = 0; for (int i = 0; i < oct; i++) { r += a * vnoise(x, y, z, s + i); x *= 2.03f; y *= 2.03f; z *= 2.03f; a *= .5f; } return r;
}

static float samp(const F &f, float x, float y, float z) {
	x = clampf(x, 0, N - 1.001f); y = clampf(y, 0, N - 1.001f); z = clampf(z, 0, N - 1.001f);
	int i = x, j = y, k = z; float a = x - i, b = y - j, c = z - k;
	const float *p = &f[id(i, j, k)]; size_t Y = N, Z = size_t(N) * N;
	float e = mixf(mixf(p[0], p[1], a), mixf(p[Y], p[Y + 1], a), b);
	float g = mixf(mixf(p[Z], p[Z + 1], a), mixf(p[Z + Y], p[Z + Y + 1], a), b);
	return mixf(e, g, c);
}

struct Sim {
	F u, v, w, d, t, p, q, a, b, c, dv;
	bool ground = false;
	float conf = 0.2f;
	Sim() { size_t n = size_t(N) * N * N; for (F *f : {&u, &v, &w, &d, &t, &p, &q, &a, &b, &c, &dv}) f->assign(n, 0.f); }
	void advect(F &f, float dt, bool sharp) {
		par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			size_t i = id(x, y, z); q[i] = samp(f, x - dt * u[i], y - dt * v[i], z - dt * w[i]); } });
		if (sharp) {
			// MacCormack: run back again, correct by half the error, stay inside the source values.
			par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
				size_t i = id(x, y, z);
				float back = samp(q, x + dt * u[i], y + dt * v[i], z + dt * w[i]);
				float r = q[i] + 0.5f * (f[i] - back);
				float px = clampf(x - dt * u[i], 0, N - 1.001f), py = clampf(y - dt * v[i], 0, N - 1.001f), pz = clampf(z - dt * w[i], 0, N - 1.001f);
				size_t o = id(px, py, pz); float lo = 1e9, hi = -1e9;
				for (int k = 0; k < 8; k++) { float s = f[o + (k & 1) + ((k >> 1) & 1) * size_t(N) + (k >> 2) * size_t(N) * N]; lo = min(lo, s); hi = max(hi, s); }
				p[i] = clampf(r, lo, hi); } });
			f.swap(p);
		} else f.swap(q);
	}
	void confine(float dt) {
		par(N - 2, [&](int zz) { int z = zz + 1; for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++) {
			size_t i = id(x, y, z), Y = N, Z = size_t(N) * N;
			a[i] = .5f * ((w[i + Y] - w[i - Y]) - (v[i + Z] - v[i - Z]));
			b[i] = .5f * ((u[i + Z] - u[i - Z]) - (w[i + 1] - w[i - 1]));
			c[i] = .5f * ((v[i + 1] - v[i - 1]) - (u[i + Y] - u[i - Y]));
			q[i] = sqrtf(a[i] * a[i] + b[i] * b[i] + c[i] * c[i]); } });
		par(N - 4, [&](int zz) { int z = zz + 2; for (int y = 2; y < N - 2; y++) for (int x = 2; x < N - 2; x++) {
			size_t i = id(x, y, z), Y = N, Z = size_t(N) * N;
			float gx = q[i + 1] - q[i - 1], gy = q[i + Y] - q[i - Y], gz = q[i + Z] - q[i - Z];
			float l = 1.f / (sqrtf(gx * gx + gy * gy + gz * gz) + 1e-4f); gx *= l; gy *= l; gz *= l;
			float k = conf * dt;
			u[i] += k * (gy * c[i] - gz * b[i]); v[i] += k * (gz * a[i] - gx * c[i]); w[i] += k * (gx * b[i] - gy * a[i]); } });
	}
	void project(int iters) {
		size_t Y = N, Z = size_t(N) * N;
		par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			size_t i = id(x, y, z); p[i] *= .6f;
			if (x < 1 || y < 1 || z < 1 || x > N - 2 || y > N - 2 || z > N - 2) { q[i] = 0; p[i] = 0; continue; }
			float vd = (ground && y == 1) ? -v[i] : v[i - Y];
			q[i] = .5f * (u[i + 1] - u[i - 1] + v[i + Y] - vd + w[i + Z] - w[i - Z]) - dv[i]; } });
		for (int it = 0; it < iters; it++) for (int col = 0; col < 2; col++)
			par(N - 2, [&](int zz) { int z = zz + 1; for (int y = 1; y < N - 1; y++) for (int x = 1 + ((y + z + col) & 1); x < N - 1; x += 2) {
				size_t i = id(x, y, z); float dn = (ground && y == 1) ? p[i] : p[i - Y];
				float r = (p[i + 1] + p[i - 1] + p[i + Y] + dn + p[i + Z] + p[i - Z] - q[i]) / 6.f;
				p[i] += 1.75f * (r - p[i]); } });
		par(N - 2, [&](int zz) { int z = zz + 1; for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++) {
			size_t i = id(x, y, z); float dn = (ground && y == 1) ? p[i] : p[i - Y];
			u[i] -= .5f * (p[i + 1] - p[i - 1]); v[i] -= .5f * (p[i + Y] - dn); w[i] -= .5f * (p[i + Z] - p[i - Z]);
			if (ground && y == 1) v[i] = max(v[i], 0.f); } });
	}
};

struct Atlas {
	int S, C; vector<uint8_t> A, B, M;
	int ms = 64;
	Atlas(int s, int cols) : S(s), C(cols), A(size_t(s) * s * cols * cols * 4), B(A.size()), M(size_t(64) * 64 * cols * cols * 4, 128) {}
	static uint8_t b8(float v) { return uint8_t(clampf(v, 0, 1) * 255.f + .5f); }
	void save(const std::string &base) {
		auto wr = [&](const char *e, vector<uint8_t> &v, int side) { FILE *f = fopen((base + e).c_str(), "wb"); int h[2] = {side, side}; fwrite(h, 4, 2, f); fwrite(v.data(), 1, v.size(), f); fclose(f); };
		wr("_a.raw", A, S * C); wr("_b.raw", B, S * C); wr("_m.raw", M, ms * C);
	}
	// sigma: opacity per unit density across the whole box. frame_dt: solver time from this frame to the next.
	void frame(int n, const F &d, const F *heat, const F *u, const F *v, float sigma, float ls, float frame_dt) {
		float k = sigma / N, kl = ls / N;
		static F L[6];
		for (auto &l : L) l.resize(d.size());
		// Light sweeps. Neighbour mixing on the way spreads the light like soft scattering.
		par(6, [&](int s) {
			F cur(size_t(N) * N, 1.f), nx(size_t(N) * N);
			int ax = s % 3; bool pos = s < 3;
			for (int step = 0; step < N; step++) {
				int c = pos ? N - 1 - step : step;
				for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
					size_t q = ax == 0 ? id(c, i, j) : ax == 1 ? id(i, c, j) : id(i, j, c);
					size_t m = size_t(j) * N + i;
					L[s][q] = cur[m]; nx[m] = cur[m] * expf(-d[q] * kl);
				}
				for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
					size_t m = size_t(j) * N + i;
					float o = nx[m];
					float e = nx[size_t(j) * N + min(i + 2, N - 1)] + nx[size_t(j) * N + max(i - 2, 0)] + nx[size_t(min(j + 2, N - 1)) * N + i] + nx[size_t(max(j - 2, 0)) * N + i];
					cur[m] = o * .8f + e * .05f;
				}
			}
		});
		int ox = (n % C) * S, oy = (n / C) * S;
		par(S, [&](int py) { for (int px = 0; px < S; px++) {
			float x = (px + .5f) / S * N - .5f, y = (1.f - (py + .5f) / S) * N - .5f;
			float T = 1, l[6] = {0}, h = 0, W = 0;
			for (int z = N - 1; z >= 0 && T > .004f; z--) {
				float den = samp(d, x, y, z);
				float hh = heat ? samp(*heat, x, y, z) : 0.f;
				if (den < 1e-4f && hh < 1e-3f) continue;
				float a = 1.f - expf(-den * k), wgt = T * a;
				for (int s = 0; s < 6; s++) l[s] += wgt * samp(L[s], x, y, z);
				h += T * hh * (3.5f / N) * 4.f; W += wgt; T *= 1.f - a;
			}
			float edge = 1.f; { float e = min(min(px, S - 1 - px), min(py, S - 1 - py)) / float(S); edge = sstep(0.f, .05f, e); }
			float al = (1.f - T) * edge; float iw = W > 1e-4f ? 1.f / W : 0.f;
			if (W <= 1e-4f) for (int s = 0; s < 6; s++) l[s] = .6f; else for (int s = 0; s < 6; s++) l[s] *= iw;
			size_t o = (size_t(oy + py) * S * C + ox + px) * 4;
			A[o] = b8(l[0]); A[o + 1] = b8(l[1]); A[o + 2] = b8(l[2]); A[o + 3] = b8(al);
			B[o] = b8(l[3]); B[o + 1] = b8(l[4]); B[o + 2] = b8(l[5]); B[o + 3] = b8(h * edge);
		} });
		if (!u) return;
		int mx = (n % C) * ms, my = (n / C) * ms;
		par(ms, [&](int py) { for (int px = 0; px < ms; px++) {
			float x = (px + .5f) / ms * N, y = (1.f - (py + .5f) / ms) * N, sx = 0, sy = 0, W = 1e-5f;
			for (int z = 0; z < N; z += 2) { float den = samp(d, x, y, z) + (heat ? samp(*heat, x, y, z) : 0); sx += den * samp(*u, x, y, z); sy += den * samp(*v, x, y, z); W += den; }
			// Shift in cell widths over one frame, 0.25 of a cell = full scale.
			float dx = sx / W * frame_dt / N, dy = -sy / W * frame_dt / N;
			size_t o = (size_t(my + py) * ms * C + mx + px) * 4;
			M[o] = b8(.5f + dx * 2.f); M[o + 1] = b8(.5f + dy * 2.f); M[o + 2] = 128; M[o + 3] = 255;
		} });
	}
};

static void explosion(const std::string &out) {
	Sim s; s.ground = true; s.conf = .42f; Atlas at(256, 8);
	float U = N / 128.f, cy = N * .10f;
	const int sub = 4;
	for (int f = 0; f < 64; f++) {
		// Time runs fast at first (the burst) and slows down.
		float dtf = mixf(2.0f, 4.4f, sstep(2, 36, f)), dt = dtf / sub;
		for (int k = 0; k < sub; k++) {
			float tm = f + k / float(sub);
			float burst = tm < 4.f ? 1.f - tm / 4.f : 0.f;
			par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
				size_t i = id(x, y, z);
				float dx = (x - N * .5f) / N, dy = (y - cy) / N, dz = (z - N * .5f) / N;
				s.dv[i] = 0;
				if (burst > 0) {
					float r = sqrtf(dx * dx + dy * dy * 1.2f + dz * dz) + 1e-4f;
					float ax = dx / r, ay = dy / r, az = dz / r;
					// Lobes: some directions are thrown out faster than others.
					float lobe = fbm(ax * 2.6f + 5, ay * 2.6f, az * 2.6f, 71, 4);
					float n = fbm(dx * 15 + 7, dy * 15 + tm * .3f, dz * 15, 11, 4);
					float m = sstep(.125f, .06f, r + n * .05f - lobe * .05f);
					if (m > 0) {
						float sp = burst * m * U * (7.6f + 5.0f * lobe + 4.2f * n) * min(1.f, r / .05f);
						s.u[i] = mixf(s.u[i], ax * sp, .6f * m); s.v[i] = mixf(s.v[i], (ay * .85f + .35f) * sp, .6f * m); s.w[i] = mixf(s.w[i], az * sp, .6f * m);
						s.dv[i] = m * burst * .16f;
						s.d[i] = max(s.d[i], m * (.9f + 1.1f * n)); s.t[i] = max(s.t[i], m * (1.15f + 1.5f * n + .5f * lobe));
					}
				}
				float T = s.t[i], D = s.d[i];
				s.v[i] += dt * (T * .135f + min(D, 1.f) * .024f * sstep(4, 14, f)) * U;
				// Fire cools by radiation and turns into soot on the way.
				float cool = (.008f + .030f * T * T) * dt;
				if (T > .10f) s.d[i] = min(D + dt * .030f * T, 2.0f);
				s.t[i] = max(0.f, T - cool); s.d[i] *= 1.f - .0045f * dt;
				float drag = 1.f - .016f * dt; s.u[i] *= drag; s.v[i] *= drag; s.w[i] *= drag;
			} });
			s.conf = mixf(.42f, .13f, sstep(5, 22, f)); s.confine(dt); s.project(50);
			F u0 = s.u, v0 = s.v, w0 = s.w;
			s.advect(s.d, dt, true); s.advect(s.t, dt, true);
			F nu = s.u, nv = s.v, nw = s.w;
			s.advect(nu, dt, true); s.advect(nv, dt, true); s.advect(nw, dt, true);
			s.u.swap(nu); s.v.swap(nv); s.w.swap(nw);
		}
		F D = s.d; float fade = 1.f - sstep(42, 64, f);
		par(N, [&](int z) { for (size_t i = id(0, 0, z), e = i + size_t(N) * N; i < e; i++) D[i] *= fade; });
		at.frame(f, D, &s.t, &s.u, &s.v, 34.f, 24.f, mixf(2.0f, 4.4f, sstep(2, 36, f + 1)));
		if (f % 8 == 0) { fprintf(stderr, "explosion %d\n", f); }
	}
	at.save(out + "/explosion");
}

// One drifting ball of smoke that rolls, grows and thins out.
static void puff(const std::string &out) {
	Sim s; s.conf = .30f; Atlas at(256, 8);
	const int sub = 2;
	par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		size_t i = id(x, y, z); float dx = (x + .5f) / N - .5f, dy = (y + .5f) / N - .5f, dz = (z + .5f) / N - .5f;
		float r = sqrtf(dx * dx + dy * dy + dz * dz), n = fbm(dx * 9 + 3, dy * 9, dz * 9 + 5, 3, 5), g = fbm(dx * 4, dy * 4 + 9, dz * 4, 23, 2);
		s.d[i] = sstep(.24f, .13f, r + n * .13f + g * .12f) * (1.f + .5f * n);
		float a = sstep(.36f, .10f, r) * N / 128.f;
		s.u[i] = a * (1.9f * fbm(dx * 6, dy * 6, dz * 6, 100, 3) + dx * .3f);
		s.v[i] = a * (1.9f * fbm(dx * 6, dy * 6, dz * 6, 200, 3) + dy * .3f);
		s.w[i] = a * (1.9f * fbm(dx * 6, dy * 6, dz * 6, 300, 3) + dz * .3f);
	} });
	for (int f = 0; f < 64; f++) {
		float dt = .65f;
		F D = s.d;   // round mask, so the box never shows
		par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			float dx = (x + .5f) / N - .5f, dy = (y + .5f) / N - .5f, dz = (z + .5f) / N - .5f, r = sqrtf(dx * dx + dy * dy + dz * dz);
			D[id(x, y, z)] *= sstep(.43f, .20f, r + .20f * fbm(dx * 6, dy * 6, dz * 6, 55, 4)); } });
		at.frame(f, D, nullptr, &s.u, &s.v, 30.f, 16.f, dt * sub);
		for (int k = 0; k < sub; k++) {
			s.confine(dt); s.project(20);
			s.advect(s.d, dt, true);
			F nu = s.u, nv = s.v, nw = s.w;
			s.advect(nu, dt, false); s.advect(nv, dt, false); s.advect(nw, dt, false);
			s.u.swap(nu); s.v.swap(nv); s.w.swap(nw);
			// A light push outwards keeps the ball growing after the first roll.
			par(N, [&](int z) { for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) { size_t i = id(x, y, z);
				float dx = (x + .5f) / N - .5f, dy = (y + .5f) / N - .5f, dz = (z + .5f) / N - .5f;
				float g = .0035f * dt * N / 128.f * sstep(.5f, .3f, sqrtf(dx * dx + dy * dy + dz * dz));
				s.u[i] += dx * g * 2; s.v[i] += dy * g * 2; s.w[i] += dz * g * 2; s.d[i] *= 1.f - .010f * dt; } });
		}
		if (f % 16 == 0) fprintf(stderr, "puff %d\n", f);
	}
	at.save(out + "/puff");
}

// Water: droplets with air drag, collected in the grid and lit like smoke.
static void water(const std::string &out, bool column) {
	Atlas at(256, 8);
	const int P = column ? 900000 : 500000;
	struct D { float x, y, z, u, v, w, m, drag, born; };
	vector<D> ps(P);
	for (int i = 0; i < P; i++) {
		auto r = [&](int k) { return rnd(i, k, 0, column ? 5 : 9); };
		D &d = ps[i]; float an = r(0) * 6.2832f; float fine = r(1);
		// Fingers: droplets share a direction and speed with their neighbours.
		int fg = int(r(2) * r(2) * (column ? 900 : 700)); auto h = [&](int k) { return rnd(fg, k, 7, 77); };
		if (column) {
			bool crown = h(0) < .42f;
			float fa = h(1) * 6.2832f, sp = crown ? mixf(.30f, .74f, h(2)) : mixf(.45f, 1.22f, h(2) * .9f);
			float el = crown ? mixf(.75f, 1.15f, h(3)) : mixf(1.18f, 1.565f, powf(h(3), .6f));
			sp *= mixf(.35f, 1.f, powf(r(3), .55f));
			fa += (r(4) - .5f) * .10f; el += (r(5) - .5f) * .035f;
			float rad = crown ? .065f : .045f * sqrtf(r(6));
			d = {cosf(fa) * rad, 0, sinf(fa) * rad, cosf(el) * cosf(fa) * sp, sinf(el) * sp, cosf(el) * sinf(fa) * sp, mixf(.5f, 1.4f, r(7)), mixf(.25f, 1.5f, fine * fine), (crown ? 0.f : r(8) * .16f)};
		} else {
			float fa = h(1) * 6.2832f, el = mixf(.45f, 1.45f, h(3)), sp = mixf(.28f, .92f, h(2)) * mixf(.3f, 1.f, r(3));
			fa += (r(4) - .5f) * .16f; el += (r(5) - .5f) * .08f;
			d = {(h(6) - .5f) * .20f + (r(6) - .5f) * .012f, 0, (h(8) - .5f) * .20f + (r(8) - .5f) * .012f, cosf(el) * cosf(fa) * sp, sinf(el) * sp, cosf(el) * sinf(fa) * sp, mixf(.5f, 1.3f, r(7)), mixf(.4f, 2.6f, fine), h(9) * .22f};
		}
		(void)an;
	}
	const float dur = column ? 2.35f : 1.35f, g = column ? .62f : .55f;
	F G(size_t(N) * N * N), T(size_t(N) * N * N);
	float t = 0;
	for (int f = 0; f < 64; f++) {
		float t1 = dur * powf((f + 1) / 64.f, 1.25f);
		while (t < t1) {
			float dt = min(.01f, t1 - t + 1e-5f); t += dt;
			par(64, [&](int c) { for (int i = c; i < P; i += 64) { D &d = ps[i]; if (t < d.born || d.y < 0) continue;
				float k = expf(-d.drag * dt); d.u *= k; d.v = d.v * k - g * dt; d.w *= k; d.x += d.u * dt; d.y += d.v * dt; d.z += d.w * dt; } });
		}
		std::fill(G.begin(), G.end(), 0.f);
		float fade = 1.f - sstep(46, 64, f);
		for (auto &d : ps) {
			if (d.y < 0 || t < d.born) continue;
			float s = column ? .80f : .95f;
			float x = (.5f + d.x * s) * N - .5f, y = (.015f + d.y * s) * N, z = (.5f + d.z * s) * N - .5f;
			if (x < 1 || y < 1 || z < 1 || x > N - 3 || y > N - 3 || z > N - 3) continue;
			int i = x, j = y, k = z; float a = x - i, b = y - j, c = z - k;
			float m = d.m * (N / 128.f) * (N / 128.f) * .13f;
			for (int q = 0; q < 8; q++) G[id(i + (q & 1), j + ((q >> 1) & 1), k + (q >> 2))] += m * ((q & 1) ? a : 1 - a) * (((q >> 1) & 1) ? b : 1 - b) * ((q >> 2) ? c : 1 - c);
		}
		// Fine mist: a softened copy under the droplets.
		T = G;
		for (int pass = 0; pass < 2; pass++) for (int ax = 0; ax < 3; ax++) {
			F Q = T; size_t o = ax == 0 ? 1 : ax == 1 ? N : size_t(N) * N;
			par(N - 6, [&](int zz) { int z = zz + 3; for (int y = 3; y < N - 3; y++) for (int x = 3; x < N - 3; x++) { size_t i = id(x, y, z);
				T[i] = (Q[i] * 2 + Q[i - o] * 1.5f + Q[i + o] * 1.5f + Q[i - 2 * o] + Q[i + 2 * o] + .5f * (Q[i - 3 * o] + Q[i + 3 * o])) / 8.f; } });
		}
		par(N, [&](int z) { for (size_t i = id(0, 0, z), e = i + size_t(N) * N; i < e; i++) G[i] = (min(G[i], 8.f) * .85f + T[i] * T[i] / (T[i] + .5f) * .28f) * fade; });
		at.frame(f, G, nullptr, nullptr, nullptr, column ? 20.f : 17.f, 11.f, 0);
		if (f % 16 == 0) fprintf(stderr, "water %d\n", f);
	}
	at.save(out + (column ? "/column" : "/spray"));
}

// Tiling 3D noise: r = billowy, g = fine billow, b = smooth, a = wispy.
static void noise3(const std::string &out) {
	const int S = 64; vector<uint8_t> v(S * S * S * 4);
	auto worley = [&](float x, float y, float z, int p, int s) {
		x *= p; y *= p; z *= p; int ix = floorf(x), iy = floorf(y), iz = floorf(z); float b = 9;
		for (int k = -1; k < 2; k++) for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) {
			int a = wrap(ix + i, p), c = wrap(iy + j, p), e = wrap(iz + k, p);
			float dx = ix + i + rnd(a, c, e, s) - x, dy = iy + j + rnd(a, c, e, s + 1) - y, dz = iz + k + rnd(a, c, e, s + 2) - z;
			b = min(b, dx * dx + dy * dy + dz * dz); }
		return 1.f - min(1.f, sqrtf(b)); };
	par(S, [&](int z) { for (int y = 0; y < S; y++) for (int x = 0; x < S; x++) {
		float a = (x + .5f) / S, b = (y + .5f) / S, c = (z + .5f) / S;
		float w = worley(a, b, c, 4, 1) * .6f + worley(a, b, c, 8, 11) * .28f + worley(a, b, c, 16, 21) * .12f;
		float w2 = worley(a, b, c, 10, 31) * .65f + worley(a, b, c, 20, 41) * .35f;
		float p = 0, am = 1; for (int o = 0, f = 4; o < 4; o++, f *= 2, am *= .5f) p += am * vnoise(a * f, b * f, c * f, 61 + o, f);
		float r = 0; am = 1; for (int o = 0, f = 4; o < 4; o++, f *= 2, am *= .55f) r += am * (1.f - fabsf(vnoise(a * f, b * f, c * f, 81 + o, f)) * 2.6f);
		uint8_t *q = &v[(size_t(z) * S + y) * S * 4 + x * 4];
		q[0] = Atlas::b8((w - .25f) * 1.6f); q[1] = Atlas::b8((w2 - .2f) * 1.5f); q[2] = Atlas::b8(.5f + p * .62f); q[3] = Atlas::b8((r / 2.1f - .35f) * 1.7f);
	} });
	FILE *f = fopen((out + "/noise3.raw").c_str(), "wb"); int h[2] = {S, S}; fwrite(h, 4, 2, f); fwrite(v.data(), 1, v.size(), f); fclose(f);
}

static void scorch(const std::string &out) {
	const int S = 1024; vector<uint8_t> v(size_t(S) * S * 4);
	par(S, [&](int y) { for (int x = 0; x < S; x++) {
		float a = (x + .5f) / S * 2 - 1, b = (y + .5f) / S * 2 - 1, r = sqrtf(a * a + b * b) + 1e-5f;
		float ca = a / r, sa = b / r;
		float ray = fbm(ca * 3.f, sa * 3.f, r * 1.5f, 5, 5) * .42f, n = fbm(a * 5, b * 5, 1.5f, 9, 6), fine = fbm(a * 22, b * 22, 4.5f, 19, 4);
		float edge = .52f + ray * .62f + n * .16f;
		float m = sstep(edge + .26f, edge - .34f, r) * (.80f + .35f * n);
		float specks = sstep(.18f, .42f, fine + .35f * n) * sstep(1.f, .45f, r) * .7f;
		m = max(m, specks * sstep(1.f, .7f, r)); m *= sstep(1.f, .82f, r);
		float ash = sstep(.32f, .05f, r + n * .2f) * .5f + max(0.f, fine) * .18f;
		size_t o = (size_t(y) * S + x) * 4;
		v[o] = Atlas::b8(.022f + ash * .10f); v[o + 1] = Atlas::b8(.019f + ash * .092f); v[o + 2] = Atlas::b8(.017f + ash * .085f); v[o + 3] = Atlas::b8(m * .93f);
	} });
	FILE *f = fopen((out + "/scorch.raw").c_str(), "wb"); int h[2] = {S, S}; fwrite(h, 4, 2, f); fwrite(v.data(), 1, v.size(), f); fclose(f);
}

int main(int c, char **v) {
	if (c < 3) return 2;
	if (c > 3) N = atoi(v[3]);
	std::string k = v[1], o = v[2];
	if (k == "explosion") explosion(o); else if (k == "puff") puff(o); else if (k == "column") water(o, true);
	else if (k == "spray") water(o, false); else if (k == "noise") noise3(o); else if (k == "scorch") scorch(o); else return 2;
	return 0;
}
