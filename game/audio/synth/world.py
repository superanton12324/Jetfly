"""Ambience loops around the camera, and thunder."""
from dsp import *

FIELD = make_ir(4.0, rng(290), 3.4, 0.5, 0.04, 8, 1400, 0.15)
WOOD = make_ir(2.0, rng(291), 1.3, 0.7, 0.02, 10, 6000, 0.06)


def amb_wind():
    """Wind over ridges: moving resonances above a soft low bed."""
    n = 16 * SR; r = rng(200)
    gust = .5 + .5 * np.tanh(slow(n, r, .35))
    x = wide(n, r, lambda f: hump(f, 170, 5, 7), .3) * (.55 + .7 * gust)
    for fc, w, g in [(420, .22, .55), (690, .16, .32), (1080, .14, .14)]:
        a, b = (wide(n, r, lambda f: np.exp(-.5 * (np.log2(f / (fc * k)) / w) ** 2), .3) for k in (.88, 1.14))
        m = .5 + .5 * np.sin(2.2 * slow(n, r, .5))        # the pitch glides between two bands
        x = x + g * (a * np.sqrt(m) + b * np.sqrt(1 - m)) * np.exp(.55 * slow(n, r, .6)) * (.25 + gust)
    return level(filt(x, ("hp", 45, .7), ("lp", 4500, .5)), -22)


def amb_waves():
    """Swell on a beach: each wave gathers, breaks and drains away."""
    n = 24 * SR; r = rng(201)
    x = .22 * wide(n, r, lambda f: hump(f, 260, 5, 5), .2)
    at = 0.0
    for i in range(6):
        for side in (-1, 1):
            m = int(9 * SR); t = t_axis(m); g = r.uniform(.6, 1.1)
            e1 = np.clip(t / 2.6, 0, 1) ** 2.4 * np.exp(-np.clip(t - 2.6, 0, None) * 1.0)
            e2 = np.clip((t - 2.3) / .5, 0, 1) * np.exp(-np.clip(t - 2.8, 0, None) * .75)
            e3 = np.clip((t - 3.4) / 1.4, 0, 1) * np.exp(-np.clip(t - 4.8, 0, None) * .8)
            y = .9 * noise(m, r, lambda f: hump(f, 150, 6, 7)) * e1 + .8 * noise(m, r, lambda f: hump(f, 650, 5, 5)) * e2
            y = y + .3 * noise(m, r, lambda f: hump(f, 3600, 7, 6)) * e3
            add(x, pan(fade(y, .01, 1.0), side * r.uniform(.2, .8)), at + r.uniform(0, .9), g, loop=True)
        at += 4.0
    return level(filt(x, ("hp", 40, .7), ("lp", 9000, .6)), -22)


def _chirp(r, kind):
    """One bird phrase; kinds differ in range, speed and shape."""
    y = np.zeros(int(2.2 * SR)); t0 = 0.0
    if kind == 0:       # falling whistles
        plan = [(r.uniform(3300, 3700), -.25, .16, .07)] * 3 + [(2700, -.1, .3, .1)]
    elif kind == 1:     # quick trill
        f = r.uniform(4200, 5000)
        plan = [(f * (1 + .02 * i), .12, .045, .018) for i in range(int(r.integers(9, 15)))]
    elif kind == 2:     # two-note call
        f = r.uniform(3900, 4300)
        plan = [(f, -.02, .11, .03), (f * .78, -.02, .14, .06)] * 3
    else:               # slow fluting
        f = r.uniform(1900, 2300)
        plan = [(f * k, s, d, g) for k, s, d, g in [(1, .1, .2, .05), (1.26, -.12, .16, .03), (1.12, .18, .28, .1), (.94, -.1, .34, .05)]]
    for f, sl, d, gap in plan:
        m = int(d * SR); u = np.linspace(0, 1, m)
        fr = f * (1 + sl * (u - .5) + .025 * np.sin(2 * np.pi * u * d * 28))
        ph = 2 * np.pi * np.cumsum(fr) / SR
        add(y, (np.sin(ph) + .12 * np.sin(2 * ph)) * np.sin(np.pi * u) ** .8, t0, r.uniform(.7, 1))
        t0 += d + gap
    return y


def amb_birds():
    n = 28 * SR; r = rng(202)
    x = np.zeros((2, n))
    birds = [(int(r.integers(4)), r.uniform(-.9, .9), r.uniform(.12, .9)) for _ in range(9)]
    t = 0.0
    while t < 28:
        k, p, dist = birds[int(r.integers(len(birds)))]
        y = pan(_chirp(r, k), p) * (1 - .8 * dist)
        far = conv(y, WOOD, False)
        add(x, y * (1 - .6 * dist), t, .5, loop=True); add(x, far, t, .28, loop=True)
        t += r.gamma(2.2, .42)
    leaves = wide(n, r, lambda f: hump(f, 2300, 5, 6), .2) * np.exp(.5 * slow(n, r, .5, 2)) * .012
    x = filt(x + leaves + .010 * wide(n, r, lambda f: hump(f, 300, 5, 6)), ("lp", 9000, .6), ("hp", 120, .7))
    return level(x, -25)


def amb_crickets():
    """Several crickets, each with its own pulse, over a quiet night bed."""
    n = 16 * SR; r = rng(203); t = t_axis(n); x = np.zeros((2, n))
    for i in range(9):
        f = r.uniform(3900, 5100); rate = round(r.uniform(1.4, 2.6) * 16) / 16; pulses = round(r.uniform(26, 34) * 16) / 16
        a = .5 - .5 * np.cos(2 * np.pi * pulses * t)
        g = np.clip(np.sin(2 * np.pi * (rate * t + r.random())) * 5 + .5, 0, 1)
        y = tone(n, f, r, .3, 3) * a ** 1.5 * g * (1 + .25 * slow(n, r, .4))
        x += pan(y, r.uniform(-.95, .95)) * r.uniform(.12, .8) ** 1.5
    x = x * .5 + conv(x, WOOD) * .35
    x += .05 * wide(n, r, lambda f: hump(f, 350, 5, 6), .3) * (1 + .3 * slow(n, r, .5))
    return level(filt(x, ("lp", 7500, .6), ("hp", 90, .7)), -26)


def amb_rain():
    n = 11 * SR; r = rng(204)
    x = wide(n, r, lambda f: hump(f, 1500, 3.5, 3.5), .15) * (1 + .1 * slow(n, r, 1.5, 2))
    k = np.zeros((2, n)); m = 14000                         # single drops give it grain
    for c in range(2):
        np.add.at(k[c], r.integers(0, n, m), r.normal(size=m) * r.random(m) ** 3 * 14)
    x = x + filt(k, ("bp", 3400, .5)) * 1.4 + .25 * wide(n, r, lambda f: hump(f, 220, 6, 6), .3)
    return level(filt(x, ("hp", 90, .7), ("lp", 9000, .6), ("hs", 6000, .7, -3)), -22)


def amb_fall():
    n = 12 * SR; r = rng(205)
    x = wide(n, r, lambda f: hump(f, 420, 4, 4.5), .25) * (1 + .1 * slow(n, r, 7, 2))
    x += .7 * wide(n, r, lambda f: hump(f, 95, 7, 7), .5) * (1 + .22 * slow(n, r, 5))
    x += .35 * wide(n, r, lambda f: hump(f, 2800, 7, 6), .1) * (1 + .15 * slow(n, r, 14, 2))
    return level(filt(x, ("hp", 38, .7), ("lp", 8500, .6)), -21)


def amb_base():
    """Air base from a distance: ground power units, ventilation, a far idling engine."""
    n = 18 * SR; r = rng(206)
    x = .8 * wide(n, r, lambda f: hump(f, 130, 6, 8), .5) * (1 + .15 * slow(n, r, .6))
    for f, g in [(50, .4), (100, .5), (150, .18), (200, .16), (300, .07), (400, .05)]:
        x += g * np.stack([tone(n, f, r, .08, 1), tone(n, f, r, .08, 1)]) * .5
    far = tone(n, 1240, r, .8, .8) + .5 * tone(n, 2480, r, 1.2, .8) + .8 * noise(n, r, lambda f: np.exp(-.5 * (np.log2(f / 1250) / .15) ** 2))
    x += .05 * pan(far, .4) * np.exp(.5 * slow(n, r, .2))
    y = np.zeros((2, n))
    for at, f, p in [(3.1, 640, -.6), (3.55, 610, -.6), (9.4, 420, .7), (13.8, 830, .2)]:   # someone working with steel
        m = int(.5 * SR); t = t_axis(m)
        add(y, pan(sum(np.sin(2 * np.pi * f * k * t) * g * np.exp(-t * d) for k, g, d in [(1, 1, 18), (2.31, .6, 26), (4.1, .3, 40)]), p), at, .10, loop=True)
    x = x + y * .35 + conv(y, FIELD) * .8
    return level(filt(x, ("hp", 42, .7), ("lp", 5000, .6)), -24)


def _thunder(seed, sec, near):
    r = rng(seed); n = int(sec * SR); t = t_axis(n); x = np.zeros((2, n))
    claps = [(0, 1.0)] if near else [(0, .5)]
    claps += [(r.gamma(2, .55 if near else 1.0) + .1, r.uniform(.3, .9)) for _ in range(9)]
    for at, g in claps:
        m = int(3.5 * SR); tt = t_axis(m)
        y = noise(m, r, lambda f: hump(f, r.uniform(45, 95), 8, 7), 2) * np.exp(-tt * r.uniform(1.0, 2.4)) * np.clip(tt / (.01 if near else .16), 0, 1)
        add(x, y * np.exp(.4 * slow(m, r, 9)), at, g)
    if near:
        for i in range(26):                                # the tearing crack
            at = r.uniform(0, .5) ** 1.6; m = int(.12 * SR)
            add(x, pan(filt(r.normal(size=m), ("bp", r.uniform(500, 2600), .6), loop=False) * np.exp(-t_axis(m) * 55), r.uniform(-.7, .7)), at, 2.6 * np.exp(-at * 4))
    x = sat(x * .55, 1.7)
    x = x + conv(x, FIELD, False)[:, :n] * .7
    return peak(fade(filt(x, ("hp", 26, .7), ("lp", 6000 if near else 420, .55), loop=False), .001 if near else .1, 2.0), .92)


def thunder_near(): return _thunder(210, 7.5, True)
def thunder_far(): return _thunder(211, 8.5, False)


def amb_city():
    """A big city from above its streets: the roar of a thousand tyres, engines, horns, a siren far away."""
    n = 22 * SR; r = rng(231)
    x = wide(n, r, lambda f: hump(f, 95, 6, 8), .4) * (1 + .18 * slow(n, r, .4)) + .45 * wide(n, r, lambda f: hump(f, 420, 5, 6), .4) * (1 + .3 * slow(n, r, .25)) + .10 * wide(n, r, lambda f: hump(f, 2300, 5, 6), .3)
    y = np.zeros((2, n))
    for i in range(17):      # horns: two reeds, a third apart
        m = int(r.uniform(.12, .75) * SR); t = t_axis(m); f = r.choice([330, 370, 392, 415, 440, 466]) * r.uniform(.97, 1.03); e = np.clip(t / .02, 0, 1) * np.clip((t[-1] - t) / .05, 0, 1)
        add(y, pan(sum(np.sign(np.sin(2 * np.pi * f * k * t)) * .5 + np.sin(2 * np.pi * f * k * t) for k in (1, 1.26)) * e, r.uniform(-.9, .9)), r.uniform(0, 21), r.uniform(.04, .15), loop=True)
    for i in range(14):      # buses and lorries pulling away
        m = int(3.2 * SR); t = t_axis(m); f = 48 + 38 * np.clip(t / 2.2, 0, 1); ph = 2 * np.pi * np.cumsum(f) / SR
        add(y, pan(sum(np.sin(ph * k) / k for k in range(1, 9)) * np.sin(np.pi * t / t[-1]) ** 1.5, r.uniform(-.8, .8)), r.uniform(0, 21), r.uniform(.10, .24), loop=True)
    m = int(9 * SR); t = t_axis(m); ph = 2 * np.pi * np.cumsum(880 + 300 * np.sin(2 * np.pi * .28 * t)) / SR
    add(y, pan(np.sin(ph) * np.sin(np.pi * t / t[-1]) ** 2, .6), 6.0, .035, loop=True)
    x = x + filt(y, ("lp", 1900, .5)) * .35 + conv(y, FIELD) * 1.1
    return level(filt(x, ("hp", 38, .7), ("lp", 6000, .6)), -22)


LOOPS = [amb_city, amb_wind, amb_waves, amb_birds, amb_crickets, amb_rain, amb_fall, amb_base]
SHOTS = [thunder_near, thunder_far]
