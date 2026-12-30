"""Gameplay, warning and menu sounds. Pitched sounds are tuned to D minor / F major, like the music."""
from dsp import *

HALL = make_ir(2.6, rng(190), 2.4, 0.9, 0.018, 8, 5000, 0.02)
ROOM = make_ir(0.7, rng(191), 0.45, 0.2, 0.004, 8, 5000, 0.004)
FIELD = make_ir(4.0, rng(192), 3.6, 0.5, 0.05, 8, 900, 0.18)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def bell(n, f, r, d=1.6, bright=1.0):
    """Soft mallet tone: nearly harmonic partials, the high ones fade first."""
    t = t_axis(n)
    x = np.zeros((2, n))
    for k, g, dd in [(1, 1, 1), (2.0, .32, .6), (3.01, .2 * bright, .38), (4.05, .12 * bright, .26), (6.3, .05 * bright, .12)]:
        if f * k > 14000:
            continue
        for c in range(2):
            e = (.0011 if c else -.0011)
            x[c] += g * np.sin(2 * np.pi * f * k * (1 + e) * t + r.random() * .6) * 10 ** (-3 * t / (d * dd))
    return x * np.clip(t / .004, 0, 1) ** .7


def wet(x, ir, g):
    return x + conv(x, ir, False)[:, :x.shape[1]] * g


def finish_up(x, lv, a=.001, b=.25):
    return fade(level(x, lv, .89, False), a, b)


def ring():
    """Ring passed: a fifth and an octave struck almost together, with a breath of air."""
    r = rng(100); n = int(2.2 * SR); x = np.zeros((2, n))
    for m, at, g in [(74, 0, 1), (81, .055, .75), (86, .11, .55)]:
        add(x, bell(n, hz(m), r, 1.5), at, g)
    a = noise(n, r, lambda f: hump(f, 3500, 8, 8), 2) * env(n, .05, .5) * .12
    return finish_up(filt(wet(x + a, HALL, .4), ("hp", 200, .7), ("hs", 6000, .7, -4), loop=False), -17)


def ring_miss():
    r = rng(101); n = int(1.2 * SR); x = np.zeros((2, n)); t = t_axis(n)
    for m, at, g in [(57, 0, 1), (50, .13, 1)]:
        y = bell(n, hz(m), r, .7, .6)
        add(x, y + .3 * pan(sat(np.sin(2 * np.pi * hz(m) * t) * 1.5, 1.5) * env(n, .004, .5), 0), at, g)
    return finish_up(wet(filt(x, ("lp", 1800, .7), loop=False), HALL, .25), -19)


def _beep(m, d, seed):
    r = rng(seed); n = int((d + .5) * SR); t = t_axis(n)
    e = np.clip(t / .004, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) * 28))
    x = sum(g * np.sin(2 * np.pi * hz(m) * k * t) for k, g in [(1, 1), (2, .28), (3, .12)]) * e
    return finish_up(wet(pan(x, 0), HALL, .22), -17)


def beep(): return _beep(74, .11, 102)
def beep_go(): return _beep(86, .42, 103)


def finish():
    """Goal: a rising F major figure that settles on an open chord."""
    r = rng(104); n = int(4 * SR); x = np.zeros((2, n))
    for m, at, g in [(65, 0, .8), (69, .13, .8), (72, .26, .85), (77, .42, 1), (53, .42, .8), (81, .44, .55), (84, .46, .45)]:
        add(x, bell(n, hz(m), r, 2.6), at, g)
    p = sum(saw(n, hz(m), r) for m in (53, 60, 65, 69, 72)) * env(n, .35, 3.6)
    return finish_up(wet(x + .16 * filt(p, ("lp", 1500, .6), loop=False), HALL, .5), -17, b=.8)


def fail():
    r = rng(105); n = int(2.6 * SR); x = np.zeros((2, n))
    for m, at in [(65, 0), (62, .2), (57, .4), (50, .4), (53, .42)]:
        add(x, bell(n, hz(m), r, 1.8, .5), at, .8)
    return finish_up(wet(filt(x, ("lp", 2200, .7), loop=False), HALL, .4), -19, b=.6)


def saw(n, f, r, voices=3):
    """Detuned band-limited saws, stereo."""
    t = t_axis(n); x = np.zeros((2, n))
    for v in range(voices):
        d = 1 + (v - (voices - 1) / 2) * .0035
        ph = r.random()
        s = sum(np.sin(2 * np.pi * (f * d * k * t + ph * k)) / k for k in range(1, min(24, int(9000 / f)) + 1))
        x += pan(s, (v - (voices - 1) / 2) * .7)
    return x / voices


# --- cannon ---
def _round(r, m):
    t = t_axis(m)
    x = np.sin(2 * np.pi * (72 * t + 3.0 * (1 - np.exp(-t * 70)))) * np.exp(-t * 60) * 1.2
    x += filt(r.normal(size=m), ("bp", 700 * r.uniform(.9, 1.1), .5), loop=False) * np.exp(-t * 130) * 1.5
    x += filt(r.normal(size=m), ("hp", 2500, .7), loop=False) * np.exp(-t * 420) * .5
    return x * np.clip(t / .0006, 0, 1)


def gun():
    r = rng(110); n = 2 * SR; x = np.zeros((2, n)); m = int(.09 * SR)
    for i in range(90):                                   # 45 rounds a second
        add(x, pan(_round(r, m), r.uniform(-.12, .12)), (i + r.uniform(-.03, .03)) / 45, r.uniform(.85, 1.1), loop=True)
    x = sat(x * .55, 1.6)
    x = x + conv(x, ROOM) * .35
    return level(filt(x, ("hp", 45, .7), ("lp", 7500, .6), ("hs", 3500, .7, -3)), -16)


def gun_tail():
    r = rng(111); n = int(1.9 * SR); x = np.zeros((2, n))
    add(x, pan(_round(r, SR // 5), 0), 0, 1)
    t = t_axis(n)
    f = 45 * np.exp(-t * 1.6)                             # the barrels run down
    x += .06 * pan(sat(np.sin(2 * np.pi * np.cumsum(f * 6) / SR), 2) * np.exp(-t * 3), 0)
    x = x * .8 + conv(x, FIELD, False)[:, :n] * .5
    return peak(finish_up(filt(x, ("lp", 5000, .6), loop=False), -20, b=.6), .7)


def _metal(r, n, base, d, bright=1.0):
    t = t_axis(n); x = np.zeros(n)
    for k, g in [(1, 1), (1.51, .7), (2.27, .55), (2.93, .5), (4.18, .4), (5.42, .3), (7.6, .2), (10.1, .12)]:
        x += g * (bright if k > 3 else 1) * np.sin(2 * np.pi * base * k * r.uniform(.98, 1.02) * t + r.random() * 6) * 10 ** (-3 * t / (d / k ** .6))
    return x * np.clip(t / .0008, 0, 1)


def hit():
    r = rng(112); n = int(.8 * SR); t = t_axis(n)
    x = _metal(r, n, 310, .55) * .6 + filt(r.normal(size=n), ("bp", 1600, .6), loop=False) * np.exp(-t * 70) * 1.3
    x += np.sin(2 * np.pi * (90 * t + .8 * (1 - np.exp(-t * 60)))) * np.exp(-t * 25)
    return peak(fade(wet(filt(pan(sat(x * .6, 1.4), 0), ("lp", 7000, .6), loop=False), ROOM, .3), .0005, .2), .8)


def target_down():
    r = rng(113); n = int(2.4 * SR); x = np.zeros((2, n))
    for at, b, g in [(0, 130, 1), (.33, 105, .8), (.52, 118, .4), (.63, 112, .2)]:
        m = int(1.5 * SR); t = t_axis(m)
        y = _metal(r, m, b, 1.3, .6) * .5 + np.sin(2 * np.pi * (55 * t + (1 - np.exp(-t * 50)))) * np.exp(-t * 14)
        add(x, pan(y + filt(r.normal(size=m), ("bp", 900, .6), loop=False) * np.exp(-t * 45) * .7, r.uniform(-.2, .2)), at, g)
    return peak(fade(wet(filt(sat(x * .5, 1.4), ("lp", 5000, .6), loop=False), FIELD, .35), .0005, .5), .85)


# --- large events ---
def _blast(seed, sec, near):
    r = rng(seed); n = int(sec * SR); t = t_axis(n)
    x = np.zeros((2, n))
    x += pan(np.sin(2 * np.pi * (26 * t + 3.6 * (1 - np.exp(-t * 9)))) * np.exp(-t * 2.1) * 1.4, 0)
    f = slow(n, r, 14)
    body = noise(n, r, lambda f_: hump(f_, 75, 8, 7), 2) * np.exp(-t * 1.7) * np.clip(t / .02, 0, 1) * np.exp(.35 * f)
    x += 1.1 * body
    x += .7 * noise(n, r, lambda f_: hump(f_, 420, 7, 6), 2) * np.exp(-t * 4.0) * np.clip(t / .004, 0, 1)
    if near:
        x += 1.3 * filt(noise(n, r, None, 2), ("lp", 6500, .6), loop=False) * np.exp(-t * 20) * np.clip(t / .0008, 0, 1)
        for _ in range(46):                               # debris raining down
            at = r.uniform(.5, 3.4)
            m = int(.35 * SR)
            y = _metal(r, m, r.uniform(180, 900), .2, .6) if r.random() < .4 else filt(r.normal(size=m), ("bp", r.uniform(300, 1800), .8), loop=False) * np.exp(-t_axis(m) * 50) * 1.6
            add(x, pan(y, r.uniform(-.8, .8)), at, .11 * np.exp(-(at - .5) * .7) * r.uniform(.3, 1))
    x = sat(x * .8, 1.9)
    x = x + conv(x, FIELD, False)[:, :n] * (.35 if near else .9)
    lp = 9000 if near else 650
    return peak(fade(filt(x, ("hp", 24, .7), ("lp", lp, .55), loop=False), .0005, 1.4), .93)


def explosion_near(): return _blast(120, 5.5, True)
def explosion_far(): return _blast(121, 5.5, False)


def splash():
    r = rng(122); n = int(4.2 * SR); t = t_axis(n)
    x = pan(np.sin(2 * np.pi * (40 * t + 1.8 * (1 - np.exp(-t * 14)))) * np.exp(-t * 5) * 1.3, 0)
    x = x + noise(n, r, lambda f: hump(f, 380, 6, 5), 2) * np.exp(-t * 5) * np.clip(t / .006, 0, 1) * 1.2
    spray = np.clip(t / .35, 0, 1) ** 1.5 * np.exp(-np.clip(t - .35, 0, None) * 1.5)
    x = x + .55 * noise(n, r, lambda f: hump(f, 2600, 7, 6), 2) * spray * (1 + .3 * slow(n, r, 20, 2))
    x = x + _drops(n, r, 260, lambda: .5 + r.gamma(2, .55), 500, 1800) * .8
    return peak(fade(filt(sat(x * .6, 1.3), ("lp", 8500, .6), ("hp", 28, .7), loop=False), .001, 1), .9)


def _drops(n, r, count, when, lo, hi, loop=False):
    """Bubbles: short sines that rise a little in pitch."""
    x = np.zeros((2, n))
    for _ in range(count):
        m = int(r.uniform(.02, .07) * SR); t = t_axis(m)
        f = r.uniform(lo, hi)
        y = np.sin(2 * np.pi * (f * t + f * 2.2 * t * t)) * np.exp(-t * 90) * np.clip(t / .002, 0, 1)
        add(x, pan(y, r.uniform(-.9, .9)), when(), .12 * r.uniform(.2, 1), loop)
    return x


def fire():
    """Wreck burning, heard from some distance."""
    n = 7 * SR; r = rng(123)
    x = wide(n, r, lambda f: hump(f, 160, 6, 6), .4) * np.exp(.35 * slow(n, r, 7, 2))
    for _ in range(170):
        m = int(r.uniform(.004, .03) * SR)
        add(x, pan(filt(r.normal(size=m), ("bp", r.uniform(700, 3200), 1), loop=False) * np.exp(-t_axis(m) * 180), r.uniform(-.7, .7)),
            r.uniform(0, 7), 3.2 * r.uniform(.2, 1) ** 2, loop=True)
    return level(filt(x, ("hp", 50, .7), ("lp", 6000, .6)), -22)


# --- warnings: rounded tones, clear but not shrill ---
def _tone(m, d, r, parts=((1, 1), (2, .35), (3, .2), (5, .06)), a=.006, b=.012):
    n = int(d * SR); t = t_axis(n)
    return fade(sum(g * np.sin(2 * np.pi * m * k * t) for k, g in parts), a, b)


def _pattern(sec, notes, lv):
    n = int(sec * SR); r = rng(130); x = np.zeros(n)
    for at, f, d in notes:
        add(x, _tone(f, d, r), at)
    y = pan(sat(x * .8, 1.3), 0)
    return level(filt(y + conv(y, ROOM) * .18, ("lp", 4200, .7), ("hp", 200, .7)), lv)


def warn_stall():
    """Steady reedy horn with a slow beat."""
    n = 2 * SR; r = rng(131)
    x = sum(tone(n, 392 * k, r) * g + tone(n, 396 * k, r) * g * .8 for k, g in [(1, 1), (2, .5), (3, .38), (4, .14), (5, .1)])
    y = pan(sat(x * .4, 1.4), 0)
    return level(filt(y + conv(y, ROOM) * .15, ("lp", 3200, .7), ("hp", 220, .7)), -18)


def warn_pullup():
    """Two rising calls, then a short rest."""
    return _pattern(.9, [(0, 740, .11), (.13, 988, .2), (.42, 740, .11), (.55, 988, .2)], -16)


def warn_gear(): return _pattern(1.4, [(0, 587, .16), (.24, 587, .16)], -20)
def warn_turn(): return _pattern(2.4, [(0, 659, .2), (.24, 523, .3)], -21)


def lock_tick():
    r = rng(133); n = int(.16 * SR)
    x = np.zeros(n); add(x, _tone(1175, .045, r, ((1, 1), (2, .2))), 0)
    return peak(wet(pan(x, 0), ROOM, .2), .6)


def lock():
    n = SR; r = rng(134)
    x = (tone(n, 1175, r) + .25 * tone(n, 2350, r)) * (.78 + .22 * tone(n, 14, r))
    return level(filt(pan(x, 0), ("lp", 5000, .7)), -20)


# --- menu ---
def ui_hover():
    r = rng(140); n = int(.12 * SR); t = t_axis(n)
    x = np.sin(2 * np.pi * hz(89) * t) * np.exp(-t * 75) + .3 * np.sin(2 * np.pi * hz(77) * t) * np.exp(-t * 60)
    return peak(fade(pan(x * np.clip(t / .003, 0, 1), 0), .001, .03), .3)


def ui_click():
    r = rng(141); n = int(.4 * SR); t = t_axis(n)
    x = bell(n, hz(77), r, .3, .7) + .6 * bell(n, hz(84), r, .22, .6)
    x += pan(np.sin(2 * np.pi * 140 * t) * np.exp(-t * 60) * .5 + filt(r.normal(size=n), ("bp", 2400, .8), loop=False) * np.exp(-t * 400) * .8, 0)
    return peak(fade(wet(x, ROOM, .2), .0008, .1), .5)


def ui_back():
    r = rng(142); n = int(.45 * SR); x = np.zeros((2, n))
    add(x, bell(n, hz(77), r, .28, .6), 0); add(x, bell(n, hz(70), r, .3, .6), .06)
    return peak(fade(wet(filt(x, ("lp", 3500, .7), loop=False), ROOM, .2), .0008, .1), .45)


def ui_start():
    """Low swell into an open chord: off we go."""
    r = rng(143); n = int(3 * SR); t = t_axis(n); x = np.zeros((2, n))
    for m, at, g in [(53, 0, .8), (60, .06, .7), (65, .12, .7), (72, .18, .6), (77, .26, .55)]:
        add(x, bell(n, hz(m), r, 2.2), at, g)
    w = noise(n, r, lambda f: hump(f, 700, 6, 6), 2) * np.clip(t / .5, 0, 1) ** 2 * np.exp(-np.clip(t - .5, 0, None) * 3) * .28
    low = pan(np.sin(2 * np.pi * (43.65 * t + .8 * (1 - np.exp(-t * 20)))) * env(n, .01, 2.0), 0) * .7
    return finish_up(wet(x + w + low, HALL, .4), -17, b=.7)


def ui_medal():
    """Metal set down on a table, with a bright halo."""
    r = rng(144); n = int(3 * SR); t = t_axis(n); x = np.zeros((2, n))
    x += pan(np.sin(2 * np.pi * (75 * t + .7 * (1 - np.exp(-t * 50)))) * np.exp(-t * 16) * 1.1, 0)
    for m, at, g in [(77, .02, .9), (84, .05, .7), (89, .09, .5), (93, .15, .4), (96, .22, .3)]:
        add(x, bell(n, hz(m), r, 2.2, 1.3), at, g)
    return finish_up(wet(x, HALL, .5), -17, b=.7)


LOOPS = [gun, fire, warn_stall, warn_pullup, warn_gear, warn_turn, lock]
SHOTS = [ring, ring_miss, beep, beep_go, finish, fail, gun_tail, hit, target_down, explosion_near, explosion_far, splash,
         lock_tick, ui_hover, ui_click, ui_back, ui_start, ui_medal]
