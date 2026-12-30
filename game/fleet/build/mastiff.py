"""GA-4 Mastiff: straight-wing ground attack aircraft, 16.3 m, two fans high at the back. tools/gd blender -P fleet/build/mastiff.py [-- draft]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from common import *; import paintlib as PL; from paintlib import fbm; bpy.ops.wm.read_factory_settings(use_empty=True)
DRAFT = 'draft' in sys.argv; CG = 7.35; pl = Plane('mastiff', CG, (2048, 2048) if DRAFT else (4096, 4096)); Z = pl.z; GY = -2.22

fus = Body([[0, .03, -.05, -.14, -.09, 2, 2], [.12, .17, .06, -.30, -.11, 2, 2], [.4, .31, .17, -.46, -.13, 2.05, 2.1], [.9, .44, .29, -.63, -.15, 2.1, 2.2], [1.6, .56, .41, -.76, -.16, 2.2, 2.4], [2.4, .63, .51, -.83, -.14, 2.2, 2.6], [3.3, .67, .60, -.87, -.10, 2.2, 2.8], [4.6, .69, .73, -.88, -.05, 2.2, 3.0],
    [5.6, .69, .82, -.88, 0, 2.2, 3.2], [7.2, .69, .83, -.88, 0, 2.3, 3.2], [9, .67, .80, -.80, .02, 2.3, 3.0], [11, .58, .72, -.58, .08, 2.3, 2.7], [13, .43, .60, -.26, .16, 2.2, 2.4], [15, .25, .46, .03, .24, 2, 2.1], [16.2, .09, .33, .17, .25, 2, 2]], CG)
HOLE = (2.32, 5.42, .5 - .150, .5 + .150); S = np.concatenate([np.linspace(0, 1, 11)**1.8*1.6, np.linspace(1.6, 16.2, 54)[1:]])
pl.add('Body', fus.loft(S, 64, HOLE, name='fus'), fus.lid(16.2, True, 64, name='fus'), fus.lid(0, False, 64, name='fus'))

# ---------- the gun: seven barrels in a collar under the nose
for i in range(7): a = i*2*math.pi/7; pl.add('Gun', tube([(math.cos(a)*.062, -.40 + math.sin(a)*.062, Z(.9)), (math.cos(a)*.062, -.40 + math.sin(a)*.062, Z(-.20))], .026, 12, **dict(STEEL, col=(.13, .13, .135))), lathe([(.05, .001), (.05, .019), (-.003, .019)], 10, at=(math.cos(a)*.062, -.40 + math.sin(a)*.062, Z(-.20)), **DARK))
for z in (-.10, .10): pl.add('Gun', lathe([(0, .055), (0, .102), (.05, .102), (.05, .055)], 24, at=(0, -.40, Z(z)), **dict(STEEL, col=(.18, .18, .185))))
pl.add('Body', lathe([(-.10, .15), (-.11, .165), (-.05, .185), (.25, .215), (.6, .22)], 28, at=(0, -.40, Z(.25)), col=(.10, .10, .10), rough=.5, metal=.5), lathe([(.2, .001), (.2, .14), (-.10, .15)], 24, at=(0, -.40, Z(.25)), **DARK)); pl.mark['Gun'] = (0, -.40, Z(-.3))

# ---------- wing: thick, straight, low
W = Wing([(.40, -.50, 6.02, 3.10, .165, 1.0, .025), (2.95, -.50, 6.02, 3.10, .160, 1.0, .025), (3.05, -.494, 6.03, 3.08, .160, 1, .025), (7.95, .02, 6.62, 2.02, .135, -1.0, .028), (8.35, .035, 6.72, 1.86, .13, -1, .02), (8.62, -.02, 6.90, 1.60, .12, -1, .01), (8.76, -.16, 7.12, 1.30, .11, -1, 0)], flare=(.28, .45, .09), te=.008, cg=CG)
b = lambda x: float(np.interp(x, W.r[:, 0], W.b)); HL = .72; X = [.40, .85, 2.35, 2.95, 5.35, 7.75, 8.76]; B = [b(x) for x in X]
cut = [('Flap', 1, 'flap', 32.), (None, 2, None, 0), ('FlapO', 3, 'flap', 32.), ('Ail', 4, 'aileron', 22.)]
for e, n in ((1, 'R'), (-1, 'L')):
    m = (lambda p: p) if e > 0 else (lambda p: p.mirror()); pl.add('Body', m(W.piece(B[0], B[1], 0, 1, 7, 22, (False, True), name='wing')), m(W.piece(B[5], B[6], 0, 1, 9, 18, name='wing', bs=[B[5], b(7.95), b(8.15), b(8.35), b(8.5), b(8.62), b(8.70), B[6]])))
    for nm, i, kind, ang in cut:
        q0, q1 = B[i], B[i+1]
        if nm is None: pl.add('Body', m(W.piece(q0, q1, 0, 1, 4, 22, name='wing'))); continue
        pl.add('Body', m(W.piece(q0, q1, 0, HL, 9, 20, name='wing'))); pl.add(nm + n, m(W.piece(q0, q1, HL + .006, 1, 9, 8, gap=.010, name=nm.lower())))
        p0, p1 = W.at(q0, HL + .03, 0.)*(e, 1, 1), W.at(q1, HL + .03, 0.)*(e, 1, 1); pl.move(nm + n, kind, p0, (p1 - p0)*e, ang, side=e)
        if nm == 'Ail':                                    # the aileron splits open as an airbrake
            for u, s_ in (('U', 1), ('D', -1)): k = nm + u + n; pl.add(k, m(W.patch(q0 + .03, q1 - .03, HL + .05, .985, s_, .006, .012, 9, 4, name='ailskin'))); h0, h1 = W.at(q0, HL + .05, s_)*(e, 1, 1), W.at(q1, HL + .05, s_)*(e, 1, 1); pl.move(k, 'airbrake', h0, (h1 - h0)*e*s_, 48., parent=nm + n)
    # pod for the main wheel
    pb = Body([[5.05, .03, -.70, -.76, -.73, 2, 2, e*2.68], [5.25, .16, -.56, -.95, -.74, 2, 2, e*2.68], [5.7, .30, -.42, -1.13, -.76, 2.2, 2.2, e*2.68], [6.4, .345, -.34, -1.20, -.76, 2.4, 2.4, e*2.68], [7.6, .33, -.36, -1.17, -.74, 2.4, 2.4, e*2.68], [8.6, .24, -.42, -.98, -.68, 2.2, 2.2, e*2.68], [9.35, .05, -.52, -.66, -.59, 2, 2, e*2.68]], CG)
    pl.add('Body', pb.loft(np.concatenate([[5.05, 5.1, 5.17], np.linspace(5.25, 9.35, 18)]), 36, name='pod'), pb.lid(5.05, False, 36, name='pod'), pb.lid(9.35, True, 36, name='pod')); pl.add('Body', pb.patch(5.75, 8.05, -.10, .10, .003, .003, 10, 6, slot='detail', col=(.030, .031, .032), rough=.8))
    # engine and its carrier
    E = np.array((e*1.62, 1.20, Z(8.75))); turbofan(pl, E, .70, 3.15, e, .20, blades=26, core=.50, core_out=.10, lip_col=(.05, .055, .05), lip_metal=0., name='cowl' + n)
    cr = Wing([(.30, .58, 9.55, 2.60, .13, 0, 0), (.62, .66, 9.55, 2.55, .125, 0, 0), (1.20, .98, 9.5, 2.35, .12, 0, 0)], flare=(.30, .3, .06), cg=CG); pl.add('Body', m(cr.piece(0, cr.b[-1], 0, 1, 10, 18, (False, False), name='carrier')))
    # tail
    st = Wing([(.10, .34, 13.05, 1.98, .11, 0, 0), (2.92, .34, 13.18, 1.78, .10, 0, 0)], flare=(.2, .3, .04), te=.006, cg=CG); H2 = .66; ps = [st.piece(0, .42, 0, 1, 5, 16, (False, True), name='stab'), st.piece(.42, st.b[-1], 0, H2, 7, 14, name='stab')]; el = st.piece(.42, st.b[-1] - .16, H2 + .008, 1, 7, 8, gap=.01, name='elev')
    pl.add('Body', *[m(p) for p in ps]); pl.add('Elev' + n, m(el)); p0, p1 = st.at(.42, H2 + .03, 0.)*(e, 1, 1), st.at(st.b[-1], H2 + .03, 0.)*(e, 1, 1); pl.move('Elev' + n, 'elevator', p0, (p1 - p0)*e, 22., side=e)
    F = Wing([(2.92, -.52, 13.60, 1.25, .10, 0, 0), (2.92, -.28, 13.22, 1.75, .10, 0, 0), (2.92, .34, 12.98, 2.05, .10, 0, 0), (2.92, 2.15, 13.55, 1.42, .09, 0, 0), (2.92, 2.42, 13.75, 1.10, .085, 0, 0)], te=.006, cg=CG); H3 = .66
    ps = [F.piece(0, F.b[1], 0, 1, 3, 14, name='fin'), F.piece(F.b[1], F.b[3], 0, H3, 10, 14, name='fin'), F.piece(F.b[3], F.b[4], 0, 1, 4, 14, name='fin')]; ru = F.piece(F.b[1], F.b[3], H3 + .008, 1, 9, 8, gap=.01, name='rud'); pl.add('Body', *[m(p) for p in ps]); pl.add('Rud' + n, m(ru))
    p0, p1 = F.at(F.b[1], H3 + .03, 0.)*(e, 1, 1), F.at(F.b[3], H3 + .03, 0.)*(e, 1, 1); pl.move('Rud' + n, 'rudder', p0, p1 - p0, 25., side=e); pl.add('Body', lamp((e*2.92, .30, Z(15.12)), .035, (.9, .9, .9), 3., axis=(0, 0, 1)))
    # stores: bombs inside, rockets, missiles outside
    c = (.115, .125, .10)
    for x, h, kind in ((3.65, .30, 'bomb'), (4.75, .28, 'pod'), (5.85, .26, 'bomb'), (6.95, .20, 'aam')):
        y = W.at(b(x), .4, -1.)[1]; pl.add('Body', pylon((e*x, y + .03, Z(6.55)), 1.7, h + .03, .11, c)); zc = Z(7.45); yy = y - h
        if kind == 'bomb': pl.add('Stores', bomb((e*x, yy - .17, zc), 2.2, .17, (.095, .11, .075)))
        elif kind == 'pod': pl.add('Stores', pod((e*x, yy - .21, zc - .1), 2.1, .21, 7, (.12, .13, .105)))
        else:
            for k in (1, -1): pl.add('Stores', lib(['Store_AAM_Outer_L'], (np.array((e*x + k*.24, yy - .02, zc - .1)) - (-3.95, -.33, 9.9 - 8.6)), 1., .34))
            pl.add('Stores', box((e*x, yy - .02, zc + .1), (.40, .07, 1.7), col=c, rough=.5))
    tip = W.at(b(8.6), .25, 0.)*(e, 1, 1); pl.add('Body', lamp(tip + (e*.05, 0, -.15), .05, (.02, .9, .2) if e > 0 else (.9, .03, .02), 5., axis=(e*.8, 0, -.6))); pl.mark['Tip' + n] = W.at(W.b[-1], .8, 0.)*(e, 1, 1)
pl.mark['StoreR'] = (3.65, -1.1, Z(7.4)); pl.mark['StoreL'] = (-3.65, -1.1, Z(7.4))

# ---------- cockpit: high bubble, armoured tub
CR = [(2.32, .50), (2.52, .69), (2.85, .97), (3.3, 1.23), (3.85, 1.39), (4.3, 1.41), (4.75, 1.29), (5.15, 1.04), (5.42, .81)]
canopy(pl, fus, HOLE[0], HOLE[1], .150, CR, [HOLE[0], (3.36, .055), (HOLE[1], .12)], frame_col=(.055, .06, .05)); tub(pl, fus, *HOLE[:2], .150, .44, depth=1.0)
CO = (0, .06, Z(3.95) - (4.35 - 8.6)); pl.add('Cockpit', lib(COCKPIT, CO, 1., .5)); pl.add('Pilot', lib(PILOT, CO, 1., .38)); pl.add('Head', lib(HEAD, CO, 1., .45)); pl.pivot('Head', (0, .80 + CO[1], CO[2] - 4.20)); pl.mark['Eye'] = (0, .97 + CO[1], CO[2] - 4.27)

# ---------- small things
pl.add('Body', tube([(-6.9, -.12, Z(6.9)), (-6.9, -.14, Z(6.3)), (-6.9, -.14, Z(5.75))], (.016, .013, .009), 8, **ALU))
for s_, h in ((6.6, .30), (9.0, .22)): r = fus.at(s_, .5); bl = Wing([(0, r[1] - .02, s_, .34, .05, 0, 0), (0, r[1] + h, s_ + .18, .17, .05, 0, 0)], cg=CG); pl.add('Body', bl.piece(0, bl.b[-1], 0, 1, 2, 8, slot='detail', col=(.05, .055, .045), rough=.5))
for s_ in (9.6, 10.6): r = fus.at(s_, 0.); bl = Wing([(0, r[1] + .02, s_, .32, .06, 0, 0), (0, r[1] - .20, s_ + .16, .16, .06, 0, 0)], cg=CG); pl.add('Body', bl.piece(0, bl.b[-1], 0, 1, 2, 8, slot='detail', col=(.05, .055, .045), rough=.5))
pl.add('Body', lamp((0, .25, Z(16.2)), .05, (.9, .9, .9), 3., axis=(0, 0, 1)), lathe([(0, .10), (.10, .10), (.14, .09), (.14, .001)], 16, at=(0, .80, Z(5.9)), axis=(0, 1, 0), col=(.05, .055, .045)))
pl.add('Body', lathe([(-.22, .001), (-.2, .05), (-.1, .10), (.05, .115), (.75, .10), (.95, .06)], 20, at=(.70, -.62, Z(2.9)), col=(.05, .055, .045), rough=.45), lathe([(-.226, .05), (-.19, .055)], 16, at=(.70, -.62, Z(2.9)), col=(.02, .03, .05), rough=.05))      # seeker pod on the right side
pl.mark['Strobe'] = (0, 1.0, Z(9)); 
for e in (1, -1): pl.add('Body', fus.patch(5.9, 6.7, .5 + e*.235 - .012, .5 + e*.235 + .012, .004, .004, 6, 1, slot='detail', col=(.42, .50, .22), rough=.4, emit=6.))

# ---------- landing gear, wheels stay half out in the pods
NX = .20; NW, MW = (NX, GY + .31, Z(2.75)), (2.68, GY + .47, Z(7.62)); pl.mark['WheelNose'] = (0, GY, NW[2]); pl.mark['WheelR'] = (MW[0], GY, MW[2]); pl.mark['WheelL'] = (-MW[0], GY, MW[2]); T = np.array((NX, -.62, Z(2.72)))
up, lo = oleo(T, (NX, NW[1] + .06, NW[2] - .02), .062, .60); pl.add('LegN', *up, *links((NX, -1.22, Z(2.80)), (NX, -1.72, Z(2.80)), (0, 0, .2)), tube([(NX, -1.05, Z(2.72)), (NX, -.70, Z(3.55))], .035, 10, **WHITE), *hoses([(NX + .06, -.8, Z(2.76)), (NX + .075, -1.3, Z(2.80)), (NX + .05, -1.75, Z(2.80))]), lamp((NX, -1.18, Z(2.58)), .075, (.9, .9, .85), 4.), lamp((NX, -1.40, Z(2.60)), .055, (.9, .9, .85), 4.)); pl.mark['Lamp'] = (NX, -1.18, Z(2.5))
pl.add('ForkN', *lo, *[tube([(NX, NW[1] + .33, NW[2] - .02), (NX + k*.15, NW[1] + .27, NW[2]), (NX + k*.15, NW[1], NW[2])], .032, 10, **STEEL) for k in (1, -1)], tube([(NX - .18, NW[1], NW[2]), (NX + .18, NW[1], NW[2])], .026, 10, **STEEL)); pl.add('WheelN', wheel(.31, .20).move(NW))
pl.move('LegN', 'leg', T, (1, 0, 0), 97., wheel=0); pl.move('ForkN', 'fork', T, (0, -1, 0), 0., parent='LegN', wheel=0); pl.move('WheelN', 'wheel', NW, (1, 0, 0), 0., parent='ForkN', radius=.31)
for e, n in ((1, 'R'), (-1, 'L')):
    T = np.array((e*2.42, -.74, Z(7.55))); K = np.array((e*2.42, MW[1] + .06, MW[2] - .02)); up, lo = oleo(T, K, .085, .52); mm = T + (K - T)*.52
    pl.add('Leg' + n, *up, *links(mm + (0, .03, .07), K + (0, .08, .07), (0, 0, .2), .022), tube([T + (K - T)*.42, (e*2.42, -.78, Z(6.75))], .045, 12, **WHITE), *hoses([T + (0, 0, .1), mm + (0, 0, .10), K + (0, .1, .09)], 2, .010))
    pl.add('Low' + n, *lo, tube([K, (e*(MW[0] + .06), MW[1], MW[2])], .055, 12, **STEEL), lathe([(-.05, .18), (.05, .18), (.05, .06)], 20, at=(e*(MW[0] - .15), MW[1], MW[2]), axis=(e, 0, 0), **STEEL)); w = wheel(.47, .28); w = w if e > 0 else w.mirror(); pl.add('Wheel' + n, w.move((e*MW[0], MW[1], MW[2])))
    pl.move('Leg' + n, 'leg', T, (1, 0, 0), 84., wheel=1 if e < 0 else 2, stay=1); pl.move('Low' + n, 'low', K, (0, -1, 0), 0., parent='Leg' + n, wheel=1 if e < 0 else 2); pl.move('Wheel' + n, 'wheel', (e*MW[0], MW[1], MW[2]), (1, 0, 0), 0., parent='Low' + n, radius=.47)
a0 = .055; d = fus.patch(1.55, 2.95, -.02, .10, .008, .02, 10, 6, name='door'); pl.add('DoorN', d); h0, h1 = fus.at(1.55, .10), fus.at(2.95, .10); pl.move('DoorN', 'door', h0, h1 - h0, 92.); pl.add('Well', fus.patch(1.6, 2.9, -.015, .095, .003, .003, 8, 5, slot='detail', col=(.030, .031, .032), rough=.8))
data = finish(pl, ('LegN', 'ForkN', 'WheelN', 'LegR', 'LowR', 'WheelR', 'LegL', 'LowL', 'WheelL'), 1.3)

# ---------- paint: three dark greens and greys, dog face
s = PL.Skin(pl, data); s.begin(); P, N, S_ = s.P, s.N, s.S; body = np.ones(len(P), bool); fusm, w = s.part('fus'), s.part('wing', 'flap', 'ail'); ang = s.st[:, 1]; c = np.abs(s.st[:, 1]); bs = s.st[:, 0]; u = s.st[:, 1] > 0
Q = P*np.array((1, .55, 1), np.float32); n1, n2 = fbm(Q, (.40, .40, .36), 3), fbm(Q + 31, (.34, .34, .42), 3); s.color(body, (.088, .102, .062), .55); s.color(sm(.505, .53, n1), (.036, .056, .038)); s.color(sm(.545, .57, n2), (.060, .065, .066))
arc = np.full(len(P), 4.5, np.float32); s.panels(fusm & (S_ > .93), S_, ang, [.95, 1.5, 2.25, 3.1, 3.9, 4.7, 5.5, 6.4, 7.3, 8.2, 9.1, 10, 10.9, 11.8, 12.7, 13.6, 14.5, 15.4], [.05, .13, .21, .29, .37, .44, .56, .63, .71, .79, .87, .95], 1, .22, .07, scale_y=arc)
ch = np.interp(bs, W.b, W.r[:, 3]).astype(np.float32); s.panels(w & u, bs, c, [.45, 1.2, 1.95, 2.55, 3.3, 4.1, 4.95, 5.8, 6.6, 7.4], [.10, .28, .46, .62, .715, .86], 4, .15, .06, scale_y=ch); s.panels(w & ~u, bs, c, [.45, 1.2, 1.95, 2.55, 3.3, 4.1, 4.95, 5.8, 6.6, 7.4], [.10, .30, .52, .715, .86], 5, .15, .06, scale_y=ch)
fi = s.part('fin', 'rud'); s.panels(fi, P[:, 1], S_, [-.2, .34, .9, 1.45, 1.95], [13.5, 14.0, 14.55], 6, .15, .05); s.panels(s.part('stab', 'elev'), P[:, 0], S_, [-2.4, -1.7, -1, 1, 1.7, 2.4], [13.5, 14.0, 14.5], 7, .15, .05)
cw = s.part('cowl'); th = (np.arctan2(P[:, 1] - 1.20, np.abs(P[:, 0]) - 1.62)/6.2832).astype(np.float32); s.panels(cw, S_, th, [9.0, 9.75, 10.55, 11.05], [-.38, -.13, .02, .13, .37], 8, .1, .06, scale_y=np.full(len(P), 4.5, np.float32)); s.panels(s.part('pod'), S_, ang, [5.6, 6.3, 7.1, 8.0, 8.7], [.15, .33, .5, .67, .85], 9, .2, .05, scale_y=np.full(len(P), 2., np.float32))
for k in range(96): m, x, y, sy, X_, Y_ = [(fusm, S_, ang, arc, s.rng.uniform(1.2, 14), s.rng.uniform(.08, .92)), (w & ~u, bs, c, ch, s.rng.uniform(.5, 7.5), s.rng.uniform(.12, .65)), (cw & (P[:, 0]*(1 if k % 2 else -1) > 0), S_, th, np.full(len(P), 4.5, np.float32), s.rng.uniform(9.2, 11), s.rng.uniform(-.45, .45))][k % 3]; s.hatch(m, x, y, X_, Y_, s.rng.uniform(.14, .40), s.rng.uniform(.12, .26), .03, s.rng.uniform(.9, 1.12), scale_y=sy)
for q in ('flap', 'ail', 'elev', 'rud'): s.color(s.part(q)*(c < (HL if q in ('flap', 'ail') else .66) + .02), (.03, .032, .03))
s.color((fusm & (S_ > 1.45) & (S_ < 2.6) & (np.abs(P[:, 0]) < .34) & (N[:, 1] > .3))*1., (.018, .019, .018), .8)
s.color((w & (c < .035) & (bs > .4))*1., (.045, .05, .045), .5)
# the dog: mouth with teeth and an eye on both sides of the nose
def tri(a, b_, c_): return [a, b_, c_]
mo = PL.poly([(.0, .42), (.12, .56), (.34, .60), (.62, .66), (1, .93), (.90, .60), (.66, .28), (.36, .12), (.10, .16)], 600, 300)[0]; te = np.zeros_like(mo); top = lambda t: np.interp(t, [0, .12, .34, .62, 1], [.42, .56, .60, .66, .93]); bot = lambda t: np.interp(t, [0, .10, .36, .66, .90, 1], [.42, .16, .12, .28, .60, .93])
for i in range(9): t = .06 + i*.095; k = .23*(1 - .35*i/9); te = np.maximum(te, PL.poly(tri((t - .045, top(t - .045) - .012), (t + .045, top(t + .045) - .012), (t + .012, top(t) - k)), 600, 300)[0])
for i in range(8): t = .11 + i*.095; k = .20*(1 - .35*i/9); te = np.maximum(te, PL.poly(tri((t - .042, bot(t - .042) + .012), (t + .042, bot(t + .042) + .012), (t + .008, bot(t) + k)), 600, 300)[0])
ey = PL.poly([(.5 + .48*math.cos(a), .5 + .30*math.sin(a)*(1 if math.sin(a) < 0 else .55) + .20*math.cos(a)) for a in np.linspace(0, 6.2, 30)], 160, 160)[0]; iris = PL.poly([(.42 + .15*math.cos(a), .42 + .17*math.sin(a)) for a in np.linspace(0, 6.2, 20)], 160, 160)[0]
for e in (1, -1):
    sd = fusm & (P[:, 0]*e > 0) & (S_ < 3) & (N[:, 0]*e > .12); U, V = (S_ - .28)/1.62, (P[:, 1] + .60)/.62; s.stamp(sd, U, V, mo, (.012, .012, .012)); s.stamp(sd, (U - .5)*1.12 + .5, (V - .42)*1.18 + .42, mo, (.20, .016, .014), .9); s.stamp(sd, U, V, te, (.60, .59, .55)); s.stamp(sd, (S_ - 1.02)/.34, (P[:, 1] - .02)/.24, ey, (.60, .58, .50)); s.stamp(sd, (S_ - 1.02)/.34, (P[:, 1] - .02)/.24, iris, (.015, .012, .01))
LG = (.016, .018, .016)
ax = np.array([(0, .42), (.42, 1), (.60, 1), (.28, .56), (1, .56), (1, .44), (.28, .44), (.60, 0), (.42, 0)]); em = PL.poly([(y, x) for x, y in ax], 220, 220)
for e in (1, -1):
    f2 = fi & (np.sign(P[:, 0]) == e); s.stamp(f2, np.where(N[:, 0] > 0, (14.55 - S_)/1.0, (S_ - 13.55)/1.0), (P[:, 1] - 1.35)/.52, PL.text('G4', 'din', 220), LG); s.stamp(f2, np.where(N[:, 0] > 0, (14.55 - S_)/.95, (S_ - 13.6)/.95), (P[:, 1] - 1.05)/.20, PL.text('J F   0 4 2', 'din', 150), LG); s.color((f2 & (P[:, 1] > 2.05) & (P[:, 1] < 2.17))*1., (.42, .17, .025)); s.stamp(w & u & (np.sign(P[:, 0]) == e), (P[:, 0] - (e*6.6 - .5))/1.0, (7.95 - S_)/1.0, em, LG)
s.side_text(fusm, 'RESCUE', 4.3, .16, .07, (.35, .30, .06)); s.side_text(fusm, 'MASTIFF', 5.2, -.02, .13, LG); s.side_text(fusm, '042', 11.6, .10, .34, LG); s.side_text(w & u, 'NO STEP', 6.0, -5, .1, LG)
hot = sm(10.9, 11.25, S_)*cw; s.color(hot*.6, (.07, .065, .055), .5); soot = sm(11.2, 13.6, S_)*sm(.35, .7, fbm(P, (5, 5, .5)))*(s.part('stab', 'elev', 'fin', 'rud')); s.color(soot*.4*(N[:, 1] > -.2), (.02, .02, .02)); gs = fusm*sm(-.05, -.35, P[:, 1])*sm(.2, .6, S_)*(1 - sm(2.5, 6., S_))*sm(.42, .7, fbm(P, (8, 8, .6))); s.color(gs*.55, (.018, .018, .018), .7)
s.weather(body, .16, .18, (7, 16), .16, .10, .30); s.save(); export(pl, dict(eye=[round(float(q), 3) for q in pl.mark['Eye']], ground=GY))
