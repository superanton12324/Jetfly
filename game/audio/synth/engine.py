"""Jet engine, air and cockpit loops, and the mechanical sounds of the aircraft."""
from dsp import *

HANGAR = make_ir(1.2, rng(90), 0.7, 0.25, 0.004, 10, 4000, 0.005)
FIELD = make_ir(3.0, rng(91), 2.2, 0.5, 0.03, 6, 1500, 0.12)


def eng_rumble():
    n = 9 * SR; r = rng(1)
    x = wide(n, r, lambda f: hump(f, 58, 10, 7) * bq(f, "lp", 420).__abs__(), 0.7)
    x *= 1 + 0.28 * slow(n, r, 5) + 0.18 * slow(n, r, 14)
    x = sat(x * 0.55, 1.6)                                # harmonics keep it audible on small speakers
    x += 0.35 * wide(n, r, lambda f: hump(f, 130, 6, 8), 0.4) * (1 + 0.3 * slow(n, r, 8, 2))
    return level(filt(x, ("hp", 28, 0.7), ("lp", 700, 0.6)), -20)


def eng_roar():
    n = 9 * SR; r = rng(2)
    x = np.zeros((2, n))
    # Three bands with their own turbulence, so the noise moves instead of sounding like static.
    for fc, lo, hi, g, rate, dep in [(190, 6, 7, 1.0, 6, .22), (460, 7, 7, .6, 10, .24), (1300, 8, 7, .26, 16, .22)]:
        x += g * wide(n, r, lambda f: hump(f, fc, lo, hi), 0.4) * (1 + dep * slow(n, r, rate, 2) + .12 * slow(n, r, 3))
    x = sat(x * 0.28, 1.2)
    return level(filt(x, ("hp", 60, 0.7), ("lp", 7500, 0.5), ("pk", 320, 0.8, 2.5), ("hs", 4000, 0.7, -4)), -20)


def eng_crackle():
    n = 9 * SR; r = rng(3)
    shape = lambda f: hump(f, 165, 9, 11)
    m = noise(n, r, shape)
    x = np.zeros((2, n))
    for c in range(2):
        p = 0.62 * m + 0.78 * noise(n, r, shape)
        p *= np.exp(0.32 * slow(n, r, 9)) * np.exp(0.15 * slow(n, r, 2))
        p /= p.std()
        p = p + 0.16 * (p * p - 1)                        # skew: strong compressions, weak suctions
        s = steepen(p, 62.0)
        x[c] = s / s.std()
    d = np.diff(x[0]); d -= d.mean()
    print("   crackle skewness: pressure %.2f, slope %.2f" % (np.mean(x[0] ** 3), np.mean(d ** 3) / d.std() ** 3))
    x = filt(x, ("hp", 70, 0.7), ("lp", 9000, 0.6), ("hs", 3500, 0.7, -3), ("pk", 900, 0.6, 2))
    return level(x, -20, 0.95)


def eng_burner():
    """Body of the afterburner: a wide, slightly torn low howl."""
    n = 9 * SR; r = rng(4)
    a = wide(n, r, lambda f: hump(f, 82, 9, 9), 0.6)
    fl = np.exp(0.38 * slow(n, r, 11))
    x = sat(a * fl * 0.7, 2.2)
    b = wide(n, r, lambda f: hump(f, 240, 9, 8), 0.4) * np.exp(0.3 * slow(n, r, 17, 2))
    x = x + 0.6 * sat(b * 0.6, 1.6)
    return level(filt(x, ("hp", 32, 0.7), ("lp", 2600, 0.5)), -20)


def eng_whine():
    n = 9 * SR; r = rng(5)
    x = np.zeros((2, n))
    shaft = 148.0
    # Buzz-saw: many shaft harmonics of uneven strength.
    for k in range(4, 34):
        f0 = shaft * k
        g = 0.11 * np.exp(r.normal() * 0.6) * db(-abs(np.log2(f0 / 1500)) * 5)
        for c in range(2):
            x[c] += g * tone(n, f0, r, 0.12, 4) * (1 + 0.3 * slow(n, r, 5))
    # Blade tones of fan, compressor and turbine, each a detuned cluster with a noisy skirt.
    for f0, g in [(1184, .55), (2368, .42), (3552, .16), (1812, .30), (3624, .12), (2960, .10), (4736, .05), (6050, .025)]:
        for c in range(2):
            cl = sum(tone(n, f0 * (1 + dt), r, 0.25, 5) for dt in (-0.0016, 0.0, 0.0013)) / 1.9
            x[c] += g * cl * (1 + 0.2 * slow(n, r, 3))
        sk = noise(n, r, lambda f: np.exp(-0.5 * ((f - f0) / (f0 * 0.018)) ** 2), 2)
        x += 0.22 * g * sk
    x += 0.10 * wide(n, r, lambda f: hump(f, 2300, 9, 9))
    x = filt(x, ("hp", 350, 0.7), ("hs", 5000, 0.7, -5))
    return level(conv(x, HANGAR) * 0.3 + x * 0.8, -20)


def eng_intake():
    """Air sucked into the intake, heard from the front."""
    n = 8 * SR; r = rng(6)
    x = wide(n, r, lambda f: hump(f, 1250, 8, 7), 0.3) * (1 + 0.14 * slow(n, r, 9, 2))
    x += 0.5 * wide(n, r, lambda f: np.exp(-0.5 * (np.log2(f / 780) / 0.16) ** 2), 0.5) * (1 + 0.25 * slow(n, r, 4))
    x += 0.25 * wide(n, r, lambda f: np.exp(-0.5 * (np.log2(f / 2100) / 0.1) ** 2), 0.5)
    return level(filt(x, ("hp", 200, 0.7), ("lp", 8000, 0.6)), -20)


def prop_engine():
    """Three blades and a hard-working engine: blade beat near 120 Hz with many harmonics, exhaust growl under it."""
    n = 9 * SR; r = rng(61)
    x = np.zeros((2, n)); shaft = 40.0
    for k in range(1, 46):
        f0 = shaft * k
        blade = k % 3 == 0
        g = (1.0 if blade else 0.16) * db(-abs(np.log2(f0 / 170)) * (5.2 if f0 > 170 else 4.0)) * np.exp(r.normal() * 0.25)
        for c in range(2):
            x[c] += g * tone(n, f0, r, 0.05, 3) * (1 + 0.12 * slow(n, r, 6))
    # Firing strokes: a pulse train at four per turn, uneven from cylinder to cylinder
    t = t_axis(n); ph = np.mod(t * shaft * 2, 1.0) * 8
    amp = 1 + 0.22 * r.normal(size=8)
    puff = np.exp(-6.0 * np.mod(ph, 1.0)) * amp[np.minimum(ph.astype(int), 7)]
    puff -= puff.mean()
    body = wide(n, r, lambda f: hump(f, 340, 6, 9), 0.6)
    x += 0.5 * filt(puff, ("lp", 900, 0.6), ("hp", 60, 0.7)) + 0.4 * body * (0.4 + puff.clip(0))
    x = sat(x * 0.42, 1.5)
    return level(filt(x, ("hp", 45, 0.7), ("lp", 5200, 0.6), ("pk", 480, 0.8, 2.0)), -20)


def prop_wash():
    """Air thrown back by the blades, beating with them."""
    n = 8 * SR; r = rng(62)
    t = t_axis(n); beat = 0.5 + 0.5 * np.cos(2 * np.pi * 120 * t)
    x = wide(n, r, lambda f: hump(f, 700, 6, 6), 0.35) * (0.45 + 0.9 * beat ** 2) * (1 + 0.16 * slow(n, r, 7, 2))
    x += 0.35 * wide(n, r, lambda f: hump(f, 2400, 8, 8), 0.2) * (0.6 + 0.6 * beat)
    return level(filt(x, ("hp", 130, 0.7), ("lp", 8000, 0.6)), -20)


def fan_buzz():
    """Large fan at high power: the buzz-saw of its blade tips over a soft blade tone."""
    n = 9 * SR; r = rng(63)
    x = np.zeros((2, n)); shaft = 78.0
    for k in range(3, 44):
        f0 = shaft * k
        g = 0.2 * np.exp(r.normal() * 0.5) * db(-abs(np.log2(f0 / 820)) * 5)
        for c in range(2):
            x[c] += g * tone(n, f0, r, 0.10, 4) * (1 + 0.25 * slow(n, r, 5))
    for f0, g in [(shaft * 36, .30), (shaft * 72, .08), (shaft * 23, .16)]:
        for c in range(2):
            x[c] += g * sum(tone(n, f0 * (1 + dt), r, 0.25, 5) for dt in (-0.0014, 0.0, 0.0012)) / 1.8
    x += 0.35 * wide(n, r, lambda f: hump(f, 900, 7, 8), 0.4) * (1 + 0.15 * slow(n, r, 8, 2))
    return level(filt(x, ("hp", 180, 0.7), ("lp", 6500, 0.6), ("hs", 4000, 0.7, -4)), -20)


def wind_rush():
    n = 9 * SR; r = rng(10)
    x = wide(n, r, lambda f: hump(f, 520, 4, 5), 0.25) * (1 + 0.16 * slow(n, r, 6, 2))
    x += 0.5 * wide(n, r, lambda f: hump(f, 2600, 9, 7), 0.2) * (1 + 0.2 * slow(n, r, 12, 2))
    return level(filt(x, ("hp", 90, 0.7), ("lp", 9500, 0.6)), -20)


def wind_aoa():
    """Separated flow: slower, lumpier, darker than the clean rush."""
    n = 8 * SR; r = rng(11)
    x = wide(n, r, lambda f: hump(f, 210, 5, 7), 0.4) * np.exp(0.42 * slow(n, r, 13, 2))
    x += 0.4 * wide(n, r, lambda f: hump(f, 900, 8, 8), 0.2) * np.exp(0.5 * slow(n, r, 18, 2))
    return level(sat(filt(x, ("hp", 50, 0.7), ("lp", 5000, 0.6)) * 0.22, 1.2), -20)


def modes(n, r, spec, a=0.0008):
    """Struck metal: list of (frequency, gain, seconds to -60 dB)."""
    t = t_axis(n)
    x = np.zeros(n)
    for f, g, d in spec:
        x += g * np.sin(2 * np.pi * f * t + r.random() * 6.28) * 10 ** (-3 * t / d)
    return x * np.clip(t / a, 0, 1)


def buffet():
    """Airframe shake: irregular thumps near 13 per second with a panel rattle."""
    n = 8 * SR; r = rng(12)
    x = np.zeros((2, n)); t = 0.0
    while t < 8:
        g = np.exp(r.normal() * 0.4)
        m = int(0.22 * SR); tt = t_axis(m)
        f = 48 + 20 * r.random()
        th = np.sin(2 * np.pi * (f * tt + 18 * np.exp(-tt * 40) / 40)) * np.exp(-tt * 24) * np.clip(tt / 0.004, 0, 1)
        rat = modes(m, r, [(410 * r.uniform(.95, 1.05), .10, .10), (760, .06, .07), (1320, .035, .05)], 0.002)
        add(x, pan(th + rat * r.uniform(0.2, 1), r.uniform(-.5, .5)), t, g, loop=True)
        t += r.gamma(9, 1 / 118.0)
    x += 0.16 * wide(n, r, lambda f: hump(f, 95, 9, 9), 0.6)
    return level(sat(filt(x, ("lp", 2200, 0.6)), 1.3), -20)


def airbrake():
    n = 8 * SR; r = rng(13)
    x = wide(n, r, lambda f: hump(f, 260, 9, 6), 0.35) * (1 + 0.42 * slow(n, r, 24) + .2 * slow(n, r, 8, 2))
    x += .35 * wide(n, r, lambda f: np.exp(-0.5 * (np.log2(f / 640) / 0.12) ** 2), .4) * (1 + .5 * slow(n, r, 20))
    return level(filt(x, ("hp", 80, 0.7), ("lp", 4500, 0.6)), -20)


def hydraulics():
    n = 3 * SR; r = rng(14)
    x = np.zeros(n)
    for k in range(1, 15):
        x += tone(n, 212 * k, r, 0.05, 6) * 0.5 / k ** 1.15 * np.exp(r.normal() * 0.35)
    x *= 1 + 0.25 * tone(n, 23.33, r)
    x = pan(sat(x, 1.2), -0.05) + 0.22 * wide(n, r, lambda f: hump(f, 2200, 8, 7), 0.4)
    x = conv(filt(x, ("lp", 3800, 0.7), ("hp", 130, 0.7)), HANGAR) * .45 + filt(x, ("lp", 3000, 0.7)) * .6
    return level(x, -20)


def _clunk(seed, low, weight):
    r = rng(seed); n = int(1.1 * SR); t = t_axis(n)
    x = 1.1 * weight * np.sin(2 * np.pi * (low * t + 1.1 * (1 - np.exp(-t * 60)))) * np.exp(-t * 17)
    x += modes(n, r, [(low * 2.7, .5, .35), (low * 4.3, .34, .28), (low * 7.1, .24, .22), (low * 11.3, .14, .16),
                      (low * 17.9, .08, .1), (low * 26, .04, .07)])
    x += filt(r.normal(size=n), ("bp", 900, 0.6), loop=False) * np.exp(-t * 90) * 0.7
    y = pan(sat(x, 1.4), 0) + 0
    d = int(0.052 * SR)                                   # the latch follows the leg
    y[:, d:] += 0.38 * pan(modes(n, r, [(520, .5, .12), (1130, .4, .09), (1980, .22, .06)]), .1)[:, :-d]
    w = conv(y, HANGAR, False)[:, :n]
    return peak(fade(filt(y + w * .35, ("lp", 6000, 0.7), loop=False), .0005, .2), .85)


def clunk_down(): return _clunk(20, 62, 1.0)
def clunk_up(): return _clunk(21, 78, 0.8)
def clunk_small(): return _clunk(22, 118, 0.5) * 0.8


def _screech(seed, dur, f0, f1):
    r = rng(seed); n = int((dur + .35) * SR); t = t_axis(n)
    u = np.clip(t / dur, 0, 1)
    f = f0 + (f1 - f0) * u ** 0.6 + 35 * slow(n, r, 30) * (1 - .5 * u)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = sum(np.sin(ph * k + r.random() * 6) * g for k, g in [(1, 1), (2, .5), (3, .32), (4, .15), (5.03, .1)])
    x *= 1 + 0.5 * slow(n, r, 70)
    nb = noise(n, r, lambda f_: hump(f_, 1500, 7, 7)) * 0.75
    e = np.clip(t / .006, 0, 1) * np.where(u < 1, (1 - u) ** .6, 0)
    th = np.sin(2 * np.pi * (55 * t + 1.2 * (1 - np.exp(-t * 50)))) * np.exp(-t * 14) * 1.4
    y = pan(sat(filt((x * .55 + nb) * e, ("lp", 3600, .6), ("hp", 300, .7), loop=False), 1.3) * .7 + th, 0)
    y = y + conv(y, FIELD, False)[:, :n] * .3
    return peak(fade(y, .001, .25), .85)


def tyre_1(): return _screech(23, .42, 980, 620)
def tyre_2(): return _screech(24, .3, 1120, 760)


def roll():
    n = 6 * SR; r = rng(25)
    x = wide(n, r, lambda f: hump(f, 75, 9, 8), .6) * (1 + .3 * slow(n, r, 12))
    x += .45 * wide(n, r, lambda f: hump(f, 420, 8, 8), .3) * (1 + .25 * slow(n, r, 20, 2))
    for i in range(18):                                   # slab joints: main wheels right after the nose wheel
        for dt, g in ((0, .7), (.05, 1.0)):
            m = int(.14 * SR); tt = t_axis(m)
            add(x, pan(np.sin(2 * np.pi * 68 * tt) * np.exp(-tt * 40) + .12 * r.normal(size=m) * np.exp(-tt * 160), r.uniform(-.2, .2)),
                i / 3 + dt, 2.0 * g * r.uniform(.6, 1.1), loop=True)
    return level(filt(sat(x * .5, 1.3), ("lp", 3000, .6), ("hp", 30, .7)), -20)


def canopy_motor():
    n = 3 * SR; r = rng(26)
    x = sum(tone(n, 96 * k, r, .04, 5) * g for k, g in [(1, .7), (2, .6), (3, .5), (5, .35), (8, .3), (13, .14), (21, .08)])
    x += .3 * tone(n, 1430, r, .1, 6) + .25 * noise(n, r, lambda f: hump(f, 1200, 8, 8))
    y = pan(x * (1 + .15 * tone(n, 12, r)), 0)
    return level(filt(conv(y, HANGAR) * .5 + y * .5, ("lp", 4200, .7), ("hp", 80, .7)), -22)


def canopy_lock():
    r = rng(27); n = int(1.6 * SR); t = t_axis(n)
    x = stereo(np.zeros(n)).copy()
    c = _clunk(28, 95, .8)
    x[:, :c.shape[1]] += c * .9
    hs = noise(n, r, lambda f: hump(f, 3000, 8, 7), 2) * np.clip((t - .12) / .05, 0, 1) * np.exp(-np.clip(t - .12, 0, None) * 5)
    return peak(fade(x + hs * .13, .001, .3), .8)


def ab_ignite():
    r = rng(29); n = int(2.2 * SR); t = t_axis(n)
    e = np.clip(t / .05, 0, 1) ** 2 * np.exp(-np.clip(t - .05, 0, None) * 3.2)
    x = noise(n, r, lambda f: hump(f, 90, 9, 8), 2) * e * .8
    s = np.sin(2 * np.pi * (38 * t + 2.2 * (1 - np.exp(-t * 14)))) * e
    x = sat(x + 1.5 * s, 1.5) + .25 * noise(n, r, lambda f: hump(f, 600, 8, 7), 2) * e ** 1.4
    x = x + conv(x, FIELD, False)[:, :n] * .3
    return peak(fade(x, .003, .5), .88)


def boom():
    """Sonic boom: two N-waves (nose and tail) and the ground echo."""
    r = rng(30); n = int(5 * SR)
    x = np.zeros(n)
    d = int(.105 * SR)
    w = np.linspace(1, -1, d)
    rise = int(.0012 * SR)
    w[:rise] = np.linspace(0, 1, rise); w[-rise:] = np.linspace(-1, 0, rise)
    add(x, w, .01); add(x, w * -.12, .01 + .105)
    k = np.zeros(int(.03 * SR)); k[0] = 1; k[int(.0052 * SR)] = .55; k[int(.021 * SR)] = .25
    x = np.convolve(x, k)[:n]
    lp = filt(x, ("lp", 2600, .6), loop=False)
    tail = conv(x, make_ir(4.6, r, 4.5, .5, .05, 14, 260, .25), False)[:, :n]
    y = stereo(sat(lp, 1.7)) * .9 + tail / np.max(np.abs(tail)) * .5
    return peak(fade(filt(y, ("hp", 22, .7), loop=False), .0003, 1.2), .95)


def cp_hum():
    n = 8 * SR; r = rng(31)
    x = wide(n, r, lambda f: hump(f, 105, 8, 9), .7) * (1 + .1 * slow(n, r, 3))
    for f0, g in [(148, .5), (296, .22), (400, .10), (800, .035), (1184, .05), (444, .09)]:
        x += g * np.stack([tone(n, f0 * (1 + e), r, .1, 2) for e in (-.0009, .0009)])
    x += .34 * wide(n, r, lambda f: hump(f, 620, 7, 9), .3)       # air conditioning
    x += .05 * wide(n, r, lambda f: hump(f, 3000, 9, 9), .2)
    return level(filt(x, ("hp", 45, .7), ("lp", 5000, .6)), -22)


def _breath(seed, dur, out):
    r = rng(seed); n = int((dur + .12) * SR); t = t_axis(n)
    u = np.clip(t / dur, 0, 1)
    e = np.sin(np.pi * u ** (.6 if out else .8)) ** (1.3 if out else .9)
    e *= 1 + .12 * slow(n, r, 14)
    w = r.normal(size=n)
    fm = [(420, 3, 1.0), (1050, 4, .55), (2300, 4, .22)] if out else [(700, 3, .8), (1650, 4, .7), (3100, 4, .45)]
    x = sum(g * filt(w, ("bp", f, q), loop=False) for f, q, g in fm) * e
    x += .06 * filt(r.normal(size=n), ("bp", 5200, 1.2), loop=False) * e * (0.4 if out else 1)
    ck = modes(n, r, [(900, .4, .03), (2100, .3, .02), (340, .5, .05)])   # valve of the mask
    x = x / np.max(np.abs(x)) + np.roll(ck * .22, int((.02 if out else .01) * SR))
    y = pan(x, 0); y = y + conv(y, make_ir(.12, r, .08, .04, .001, 4, 3000, 0), False)[:, :n] * .5
    return peak(fade(filt(y, ("lp", 6500, .6), ("hp", 180, .7), loop=False), .003, .08), .6)


def breath_in_1(): return _breath(32, .95, False)
def breath_in_2(): return _breath(33, .8, False)
def breath_out_1(): return _breath(34, 1.15, True)
def breath_out_2(): return _breath(35, .95, True)


LOOPS = [eng_rumble, eng_roar, eng_crackle, eng_burner, eng_whine, eng_intake, prop_engine, prop_wash, fan_buzz, wind_rush, wind_aoa, buffet, airbrake,
         hydraulics, roll, canopy_motor, cp_hum]
SHOTS = [clunk_down, clunk_up, clunk_small, tyre_1, tyre_2, canopy_lock, ab_ignite, boom,
         breath_in_1, breath_in_2, breath_out_1, breath_out_2]
