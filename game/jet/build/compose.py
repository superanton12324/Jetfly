"""Stage 4: raw bakes -> jet/textures/<name>_<albedo|orm|normal>.png. Runs with Blender's python, no Blender needed.
python3.13 jet/build/compose.py <set A|W|P|C> [size]    then tools/gd import"""
import sys, os, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.dont_write_bytecode = True; import png
W = os.path.join(HERE, 'work'); OUT = os.path.join(os.path.dirname(HERE), 'textures'); os.makedirs(OUT, exist_ok=True)
SET = sys.argv[1]; NAME = dict(A='fuselage', W='wings', P='parts', C='cockpit')[SET]
def load(p, ch=3):
    f = f'{W}/{SET}_{p}.npy'
    return np.load(f)[::-1, :, :ch].astype(np.float32) if os.path.exists(f) else None
def fit(a, n):
    """Resize by whole factors: average down, bilinear up."""
    while a.shape[0] > n: a = (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2])/4
    while a.shape[0] < n:
        a = np.repeat(np.repeat(a, 2, 0), 2, 1); a[1:-1, 1:-1] = (a[1:-1, 1:-1]*2 + a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:])/6
    return a
def blur(a, r):
    for ax in (0, 1):
        k = 2*r + 1; c = np.cumsum(np.concatenate([np.repeat(a.take([0], ax), r + 1, ax), a, np.repeat(a.take([-1], ax), r, ax)], ax, dtype=np.float64), ax)
        n = a.shape[ax]; a = ((c.take(range(k, n + k), ax) - c.take(range(0, n), ax))/k).astype(np.float32)
    return a
def sm(a, b, x): t = np.clip((x - a)/(b - a), 0, 1); return t*t*(3 - 2*t)
rng = np.random.default_rng(7); LAT = rng.random((64, 64, 64), np.float32)
def noise(p, s):
    q = p*np.asarray(s, np.float32); i = np.floor(q).astype(np.int32); f = q - i; f = f*f*(3 - 2*f); i &= 63; j = (i + 1) & 63; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0])*(f[..., 1] if b else 1 - f[..., 1])*(f[..., 2] if c else 1 - f[..., 2])
                o = o + w*LAT[(j if a else i)[..., 0], (j if b else i)[..., 1], (j if c else i)[..., 2]]
    return o
def fbm(p, s, n=3):
    s = np.asarray(s, np.float32); return sum(noise(p + 7.3*k, s*2.03**k)*.5**k for k in range(n))/sum(.5**k for k in range(n))

alb = load('albedo'); N = int(sys.argv[2]) if len(sys.argv) > 2 else alb.shape[0]
alb = fit(alb, N); mr = fit(load('mr'), N); H = N//2
pos, nrm, ao = load('pos'), load('nrm'), load('ao', 4)
line = np.clip(mr[..., 2], 0, 1); rough, metal = mr[..., 0].copy(), mr[..., 1].copy()
occ = np.ones((N, N), np.float32)
if ao is not None:
    a = blur(ao[..., 0], 1); occ = fit(a, N) if ao.shape[0] != N else a
paint = 1 - sm(.18, .4, metal)
if SET in 'AW':
    lum = alb.mean(-1); body = paint*sm(.045, .065, lum)
    # The render paint has two greys a factor 2 apart. Against hills they hide the outline and wings look see-through,
    # so the upper greys are pulled to one tone. The belly goes down a little, or it glows over snow and sand.
    flat = np.where(lum < .19, .165 + (lum - .14)*.22, .19 + (lum - .19)*.5)
    alb = alb*(1 - body[..., None]) + (alb*(flat/np.maximum(lum, .01))[..., None])*body[..., None]
    soft = np.clip(blur(line, max(2, N//700))*2.6, 0, 1)
else: body = paint; soft = 0
if pos is not None:
    P = fit(pos, H) if pos.shape[0] != H else pos; P = (P - .5)*32
    U = fit(nrm, H) if nrm.shape[0] != H else nrm; U = (U - .5)*2
    wind = fbm(P, (9, .55, 9)); cloud = fbm(P, (1.1, 1.1, 1.1)); fine = fbm(P, (26, 9, 26), 2)
    if SET in 'AW':
        belly = sm(.2, .8, -U[..., 2]); aft = sm(9.5, 13.8, P[..., 1])
        dirt = .05*sm(.45, .75, wind) + .20*belly*sm(.48, .72, wind)*sm(5, 9, P[..., 1]) + .14*aft*sm(.35, .7, cloud*.5 + wind*.5)
        # Sun-bleached and re-touched patches keep large grey areas from looking like plastic.
        tone = 1 + .07*(cloud - .5) + .07*(fine - .5)
        streak = sm(.45, .7, wind)
        D, T, S = (fit(x, N) for x in (dirt, tone, streak))
        alb *= (1 - body*np.clip(D + soft*(.14 + .30*S), 0, .75))[..., None]*(1 - body + body*T)[..., None]*np.array((1, .985, .955), np.float32)**(D*2)[..., None]
        rough = np.clip(rough + body*(.05 + .22*D + .10*soft), 0, 1)
        if SET == 'W':      # bare metal where hands and rain wear the leading edges
            edge = sm(.80, .97, -U[..., 1])*sm(.62, .74, fine); E = fit(edge, N)*body
            alb = alb*(1 - .5*E[..., None]) + .5*E[..., None]*np.array((.42, .42, .41), np.float32); metal = metal*(1 - E) + .6*E
    else:
        D = fit(.16*sm(.4, .75, cloud) + .16*sm(.55, .75, fine), N); alb *= (1 - (.4 if SET == 'C' else 1)*D)[..., None]; rough = np.clip(rough + .12*D*paint, 0, 1)
if SET != 'C': alb *= (1 - .32*sm(.45, .62, alb.min(-1))*paint)[..., None]        # white bays and legs would glow in sunlight
if SET == 'P' and pos is not None: alb *= (1 - .38*sm(1.4, 1.6, fit(np.abs(P[..., 0]), N))*paint)[..., None]      # tanks and missiles
if SET == 'C': alb = np.where(alb.max(-1, keepdims=True) < .25, alb*1.25 + .004, alb)      # readable in shade
grime = (1 - sm(.25, .8, occ))*paint; alb *= (1 - .35*grime)[..., None]
alb *= (1 - .55*line*paint)[..., None]
rough = np.clip(rough, .04, 1)
def save(kind, a): png.write(f'{OUT}/{NAME}_{kind}.png', (np.clip(a, 0, 1)*255 + .5).astype(np.uint8), 4)
save('albedo', png.srgb(alb)); save('orm', np.stack([np.clip(occ, 0, 1), rough, metal], -1))
n = np.load(f'{W}/{SET}_normal.npy').astype(np.float32)[::-1] if os.path.exists(f'{W}/{SET}_normal.npy') else None
if n is not None:
    n = fit(n, N); v = n[..., :3]*2 - 1; bad = (n[..., 3] < .5) | (v[..., 2] < .1); v[bad] = (0, 0, 1); v /= np.linalg.norm(v, axis=-1, keepdims=True); save('normal', v*.5 + .5)
print('COMPOSED', NAME, N, 'ao', round(float(occ.mean()), 2), 'albedo', round(float(alb[body > .5].mean()) if SET in 'AW' else float(alb.mean()), 3))
