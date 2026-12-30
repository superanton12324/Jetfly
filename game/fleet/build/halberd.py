"""HF-7 Halberd: heavy fighter with two engines and two tails, 19.4 m. tools/gd blender -P fleet/build/halberd.py [-- draft]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from common import *; import paintlib as PL; from paintlib import fbm; bpy.ops.wm.read_factory_settings(use_empty=True)
DRAFT = 'draft' in sys.argv; CG = 11.6; pl = Plane('halberd', CG, (2048, 2048) if DRAFT else (4096, 4096)); Z = pl.z; GY = -2.32

# ---------- fuselage: forebody and spine, flat deck between the engines, two engine trunks
fus = Body([[0, .012, -.292, -.316, -.304, 2, 2], [.25, .105, -.195, -.405, -.30, 2, 2], [.8, .265, -.045, -.565, -.30, 2, 2], [1.4, .385, .085, -.685, -.29, 2, 2], [2.1, .485, .205, -.78, -.27, 2.05, 2.05], [3.0, .575, .32, -.86, -.22, 2.1, 2.2], [4.0, .635, .42, -.91, -.15, 2.15, 2.3],
    [5.0, .675, .51, -.94, -.10, 2.2, 2.4], [6.0, .71, .60, -.95, -.05, 2.2, 2.5], [7.2, .75, .70, -.93, 0, 2.1, 2.6], [8.4, .80, .74, -.88, .05, 2.0, 2.6], [10, .85, .70, -.80, .1, 2.0, 2.6], [12.5, .85, .56, -.70, .1, 2.0, 2.6], [15, .75, .40, -.60, .05, 2, 2.5], [17, .55, .28, -.45, 0, 2, 2.4], [18.4, .30, .16, -.24, 0, 2, 2], [19.0, .10, .08, -.08, 0, 2, 2]], CG)
HOLE = (3.80, 7.0, .5 - .148, .5 + .148); S = np.concatenate([np.linspace(0, 1, 10)**1.4*2.1, np.linspace(2.1, 19, 62)[1:]])
pl.add('Body', fus.loft(S, 64, HOLE, name='fus')); pl.add('Body', fus.lid(19.0, True, 64, name='fus'))
deck = Body([[7.6, 1.45, .30, .02, .16, 5, 5], [8.6, 1.62, .42, -.05, .18, 5, 5], [11, 1.70, .44, -.10, .18, 5, 5], [14, 1.60, .38, -.12, .14, 5, 5], [16.5, 1.35, .28, -.10, .10, 4, 4], [17.8, 1.0, .18, -.05, .06, 3, 3]], CG); pl.add('Body', deck.loft(np.linspace(7.6, 17.8, 24), 40, name='deck'), deck.lid(7.6, False, 40, name='deck'), deck.lid(17.8, True, 40, name='deck'))
LIP = 6.05; rake = lambda s, y: (.50 - y)*.62*(1 - sm(LIP, LIP + 1.9, s))
TR = [[LIP, .50, .50, -.86, -.18, 6.5, 6.5, 1.37], [7.5, .525, .52, -.93, -.18, 6, 5.5, 1.37], [9.0, .545, .50, -.95, -.18, 5, 4.6, 1.33], [11, .56, .46, -.92, -.18, 4.2, 3.8, 1.22], [13, .58, .42, -.84, -.18, 3.2, 3.0, 1.06], [15, .60, .40, -.76, -.17, 2.4, 2.4, .92], [16.4, .585, .40, -.72, -.16, 2.05, 2.05, .85], [17.5, .56, .40, -.72, -.16, 2, 2, .83]]
for e in (1, -1):
    t = np.array(TR, float); t[:, 7] *= e; tr = Body(t, CG, rake); n = 'trunkR' if e > 0 else 'trunkL'; pl.add('Body', tr.loft(np.concatenate([np.linspace(LIP, 8, 9), np.linspace(8, 17.5, 30)[1:]]), 56, name=n))
    ti = t.copy(); ti[:, 1] -= .022; ti[:, 2] -= .022; ti[:, 3] += .022; du = Body(ti, CG, rake); A_ = np.linspace(0, 1, 57); o, i = tr.at(LIP, A_), du.at(LIP + .012, A_); m = (o + i)/2; m[:, 2] -= .012
    lip = grid(np.stack([o, m, i], 0), name=n); orient(lip, np.tile((0., 0, -1), (57*3, 1))); lip.st[:] = (LIP, .3); pl.add('Body', lip)
    IS = np.linspace(LIP + .012, 9.6, 14); Q = du.at(IS[:, None], A_[None]); col = np.array([(.42, .43, .43)])*(1 - .93*sm(LIP + .3, 9.0, Q[..., 2] + CG).reshape(-1)[:, None]); p = orient(grid(Q, slot='detail', rough=.5), (Q.mean(1, keepdims=True) - Q).reshape(-1, 3)); p.col = col; pl.add('Body', p, cap(Q[-1], (0, 0, -1), slot='detail', **DARK))
    for k in (.36, .02): r = du.at(np.array([LIP + .02, LIP + 1.6]), .5)            # moving ramp edges inside the intake
    # splitter plate and its gap to the body
    xi = t[0, 7] - e*.50; y = np.linspace(-.62, .40, 6); zf = LIP - CG + (.50 - y)*.62; f = np.stack([np.full(6, xi - e*.025), y, zf - .30 + .1*np.abs(y + .1)], -1); b = np.stack([np.full(6, xi - e*.025), y, np.full(6, Z(8.2))], -1); g = np.stack([f, b], 1); h = g + (e*.022, 0, 0); pl.add('Body', slab(g, h, np.tile((-e*1., 0, 0), (12, 1)), slot='detail', col=(.33, .36, .39), rough=.45))
    pl.add('Body', box((xi - e*.10, -.14, Z(7.9)), (.16, .55, 1.1), col=(.20, .21, .22), rough=.6))
    # nozzle and what is around it
    X, Y = e*.83, -.16; pl.add('Body', lathe([(0, .565), (.10, .575), (.16, .56), (.18, .50)], 48, at=(X, Y, Z(17.42)), col=(.30, .29, .28), rough=.42, metal=.75))
    nz = lib(['Engine_Petals_Outer', 'Engine_Petal_Seals', 'Engine_Nozzle_Ring'], (X, Y, Z(17.5) - (13.82 - 8.6)), 1., .42); nz.paint(rough=.38, metal=.8); k = nz.v[:, 2] - Z(17.5); nz.col = np.array((.23, .215, .205))*(1 - .45*sm(.25, 1.0, k))[:, None]*(.9 + .2*np.sin(k*40))[:, None]
    inn = lib(['Engine_Petals_Inner'], (X, Y, Z(17.5) - (13.82 - 8.6)), 1., .5); inn.paint(col=(.16, .13, .115), rough=.6, metal=.5, emit=1.); pipe = lib(['Engine_Tailpipe'], (X, Y, Z(17.5) - (13.82 - 8.6)), 1., .4); pipe.paint(col=(.13, .11, .10), rough=.7, metal=.4, emit=1.); ab = lib(['Engine_Afterburner'], (X, Y, Z(17.5) - (13.82 - 8.6)), 1., .30); ab.paint(emit=1.)
    pl.add('Body', nz, inn, pipe, ab); pl.mark['Nozzle' + ('R' if e > 0 else 'L')] = (X, Y, Z(18.45))
    # boom outside the engine carries fin and stabiliser
    B = np.array([[11.6, .05, .34, .10, .22, 3, 3, 1.62], [12.6, .16, .42, -.06, .18, 3.5, 3, 1.62], [14.5, .22, .43, -.16, .15, 3.5, 3, 1.62], [17, .22, .36, -.18, .10, 3.5, 3, 1.60], [18.6, .17, .24, -.14, .06, 3, 3, 1.58], [19.3, .06, .13, -.04, .05, 2, 2, 1.58]], float); B[:, 7] *= e; bo = Body(B, CG); pl.add('Body', bo.loft(np.linspace(11.6, 19.3, 26), 28, name='boom'), bo.lid(19.3, True, 28, name='boom'))

# ---------- wing
W = Wing([(1.30, .225, 8.15, 7.55, .041, 0, .004), (1.75, .225, 8.55, 7.12, .042, 0, .006), (6.20, .14, 13.0, 2.42, .040, -1.5, .012), (6.62, .125, 13.72, 1.62, .034, -2, .010)], flare=(.45, .4, .045), sharp=True, cg=CG)
b = lambda x: float(np.interp(x, W.r[:, 0], W.b)); B = [b(x) for x in (1.30, 1.95, 3.85, 5.95, 6.62)]; HL = .74
def wing(e):
    ps = [W.piece(B[0], B[1], 0, 1, 10, 22, (False, True), name='wing'), W.piece(B[1], B[2], 0, HL, 9, 20, name='wing'), W.piece(B[2], B[3], 0, HL, 9, 20, name='wing'), W.piece(B[3], B[4], 0, 1, 5, 20, name='wing', bs=[B[3], b(6.2), b(6.45), b(6.55), B[4]])]
    fl = W.piece(B[1], B[2], HL + .004, 1, 7, 8, gap=.008, name='flap'); al = W.piece(B[2], B[3], HL + .004, 1, 7, 8, gap=.008, name='ail'); return (ps, fl, al) if e > 0 else ([p.mirror() for p in ps], fl.mirror(), al.mirror())
for e, n in ((1, 'R'), (-1, 'L')):
    ps, fl, al = wing(e); pl.add('Body', *ps); pl.add('Flap' + n, fl); pl.add('Ail' + n, al)
    for nm, q0, q1, kind in (('Flap', B[1], B[2], 'flap'), ('Ail', B[2], B[3], 'aileron')):
        p0, p1 = W.at(q0, HL + .02, 0.), W.at(q1, HL + .02, 0.); ax = (p1 - p0)*(1, 1, 1) if e > 0 else (p0 - p1)*(-1, 1, 1)*(1, -1, 1)*(1, 1, 1); p0 = p0*(e, 1, 1); ax = (p1*(e, 1, 1) - p0)*e; pl.move(nm + n, kind, p0, ax, {'flap': 28., 'aileron': 20.}[kind], side=e)
tip = W.at(W.b[-1], .3, 0.); pl.mark['TipR'] = W.at(W.b[-1], .95, 0.); pl.mark['TipL'] = pl.mark['TipR']*(-1, 1, 1)
for e, c in ((1, (.02, .9, .2)), (-1, (.9, .03, .02))): pl.add('Body', lamp((e*(tip[0] + .0), tip[1], tip[2] - .35), .045, c, 5., axis=(e, 0, -.6)))

# ---------- tail
CANT = math.radians(7); H_ = 2.95
def finrow(h, le, ch, tc): return (1.62 + math.sin(CANT)*h, .30 + math.cos(CANT)*h, le, ch, tc, 0, 0)
F = Wing([finrow(0, 14.55, 3.75, .052), finrow(.35, 14.95, 3.38, .05), finrow(H_ - .25, 16.95, 1.62, .038), finrow(H_, 17.22, 1.28, .034)], flare=(.08, .3, .03), sharp=True, cg=CG); RH = .72
for e, n in ((1, 'R'), (-1, 'L')):
    ps = [F.piece(0, .42, 0, 1, 5, 16, (False, True), name='fin'), F.piece(.42, 2.35, 0, RH, 9, 14, name='fin'), F.piece(2.35, F.b[-1], 0, 1, 4, 16, name='fin')]; ru = F.piece(.42, 2.35, RH + .005, 1, 8, 8, gap=.008, name='rud')
    p0, p1 = F.at(.42, RH + .02, 0.), F.at(2.35, RH + .02, 0.)
    if e < 0: ps = [p.mirror() for p in ps]; ru = ru.mirror(); p0 = p0*(-1, 1, 1); p1 = p1*(-1, 1, 1)
    pl.add('Body', *ps); pl.add('Rud' + n, ru); pl.move('Rud' + n, 'rudder', p0, p1 - p0, 25., side=e); t = F.at(F.b[-1], .0, 0.)*(e, 1, 1)
    pl.add('Body', lathe([(-.42, .003), (-.30, .035), (-.12, .058), (.2, .065), (.9, .062), (1.25, .045), (1.42, .02), (1.44, .001)], 16, at=t + (0, .03, .1), col=(.30, .33, .36), rough=.45))       # sensor pod on the fin tip
    pl.add('Body', lamp(t + (0, .03, 1.53), .03, (.9, .9, .9), 3., axis=(0, 0, 1)))
    # all-moving stabiliser with a notch in its leading edge
    st = Wing([(1.72, .06, 15.75, 3.55, .045, 0, 0), (2.75, .02, 16.85, 2.62, .042, 0, 0), (2.80, .018, 16.62, 2.86, .040, 0, 0), (4.35, -.04, 18.15, 1.52, .034, 0, 0), (4.55, -.047, 18.5, 1.12, .03, 0, 0)], sharp=True, cg=CG); q = join([st.piece(0, st.b[1], 0, 1, 7, 16, (True, True), name='stab'), st.piece(st.b[2], st.b[-1], 0, 1, 9, 16, name='stab', bs=[*np.linspace(st.b[2], st.b[3], 8), st.b[4]])])
    if e < 0: q = q.mirror()
    pl.add('Stab' + n, q); pl.move('Stab' + n, 'stab', (e*1.72, .06, Z(17.6)), (1, 0, 0), 17., side=e)

# ---------- cockpit
CR = [(3.80, .40), (4.05, .60), (4.4, .87), (4.85, 1.10), (5.35, 1.25), (5.8, 1.28), (6.25, 1.20), (6.7, .97), (7.0, .69)]
can = canopy(pl, fus, HOLE[0], HOLE[1], .148, CR, [HOLE[0], (4.86, .045), (HOLE[1], .12)]); tub(pl, fus, *HOLE[:2], .148, .44, depth=1.0)
CO = (0, -.03, Z(5.43) - (4.35 - 8.6)); pl.add('Cockpit', lib(COCKPIT, CO, 1., .5)); pl.add('Pilot', lib(PILOT, CO, 1., .38)); pl.add('Head', lib(HEAD, CO, 1., .45)); pl.pivot('Head', (0, .80 + CO[1], CO[2] - 4.20)); pl.mark['Eye'] = (0, .97 + CO[1], CO[2] - 4.27)
AB = fus.patch(8.55, 10.9, .5 - .085, .5 + .085, .014, .02, 16, 10, name='brake'); pl.add('Brake', AB); h0 = fus.at(8.55, .5); pl.move('Brake', 'airbrake', h0, (1, 0, 0), 42.); BW = fus.patch(8.62, 10.85, .5 - .078, .5 + .078, .003, .004, 8, 6, slot='detail', col=(.05, .05, .05), rough=.8); pl.add('BrakeWell', BW)

# ---------- small things on the skin
pl.add('Body', lathe([(-.55, .006), (-.1, .011), (.05, .02)], 10, at=(0, -.304, Z(0)), **ALU))
for s_, a_ in ((2.5, .20), (2.5, .80), (2.75, .27), (2.75, .73)): p = fus.at(s_, a_); d = p - (0, -.28, p[2]); d /= np.linalg.norm(d); pl.add('Body', tube([p - d*.01, p + d*.07, p + d*.075 + (0, 0, -.12)], (.010, .009, .006), 8, **ALU))
for s_, h in ((9.6, .0), (11.6, .26), (13.4, .22)):
    if h: r = fus.at(s_, .5); bl = Wing([(0, r[1] - .02, s_, .34, .05, 0, 0), (0, r[1] + h, s_ + .16, .17, .05, 0, 0)], cg=CG); q = bl.piece(0, bl.b[-1], 0, 1, 2, 8, slot='detail', col=(.27, .30, .33), rough=.5); pl.add('Body', q)
r = fus.at(5.6, 0.); bl = Wing([(0, r[1] + .02, 5.5, .32, .06, 0, 0), (0, r[1] - .22, 5.68, .15, .06, 0, 0)], cg=CG); pl.add('Body', bl.piece(0, bl.b[-1], 0, 1, 2, 8, slot='detail', col=(.27, .30, .33), rough=.5))
pl.add('Body', lathe([(.25, .001), (.25, .05), (0, .055), (0, .075), (.3, .078)], 18, at=(1.36, .47, Z(8.12)), **DARK), lamp((0, .1, Z(19.02)), .05, (.9, .9, .9), 3., axis=(0, 0, 1)))       # gun muzzle, tail strobe
pl.mark['Gun'] = (1.36, .47, Z(8.0)); pl.mark['Strobe'] = (0, .85, Z(12.0))
for e in (1, -1):                                      # formation strips
    for s0, s1, a in ((2.9, 3.6, .29),): pl.add('Body', fus.patch(s0, s1, .5 + e*(.5 - a) - .010, .5 + e*(.5 - a) + .010, .004, .004, 6, 1, slot='detail', col=(.42, .50, .22), rough=.4, emit=6.))

# ---------- weapons: four on the corners of the trunks, four under the wings
def mrm(at): return lib(['Store_MRM_Mid_L'], (np.array(at) - (-3.05, -.36, 9.55 - 8.6)), 1., .42)
def aam(at): return lib(['Store_AAM_Outer_L'], (np.array(at) - (-3.95, -.33, 9.9 - 8.6)), 1., .42)
for e in (1, -1):
    for i, s_ in enumerate((9.2, 13.1)): at = (e*(1.52 - .28*i), -.98 + .04*i, Z(s_)); pl.add('Stores', mrm(at), box((at[0], at[1] + .12, at[2] - .1), (.06, .10, 1.3), col=(.30, .33, .36)))
    x = 3.35; yw = W.at(b(x), .4, -1.)[1]; pl.add('Stores', pylon((e*x, yw + .02, Z(11.0)), 2.5, .42, .13, (.31, .34, .37)))
    for k in (1, -1): pl.add('Stores', aam((e*x + k*.30, yw - .20, Z(12.0))), box((e*x + k*.13, yw - .20, Z(12.2)), (.16, .07, 1.9), col=(.31, .34, .37)))
pl.mark['StoreR'] = (1.5, -1.0, Z(9.2)); pl.mark['StoreL'] = (-1.5, -1.0, Z(9.2))

# ---------- landing gear
NW, MW = (0, GY + .29, Z(5.75)), (1.42, GY + .43, Z(12.55)); pl.mark['WheelNose'] = (0, GY, NW[2]); pl.mark['WheelR'] = (MW[0], GY, MW[2]); pl.mark['WheelL'] = (-MW[0], GY, MW[2])
up, lo = oleo((0, -.72, Z(5.62)), (0, NW[1] + .06, NW[2] - .02), .062, .62); pl.add('LegN', *up, *links((0, -1.35, Z(5.76)), (0, -1.88, Z(5.80)), (0, 0, .20)), tube([(0, -1.15, Z(5.66)), (0, -.80, Z(4.75))], .035, 10, **WHITE), *hoses([(.06, -.8, Z(5.66)), (.075, -1.3, Z(5.70)), (.05, -1.85, Z(5.76))]), box((0, -1.22, Z(5.50)), (.26, .13, .07), **WHITE), lamp((.07, -1.22, Z(5.46)), .055, (.9, .9, .85), 4.), lamp((-.07, -1.22, Z(5.46)), .055, (.9, .9, .85), 4.))
pl.add('ForkN', *lo, tube([(0, NW[1] + .30, NW[2] - .02), (.15, NW[1] + .24, NW[2]), (.15, NW[1], NW[2])], .032, 10, **STEEL), tube([(0, NW[1] + .30, NW[2] - .02), (-.15, NW[1] + .24, NW[2]), (-.15, NW[1], NW[2])], .032, 10, **STEEL), tube([(-.18, NW[1], NW[2]), (.18, NW[1], NW[2])], .026, 10, **STEEL)); pl.add('WheelN', wheel(.29, .19).move(NW))
pl.move('LegN', 'leg', (0, -.72, Z(5.62)), (1, 0, 0), 98., wheel=0); pl.move('ForkN', 'fork', (0, -.72, Z(5.62)), (0, -1, 0), 0., parent='LegN', wheel=0); pl.move('WheelN', 'wheel', NW, (1, 0, 0), 0., parent='ForkN', radius=.29)
for e, n in ((1, 'R'), (-1, 'L')):
    T = np.array((e*1.12, -.55, Z(12.05))); K = np.array((e*1.22, MW[1] + .10, MW[2] - .02)); up, lo = oleo(T, K, .085, .60); m = T + (K - T)*.62
    pl.add('Leg' + n, *up, *links(m + (0, .05, .07), K + (0, .06, .07), (0, 0, .22), .022), tube([T + (K - T)*.5, (e*.95, -.60, Z(11.1))], .045, 12, **WHITE), tube([T + (K - T)*.42, (e*.62, -.62, Z(12.2))], .032, 10, **STEEL), *hoses([T + (0, 0, .1), m + (0, 0, .10), K + (0, .1, .09)], 2, .010))
    pl.add('Low' + n, *lo, tube([K - (0, .0, 0), (e*(MW[0] + .06), MW[1], MW[2])], .055, 12, **STEEL), lathe([(-.05, .16), (.05, .16), (.05, .06)], 20, at=(e*(MW[0] - .15), MW[1], MW[2]), axis=(e, 0, 0), **STEEL)); w = wheel(.43, .26); w = w if e > 0 else w.mirror(); pl.add('Wheel' + n, w.move((e*MW[0], MW[1], MW[2])))
    pl.move('Leg' + n, 'leg', T, (1, 0, 0), 92., wheel=1 if e < 0 else 2, twist=0); pl.move('Low' + n, 'low', K, (0, -1, 0), 0., parent='Leg' + n, wheel=1 if e < 0 else 2); pl.move('Wheel' + n, 'wheel', (e*MW[0], MW[1], MW[2]), (1, 0, 0), 0., parent='Low' + n, radius=.43)
    # doors: the well itself is painted dark under them
    t = np.array(TR, float); t[:, 7] *= e; tr = Body(t, CG, rake); a0, a1 = (.055, .155) if e > 0 else (.845, .945)
    for a_, b_, hinge, ang, nm in ((a0, a1, a1 if e > 0 else a0, -88.*e, 'Door' + n),): d = tr.patch(10.55, 12.75, min(a_, b_), max(a_, b_), .008, .022, 12, 6, name='door'); pl.add(nm, d); h0, h1 = tr.at(10.55, hinge), tr.at(12.75, hinge); pl.move(nm, 'door', h0, h1 - h0, -ang)
    pl.add('Well', tr.patch(10.6, 12.7, a0 + .004, a1 - .004, .003, .003, 8, 6, slot='detail', col=(.030, .031, .032), rough=.8))
d = fus.patch(4.35, 5.95, -.055, .055, .008, .02, 10, 6, name='door'); pl.add('DoorN', d); h0, h1 = fus.at(4.35, .055), fus.at(5.95, .055); pl.move('DoorN', 'door', h0, h1 - h0, 92.); pl.add('Well', fus.patch(4.4, 5.9, -.05, .05, .003, .003, 8, 5, slot='detail', col=(.030, .031, .032), rough=.8))
GEAR = ('LegN', 'ForkN', 'WheelN', 'LegR', 'LowR', 'WheelR', 'LegL', 'LowL', 'WheelL')
data = finish(pl, GEAR, 1.3)

# ---------- paint: two soft greys, dark nose, own markings
s = PL.Skin(pl, data); s.begin(); P, N, S_ = s.P, s.N, s.S; fusm, tr, dk = s.part('fus'), s.part('trunk'), s.part('deck'); body = np.ones(len(P), bool); ang = s.st[:, 1]
s.color(body, (.150, .166, .182), .43); cam = sm(.50, .56, fbm(P*(1, .35, 1), (.36, .36, .30), 3) + .06*np.sin(P[:, 2]*.9 + np.abs(P[:, 0])*1.3)); s.color(cam*(N[:, 1] > -.35), (.094, .107, .121)); low = sm(-.15, -.55, N[:, 1]); s.color(low, (.190, .205, .218))
arc = 2*np.pi*.72*np.ones(len(P), np.float32); F1 = [2.1, 2.9, 3.55, 4.0, 5.1, 6.1, 7.05, 7.9, 8.5, 10.95, 12.1, 13.3, 14.6, 15.9, 17.0, 18.2]
s.panels(fusm & (S_ > 2.0), S_, ang, F1, [.06, .14, .21, .29, .36, .43, .57, .64, .71, .79, .86, .94], 1, .28, .05, scale_y=arc); s.panels(tr, S_, ang, [6.9, 7.7, 8.6, 9.5, 10.5, 12.8, 13.8, 14.7, 15.6, 16.4, 17.1], [.05, .16, .25, .34, .45, .55, .66, .75, .84, .95], 2, .25, .05, scale_y=np.full(len(P), 3.6, np.float32)); s.panels(dk, S_, P[:, 0], [8.8, 9.9, 11, 12.2, 13.4, 14.6, 15.8, 16.8], [-1.3, -.95, .95, 1.3], 3, .2, .04)
w = s.part('wing'); u = (s.st[:, 1] > 0); c = np.abs(s.st[:, 1]); bs = s.st[:, 0]; ch = np.interp(bs, W.b, W.r[:, 3]).astype(np.float32); s.panels(w & u, bs, c, [.6, 1.25, 1.95, 2.55, 3.3, 4.0, 4.65, 5.0], [.10, .28, .45, .60, .735], 4, .22, .05, scale_y=ch); s.panels(w & ~u, bs, c, [.6, 1.4, 2.1, 2.9, 3.6, 4.3, 4.9], [.12, .35, .55, .735], 5, .2, .05, scale_y=ch)
fi = s.part('fin'); cf = np.interp(bs, F.b, F.r[:, 3]).astype(np.float32); s.panels(fi, bs, c*np.sign(s.st[:, 1]), [.42, .95, 1.5, 2.0, 2.35], [-.71, -.45, -.12, .12, .45, .71], 6, .2, .05, scale_y=cf); s.panels(s.part('rud'), bs, c, [.9, 1.4, 1.9], [.80], 7, .2, .03, scale_y=cf); sb = s.part('stab'); s.panels(sb, bs, S_ - .9*bs, [.35, .95, 1.6, 2.3], [16.4, 17.3, 18.1], 8, .2, .05)
for k in range(84): m, x, y, sy, X, Y = [(fusm, S_, ang, arc, s.rng.uniform(2.3, 15), s.rng.uniform(.08, .92)), (tr, S_, ang, np.full(len(P), 3.6, np.float32), s.rng.uniform(7, 16), s.rng.uniform(.06, .94)), (w & ~u, bs, c, ch, s.rng.uniform(.5, 4.5), s.rng.uniform(.15, .65))][k % 3]; s.hatch(m, x, y, X, Y, s.rng.uniform(.16, .42), s.rng.uniform(.12, .28), .03, s.rng.uniform(.93, 1.07), scale_y=sy)
rad = fusm & (S_ < 2.1); s.color(rad*1., (.135, .148, .160), .36); s.groove(np.abs(S_ - 2.1), .010, .002, 1., fusm)
s.color((fusm & (S_ > 3.35) & (S_ < 4.2) & (np.abs(P[:, 0]) < .30*sm(3.2, 4.0, S_)) & (N[:, 1] > .3))*1., (.035, .036, .04), .75)                 # dark in front of the windscreen against glare
for q, hc in (('flap', HL), ('ail', HL)): s.color(s.part(q)*(np.abs(s.st[:, 1]) < HL + .02), (.05, .05, .055))
s.color((s.part('fin', 'rud') & (bs > 2.42))*1., (.055, .062, .075), .42); s.color((s.part('fin', 'rud') & (bs > 2.30) & (bs < 2.40))*1., (.50, .30, .055), .42)       # fin top and its gold band
LG = (.050, .055, .062)
ax = np.array([(0, .42), (.42, 1), (.60, 1), (.28, .56), (1, .56), (1, .44), (.28, .44), (.60, 0), (.42, 0)]); em = PL.poly([(.5 + (y - .5), .5 + (x - .5)) for x, y in ax], 220, 220)
for e in (1, -1):
    f2 = s.part('fin', 'rud') & (np.sign(P[:, 0])*N[:, 0]*1. > .3 if True else 1) & (np.sign(P[:, 0]) == e); s.stamp(f2, (S_ - 16.35)/.95*(-e)*1. % 1 if False else np.where(e > 0, (17.45 - S_)/1.0, (S_ - 16.45)/1.0), (P[:, 1] - 1.55)/.75, PL.text('H7', 'din', 220), LG); s.stamp(f2, np.where(e > 0, (17.55 - S_)/.95, (S_ - 16.60)/.95), (P[:, 1] - 1.22)/.22, PL.text('4 0 7' if e > 0 else '4 0 7', 'din', 150), LG)
    sd = tr & (N[:, 0]*e > .5); s.stamp(sd, np.where(e > 0, (9.35 - S_)/.55, (S_ - 8.80)/.55), (P[:, 1] + .42)/.55, em, LG)
    s.stamp(w & u & (np.sign(P[:, 0]) == e), (P[:, 0]*1. - (e*4.75 - .5))/1.0, (13.95 - S_ + .5)/1.0, em, LG, .9)
s.side_text(fusm, 'JF 407', 3.05, -.30, .17, LG); s.side_text(fusm, 'RESCUE', 4.55, .10, .07, (.42, .06, .03)); s.side_text(tr, 'DANGER  AIR INTAKE', 7.35, .22, .055, (.42, .06, .03)); s.side_text(tr, 'NO STEP', 10.2, .24, .05, LG)
for e in (1, -1): s.color((tr & (np.abs(S_ - (LIP + (.5 - P[:, 1])*.62*(1 - sm(LIP, LIP + 1.9, S_))) - .0) < .045))*1., (.10, .11, .12), .4)
hot = sm(16.35, 16.6, S_)*s.part('trunk'); s.color(hot, (.20, .185, .17), .40, .75); burn = fbm(P, (7, 7, 1.2)); s.color(hot*sm(.45, .7, burn)*.7, (.11, .085, .09), .42, .75); s.groove(np.abs(S_ - 16.42), .012, .002, 1., s.part('trunk')); s.groove(((np.abs(ang*22 % 1 - .5))*.16), .005, .001, .8, hot > .5)
s.weather(body & (hot < .5), .13, .20, (12, 18), .16, .07, .25); s.save()
export(pl, dict(eye=[round(float(q), 3) for q in pl.mark['Eye']], ground=GY))
