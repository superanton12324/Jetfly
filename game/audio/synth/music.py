"""The score: menu theme, free-roam ambience and challenge track. Everything wraps around, so each piece loops.
Usage: python music.py [menu roam challenge] [--stems]   writes wav to the scratch folder; encode.py makes the ogg files."""
import sys, os
from dsp import *

HALL = make_ir(4.5, rng(300), 3.8, 1.3, 0.028, 10, 4200, 0.05)
PLATE = make_ir(2.0, rng(301), 1.6, 0.8, 0.010, 8, 5500, 0.015)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nn(s):
    """'Bb3' -> midi number."""
    k = NAMES[s[0]] + (s[1] == "b") * -1 + (s[1] == "#") * 1
    return 12 * (int(s[-1]) + 1) + k


def notes(s): return [nn(x) for x in s.split()]
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)


def table(f, cut, tilt=1.0, odd=1.0, size=4096):
    """One period of a rounded saw: harmonics above cut fall away."""
    p = np.arange(size) / size; x = np.zeros(size); r = rng(int(f * 7) % 9973)
    for k in range(1, min(60, int(10000 / f)) + 1):
        g = k ** -tilt / (1 + (k * f / cut) ** 2.4) * (1 if k % 2 else odd)
        x += g * np.sin(2 * np.pi * (k * p + r.random() * .25))
    return x / np.sqrt(np.mean(x ** 2))


def osc(tab, f, n, r, drift=.0006):
    """Oscillator with a slowly wandering pitch."""
    fr = f * (1 + drift * np.interp(np.arange(n), np.linspace(0, n, 12), r.normal(size=12)))
    ph = (np.cumsum(fr) / SR + r.random()) % 1.0
    return np.interp(ph * tab.size, np.arange(tab.size + 1), np.append(tab, tab[0]))


def swell(n, a, rel):
    t = t_axis(n); end = n / SR
    u = np.clip(t / a, 0, 1); d = np.clip((end - t) / rel, 0, 1)
    return np.sin(u * np.pi / 2) ** 2 * np.sin(d * np.pi / 2) ** 2


def pad(m, dur, r, cut=900, a=1.4, rel=2.2, voices=5, det=.0032):
    n = int((dur + rel) * SR); f = hz(m); tab = table(f, cut); x = np.zeros((2, n))
    for v in range(voices):
        u = (v - (voices - 1) / 2) / max(1, (voices - 1) / 2)
        x += pan(osc(tab, f * (1 + det * u), n, r), u * .8)
    return x / np.sqrt(voices) * swell(n, a, rel)


def piano(m, vel, r, soft=1.0, d=None):
    """Felt piano: stretched partials, two strings that beat, a dull hammer."""
    f = hz(m); d = d or 7.5 * 2 ** (-(m - 48) / 22)
    n = int(min(d * .8 + .5, 7) * SR); t = t_axis(n); x = np.zeros((2, n))
    B = .00035 * 2 ** ((m - 60) / 14)
    for k in range(1, 15):
        fk = f * k * np.sqrt(1 + B * k * k)
        if fk > 9000: break
        g = np.exp(-(k - 1) * (.62 - .22 * vel) * soft) * (.75 + .5 * r.random()) * (.6 if k == 1 and m < 48 else 1)
        dk = d / (1 + .42 * (k - 1))
        for c, e in ((0, -.00028), (1, .00031)):
            e1 = .7 * 10 ** (-3 * t / dk) + .3 * 10 ** (-3 * t / (dk * .3))
            x[c] += g * e1 * np.sin(2 * np.pi * fk * (1 + e) * t + r.random() * 1.2)
    th = filt(r.normal(size=n), ("bp", 260, .8), loop=False) * np.exp(-t * 60) * .10
    x = (x + th) * np.clip(t / .005, 0, 1) ** 1.3
    return fade(x * vel, .0005, .3) * .5


def pluck(m, vel, r, bright=1.0, d=3.2):
    """Nylon-like string: partials shaped by the plucking point."""
    f = hz(m); d = d * 2 ** (-(m - 52) / 26); n = int(d * .85 * SR); t = t_axis(n); x = np.zeros(n)
    for k in range(1, 22):
        fk = f * k * (1 + .00006 * k * k)
        if fk > 8500: break
        g = abs(np.sin(np.pi * k * .19)) / k ** (1.25 - .2 * bright) * 1.5
        x += g * np.sin(2 * np.pi * fk * t + .3) * 10 ** (-3 * t / (d / (1 + .22 * k)))
    x += filt(r.normal(size=n), ("bp", 1800, .9), loop=False) * np.exp(-t * 220) * .16
    return fade(x * np.clip(t / .0022, 0, 1), .0005, .2) * vel * .4


def bass(m, dur, r, cut=380, a=.02, rel=.12):
    n = int((dur + rel) * SR); f = hz(m); t = t_axis(n)
    x = osc(table(f, cut, 1.2), f, n, r, .0002) * .6 + np.sin(2 * np.pi * f * t) * .7
    return pan(sat(x * .7, 1.2) * swell(n, a, rel), 0) * .7


def lead(m, dur, vel, r, cut=1500):
    """Bowed, breathy line with late vibrato."""
    n = int((dur + .5) * SR); t = t_axis(n); f = hz(m); tab = table(f, cut, 1.15, .7); x = np.zeros((2, n))
    vib = .0042 * np.clip((t - .35) / .6, 0, 1) * np.sin(2 * np.pi * 5.1 * t + r.random())
    for v, p in ((-1, -.5), (0, .1), (1, .5)):
        ph = (np.cumsum(f * (1 + vib + .0022 * v)) / SR + r.random()) % 1
        x += pan(np.interp(ph * tab.size, np.arange(tab.size + 1), np.append(tab, tab[0])), p)
    x += .10 * pan(filt(r.normal(size=n), ("bp", min(f * 3, 4000), 1.2), loop=False), 0)
    return x * swell(n, .14, .5) * vel * .42


def glass(m, vel, r, d=5.0):
    n = int(d * SR); t = t_axis(n); f = hz(m); x = np.zeros((2, n))
    for k, g, dd in [(1, 1, 1), (2.003, .22, .6), (3.98, .10, .3), (5.9, .03, .15)]:
        for c, e in ((0, -.0009), (1, .0009)):
            x[c] += g * np.sin(2 * np.pi * f * k * (1 + e) * t) * 10 ** (-3 * t / (d * dd))
    return fade(x * np.clip(t / .012, 0, 1), .001, .4) * vel * .4


# --- drums, all soft and round ---
def kick(r, vel=1.0):
    n = int(.5 * SR); t = t_axis(n)
    x = np.sin(2 * np.pi * (47 * t + 2.3 * (1 - np.exp(-t * 32)))) * np.exp(-t * 9) + .25 * filt(r.normal(size=n), ("lp", 2400, .7), loop=False) * np.exp(-t * 190)
    return pan(fade(sat(x, 1.4), .0005, .1), 0) * vel


def tom(r, f, vel=1.0):
    n = int(.9 * SR); t = t_axis(n)
    x = np.sin(2 * np.pi * (f * t + .9 * (1 - np.exp(-t * 24)))) * np.exp(-t * 6.5) + .35 * np.sin(2 * np.pi * f * 1.59 * t) * np.exp(-t * 13)
    x += .5 * filt(r.normal(size=n), ("bp", 420, .6), loop=False) * np.exp(-t * 55)
    return fade(sat(x * .9, 1.3), .0008, .2) * vel


def shaker(r, vel=1.0):
    n = int(.12 * SR); t = t_axis(n)
    return fade(filt(r.normal(size=n), ("bp", 6200, .9), loop=False) * np.clip(t / .018, 0, 1) * np.exp(-np.clip(t - .018, 0, None) * 55), .001, .03) * vel


def snap(r, vel=1.0):
    n = int(.35 * SR); t = t_axis(n)
    x = filt(r.normal(size=n), ("bp", 1700, .7), loop=False) * np.exp(-t * 26) + .6 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return fade(x * np.clip(t / .001, 0, 1), .0005, .08) * vel


class Song:
    def __init__(self, bpm, bars, seed):
        # A whole number of blocks: the ogg encoder spoils the last samples of a broken one
        self.n = int(round(bars * 240.0 / bpm * SR / 7680)) * 7680; self.beat = self.n / SR / bars / 4
        self.r = rng(seed); self.stems = {}

    def put(self, stem, x, bar, beat=0.0, g=1.0, p=None, loose=.006):
        b = self.stems.setdefault(stem, np.zeros((2, self.n)))
        x = pan(x, p or 0) if x.ndim == 1 else x
        add(b, x, (bar * 4 + beat) * self.beat + self.r.normal() * loose, g, loop=True)

    def mix(self, plan, name):
        """plan: stem -> (loudness, hall send, plate send, filters)"""
        out = np.zeros((2, self.n)); hall = out.copy(); plate = out.copy()
        for k, (lv, h, pl, eq) in plan.items():
            x = filt(self.stems[k], *eq) if eq else self.stems[k]
            x = x * db(lv - lufs(x))
            out += x; hall += x * h; plate += x * pl
        out += filt(conv(hall, HALL), ("hp", 170, .7), ("lp", 5500, .6)) + filt(conv(plate, PLATE), ("hp", 220, .7))
        out = filt(out, ("hp", 32, .7), ("pk", 280, .7, -1.5), ("hs", 7000, .7, 1.5))
        out = level(sat(out * db(-15 - lufs(out)) * 1.0, .5), -16.5, .85)
        write(name, out, True, os.path.join(TMP, "music"))
        return out


def menu():
    """F major, 72 bpm, 24 bars: A, A with guitar, B."""
    s = Song(72, 24, 310); r = s.r
    A = ["F2|A3 C4 E4 G4", "E2|G3 C4 D4 G4", "D2|A3 C4 E4 F4", "Bb1|A3 C4 D4 F4", "A1|A3 C4 F4 G4", "Bb1|A3 C4 D4 F4", "C2|G3 C4 D4 F4", "C2|G3 Bb3 C4 E4"]
    B = ["D2|A3 C4 E4 F4", "A1|G3 C4 E4 A4", "Bb1|A3 C4 D4 F4", "A1|A3 C4 F4 G4", "G1|Bb3 D4 F4 A4", "D2|Bb3 D4 F4", "C2|G3 C4 D4 F4", "C2|G3 Bb3 C4 E4"]
    mA = [[(1, "A4", 1), (2, "C5", 1), (3, "G5", 1)], [(0, "E5", 3), (3, "D5", 1)], [(0, "F5", 1.5), (1.5, "E5", .5), (2, "C5", 2)], [(0, "D5", 4)],
          [(1, "A4", 1), (2, "C5", 1), (3, "A5", 1)], [(0, "F5", 2), (2, "D5", 1), (3, "C5", 1)], [(0, "G5", 2), (2, "F5", 2)], [(0, "E5", 2), (2, "C5", 2)]]
    mB = [[(0, "A5", 2), (2, "G5", 1), (3, "F5", 1)], [(0, "E5", 3), (3, "C5", 1)], [(0, "D5", 1), (1, "F5", 1), (2, "C6", 2)], [(0, "A5", 4)],
          [(0, "Bb5", 1.5), (1.5, "A5", .5), (2, "G5", 2)], [(0, "F5", 2), (2, "D5", 2)], [(0, "G5", 4)], [(0, "E5", 3)]]
    bar4 = 4 * s.beat
    for i in range(24):
        sec = i // 8; ch = (A if sec < 2 else B)[i % 8]
        root, up = ch.split("|"); root = nn(root); up = notes(up)
        for m in up:
            s.put("pad", pad(m, bar4, r, 750 + 350 * (sec == 2)), i, 0, .8)
        s.put("bass", bass(root + (12 if root < 34 else 0), bar4 * .96, r, 260, .25, .8), i)
        s.put("piano", piano(root + 12, .5, r, 1.2), i, 0, .55, -.2)
        # Broken chord: eighth notes that breathe
        pat = [0, 2, 1, 3, 2, 1, 3, 2]
        for e in range(1, 8):
            m = up[pat[e] % len(up)] + (12 if sec == 1 and e in (3, 6) else 0)
            v = (.42 + .12 * np.sin(e * .9)) * r.uniform(.88, 1.08)
            if sec == 1: s.put("guitar", pluck(m, v, r), i, e * .5, 1, .35)
            elif e % 2 == 0 or sec == 2: s.put("piano", piano(m, v * .7, r, 1.3), i, e * .5, .5, None)
        for at, nm, d in (mA if sec < 2 else mB)[i % 8]:
            s.put("melody", piano(nn(nm), .72 if at == 0 else .62, r), i, at, 1, None)
            if sec == 2: s.put("lead", lead(nn(nm) - 12, d * s.beat, .8, r, 1300), i, at)
            if sec == 1 and d >= 2: s.put("glass", glass(nn(nm) + 12, .5, r), i, at)
    return s.mix({"pad": (-24, .35, 0, (("hp", 180, .7),)), "bass": (-25, 0, 0, ()), "piano": (-26, .35, .1, ()), "guitar": (-26, .3, .2, (("hp", 120, .7),)),
                  "melody": (-20.5, .45, .1, ()), "lead": (-26, .5, 0, ()), "glass": (-33, .8, 0, ())}, "menu")


def roam():
    """D minor colours over F, 60 bpm, 26 bars of slow chords: air under the wings."""
    s = Song(60, 26, 320); r = s.r
    ch = [("D2", "A3 C4 E4 F4", 2), ("Bb1", "A3 D4 E4 F4", 2), ("F2", "A3 C4 E4 G4", 2), ("C2", "G3 D4 E4 A4", 2), ("G1", "Bb3 D4 F4 A4", 2), ("Bb1", "A3 C4 D4 F4", 2),
          ("D2", "A3 C4 E4 G4", 2), ("A1", "G3 C4 E4 A4", 2), ("Bb1", "A3 C4 F4 G4", 2), ("F2", "A3 C4 F4 G4", 2), ("G1", "Bb3 D4 F4 A4", 2), ("C2", "G3 C4 D4 F4", 2), ("C2", "G3 C4 E4 G4", 2)]
    # One short motif (A C G ... E) that returns in new light
    mot = {0: [(2, "A4"), (3, "C5"), (4.5, "G5")], 2: [(1, "E5"), (4, "D5")], 4: [(2, "A4"), (3, "C5"), (4.5, "A5")], 6: [(1, "G5"), (3.5, "E5")],
           8: [(2, "D5"), (3, "F5"), (4.5, "C6")], 10: [(1, "A5"), (4, "F5")], 12: [(2, "E5"), (4.5, "G5")], 14: [(1, "C6"), (3, "A5"), (5, "E5")],
           16: [(2, "D5"), (3, "F5"), (4.5, "C6")], 18: [(1, "A5"), (4, "G5")], 20: [(1, "Bb5"), (3, "A5"), (5, "D5")], 22: [(1, "G5"), (4, "F5")], 24: [(1, "E5"), (4, "C5")]}
    bar = 0
    for i, (root, up, ln) in enumerate(ch):
        d = ln * 4 * s.beat; k = nn(root); k += 12 if k < 34 else 0
        for j, m in enumerate(notes(up)):
            s.put("pad", pad(m, d, r, 620 + 260 * (i % 3), 2.8, 3.6, 6, .0038), bar, 0, .8)
            if j >= 2: s.put("air", pad(m + 12, d * .8, r, 1500, 3.4, 4.0, 4, .005), bar, 1.0, .5)
        s.put("bass", bass(k, d * .9, r, 200, 1.0, 2.0), bar)
        for at, nm in mot.get(bar, []):
            s.put("bell", piano(nn(nm), .55, r, 1.25), bar, at, 1, None, .015)
            s.put("glass", glass(nn(nm) + (12 if nn(nm) < 78 else 0), .45, r, 6), bar, at + .02, .6, None, .015)
        if i % 2 == 1:
            top = notes(up)
            for e in range(8):
                s.put("guitar", pluck(top[[0, 1, 2, 3, 2, 3, 1, 2][e] % len(top)] + (12 if e in (3, 5) else 0), .34 * r.uniform(.8, 1.1) * np.sin((e + 1) / 9 * np.pi), r, .7), bar, 2 + e * .5, 1, -.4)
        if i in (4, 5, 8, 9, 10):
            s.put("lead", lead(notes(up)[-1], d * .7, .6, r, 1000), bar, 1.5)
        bar += ln
    return s.mix({"pad": (-21, .45, 0, (("hp", 150, .7),)), "air": (-30, .7, 0, (("hp", 500, .7),)), "bass": (-24.5, .05, 0, ()), "bell": (-24, .7, 0, ()),
                  "glass": (-31, .9, 0, ()), "guitar": (-29, .6, 0, (("hp", 150, .7),)), "lead": (-29, .7, 0, ())}, "roam")


def challenge():
    """D minor, 118 bpm, 40 bars: pulse, build, theme, high theme, release."""
    s = Song(118, 40, 330); r = s.r
    P = [("D2", "A3 D4 F4"), ("Bb1", "Bb3 D4 F4"), ("F2", "A3 C4 F4"), ("C2", "G3 C4 E4")]
    Q = [("G1", "Bb3 D4 G4"), ("Bb1", "Bb3 D4 F4"), ("D2", "A3 D4 F4"), ("A1", "A3 C4 E4")]
    th = [[(0, "D5", 1.5), (1.5, "E5", .5), (2, "F5", 2)], [(0, "F5", 1), (1, "E5", 1), (2, "D5", 2)], [(0, "C5", 1.5), (1.5, "F5", .5), (2, "A5", 2)], [(0, "G5", 2), (2, "E5", 2)],
          [(0, "D5", 1.5), (1.5, "E5", .5), (2, "F5", 1), (3, "A5", 1)], [(0, "Bb5", 2), (2, "A5", 1), (3, "F5", 1)], [(0, "G5", 1), (1, "F5", 1), (2, "C5", 2)], [(0, "E5", 3)]]
    hi = [[(0, "Bb5", 2), (2, "G5", 2)], [(0, "F5", 1), (1, "G5", 1), (2, "Bb5", 2)], [(0, "A5", 3), (3, "F5", 1)], [(0, "E5", 2), (2, "C5", 2)],
          [(0, "Bb5", 2), (2, "D6", 2)], [(0, "C6", 1), (1, "Bb5", 1), (2, "F5", 2)], [(0, "A5", 4)], [(0, "G5", 2), (2, "E5", 2)]]
    power = [.45, .45, .5, .5, .55, .55, .6, .65] + [.8] * 8 + [1.0] * 16 + [.75, .7, .65, .6, .55, .5, .5, .5]
    bar4 = 4 * s.beat; six = s.beat / 4
    cache = {}
    def seq(m, cut):
        key = (m, int(cut / 120))
        if key not in cache:
            n = int(.32 * SR); t = t_axis(n); tab = table(hz(m), cut, 1.0)
            cache[key] = fade((pan(osc(tab, hz(m) * .9985, n, r), -.45) + pan(osc(tab, hz(m) * 1.0015, n, r), .45)) * np.clip(t / .004, 0, 1) * np.exp(-t * 11), .0005, .06) * .4
        return cache[key]
    for i in range(40):
        sec = i // 8; w = power[i]
        root, up = (Q if sec == 3 else P)[i % 4]; root = nn(root); up = notes(up)
        low = root + (12 if root < 33 else 0)
        # Running sixteenths; the filter opens as the piece grows
        fig = [0, 12, 7, 12, 0, 12, 7, 12, 0, 12, 7, 12, 0, 7, 12, 7]
        for e in range(16):
            acc = 1.0 if e % 4 == 0 else (.72 if e % 2 == 0 else .55)
            s.put("seq", seq(low + 12 + fig[e], 500 + 1300 * w + 350 * np.sin(2 * np.pi * (i + e / 16) / 8)), i, e / 4, acc * (.55 + .45 * w), None, .0015)
        for e in range(8):
            if sec > 0 or e % 2 == 0:
                s.put("bass", bass(low, s.beat * .42, r, 420, .006, .06), i, e / 2, (1 if e % 2 == 0 else .7) * (.6 + .4 * w), None, .001)
        for m in up:
            s.put("strings", pad(m, bar4, r, 900 + 900 * w, .5, .9, 4), i, 0, .5 + .5 * w)
            if sec in (2, 3): s.put("strings", pad(m + 12, bar4, r, 1600, .5, .9, 4), i, 0, .35)
        if sec in (1, 4):
            for e, q in ((0, 0), (1.5, 1), (3, 2)):
                s.put("pluck", pluck(up[q] + 12, .7, r, 1.2, 2.2), i, e, 1, (-.4, .1, .45)[q])
        if sec in (2, 3):
            for at, nm, d in (th if sec == 2 else hi)[i % 8]:
                s.put("lead", lead(nn(nm), d * s.beat * .97, .9, r, 2000), i, at, 1, None, .003)
                s.put("lead", lead(nn(nm) - 12, d * s.beat * .97, .5, r, 1200), i, at, 1, None, .003)
        # Drums
        for b in range(4):
            if sec in (1, 2, 3) or b in (0, 2): s.put("kick", kick(r), i, b, .7 + .3 * w, None, .001)
        if sec in (1, 2, 3):
            for b in (1, 3): s.put("snap", snap(r), i, b, .5 + .5 * w, None, .002)
        for e in range(16 if sec in (2, 3) else 8):
            st = 4 if sec in (2, 3) else 2
            s.put("shaker", shaker(r), i, e / st, (.9 if e % 2 else .5) * (.4 + .6 * w) * r.uniform(.8, 1.1), .3, .003)
        toms = [(2.5, 98), (3.5, 82)] if i % 2 else [(1.75, 98)]
        if i % 8 == 7: toms = [(2, 130), (2.5, 110), (2.75, 110), (3, 92), (3.5, 78), (3.75, 78)]
        if sec: 
            for at, f in toms: s.put("tom", tom(r, f), i, at, .5 + .5 * w, (f - 100) / 60, .002)
    # Kick makes room for the rest: a gentle dip after each beat
    k = np.abs(s.stems["kick"]).max(axis=0); b = 480
    e = np.repeat(np.maximum.reduceat(k, np.arange(0, s.n, b)), b)[:s.n]
    e = filt(e, ("lp", 7, .6)); duck = 1 - .4 * np.clip(e / e.max(), 0, 1)
    for n_ in ("seq", "strings", "bass"): s.stems[n_] *= duck
    return s.mix({"seq": (-22.5, .1, .15, (("hp", 120, .7),)), "bass": (-24.5, 0, 0, ()), "strings": (-25, .35, 0, (("hp", 220, .7),)), "pluck": (-30, .3, .25, ()),
                  "lead": (-21.5, .3, .12, (("hp", 250, .7),)), "kick": (-24.5, 0, .03, ()), "snap": (-28.5, .12, .2, ()), "shaker": (-35, .05, .1, ()), "tom": (-28, .25, .1, ())}, "challenge")


if __name__ == "__main__":
    for k in [a for a in sys.argv[1:] if a[0] != "-"] or ["menu", "roam", "challenge"]:
        globals()[k]()
