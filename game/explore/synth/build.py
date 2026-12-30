"""Synthesises the sounds of explore/ (numpy only, nothing recorded). Run with Blender's python:
/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 explore/synth/build.py ; then tools/gd import"""
import os, wave
import numpy as np
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "wav")
rng = np.random.default_rng(5)

def t_(sec): return np.arange(int(sec * SR)) / SR
def env(t, a, d): return np.minimum(t / a, 1.0) * np.exp(-np.maximum(t - a, 0) / d)
def low(x, fc):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f / (1 + (w / fc) ** 4), len(x))
def band(x, a, b):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f * (w > a) * (1 / (1 + (w / b) ** 4)), len(x))
def room(x, sec=1.4, wet=0.25):
    n = int(sec * SR); ir = rng.normal(size=n) * np.exp(-np.arange(n) / SR / (sec / 5)); ir = low(ir, 5000)
    y = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    y /= np.abs(y).max() + 1e-9
    return np.concatenate([x, np.zeros(n)]) * (1 - wet) + y * wet * np.abs(x).max()
def save(name, x, peak=0.8):
    x = x / (np.abs(x).max() + 1e-9) * peak
    k = min(400, len(x) // 4); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s")

def bell(f, sec, d=0.7):
    t = t_(sec)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (d / (1 + 0.5 * i))) for i, (r, a) in enumerate([(1, 1), (2.01, .45), (3.02, .22), (4.95, .12)])) * np.minimum(t / .003, 1)
def place(parts, sec):
    out = np.zeros(int(sec * SR))
    for at, x in parts:
        i = int(at * SR); n = min(len(x), len(out) - i); out[i:i + n] += x[:n]
    return out

# A letter: paper slides, then two soft bells
t = t_(0.3); paper = band(rng.normal(size=len(t)), 1500, 7000) * env(t, .05, .07) * .35
save("x_find", room(place([(0, paper), (.16, paper * .7), (.22, bell(587.3, 1.2)), (.42, bell(880, 1.6))], 2.2)))
# A stunt: short wooden knock with a bright edge
t = t_(0.5); k = np.sin(2 * np.pi * (320 + 240 * np.exp(-t / .02)) * t) * np.exp(-t / .07) + .5 * bell(1174.7, .5, .16)
save("x_stunt", room(k, .7, .16))
# Chain over: three steps down to the ground note
save("x_chain", room(place([(0, bell(783.99, .8, .3)), (.11, bell(987.77, .8, .3)), (.24, bell(1174.7, 1.5, .5))], 1.8), 1.2, .2))
# Organ pipe at C: chiff, then a hollow tone that beats slightly
t = t_(2.6); f = 130.81; tone = sum(a * np.sin(2 * np.pi * f * h * t + .3 * h) for h, a in [(1, 1), (2, .35), (3, .5), (4, .12), (5, .22), (7, .08)]) + .4 * np.sin(2 * np.pi * f * 1.004 * t)
e = np.minimum(t / .06, 1) * np.where(t < 1.1, 1, np.exp(-(t - 1.1) / .45)); air = band(rng.normal(size=len(t)), 300, 2500) * (.10 * e + .5 * env(t, .01, .05))
save("x_pipe", room(tone * e * .5 + air, 2.2, .3))
# The supporters' horn: two reeds, a little out of tune, and proud of it
t = t_(1.15); vib = .012 * np.sin(2 * np.pi * 6.1 * t); bend = 1 - .09 * np.exp(-t / .05)
x = sum(np.sign(np.sin(2 * np.pi * np.cumsum(f * bend * (1 + vib)) / SR)) for f in (233, 294.5)); e = np.minimum(t / .02, 1) * np.where(t < .8, 1, np.exp(-(t - .8) / .07))
save("x_horn", room(low(x * e, 1900), 1.2, .15))
# Beacon tick
t = t_(0.09); save("x_tick", np.sin(2 * np.pi * 1320 * t) * np.exp(-t / .018) + .3 * np.sin(2 * np.pi * 2640 * t) * np.exp(-t / .01), .5)
# Air rushing through a ring
t = t_(1.1); n = rng.normal(size=len(t)); w = np.exp(-((t - .38) / .16) ** 2)
save("x_whoosh", low(n, 900) * w + .35 * band(n, 900, 5000) * np.exp(-((t - .42) / .09) ** 2))
# Geese: short nasal calls, each a little different
def honk(f, d):
    t = t_(d); p = f * (1 + .18 * np.sin(np.pi * np.clip(t / d, 0, 1))); s = np.sin(2 * np.pi * np.cumsum(p) / SR); s = np.tanh(4 * s) + .5 * np.tanh(3 * np.sin(4.04 * np.pi * np.cumsum(p) / SR))
    return band(s * np.sin(np.pi * t / d) ** .5, 350, 2600)
save("x_geese", room(place([(at, honk(f, d) * g) for at, f, d, g in [(0, 420, .16, 1), (.24, 510, .13, .7), (.42, 395, .2, .9), (.75, 470, .15, .6), (.95, 430, .18, 1)]], 1.4), .8, .12))
# Radio: opens and closes with a click and hiss
t = t_(0.28); save("x_radio", band(rng.normal(size=len(t)), 600, 3200) * env(t, .004, .08) + .5 * np.sin(2 * np.pi * 980 * t) * (t < .07), .5)
# A small piston engine far away, seamless 2 s loop
n = SR * 2; tt = np.arange(n) / SR; x = sum(np.sin(2 * np.pi * 44 * h * tt + h * h) / h ** .8 for h in range(1, 16)) * (1 + .25 * np.sin(2 * np.pi * 11 * tt))
with_ = x / np.abs(x).max() * .6
with wave.open(os.path.join(OUT, "x_dandelion.wav"), "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((with_ * 32767).astype("<i2").tobytes())
