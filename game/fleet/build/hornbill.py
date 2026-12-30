"""TP-3 Hornbill: aerobatic trainer with a radial engine, 9.6 m. tools/gd blender -P fleet/build/hornbill.py [-- draft]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from common import *; import paintlib as PL; from paintlib import fbm; bpy.ops.wm.read_factory_settings(use_empty=True)
DRAFT = 'draft' in sys.argv; CG = 3.55; pl = Plane('hornbill', CG, (2048, 2048) if DRAFT else (4096, 2048)); Z = pl.z; GY = -1.80
fus = Body([[1.35, .57, .57, -.57, 0, 2, 2], [1.75, .60, .61, -.63, 0, 2, 2.05], [2.4, .60, .64, -.70, -.01, 2.05, 2.2], [3.2, .57, .66, -.72, -.02, 2.1, 2.3], [4.4, .53, .67, -.69, -.02, 2.1, 2.3], [5.4, .47, .66, -.60, 0, 2.05, 2.25], [6.2, .39, .58, -.48, .02, 2, 2.2], [7.4, .26, .44, -.27, .05, 2, 2.1], [8.6, .14, .34, -.06, .10, 2, 2], [9.4, .05, .26, .06, .15, 2, 2]], CG)
HOLE = (2.78, 6.02, .5 - .152, .5 + .152); pl.add('Body', fus.loft(np.linspace(1.35, 9.4, 46), 56, HOLE, name='fus'), fus.lid(9.4, True, 56, name='fus'))

# ---------- cowl, engine, propeller
C = (0, 0, Z(0)); cw = [(.60, .505), (.605, .535), (.65, .578), (.74, .618), (.88, .646), (1.1, .656), (1.40, .654), (1.58, .642), (1.74, .618)]
pl.add('Body', lathe(cw, 64, at=C, slot='skin', name='cowl'), lathe([(1.74, .600), (1.0, .61), (.70, .58), (.615, .50), (.60, .505)], 56, at=C, col=(.16, .16, .16), rough=.6), lathe([(1.74, .618), (1.742, .600)], 56, at=C, col=(.2, .2, .2)))
pl.add('Body', lathe([(1.30, .001), (1.30, .60)], 32, at=C, **DARK), lathe([(.60, .02), (.60, .15), (.66, .20), (.80, .235), (.95, .25), (1.3, .25)], 28, at=C, col=(.22, .23, .24), rough=.45, metal=.6))
for i in range(9):                                        # nine cylinders with cooling fins
    a = math.pi/2 + 2*math.pi*i/9; d = (math.cos(a), math.sin(a), 0); fins = []
    for k in range(11): r = .24 + k*.024; q = .078 + .012*(k > 7); fins += [(r, q), (r + .007, q), (r + .008, q - .02), (r + .023, q - .02)]
    pl.add('Body', lathe(fins + [(.51, .07), (.545, .05), (.55, .001)], 14, at=(0, 0, Z(.96)), axis=d, col=(.12, .12, .125), rough=.5, metal=.7))
    s_ = np.array((-d[1], d[0], 0)); D = np.array(d)
    for k in (1, -1): pl.add('Body', tube([D*.21 + s_*k*.035 + (0, 0, Z(.80)), D*.50 + s_*k*.06 + (0, 0, Z(.86))], .010, 8, **CHROME), box(D*.52 + s_*k*.055 + (0, 0, Z(.90)), (.06, .06, .08), col=(.16, .16, .165), rough=.4, metal=.6, bevel=.015))
    pl.add('Body', tube([D*.23 + s_*.02 + (0, 0, Z(.74)), D*.40 + s_*.03 + (0, 0, Z(.80)), D*.49 + (0, 0, Z(.86))], .006, 6, col=(.35, .12, .02), rough=.5))
HUB = np.array((0, 0, Z(.40))); R = 1.33; BL = 3
for i in range(BL):
    a = math.pi/2 + 2*math.pi*i/BL; rows = []; rr = np.concatenate([[.10, .16, .22], np.linspace(.30, 1., 13)]); G = []
    for t in rr:
        r = t*R; w = np.interp(t, [.10, .20, .32, .55, .80, .94, 1.0], [.07, .08, .15, .20, .185, .13, .05]); th = np.interp(t, [.10, .20, .32, .6, 1], [.07, .075, .036, .020, .008]); tw = math.radians(np.interp(t, [.1, .3, .6, 1], [58, 52, 33, 20])); row = []
        for u in np.linspace(0, 2*math.pi, 17): p = math.cos(u); q = math.sin(u)*th/2*(1 + .35*p) + (.012*(1 - p*p) if t > .25 else 0); c = p*w/2; row.append((c*math.cos(tw) + q*math.sin(tw)*1., -(-c*math.sin(tw) + q*math.cos(tw)), r))
        G.append([(-math.sin(a)*x + math.cos(a)*r, math.cos(a)*x + math.sin(a)*r, z) for x, z, r in row])
    G = np.array(G); g = orient(grid(G, slot='detail', col=(.030, .031, .033), rough=.32, metal=.1), (G - G.mean(1, keepdims=True)).reshape(-1, 3)); rad = np.linalg.norm(g.v[:, :2], axis=1)/R; g.col[rad > .925] = (.70, .47, .03); lid = cap(G[-1], (math.cos(a), math.sin(a), 0), slot='detail', col=(.70, .47, .03), rough=.4); pl.add('Prop', g.move(HUB), lid.move(HUB)); pl.add('Prop', lathe([(.02, .055), (.13, .055), (.17, .045)], 14, at=HUB, axis=(math.cos(a), math.sin(a), 0), **ALU))
pl.add('Spinner', lathe([(-.30, .001), (-.292, .03), (-.25, .075), (-.16, .125), (-.04, .160), (.08, .172), (.13, .172), (.14, .15)], 32, at=HUB, **dict(CHROME, rough=.13)), lathe([(.10, .07), (.30, .09)], 20, at=HUB, **STEEL))
pl.move('Prop', 'prop', HUB, (0, 0, 1), 0.); pl.move('Spinner', 'spinner', HUB, (0, 0, 1), 0.); pl.mark['Prop'] = HUB
q = R*1.0; P = np.array([[(-q, -q, 0), (q, -q, 0)], [(-q, q, 0), (q, q, 0)]], float) + HUB; disc = grid(P, slot='prop'); disc.uv = np.array([(0, 0), (1, 0), (0, 1), (1, 1)], float); pl.add('Blur', disc); pl.pivot('Blur', HUB)
for e in (1, -1):                                         # exhausts
    pl.add('Body', tube([(e*.42, -.44, Z(1.55)), (e*.50, -.50, Z(1.80)), (e*.545, -.52, Z(2.05)), (e*.56, -.525, Z(2.28))], .062, 14, caps=False, col=(.20, .14, .10), rough=.5, metal=.7), lathe([(-.12, .001), (-.12, .055), (.003, .055), (.003, .063)][::1], 14, at=(e*.56, -.525, Z(2.28)), col=(.02, .018, .016), rough=.9)); pl.mark['Exhaust' + ('R' if e > 0 else 'L')] = (e*.57, -.53, Z(2.35))
pl.add('Body', lathe([(.0, .001), (0, .09), (-.02, .10), (0, .115), (.10, .13), (.6, .12), (.9, .02)][1:], 20, at=(0, -.66, Z(1.45)), slot='skin', name='scoop'), lathe([(.02, .001), (.02, .09)], 16, at=(0, -.66, Z(1.45)), **DARK))

# ---------- wing
W = Wing([(.20, -.46, 2.52, 2.42, .155, 2.0, .02), (.60, -.45, 2.56, 2.34, .152, 2, .02), (4.85, -.06, 3.06, 1.36, .12, 0, .02), (5.12, -.03, 3.13, 1.22, .115, 0, .015), (5.27, 0, 3.27, .96, .11, 0, .01), (5.34, .03, 3.46, .62, .10, 0, 0)], flare=(.36, .32, .07), te=.005, cg=CG)
b = lambda x: float(np.interp(x, W.r[:, 0], W.b)); HL = .74; B = [b(x) for x in (.20, .72, 2.85, 4.90, 5.34)]
for e, n in ((1, 'R'), (-1, 'L')):
    m = (lambda p: p) if e > 0 else (lambda p: p.mirror()); pl.add('Body', m(W.piece(B[0], B[1], 0, 1, 7, 20, (False, True), name='wing')), m(W.piece(B[3], B[4], 0, 1, 8, 16, name='wing', bs=[B[3], b(5.0), b(5.12), b(5.2), b(5.27), b(5.31), B[4]])))
    for nm, i, kind, ang in (('Flap', 1, 'flap', 38.), ('Ail', 2, 'aileron', 23.)):
        pl.add('Body', m(W.piece(B[i], B[i+1], 0, HL, 9, 18, name='wing'))); pl.add(nm + n, m(W.piece(B[i], B[i+1], HL + .006, 1, 9, 8, gap=.008, name=nm.lower()))); p0, p1 = W.at(B[i], HL + .03, 0.)*(e, 1, 1), W.at(B[i+1], HL + .03, 0.)*(e, 1, 1); pl.move(nm + n, kind, p0, (p1 - p0)*e, ang, side=e)
    pl.mark['Tip' + n] = W.at(W.b[-1], .8, 0.)*(e, 1, 1); t = W.at(b(5.27), .1, 0.)*(e, 1, 1); pl.add('Body', lamp(t + (e*.02, 0, 0), .035, (.02, .9, .2) if e > 0 else (.9, .03, .02), 5., axis=(e*.8, 0, -.6)))
    st = Wing([(.04, .22, 7.98, 1.28, .10, 0, 0), (1.72, .24, 8.28, .78, .09, 0, 0), (1.90, .243, 8.38, .62, .085, 0, 0), (1.98, .245, 8.52, .40, .08, 0, 0)], flare=(.14, .2, .03), te=.004, cg=CG); H2 = .58; q0 = .20; q1 = st.b[1]
    pl.add('Body', m(st.piece(0, q0, 0, 1, 5, 14, (False, True), name='stab')), m(st.piece(q0, q1, 0, H2, 7, 12, name='stab')), m(st.piece(q1, st.b[-1], 0, 1, 5, 12, name='stab', bs=[q1, (q1 + st.b[2])/2, st.b[2], st.b[3]]))); pl.add('Elev' + n, m(st.piece(q0, q1, H2 + .008, 1, 7, 7, gap=.008, name='elev'))); p0, p1 = st.at(q0, H2 + .03, 0.)*(e, 1, 1), st.at(q1, H2 + .03, 0.)*(e, 1, 1); pl.move('Elev' + n, 'elevator', p0, (p1 - p0)*e, 25., side=e)
    wl = W.patch(b(.55), b(1.85), .30, .62, -1., .003, .003, 8, 6, slot='detail', col=(.030, .031, .032), rough=.8); pl.add('Well', m(wl))
F = Wing([(0, .30, 6.55, 2.72, .05, 0, 0), (0, .48, 7.35, 1.95, .075, 0, 0), (0, .66, 7.62, 1.70, .09, 0, 0), (0, 1.72, 8.18, .98, .085, 0, 0), (0, 1.88, 8.36, .76, .08, 0, 0), (0, 1.94, 8.52, .50, .07, 0, 0)], te=.004, cg=CG); H3 = .60; pl.add('Body', F.piece(0, F.b[1], 0, 1, 5, 16, (False, True), name='fin'), F.piece(F.b[1], F.b[3], 0, H3, 9, 12, name='fin'), F.piece(F.b[3], F.b[5], 0, 1, 5, 12, name='fin', bs=[F.b[3], (F.b[3] + F.b[4])/2, F.b[4], F.b[5]])); pl.add('Rud', F.piece(F.b[1], F.b[3], H3 + .008, 1, 8, 7, gap=.008, name='rud')); p0, p1 = F.at(F.b[1], H3 + .03, 0.), F.at(F.b[3], H3 + .03, 0.); pl.move('Rud', 'rudder', p0, p1 - p0, 28.)

# ---------- cockpit: two seats, round dials
CR = [(2.78, .65), (2.95, .80), (3.2, 1.00), (3.55, 1.15), (4.0, 1.21), (4.6, 1.21), (5.2, 1.13), (5.65, .96), (6.02, .62)]
canopy(pl, fus, HOLE[0], HOLE[1], .152, CR, [HOLE[0], (3.22, .035), (4.36, .035), (HOLE[1], .07)], frame_col=(.05, .05, .052), power=.92, frame_w=.04); tub(pl, fus, *HOLE[:2], .152, .40, depth=.95, col=(.13, .15, .13))
for k, (s_, nm) in enumerate(((3.86, 'Pilot'), (5.10, 'Rear'))):
    CO = np.array((0, -.075 + .03*k, Z(s_) + 4.27)); pl.add(nm if k == 0 else 'Body', lib(PILOT, CO, 1., .32)); hd = lib(HEAD, CO, 1., .40)
    if k == 0: pl.add('Head', hd); pl.pivot('Head', (0, .80 + CO[1], CO[2] - 4.20)); pl.mark['Eye'] = (0, .97 + CO[1], CO[2] - 4.27)
    else: pl.add('Body', hd)
    y = .97 + CO[1]; pl.add('Body', box((0, y - .42, Z(s_ + .20)), (.46, .95, .07), col=(.10, .055, .03), rough=.7, bevel=.03), box((0, y - .88, Z(s_ - .05)), (.46, .10, .50), col=(.10, .055, .03), rough=.7, bevel=.03), box((0, y - .02, Z(s_ + .22)), (.24, .20, .06), col=(.10, .055, .03), rough=.7, bevel=.025), tube([(-.2, y - .5, Z(s_ + .27)), (-.2, y + .12, Z(s_ + .30)), (0, y + .19, Z(s_ + .30)), (.2, y + .12, Z(s_ + .30)), (.2, y - .5, Z(s_ + .27))], .018, 8, **STEEL))
    zp = Z(s_ - .72); pw = .43; pt = y - .20; A_ = np.linspace(0, math.pi, 17); ring = np.array([(-pw, pt - .56, zp)] + [(-pw*math.cos(a)*1., pt - .16 + .16*math.sin(a)**.7, zp) for a in A_] + [(pw, pt - .56, zp)]); bd = cap(np.concatenate([ring, ring[:1]]), (0, 0, 1), slot='detail', col=(.035, .036, .038), rough=.6); bk = bd.copy().move((0, 0, -.03)).flip(); pl.add('Body', bd, bk)
    top = ring[1:-1]; pl.add('Body', orient(grid(np.stack([top + (0, .012, .07), top + (0, .016, -.10), top + (0, -.02, -.34)], 0), slot='detail', col=(.018, .018, .019), rough=.85), np.tile((0., 1, 0), (51, 1))), orient(grid(np.stack([top + (0, .012, .07), top + (0, 0, .065), top + (0, 0, 0)], 0), slot='detail', col=(.018, .018, .019), rough=.85), np.tile((0., -1, .4), (51, 1))))
    w2, h2 = .285, .19; yc = pt - .215; Q = np.array([[(-w2, yc - h2, zp + .006), (w2, yc - h2, zp + .006)], [(-w2, yc + h2, zp + .006), (w2, yc + h2, zp + .006)]]); f = grid(Q, slot='pfd'); f.uv = np.array([(0, 0), (1, 0), (0, 1), (1, 1)], float); pl.add('Panel' if k == 0 else 'Panel2', orient(f, np.tile((0., 0, 1), (4, 1))))
    for i in range(5):
        for e in (-1, 1): pl.add('Body', lathe([(0, .012), (.018, .010), (.02, .0005)], 8, at=(e*(.33 + .035*(i % 2)), pt - .10 - i*.075, zp), axis=(0, 0, 1), col=[(.5, .5, .48), (.35, .03, .02), (.5, .5, .48), (.45, .32, .03), (.05, .05, .05)][i], rough=.4))
    pl.add('Body', tube([(0, y - .95, Z(s_ - .42)), (0, y - .70, Z(s_ - .40)), (0, y - .56, Z(s_ - .36))], .014, 8, **DARK), lathe([(0, .018), (.02, .024), (.09, .022), (.11, .012), (.112, .0005)], 12, at=(0, y - .58, Z(s_ - .365)), axis=(0, 1, .25), **RUBBER), box((-.37, y - .52, Z(s_ - .30)), (.07, .16, .40), col=(.05, .05, .052), rough=.6, bevel=.02), lathe([(0, .001), (0, .022), (.03, .026), (.05, .001)], 12, at=(-.33, y - .38, Z(s_ - .36)), axis=(0, 1, 0), col=(.35, .03, .02), rough=.35), tube([(-.35, y - .46, Z(s_ - .33)), (-.33, y - .38, Z(s_ - .36))], .007, 6, **STEEL))
r = fus.at(6.35, .5); pl.add('Body', tube([r - (0, .02, 0), r + (0, .36, .06)], (.022, .012), 8, col=(.6, .6, .58), rough=.3), tube([r + (0, .35, .06), F.at(F.b[4], .15, 0.) + (0, .02, 0)], .0035, 5, **DARK), lamp((0, .17, Z(9.4)), .03, (.9, .9, .9), 3., axis=(0, 0, 1)))
pl.add('Body', tube([W.at(b(4.2), .0, -1.) + (0, -.01, .06), W.at(b(4.2), 0., -1.) + (0, -.05, -.18), W.at(b(4.2), 0., -1.) + (0, -.05, -.52)], (.014, .012, .009), 8, **ALU)); pl.mark['Strobe'] = (0, 1.0, Z(7))

# ---------- landing gear
NW, MW = (0, GY + .24, Z(1.72)), (1.62, GY + .32, Z(4.02)); pl.mark['WheelNose'] = (0, GY, NW[2]); pl.mark['WheelR'] = (MW[0], GY, MW[2]); pl.mark['WheelL'] = (-MW[0], GY, MW[2]); T = np.array((0, -.58, Z(1.92))); up, lo = oleo(T, (0, NW[1] + .05, NW[2] + .02), .042, .58)
pl.add('LegN', *up, *links((0, -1.08, Z(1.86)), (0, -1.42, Z(1.80)), (0, 0, .14), .013), tube([(0, -.98, Z(1.84)), (0, -.66, Z(2.5))], .024, 10, **WHITE), lamp((0, -1.02, Z(1.76)), .055, (.9, .9, .85), 4.)); pl.mark['Lamp'] = (0, -1.0, Z(1.7)); pl.add('ForkN', *lo, *[tube([(0, NW[1] + .26, NW[2] + .04), (k*.11, NW[1] + .20, NW[2] + .02), (k*.11, NW[1], NW[2])], .022, 10, **STEEL) for k in (1, -1)], tube([(-.13, NW[1], NW[2]), (.13, NW[1], NW[2])], .018, 10, **STEEL)); pl.add('WheelN', wheel(.24, .15).move(NW))
pl.move('LegN', 'leg', T, (1, 0, 0), -100., wheel=0); pl.move('ForkN', 'fork', T, (0, -1, 0), 0., parent='LegN', wheel=0); pl.move('WheelN', 'wheel', NW, (1, 0, 0), 0., parent='ForkN', radius=.24)
for e, n in ((1, 'R'), (-1, 'L')):
    T = np.array((e*1.62, -.42, Z(3.62))); K = np.array((e*1.62, MW[1] + .02, MW[2] - .0)); up, lo = oleo(T, K, .055, .60); mm = T + (K - T)*.60; w = wheel(.32, .18); w = w if e > 0 else w.mirror()
    pl.add('Leg' + n, *up, *links(mm + (0, .03, .05), K + (0, .10, .05), (0, 0, .15), .015), tube([T + (K - T)*.5, (e*1.05, -.46, Z(3.74))], .028, 10, **WHITE)); dr = np.array([[(e*1.80, -.46, Z(3.40)), (e*1.80, -.46, Z(3.86))], [(e*1.80, -.95, Z(3.55)), (e*1.80, -.95, Z(4.06))], [(e*1.79, -1.32, Z(3.72)), (e*1.79, -1.32, Z(4.16))]]); pl.add('Leg' + n, slab(dr, dr - (e*.014, 0, 0), np.tile((e*1., 0, 0), (6, 1)), slot='skin', name='legdoor'))
    pl.add('Low' + n, *lo, tube([K - (e*.03, 0, 0), (e*(1.62 - .16), MW[1], MW[2])], .034, 10, **STEEL)); W_ = (e*(MW[0] - .16), MW[1], MW[2]); pl.add('Wheel' + n, w.move(W_)); pl.move('Leg' + n, 'leg', T, (0, 0, -e), 86., wheel=1 if e < 0 else 2); pl.move('Low' + n, 'low', K, (0, -1, 0), 0., parent='Leg' + n, wheel=1 if e < 0 else 2); pl.move('Wheel' + n, 'wheel', W_, (1, 0, 0), 0., parent='Low' + n, radius=.32)
for e in (1, -1): d = fus.patch(1.80, 3.0, *sorted((0., e*.045)), .006, .014, 8, 4, name='door'); nm = 'DoorN' + ('R' if e > 0 else 'L'); pl.add(nm, d); h0, h1 = fus.at(1.80, e*.045), fus.at(3.0, e*.045); pl.move(nm, 'door', h0, h1 - h0, 90.*e)
pl.add('Well', fus.patch(1.82, 2.98, -.043, .043, .002, .002, 8, 5, slot='detail', col=(.030, .031, .032), rough=.8))
data = finish(pl, ('LegN', 'ForkN', 'WheelN', 'LegR', 'LowR', 'WheelR', 'LegL', 'LowL', 'WheelL', 'Prop'), .9)

# ---------- paint: a hornbill, yellow beak, black back, white belly, sun rays on the wings
s = PL.Skin(pl, data); s.begin(); P, N, S_ = s.P, s.N, s.S; body = np.ones(len(P), bool); fusm = s.part('fus', 'door', 'scoop'); w = s.part('wing', 'flap', 'ail'); cowl = s.part('cowl'); ang = s.st[:, 1]; c = np.abs(s.st[:, 1]); bs = s.st[:, 0]; u = s.st[:, 1] > 0
WHT, BLK, YEL, ORA = (.62, .61, .57), (.012, .013, .016), (.72, .40, .018), (.60, .13, .012); s.color(body, WHT, .20)
line = np.interp(S_, [1.6, 2.4, 3.4, 5.0, 6.5, 8.0, 9.5], [.30, .10, .02, .06, .12, .10, .02]).astype(np.float32); d = P[:, 1] - line; s.color((fusm | s.part('fin', 'rud'))*s.soft(-d), BLK, .16); s.color(fusm*s.soft(np.abs(d + .07) - .028), ORA); s.color(fusm*s.soft(np.abs(d + .13) - .012), BLK)
s.color(cowl*1., YEL, .18); g = sm(1.45, .75, S_)*.75; s.color(cowl*g*sm(-.35, .45, P[:, 1]), ORA); s.color(cowl*s.soft(np.abs(S_ - 1.645) - .05), BLK); s.color(cowl*s.soft(np.abs(S_ - 1.555) - .014), WHT)
f = s.part('fin', 'rud'); s.color(f*s.soft(np.abs(P[:, 1] - S_*.55 + 3.35) - .10), YEL); s.color(f*s.soft(np.abs(P[:, 1] - S_*.55 + 3.60) - .05), ORA)
an = np.arctan2(S_ - 2.4, np.abs(P[:, 0]) + .5); k = an/6.2832*34; ray = np.abs(k - np.floor(k) - .5) - .25; rr = np.hypot(S_ - 2.4, np.abs(P[:, 0]) + .5); s.color((w & u)*s.soft(ray*rr*6.2832/34)*sm(1.35, 1.37, np.abs(P[:, 0])), ORA); s.color((w & u)*(np.abs(P[:, 0]) > 4.55), BLK, .16); s.color((w & u)*s.soft(np.abs(np.abs(P[:, 0]) - 4.50) - .05), YEL)
q = np.abs(P[:, 0]); s.color((w & ~u)*s.soft(np.abs(((q - 1.9)/.62) % 1 - .5)*.62 - .155)*(q > 1.9), BLK, .2); s.color((s.part('stab', 'elev'))*(np.abs(P[:, 0]) > 1.45)*1., ORA); s.color((s.part('stab', 'elev'))*s.soft(np.abs(np.abs(P[:, 0]) - 1.42) - .03), BLK)
arc = np.full(len(P), 3.6, np.float32); s.panels(s.part('fus'), S_, ang, [1.8, 2.35, 2.75, 3.6, 4.5, 5.3, 6.05, 6.8, 7.6, 8.4], [.07, .17, .27, .36, .64, .73, .83, .93], 1, .2, .02, .004, scale_y=arc); ch = np.interp(bs, W.b, W.r[:, 3]).astype(np.float32); s.panels(w, bs, c*np.where(u, 1, -1), [.72, 1.4, 2.1, 2.85, 3.5, 4.2, 4.88], [-.72, -.42, -.14, .14, .42, .72], 2, .15, .02, .004, scale_y=ch)
th = (np.arctan2(P[:, 1], P[:, 0])/6.2832).astype(np.float32); s.panels(cowl, S_, th, [.72, 1.48], [-.45, -.25, -.05, .05, .25, .45], 3, 0., .015, .005, scale_y=np.full(len(P), 4.0, np.float32)); s.groove(((th*18) % 1 - .5)*.22, .006, .002, 1., cowl & (S_ > 1.60)); s.panels(f, P[:, 1], S_, [.7, 1.05, 1.4], [8.0], 4, .1, .02, .004); s.panels(s.part('stab', 'elev'), P[:, 0], S_, [-1.4, -.9, .9, 1.4], [8.4], 5, .1, .02, .004)
for k in range(26): m, x, y, sy, X_, Y_ = [(s.part('fus'), S_, ang, arc, s.rng.uniform(1.9, 7.5), s.rng.uniform(.08, .92)), (w & ~u, bs, c, ch, s.rng.uniform(.8, 4.5), s.rng.uniform(.15, .65))][k % 2]; s.hatch(m, x, y, X_, Y_, s.rng.uniform(.12, .26), s.rng.uniform(.10, .18), .02, s.rng.uniform(.96, 1.03), scale_y=sy)
for e in (1, -1):
    sd = s.part('fus') & (N[:, 0]*e > .2); s.stamp(sd, np.where(e > 0, (6.95 - S_)/.86, (S_ - 6.09)/.86), (P[:, 1] + .31)/.20, PL.text('TP-3', 'alt', 260), (.012, .013, .016)); s.stamp(f & (N[:, 0]*e > .3), np.where(e > 0, (8.72 - S_)/.50, (S_ - 8.22)/.50), (P[:, 1] - .72)/.24, PL.text('37', 'alt', 260), WHT); s.stamp(sd, np.where(e > 0, (7.45 - S_)/1.05, (S_ - 6.40)/1.05), (P[:, 1] - .185)/.165, PL.text('Hornbill', 'round', 220, shear=.25), YEL)
s.side_text(s.part('fus'), 'RESCUE', 4.5, .42, .045, YEL); s.color((w & u & (bs > .3) & (bs < .75) & (c > .30) & (c < .94))*1., (.03, .03, .03), .85)
soot = (s.part('fus') | w)*sm(2.2, 2.5, S_)*(1 - sm(3.2, 5.6, S_))*np.exp(-((P[:, 1] + .50)/.13)**2)*(np.abs(P[:, 0]) < .75)*sm(.3, .6, fbm(P, (9, 9, .7))); s.color(soot*.75, (.03, .026, .022), .6)
s.weather(body, .035, .07, (6, 11), .02, .02, .12); s.save(); export(pl, dict(eye=[round(float(q), 3) for q in pl.mark['Eye']], ground=GY, blades=BL, panel=0, top_speed=600))
