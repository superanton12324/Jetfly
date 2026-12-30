"""Shapes that several aircraft share: canopy, legs, stores, lamps."""
import numpy as np, math
from airlib import *

def canopy(pl, body, s0, s1, a_half, crown, frames, node='Canopy', open_at=None, frame_col=(.10, .105, .11), nu=30, nv=22, blend=.35, thick=.022, power=.9, frame_w=.05):
    """Glass bubble over a hole in the body. crown = table (station, height). frames = stations of the arches."""
    crown = np.asarray(crown, float); aL, aR = .5 - a_half, .5 + a_half
    def fn(S, F, off=0.):
        """F runs -1 (right sill) .. 1 (left sill)."""
        S, F = np.broadcast_arrays(np.asarray(S, float), np.asarray(F, float)); base = body.at(S, .5 + F*a_half); r = body.at(S, np.full_like(S, aL)); top = pchip(crown[:, 0], crown[:, 1], S); q = F*np.pi/2
        P = np.stack([r[..., 0]*0 + abs(r[..., 0])*-np.sin(q) if False else -abs(r[..., 0])*np.sin(q), r[..., 1] + (np.maximum(top, body.at(S, .5)[..., 1]) - r[..., 1])*np.abs(np.cos(q))**power, r[..., 2]], -1)
        w = sm(s0, s0 + blend, S)*(1 - sm(s1 - blend, s1, S)); w = w[..., None]**.6; P = base*(1 - w) + P*w
        if np.any(off): n = np.stack([-np.sin(q), .15 + np.cos(q), 0*q], -1); n /= np.linalg.norm(n, axis=-1)[..., None]; P = P + n*np.asarray(off)[..., None] if np.ndim(off) else P + n*off
        return P
    F = np.linspace(-1, 1, nv + 1)[None]; S = np.linspace(s0, s1, nu + 1)[:, None]; P = fn(S, F); c = P.mean(1, keepdims=True); ref = (P - c + (0, .2, 0)).reshape(-1, 3)
    pl.add('Glass', orient(grid(P, slot='glass'), ref))
    def bar(sa, sb, fa, fb, n, m):
        S = np.linspace(sa, sb, n + 1)[:, None]; F = np.linspace(fa, fb, m + 1)[None]; o = fn(S, F, .008); i = fn(S, F, .008 - thick); k = o - o.mean((0, 1)) + (0, .2, 0) if fb - fa > 1 else o - fn(S, F, -.3)
        return slab(o, i, k.reshape(-1, 3), slot='detail', col=frame_col, rough=.42)
    for f in frames: w = frame_w if np.isscalar(f) else f[1]; f = f if np.isscalar(f) else f[0]; pl.add(node, bar(max(f - w/2, s0), min(f + w/2, s1), -1, 1, 2, nv + 8))
    for e in (-1, 1): pl.add(node, bar(s0, s1, e*.90 if e > 0 else -1., 1. if e > 0 else -.90, nu + 10, 2))
    return fn

def tub(pl, body, s0, s1, a_half, inner, node='Body', col=(.09, .095, .10), depth=.75):
    """Dark strip from the edge of the hole in to the cockpit, and walls down."""
    S = np.linspace(s0, s1, 25); R = body.at(S, .5 - a_half); L = body.at(S, .5 + a_half); w = np.minimum(np.abs(R[:, 0]) - .015, inner)
    for P, e in ((R, 1), (L, -1)):
        x = np.sign(P[:, 0])*w; q = P.copy(); q[:, 0] = x; q[:, 1] -= .03; d = q.copy(); d[:, 1] -= depth
        pl.add(node, strip(P, q, out=(0, 1, 0), col=(.03, .031, .033), rough=.75), strip(q, d, out=(-np.sign(P[0, 0]), 0, 0), col=col, rough=.7))
    for i, o in ((0, (0, 0, 1)), (-1, (0, 0, -1))):
        a, b = R[i], L[i]; x = np.linspace(a, b, 6); d = x.copy(); d[:, 1] -= depth; pl.add(node, strip(x, d, out=o, col=col, rough=.7))
    f = np.stack([R, L], 1); f[..., 1] -= depth; f[:, 0, 0] = w; f[:, 1, 0] = -w; pl.add(node, orient(grid(f, slot='detail', col=(.05, .05, .055), rough=.8), np.tile((0., 1, 0), (len(S)*2, 1))))

def oleo(top, foot, r=.055, lower=.62):
    """Shock strut: painted cylinder above, bright piston below."""
    a, b = np.asarray(top, float), np.asarray(foot, float); m = a + (b - a)*lower; d = (b - a)/np.linalg.norm(b - a)
    return [tube([a, m], r, 16, **WHITE), tube([m - d*.02, m + d*.02], r*1.22, 16, **STEEL), tube([a + (m - a)*.45, a + (m - a)*.52], r*1.25, 16, **WHITE)], [tube([m - d*.05, b], r*.68, 14, **CHROME)]

def links(a, b, back, r=.018):
    """Torque links behind a strut."""
    a, b, k = (np.asarray(q, float) for q in (a, b, back)); m = (a + b)/2 + k; out = []
    for x in (-.035, .035): out += [tube([a + (x, 0, 0), m + (x*.4, 0, 0)], r, 8, **WHITE), tube([m + (x*.4, 0, 0), b + (x, 0, 0)], r, 8, **WHITE)]
    out.append(tube([m - (.04, 0, 0), m + (.04, 0, 0)], r*1.2, 8, **STEEL)); return out

def hoses(points, n=2, r=.008): return [tube([np.asarray(p, float) + (.018*i, .0, .01*i) for p in points], r, 6, **DARK) for i in range(n)]

def lamp(at, r, col, emit, axis=(0, 0, -1), **k): return lathe([(0, r), (r*.45, r*.8), (r*.75, r*.4), (r*.85, .0005)], 12, at=at, axis=axis, col=col, rough=.12, emit=emit, **k)

def bomb(at, L=2.1, r=.17, col=(.14, .155, .12)):
    p = [lathe([(-L/2 + L*t, r*k) for t, k in ((0, .02), (.02, .22), (.06, .42), (.14, .72), (.24, .93), (.34, 1), (.58, 1), (.70, .88), (.80, .62), (.88, .42), (1, .40), (1, .01))], 20, col=col, rough=.55)]
    for i in range(4): a = math.pi/4 + i*math.pi/2; d = np.array((math.cos(a), math.sin(a), 0)); q = np.array([d*r*.4 + (0, 0, L*.30), d*r*1.45 + (0, 0, L*.38), d*r*1.45 + (0, 0, L*.5), d*r*.4 + (0, 0, L*.5)]); n = np.array((-d[1], d[0], 0))*.006; p.append(slab(np.array([[q[0] + n, q[1] + n], [q[3] + n, q[2] + n]]), np.array([[q[0] - n, q[1] - n], [q[3] - n, q[2] - n]]), np.tile(n, (4, 1)), slot='detail', col=col, rough=.55))
    p.append(lathe([(-L*.24, r*1.012), (-L*.225, r*1.012)], 20, col=(.55, .42, .05), rough=.5)); b = join(p, name='bomb'); return b.move(at)

def pod(at, L=2.3, r=.2, tubes=7, col=(.36, .38, .39)):
    """Rocket pod."""
    p = [lathe([(-L/2, r*.80), (-L*.44, r*.97), (-L*.36, r), (L*.36, r), (L*.47, r*.72), (L*.5, r*.60), (L*.5, .001)], 24, col=col, rough=.45), lathe([(-L/2 + .02, .001), (-L/2, r*.80)], 24, col=(.06, .06, .06), rough=.7)]
    for i in range(tubes): a = i*2*math.pi/(tubes - 1); q = (0, 0) if i == tubes - 1 else (math.cos(a)*r*.52, math.sin(a)*r*.52); p.append(lathe([(-L/2 + .15, .001), (-L/2 + .15, r*.17), (-L/2 - .012, r*.17), (-L/2 - .012, r*.22)], 12, at=(*q, 0), col=(.30, .30, .30), rough=.5, metal=.5))
    return join(p, name='pod').move(at)

def pylon(top, L, h, w=.10, col=(.36, .38, .39), sweep=.25):
    """Pylon hanging from top (front end), length L, height h."""
    x, y, z = top; o = []
    prof = [(0, .02), (.06, .55), (.18, .95), (.4, 1), (.7, .9), (.92, .45), (1, .06)]; rows = []
    for k in (0, .08, .92, 1): 
        s = 1 - .10*k; z0 = z + sweep*h*k*1.2; e = 1 if 0 < k < 1 else .98; ring = [(x + w/2*q*e, y - h*k, z0 + L*s*t) for t, q in prof] + [(x - w/2*q*e, y - h*k, z0 + L*s*t) for t, q in prof[::-1]]; rows.append(ring + ring[:1])
    P = np.array(rows); a = orient(grid(P, slot='detail', col=col, rough=.45), (P - P.mean(1, keepdims=True)).reshape(-1, 3)); return join([a, cap(P[-1], (0, -1, 0), slot='detail', col=col, rough=.45)], name='pylon')

def turbofan(pl, at, R, L, side, fan_z=.30, node='Body', blades=22, core=.46, name='cowl', core_out=.18, lip_col=(.62, .63, .64), lip_metal=1.):
    """Pod with fan: skin outside, bright lip, fan that turns, hot nozzle behind. at = middle of the intake lip."""
    at = np.asarray(at, float)
    out = [(.030*L, .985), (.075*L, 1.02), (.16*L, 1.05), (.30*L, 1.055), (.46*L, 1.03), (.60*L, .97), (.72*L, .885), (.80*L, .815)]
    pl.add(node, lathe([(z, r*R) for z, r in out], 56, at=at, slot='skin', name=name))
    lip = [(.030*L, .985), (.012*L, .955), (.002*L, .915), (0, .885), (.006*L, .855), (.03*L, .835)]; pl.add(node, lathe([(z, r*R) for z, r in lip[::-1]], 56, at=at, col=lip_col, metal=lip_metal, rough=.16 if lip_metal > .5 else .45))
    fz = fan_z*L; pl.add(node, lathe([(fz - .02, .84*R), (.10*L, .82*R), (.03*L, .835*R)], 56, at=at, col=(.33, .34, .35), rough=.5), lathe([(fz + .30*R, .84*R), (fz - .02, .84*R)], 56, at=at, col=(.10, .10, .10), rough=.6), lathe([(fz + .30*R, .001), (fz + .30*R, .84*R)], 40, at=at, col=(.012, .012, .012), rough=.9))
    n = 'Fan' + ('R' if side > 0 else 'L'); bl = []; rr = np.linspace(.27, .825, 9)
    for i in range(blades):                        # wide twisted blades with a swept edge
        a = 2*math.pi*i/blades; rows = []
        for r in rr:
            t = (r - .27)/.555; w = R*(.16 + .13*math.sin(t*2.4)); tw = math.radians(28 + 34*t); sw = .05*math.sin(t*3.1)*R; row = []
            for q in np.linspace(-1, 1, 5): c = q*w/2; row.append((c*math.sin(tw) + .02*R*(1 - q*q), c*math.cos(tw) + sw))
            rows.append([(math.cos(a + u/(r*R))*r*R, math.sin(a + u/(r*R))*r*R, z) for u, z in row])
        P = np.array(rows); ref = np.tile((0., 0, -1), (45, 1)); g = orient(grid(P, slot='detail', col=(.20, .205, .215), rough=.32, metal=.75), ref); h = g.copy().move((0, 0, .006)).flip(); bl += [g, h]
    sp = lathe([(-.30*R, .001), (-.27*R, .06*R), (-.15*R, .16*R), (0, .235*R), (.10*R, .27*R), (.2*R, .27*R)], 28, at=(0, 0, -.02), col=(.05, .05, .055), rough=.35)
    sw = [((.10 + .12*t)*R*math.cos(t*5.5), (.10 + .12*t)*R*math.sin(t*5.5)) for t in np.linspace(0, 1, 16)]; prof = lambda r: np.interp(r/R, [0, .06, .16, .235, .27], [-.30*R, -.27*R, -.15*R, 0, .1*R]) - .024
    o = np.array([(x*(1 + .08), y*(1 + .08), prof(math.hypot(x, y)*1.08)) for x, y in sw]); i_ = np.array([(x*(1 - .08), y*(1 - .08), prof(math.hypot(x, y)*.92)) for x, y in sw]); spiral = strip(o, i_, out=(0, 0, -1), col=(.75, .75, .73), rough=.4)
    f = at + (0, 0, fz + .07*R); pl.add(n, *[b.move(f) for b in bl], sp.move(f), spiral.move(f)); pl.move(n, 'fan', f, (0, 0, 1), 0., side=side)
    # rear: fan duct edge, core cowl, plug
    e = .80*L; pl.add(node, lathe([(e, .815*R), (e + .004, .795*R), (e - .10*L, .80*R), (e - .22*L, .80*R)], 56, at=at, col=(.13, .13, .13), rough=.6, metal=.4), lathe([(e - .20*L, .80*R), (e - .20*L, .3*R)], 40, at=at, col=(.02, .02, .02), rough=.9))
    pl.add(node, lathe([(e - .20*L, .64*R), (e - .06*L, .66*R), (e + .06*L, .60*R), (L*(1 + core_out*.4), core*R)], 48, at=at, col=(.26, .245, .23), rough=.36, metal=.85), lathe([(L*(1 + core_out*.4), core*R), (L*(1 + core_out*.4) - .003, (core - .025)*R), (L*.86, (core - .03)*R)], 48, at=at, col=(.10, .08, .07), rough=.6, metal=.5, emit=1.),
        lathe([(L*.86, core*R), (L*.86, .2*R)], 32, at=at, col=(.03, .025, .02), rough=.9, emit=1.), lathe([(L*.86, .27*R), (L*1.0, .27*R), (L*(1.02 + core_out*.5), .20*R), (L*(1.02 + core_out), .06*R), (L*(1.025 + core_out), .001)], 28, at=at, col=(.20, .17, .15), rough=.45, metal=.8))
    pl.mark['Nozzle' + ('R' if side > 0 else 'L')] = at + (0, 0, L*(1.02 + core_out*.5))
