"""NR-220 of Marmalade: airliner with two fans, 37.6 m. tools/gd blender -P fleet/build/marmalade.py [-- draft]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from common import *; import paintlib as PL; from paintlib import fbm; bpy.ops.wm.read_factory_settings(use_empty=True)
DRAFT = 'draft' in sys.argv; CG = 17.6; pl = Plane('marmalade', CG, (2048, 2048) if DRAFT else (4096, 4096)); Z = pl.z; GY = -3.95
fus = Body([[0, .03, -.56, -.64, -.60, 2, 2], [.10, .27, -.30, -.87, -.59, 2, 2], [.35, .54, -.04, -1.12, -.56, 2, 2], [.8, .86, .28, -1.38, -.50, 2, 2], [1.5, 1.19, .68, -1.63, -.40, 2, 2], [2.1, 1.41, 1.12, -1.76, -.30, 2, 2], [2.7, 1.57, 1.50, -1.85, -.20, 2, 2], [3.5, 1.74, 1.78, -1.92, -.10, 2, 2], [4.5, 1.87, 1.94, -1.96, -.03, 2, 2], [5.8, 1.95, 2.01, -1.98, 0, 2, 2], [7, 1.97, 2.02, -1.98, 0, 2, 2],
    [25, 1.97, 2.02, -1.98, 0, 2, 2], [27, 1.95, 2.02, -1.82, .06, 2, 2], [29.5, 1.78, 2.00, -1.24, .32, 2, 2], [32, 1.42, 1.93, -.42, .72, 2, 2], [34.5, .92, 1.79, .42, 1.08, 2, 2], [36.6, .46, 1.58, .95, 1.26, 2, 2], [37.6, .25, 1.46, 1.08, 1.27, 2, 2]], CG)
S = np.concatenate([np.linspace(0, 1, 16)**1.6*4.5, np.linspace(4.5, 25, 30)[1:], np.linspace(25, 37.6, 26)[1:]]); pl.add('Body', fus.loft(S, 72, name='fus'), lathe([(-.3, .001), (-.3, .15), (0, .17), (.0, .20)], 24, at=(0, 1.27, Z(37.6)), col=(.06, .055, .05), rough=.7, metal=.4), fus.lid(37.6, True, 72, name='fus'), fus.lid(0, False, 72, name='fus'))
be = Body([[11.6, 1.2, -1.2, -1.96, -1.5, 2.4, 2.4], [12.6, 1.80, -.95, -2.12, -1.4, 2.6, 2.6], [14, 2.06, -.80, -2.30, -1.35, 2.8, 2.8], [17, 2.10, -.76, -2.36, -1.3, 2.8, 2.8], [20.5, 2.06, -.80, -2.32, -1.35, 2.8, 2.8], [22, 1.78, -.95, -2.14, -1.4, 2.6, 2.6], [23.4, 1.1, -1.2, -1.96, -1.5, 2.4, 2.4]], CG); pl.add('Body', be.loft(np.linspace(11.6, 23.4, 30), 48, name='belly'), be.lid(11.6, False, 48, name='belly'), be.lid(23.4, True, 48, name='belly'))

def pane(cs, off, n=8, r=.22, grow=0., inside=False, **k):
    """Rounded window between four corners (station, turns): lower front, lower back, upper back, upper front."""
    c = np.array(cs, float); m = c.mean(0); c = m + (c - m)*(1 + grow); g = np.linspace(-1, 1, n + 1); u, v = np.meshgrid(g, g); p = 2/r*.5 + 1; l = (np.abs(u)**p + np.abs(v)**p)**(1/p); q = np.maximum(np.abs(u), np.abs(v)); f = np.where(l > 0, q/np.maximum(l, 1e-6), 1); u, v = u*f, v*f; a, b = (u + 1)/2, (v + 1)/2
    st = c[0]*((1-a)*(1-b))[..., None] + c[1]*(a*(1-b))[..., None] + c[2]*(a*b)[..., None] + c[3]*((1-a)*b)[..., None]; P = fus.at(st[..., 0], st[..., 1], off); o = P - fus.at(st[..., 0], st[..., 1], -.3); p = orient(grid(P, **k), o.reshape(-1, 3)); return p.flip() if inside else p
GL = dict(slot='detail', col=(.016, .020, .026), rough=.05)
PAN = [[(1.70, .509), (1.86, .615), (2.68, .590), (2.60, .508)], [(1.90, .627), (2.36, .700), (2.98, .660), (2.74, .602)], [(2.46, .7035), (3.20, .702), (3.26, .655), (3.08, .6605)]]
def mir(p): return [(a, 1 - b) for a, b in p]
for q in PAN:
    for e in (0, 1): c = mir(q) if e else q; pl.add('HideInside', pane(c, .004, 10, .30, .10, slot='detail', col=(.02, .02, .021), rough=.5), pane(c, .008, 10, .30, **GL))
WY = .52; aw = math.acos(-WY/2.02)/(2*math.pi); wins = [s_ for s_ in np.arange(5.95, 30.0, .5334) if not (abs(s_ - 16.4) < .1)]
for s_ in wins:
    for e in (0, 1):
        y = WY; w_, tp, bt, yc = [float(q) for q in fus.row(s_)[:4]]; am = math.acos(-(y - yc)/(tp - yc))/(2*math.pi); da = .165/(2*math.pi*w_); c = [(s_ - .115, am - da), (s_ + .115, am - da), (s_ + .115, am + da), (s_ - .115, am + da)]; c = mir(c) if e else c
        pl.add('Body', pane(c, .002, 5, .5, .20, slot='detail', col=(.42, .42, .41), rough=.4), pane(c, .005, 5, .5, slot='detail', col=(.020, .024, .030), rough=.06, emit=7.))

# ---------- wing with slats, flaps, spoilers, winglets
W = Wing([(.8, -1.28, 12.55, 7.35, .150, 2.5, .012), (1.95, -1.17, 13.15, 6.55, .148, 2.5, .014), (5.95, -.78, 15.25, 4.15, .125, 1.0, .016), (16.55, .24, 20.85, 1.62, .105, -1.5, .014), (17.05, .33, 21.22, 1.42, .10, -1.5, .01), (17.42, .56, 21.62, 1.25, .095, -1, .005), (17.62, .95, 22.02, 1.08, .09, -1, 0), (17.98, 2.35, 23.10, .55, .08, 0, 0), (18.0, 2.46, 23.27, .36, .08, 0, 0)], flare=(1.2, .9, .16), te=.010, cg=CG)
b = lambda x: float(np.interp(x, W.r[:, 0], W.b)); B = [b(x) for x in (.8, 2.35, 5.70, 12.6, 16.2)]; HL = .74; SL = .105; xp = 5.75
for e, n in ((1, 'R'), (-1, 'L')):
    m = (lambda p: p) if e > 0 else (lambda p: p.mirror()); add = lambda nd, p: pl.add(nd, m(p)); E3 = lambda v: v*(e, 1, 1)
    add('Body', W.piece(B[0], B[1], 0, 1, 10, 26, (False, True), name='wing')); add('Body', W.piece(B[4], W.b[-1], 0, 1, 22, 18, name='wing', bs=np.concatenate([[B[4]], np.linspace(b(16.55), W.b[6], 13), np.linspace(W.b[6], W.b[7], 7)[1:], [W.b[8]]])))
    for i, (nm, kind, ang) in enumerate((('Flap', 'flap', 36.), ('FlapO', 'flap', 36.), ('Ail', 'aileron', 22.)), 1):
        q0, q1 = B[i], B[i+1]; add('Body', W.piece(q0, q1, SL, HL, 14, 24, name='wing')); add(nm + n, W.piece(q0, q1, HL + .004, 1, 14, 10, gap=.02, name=nm.lower())); p0, p1 = E3(W.at(q0, HL + .02, -.6)), E3(W.at(q1, HL + .02, -.6)); pl.move(nm + n, kind, p0, (p1 - p0)*e, ang, side=e)
        nm = 'Slat%d' % i; add(nm + n, W.piece(q0, q1, 0, SL - .001, 14, 10, gap=.012, name='slat')); p0, p1 = E3(W.at(q0, .17, -1.) + (0, -.12, 0)), E3(W.at(q1, .17, -1.) + (0, -.05, 0)); pl.move(nm + n, 'slat', p0, (p1 - p0)*e, -20., side=e)
    for i, (x0, x1) in enumerate(((3.0, 5.4), (6.3, 8.2), (8.25, 10.1), (10.15, 12.1))):
        nm = 'Spoil%d%s' % (i, n); add(nm, W.patch(b(x0), b(x1), .60, .765, 1., .004, .022, 8, 5, name='spoil')); p0, p1 = E3(W.at(b(x0), .60, 1.)), E3(W.at(b(x1), .60, 1.)); pl.move(nm, 'spoiler', p0, (p1 - p0)*e, 48., side=e, roll=i > 1)
    for x in (4.2, 7.6, 10.4):                            # flap track fairings
        p0 = W.at(b(x), .48, -1.); c = np.interp(x, W.r[:, 0], W.r[:, 3]); L = .62*c + .5; zz = np.array([0, .06, .2, .5, .8, 1.]); T = np.stack([p0[2] + CG + zz*L, np.array([.02, .09, .15, .16, .10, .01]), p0[1] + np.array([-.02, .05, .10, .12, .10, .03]) - zz*.0, p0[1] - np.array([.05, .14, .26, .30, .16, .05]), p0[1] - np.array([.03, .05, .08, .08, .04, 0]), np.full(6, 2.), np.full(6, 2.), np.full(6, x)], 1); fb = Body(T, CG); add('Body', join([fb.loft(np.linspace(T[0, 0], T[-1, 0], 18), 20, slot='skin', name='track')]))
    E = np.array((e*xp, -2.32, Z(11.95))); turbofan(pl, E, 1.10, 4.0, e, .22, blades=28, core=.44, core_out=.17, name='cowl' + n)
    py = Wing([(xp, -1.62, 12.95, 4.9, .085, 0, 0), (xp, -1.22, 13.30, 5.3, .085, 0, 0), (xp, -.86, 14.6, 4.6, .08, 0, 0)], te=.02, cg=CG); add('Body', py.piece(0, py.b[-1], 0, 1, 6, 20, name='pyl'))
    for s_ in (-1, 1): ck = Wing([(xp - .78 + 0*s_, -1.62, 12.9, 1.1, .02, 0, 0), (xp - .98, -1.36, 13.25, .72, .02, 0, 0)], te=.004, cg=CG)
    add('Body', ck.piece(0, ck.b[-1], 0, 1, 3, 8, name='pyl'))
    st = Wing([(.30, .92, 31.75, 3.95, .11, 0, 0), (1.15, .99, 32.25, 3.50, .10, 0, 0), (5.85, 1.40, 35.10, 1.45, .09, 0, 0), (6.10, 1.42, 35.35, 1.20, .085, 0, 0), (6.24, 1.43, 35.75, .75, .08, 0, 0)], flare=(.5, .5, .05), te=.008, cg=CG); H2 = .70; q0, q1 = st.b[1] + .15, st.b[2]
    add('Body', st.piece(0, q0, 0, 1, 6, 18, (False, True), name='stab')); add('Body', st.piece(q0, q1, 0, H2, 12, 16, name='stab')); add('Body', st.piece(q1, st.b[-1], 0, 1, 5, 14, name='stab', bs=[q1, (q1 + st.b[3])/2, st.b[3], st.b[4]])); add('Elev' + n, st.piece(q0, q1, H2 + .006, 1, 12, 8, gap=.015, name='elev')); p0, p1 = E3(st.at(q0, H2 + .03, 0.)), E3(st.at(q1, H2 + .03, 0.)); pl.move('Elev' + n, 'elevator', p0, (p1 - p0)*e, 22., side=e)
    pl.mark['Tip' + n] = E3(W.at(W.b[-1], .8, 0.)); pl.add('Body', lamp(E3(W.at(b(17.0), .0, 0.)), .06, (.02, .9, .2) if e > 0 else (.9, .03, .02), 5., axis=(e*.6, 0, -.8)), lamp(E3(W.at(b(17.0), 1., 0.)), .04, (.9, .9, .9), 3., axis=(0, 0, 1)), lamp(E3(W.at(b(2.3), .012, 0.)) - (0, 0, .02), .10, (.9, .9, .85), 4.))
F = Wing([(0, 1.55, 27.2, 8.35, .02, 0, 0), (0, 2.05, 28.9, 6.75, .045, 0, 0), (0, 2.62, 30.0, 5.75, .085, 0, 0), (0, 7.55, 33.95, 2.28, .085, 0, 0), (0, 7.78, 34.2, 1.98, .08, 0, 0), (0, 7.88, 34.6, 1.5, .07, 0, 0)], te=.010, cg=CG); H3 = .68; q0, q1 = F.b[2], F.b[3]
pl.add('Body', F.piece(0, q0, 0, 1, 8, 24, (False, True), name='fin', bs=np.concatenate([np.linspace(0, F.b[1], 4), np.linspace(F.b[1], q0, 4)[1:]])), F.piece(q0, q1, 0, H3, 14, 18, name='fin'), F.piece(q1, F.b[-1], 0, 1, 4, 14, name='fin', bs=[q1, F.b[4], F.b[5]])); pl.add('Rud', F.piece(q0, q1, H3 + .005, 1, 14, 8, gap=.02, name='rud')); p0, p1 = F.at(q0, H3 + .03, 0.), F.at(q1, H3 + .03, 0.); pl.move('Rud', 'rudder', p0, p1 - p0, 24.)

# ---------- small things
for s_, h, sg in ((8.4, .34, 1), (13.0, .30, 1), (18.5, .34, 1), (9.5, .30, -1), (24.6, .32, -1)): r = fus.at(s_, .5 if sg > 0 else 0.); bl = Wing([(0, r[1] - .03*sg, s_, .46, .05, 0, 0), (0, r[1] + h*sg, s_ + .22, .22, .05, 0, 0)], cg=CG); pl.add('Body', bl.piece(0, bl.b[-1], 0, 1, 2, 8, slot='detail', col=(.60, .60, .58), rough=.4))
pl.add('Body', lathe([(0, .11), (.05, .10), (.09, .06), (.10, .001)], 16, at=(0, 2.02, Z(15.4)), axis=(0, 1, 0), col=(.8, .04, .02), rough=.15, emit=5.), Body([[19.6, .02, 2.0, 1.96, 1.98, 2, 2], [19.9, .30, 2.16, 1.9, 2.0, 2, 2], [20.6, .42, 2.26, 1.9, 2.0, 2, 2], [21.6, .36, 2.20, 1.9, 2.0, 2, 2], [22.6, .03, 2.02, 1.98, 2.0, 2, 2]], CG).loft(np.linspace(19.6, 22.6, 16), 28, slot='detail', col=(.70, .70, .67), rough=.3))
for a_ in (.33, .36, .67, .64): p = fus.at(2.0 if a_ in (.33, .67) else 2.35, a_ - (.06 if a_ < .5 else -.06)); d = p - (0, -.4, p[2]); d /= np.linalg.norm(d); pl.add('Body', tube([p - d*.01, p + d*.10, p + d*.105 + (0, 0, -.18)], (.016, .013, .009), 8, **ALU))
pl.mark['Strobe'] = (0, 2.6, Z(15.4)); pl.mark['Lamp'] = (0, -2.6, Z(4.6))

# ---------- landing gear, double wheels
NW, MW = (0, GY + .39, Z(4.75)), (3.80, GY + .59, Z(18.75)); pl.mark['WheelNose'] = (0, GY, NW[2]); pl.mark['WheelR'] = (MW[0], GY, MW[2]); pl.mark['WheelL'] = (-MW[0], GY, MW[2]); T = np.array((0, -1.70, Z(4.95))); up, lo = oleo(T, (0, NW[1], NW[2]), .085, .58)
pl.add('LegN', *up, *links((0, -2.75, Z(4.97)), (0, -3.36, Z(4.92)), (0, 0, .26), .025), tube([(0, -2.55, Z(4.88)), (0, -1.75, Z(3.75))], .05, 12, **WHITE), *hoses([(.09, -1.9, Z(4.98)), (.11, -2.7, Z(4.98)), (.07, -3.4, Z(4.92))], 2, .012), *[lamp((k*.16, -2.35, Z(4.78)), .085, (.9, .9, .85), 4.) for k in (1, -1)], box((0, -2.35, Z(4.86)), (.40, .10, .08), **WHITE)); pl.add('ForkN', *lo, tube([(-.32, NW[1], NW[2]), (.32, NW[1], NW[2])], .045, 12, **STEEL)); w = wheel(.39, .22); pl.add('WheelN', w.copy().move((NW[0] + .24, NW[1], NW[2])), w.mirror().move((NW[0] - .24, NW[1], NW[2])))
pl.move('LegN', 'leg', T, (1, 0, 0), 96., wheel=0); pl.move('ForkN', 'fork', T, (0, -1, 0), 0., parent='LegN', wheel=0); pl.move('WheelN', 'wheel', NW, (1, 0, 0), 0., parent='ForkN', radius=.39)
for e, n in ((1, 'R'), (-1, 'L')):
    T = np.array((e*3.80, -1.12, Z(18.75))); K = np.array((e*3.80, MW[1], MW[2])); up, lo = oleo(T, K, .145, .60); mm = T + (K - T)*.60; w = wheel(.59, .38)
    pl.add('Leg' + n, *up, *links(mm + (0, .03, .13), K + (0, .16, .13), (0, 0, .34), .038), tube([T + (K - T)*.46, (e*2.35, -1.45, Z(18.75))], .070, 12, **WHITE), tube([T + (K - T)*.30, (e*2.9, -1.35, Z(18.75))], .045, 12, **STEEL), *hoses([T + (0, -.1, .16), mm + (0, 0, .17), K + (0, .2, .15)], 3, .016))
    dr = np.array([[(e*(4.20 - .05*i), y, Z(18.35 - .0*i)), (e*(4.20 - .05*i), y, Z(19.25))] for i, y in enumerate((-1.18, -1.7, -2.3, -2.62))]); pl.add('Leg' + n, slab(dr, dr - (e*.03, 0, 0), np.tile((e*1., 0, 0), (8, 1)), slot='skin', name='legdoor')); pl.add('Low' + n, *lo, tube([(e*(3.8 - .62), MW[1], MW[2]), (e*(3.8 + .62), MW[1], MW[2])], .085, 14, **STEEL)); pl.add('Wheel' + n, w.copy().move((MW[0]*e + .43, MW[1], MW[2])), w.mirror().move((MW[0]*e - .43, MW[1], MW[2])))
    pl.move('Leg' + n, 'leg', T, (0, 0, -e), 84., wheel=1 if e < 0 else 2); pl.move('Low' + n, 'low', K, (0, -1, 0), 0., parent='Leg' + n, wheel=1 if e < 0 else 2); pl.move('Wheel' + n, 'wheel', (e*MW[0], MW[1], MW[2]), (1, 0, 0), 0., parent='Low' + n, radius=.59)
    dr_ = be.patch(18.05, 19.5, *sorted((e*.012, e*.17)), .006, .03, 10, 8, name='door'); pl.add('Door' + n, dr_); h0, h1 = be.at(18.05, e*.012), be.at(19.5, e*.012); pl.move('Door' + n, 'shut', h0, h1 - h0, -80.*e); pl.add('Well', be.patch(18.1, 19.45, *sorted((e*.015, e*.165)), .002, .002, 8, 8, slot='detail', col=(.030, .031, .032), rough=.8)); wl = W.patch(b(2.3), b(4.15), .60, .73, -1., .003, .003, 8, 4, slot='detail', col=(.030, .031, .032), rough=.8); pl.add('Well', m(wl) if False else (wl if e > 0 else wl.mirror()))
    d = fus.patch(3.35, 5.15, *sorted((0., e*.05)), .008, .025, 10, 4, name='door'); nm = 'DoorN' + n; pl.add(nm, d); h0, h1 = fus.at(3.35, e*.05), fus.at(5.15, e*.05); pl.move(nm, 'door', h0, h1 - h0, 90.*e)
pl.add('Well', fus.patch(3.4, 5.1, -.048, .048, .003, .003, 8, 5, slot='detail', col=(.030, .031, .032), rough=.8))

# ---------- flight deck, only seen from inside
G1, G2, BLK_ = dict(col=(.36, .375, .385), rough=.65), dict(col=(.20, .215, .23), rough=.6), dict(col=(.020, .020, .021), rough=.75); ci = 'Cockpit'; eye = (-.50, .92, Z(3.14)); pl.mark['Eye'] = eye
def loop(c, n=72, r=.30):
    """Edge of a rounded window as (station, turns)."""
    c = np.array(c, float); t = np.linspace(0, 2*np.pi, n + 1); u, v = np.cos(t), np.sin(t); p = 2/r*.5 + 1; l = (np.abs(u)**p + np.abs(v)**p)**(1/p); u, v = u/l, v/l; a, b_ = ((u + 1)/2)[:, None], ((v + 1)/2)[:, None]; return c[0]*(1-a)*(1-b_) + c[1]*a*(1-b_) + c[2]*a*b_ + c[3]*(1-a)*b_
LO = [loop(mir(q) if e else q) for q in PAN for e in (0, 1)]; KA = 9.0           # the inner shell with clean window openings
from outline import inside_poly, nearest
SS, AA = np.linspace(1.62, 4.4, 100), np.linspace(.27, .73, 150); V = np.stack(np.meshgrid(SS, AA, indexing='ij'), -1); flat = V.reshape(-1, 2).copy(); inn = np.zeros(len(flat), bool)
for L_ in LO: inn |= inside_poly(flat, L_)
fcs = [(i_*150 + k, i_*150 + k + 1, (i_+1)*150 + k + 1, (i_+1)*150 + k) for i_ in range(99) for k in range(149)]; keep = [q for q in fcs if not all(inn[list(q)])]; near = nearest(flat, LO, KA); mv = sorted({v for q in keep for v in q if inn[v]}); flat[mv] = near[mv]
P_ = fus.at(flat[:, 0], flat[:, 1], -.07); sh = Part(P_, keep, slot='detail', uv=flat, **G1); pl.add(ci, orient(sh, fus.at(flat[:, 0], flat[:, 1], -.5) - P_))
for L_ in LO: o_, i_ = fus.at(L_[:, 0], L_[:, 1], -.005), fus.at(L_[:, 0], L_[:, 1], -.072); c_ = o_.mean(0); g = grid(np.stack([o_, i_], 1), slot='detail', col=(.05, .053, .056), rough=.6); pl.add(ci, orient(g, np.repeat(c_ - o_, 2, 0)))
def inner(s0, s1, a0, a1, off=-.07, **k): SS, AA = np.linspace(s0, s1, 13)[:, None], np.linspace(a0, a1, 13)[None]; P = fus.at(SS, AA, off); return orient(grid(P, slot='detail', **k), (fus.at(SS, AA, -.5) - P).reshape(-1, 3))
for e in (0, 1): f = (lambda a, b_: (a, b_)) if e == 0 else (lambda a, b_: (1 - b_, 1 - a)); pl.add(ci, inner(1.9, 4.4, *f(.03, .272), **G2))
X = np.linspace(-1.12, 1.12, 21); gl = np.stack([np.stack([X, .60 + .04*np.cos(X*1.3), np.full(21, Z(2.42))], -1), np.stack([X, .665 + .04*np.cos(X*1.3), np.full(21, Z(2.34))], -1), np.stack([X*.96, .66 + .04*np.cos(X*1.3), np.full(21, Z(2.05))], -1), np.stack([X*.80, .55 + .04*np.cos(X*1.3), np.full(21, Z(1.72))], -1)], 0); pl.add(ci, orient(grid(gl, slot='detail', **BLK_), np.tile((0., 1, .2), (84, 1))))
un = np.stack([gl[0], gl[0] + (0, -.02, -.14)], 0); pl.add(ci, orient(grid(un, slot='detail', **BLK_), np.tile((0., -1, 0), (42, 1)))); pt = .575; zp = Z(2.33); pn = np.array([[(-1.12, pt + .02, zp), (1.12, pt + .02, zp)], [(-1.0, pt - .56, zp + .08), (1.0, pt - .56, zp + .08)]]); pl.add(ci, orient(grid(pn, slot='detail', col=(.20, .225, .25), rough=.6), np.tile((0., 0, 1), (4, 1))))
pl.add(ci, box((0, .655, Z(2.40)), (.92, .11, .10), col=(.05, .053, .056), rough=.6, bevel=.012)); 
for i, x in enumerate(np.linspace(-.36, .36, 7)): pl.add(ci, box((x, .665, Z(2.455)), (.075, .030, .006), col=(.9, .45, .05), rough=.4, emit=2.), lathe([(0, .013), (.025, .011), (.026, .0005)], 10, at=(x, .625, Z(2.45)), axis=(0, 0, 1), col=(.35, .36, .37), rough=.4))
def screen(x, w, nd):
    y0 = pt - .005; h = .27; f = lambda y: zp + .008 + (pt + .02 - y)*.08/.58; Q = np.array([[(x - w/2, y0 - h, f(y0 - h)), (x + w/2, y0 - h, f(y0 - h))], [(x - w/2, y0, f(y0)), (x + w/2, y0, f(y0))]]); g = grid(Q, slot='pfd'); g.uv = np.array([(0, 0), (1, 0), (0, 1), (1, 1)], float); pl.add(nd, orient(g, np.tile((0., 0, 1), (4, 1)))); bz = box((x, y0 - h/2, f(y0 - h/2) - .024), (w + .05, h + .05, .03), col=(.03, .032, .034), rough=.5, bevel=.01); bz.v[:, 2] -= (bz.v[:, 1] - (y0 - h/2))*.08/.58; pl.add(ci, bz)
for i, x in enumerate((-.66, -.33, 0., .33, .66)): screen(x, .28, 'Screen%d' % i)
for i in range(4): pl.add(ci, box((-.25 + i*.165, pt - .40, zp + .066), (.13, .10, .02), col=(.03, .032, .034), rough=.5, bevel=.006), box((-.25 + i*.165, pt - .385, zp + .077), (.09, .025, .004), col=(.1, .8, .35), rough=.4, emit=2.))
pl.add(ci, box((0, .02, Z(2.98)), (.44, .36, .95), col=(.12, .13, .138), rough=.6, bevel=.03)); 
for k in (-1, 1): pl.add(ci, box((k*.05, .27, Z(2.86)), (.026, .20, .035), col=(.35, .36, .37), rough=.4), box((k*.05, .375, Z(2.86)), (.07, .05, .06), col=(.75, .75, .72), rough=.4, bevel=.015), lathe([(0, .055), (.03, .055), (.03, .001)], 18, at=(k*.15, .20, Z(3.05)), axis=(0, 1, 0), col=(.05, .05, .052), rough=.5))
for x in (-.12, 0, .12):
    for z in (3.2, 3.3, 3.4): pl.add(ci, box((x, .205, Z(z)), (.09, .012, .07), col=(.035, .037, .04), rough=.5), box((x, .213, Z(z - .015)), (.06, .004, .012), col=(.9, .5, .08), rough=.4, emit=2.))
pl.add(ci, box((0, 1.50, Z(3.30)), (.62, .07, .75), col=(.115, .125, .135), rough=.6, bevel=.02)); 
for i in range(6):
    for j in range(5): on = (i*7 + j*3) % 11 == 0; pl.add(ci, box((-.24 + i*.096, 1.46, Z(3.02 + j*.13)), (.060, .014, .060), col=(.9, .55, .1) if on else (.05, .053, .057), rough=.45, emit=2. if on else 0.))
for k in (-1, 1): pl.add(ci, tube([(k*.95, .10, Z(2.75)), (k*.95, .36, Z(2.72))], .02, 8, **DARK), lathe([(0, .02), (.05, .026), (.11, .022), (.13, .001)], 12, at=(k*.95, .34, Z(2.72)), axis=(0, 1, .2), **RUBBER), box((k*.95, .06, Z(2.9)), (.26, .12, .8), col=(.12, .13, .138), rough=.6, bevel=.02))
data = finish(pl, ('LegN', 'ForkN', 'WheelN', 'LegR', 'LowR', 'WheelR', 'LegL', 'LowL', 'WheelL', 'Cockpit', 'HideInside'), 1.8, own=('Cockpit',))

# ---------- paint
s = PL.Skin(pl, data); s.begin(); P, N, S_ = s.P, s.N, s.S; body = np.ones(len(P), bool); fusm = s.part('fus', 'belly'); fm = s.part('fus'); w = s.part('wing', 'flap', 'ail', 'slat', 'spoil', 'track'); c = np.abs(s.st[:, 1]); bs = s.st[:, 0]; u = s.st[:, 1] > 0; ang = s.st[:, 1]
WHT, ORA, DOR, CRE = (.70, .70, .68), (.78, .185, .008), (.52, .085, .006), (.74, .62, .42); s.color(body, WHT, .20); s.color((w | s.part('stab', 'elev'))*1., (.36, .375, .385), .34); s.color(s.part('track')*1., (.42, .43, .43))
s.color(((w & ~s.part('slat')) & (c < SL + .012) & (bs > B[1]))*1., (.10, .10, .10)); s.color(s.part('slat')*sm(.10, .02, c)*1., (.60, .61, .62), .20, .85); lead = (s.part('stab', 'fin'))*(c < .045)*1.; s.color(lead, (.58, .59, .60), .22, .8)
sw = lambda off: S_ - (28.6 + off - (P[:, 1] + .6)*1.35 + .16*(P[:, 1] + .6)**2)
s.color(fm*s.soft(-sw(0.)), ORA, .18); s.color(fm*s.soft(np.abs(sw(-.75)) - .22), CRE); s.color(fm*s.soft(np.abs(sw(-1.35)) - .10), ORA)
s.color(fm*s.soft(P[:, 1] + 1.52)*(S_ < 27), (.44, .455, .46), .28); s.color(s.part('belly')*1., (.44, .455, .46), .28); s.color(fm*s.soft(np.abs(P[:, 1] + 1.49) - .035)*(S_ < 26.6)*(S_ > .7), ORA)
f = s.part('fin', 'rud'); s.color(f*(lead < .5)*1., ORA, .18); ce = (33.35, 4.75); r = np.hypot(S_ - ce[0], P[:, 1] - ce[1]); th = np.arctan2(P[:, 1] - ce[1], S_ - ce[0]); R0 = 2.05                       # a slice of orange on the fin
fl = f*(lead < .5); s.color(fl*s.soft(r - R0), DOR); s.color(fl*s.soft(r - R0*.93), CRE); k = th/6.2832*10; h = (np.abs(k - np.floor(k) - .5)); gap = (.5 - h)*6.2832/10*r - .055; se = np.maximum(np.maximum(-gap, r - R0*.86), .16 - r); se = np.where(True, se, se); pulp = fbm(np.stack([r*1.2, k*3, 0*r], -1).astype(np.float32), (1.5, 6, 1), 2); s.color(fl*s.soft(se), (.86, .27, .012)); s.color(fl*s.soft(se + .03)*sm(.5, .75, pulp)*.5, (.92, .42, .05))
wl = w & (np.abs(P[:, 0]) > 17.25); s.color(wl*1., ORA, .2); s.color((w & (np.abs(P[:, 0]) > 17.05) & (np.abs(P[:, 0]) < 17.25))*1., CRE)
cw = s.part('cowl'); s.color(cw*1., ORA, .18); s.color(cw*s.soft(np.abs(S_ - 13.55) - .06), CRE); s.color(cw*s.soft(14.85 - S_ - 0.), (.44, .455, .46), .3); s.color(s.part('pyl')*1., (.60, .60, .585))
arc = np.full(len(P), 12.4, np.float32); s.panels(fm & (S_ > 1.0), S_, ang, [1.4, 3.4, 5.4, 7.4, 9.5, 11.7, 13.8, 16.0, 18.1, 20.2, 22.4, 24.5, 26.6, 28.6, 30.4, 32.2, 34, 35.6], [.06, .155, .235, .325, .42, .58, .675, .765, .845, .94], 1, .12, .012, .006, scale_y=arc)
ch = np.interp(bs, W.b, W.r[:, 3]).astype(np.float32); s.panels(w & ~s.part('track') & (np.abs(P[:, 0]) < 17), bs, c*np.where(u, 1, -1), [1.2, 2.4, 3.6, 4.9, 6.2, 7.5, 8.8, 10.1, 11.4, 12.7, 14, 15.3], [-.72, -.55, -.35, -.18, .18, .35, .55, .72], 2, .12, .035, .006, scale_y=ch); s.panels(s.part('stab', 'elev'), P[:, 0], c*np.where(u, 1, -1), [-5, -3.6, -2.3, 2.3, 3.6, 5], [-.4, .4], 3, .1, .03, scale_y=np.full(len(P), 2.4, np.float32)); s.panels(f, P[:, 1], c, [2.7, 3.9, 5.1, 6.3, 7.5], [.18, .67], 4, .1, .02, scale_y=np.full(len(P), 4., np.float32))
tc = (np.arctan2(P[:, 1] + 2.32, np.abs(P[:, 0]) - xp)/6.2832).astype(np.float32); s.panels(cw, S_, tc, [12.75, 14.0, 14.7], [-.25, .25], 5, 0., .01, .007, scale_y=np.full(len(P), 7.2, np.float32)); s.panels(s.part('belly'), S_, P[:, 0], [12.6, 14, 15.4, 16.8, 18, 19.5, 21, 22.2], [-1.2, 0, 1.2], 6, .1, .03)
for k in range(110): m, x, y, sy, X_, Y_ = [(fm, S_, ang, arc, s.rng.uniform(4, 27), s.rng.choice((-1, 1))*s.rng.uniform(.02, .15) % 1), (w & ~u & ~s.part('track'), bs, c, ch, s.rng.uniform(1.5, 14), s.rng.uniform(.2, .68)), (s.part('belly'), S_, P[:, 0], np.ones(len(P), np.float32), s.rng.uniform(13, 22), s.rng.uniform(-1.6, 1.6))][k % 3]; s.hatch(m, x, y, X_, Y_, s.rng.uniform(.25, .60), s.rng.uniform(.18, .42), .06, s.rng.uniform(.95, 1.03), scale_y=sy)
dm = fm & (np.abs(N[:, 0]) > .3)
for st_, y0, dw, dh, sides in ((4.75, .28, .86, 1.90, 0), (30.6, .55, .80, 1.75, 0), (15.9, .42, .52, 1.0, 0), (17.0, .42, .52, 1.0, 0), (8.6, -1.12, 1.80, 1.05, 1), (25.2, -.95, 1.60, .95, 1)):
    q = dm if not sides else dm & (P[:, 0] > 0); X, Y = np.abs(S_ - st_) - dw/2 + .14, np.abs(P[:, 1] - y0) - dh/2 + .14; d = np.sqrt(np.maximum(X, 0)**2 + np.maximum(Y, 0)**2) + np.minimum(np.maximum(X, Y), 0) - .14; s.groove(d, .016, .004, 1., q); s.color(q*s.soft(np.abs(d - .055) - .020)*(.8 if not sides else 0.), (.38, .39, .40) if st_ < 27 else CRE)
    if dh > 1.5: hx, hy = np.abs(S_ - st_ - .18) - .09, np.abs(P[:, 1] - y0 + .05) - .025; s.color(q*s.soft(np.maximum(hx, hy)), (.20, .20, .21), .3, .6)
s.side_text(fm, 'Marmalade', 10.1, .94, .82, ORA, 'round'); s.side_text(fm, 'JF-MAR', 25.6, .92, .30, (.10, .105, .12), 'alt'); s.side_text(fm, 'NR-220', 34.35, .80, .20, CRE, 'alt'); s.side_text(cw, 'Marmalade', 13.05, -2.42, .26, CRE, 'round'); s.side_text(fm, 'Spread the sky', 6.9, -.55, .19, (.10, .105, .12), 'round')
for e in (1, -1): s.stamp(w & ~u & (P[:, 0]*e > 0), (P[:, 0] - (e*10. - 2.4))/4.8*1., (S_ - 17.35)/1.05, PL.text('JF-MAR', 'alt', 300), (.10, .105, .12))
s.color((dm & (S_ > 5.95) & (S_ < 29.9) & (np.abs(P[:, 1] - .52) < .32))*0., WHT)
rad = fm & (S_ < .92); s.groove(np.abs(S_ - .92), .014, .003, 1., fm); s.color((fm & (S_ > 36.9))*1., (.33, .32, .31), .35, .7); s.color((f & (P[:, 1] > 7.7))*1., CRE)
s.weather(body, .035, .10, (24, 37), .04, .02, .06); s.save(); export(pl, dict(eye=[round(float(q), 3) for q in eye], ground=GY, panel=1, top_speed=950, inside=['Cockpit', 'Screen0', 'Screen1', 'Screen2', 'Screen3', 'Screen4']))
