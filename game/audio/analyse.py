"""Checks the sounds by numbers and pictures, since nobody listens during the build.
  python analyse.py [file.wav or name ...]   prints a table and writes shots/audio_<group>.png
  --out=name  --cols=4  --tw=380  --th=200  picture layout"""
import sys, os, glob
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "synth"))
import numpy as np
from dsp import SR, WAV, read, lufs, stereo
import OpenImageIO as oiio

SHOTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shots")
opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
names = [a for a in sys.argv[1:] if not a.startswith("--")]
TW, TH, COLS = int(opt.get("tw", 380)), int(opt.get("th", 200)), int(opt.get("cols", 4))
BANDS = [20, 60, 120, 250, 500, 1000, 2000, 4000, 8000, 20000]


def colour(v):
    """Dark blue to white, v in 0..1."""
    p = np.array([[0, .01, .01, .04], [.3, .15, .06, .35], [.55, .65, .15, .35], [.78, .97, .55, .15], [1, 1, 1, .85]])
    return np.stack([np.interp(v, p[:, 0], p[:, i]) for i in (1, 2, 3)], -1)


def spectrogram(x, w, h, lo=30, hi=20000, rng_db=80):
    m = x.mean(axis=0)
    n = 4096
    at = np.linspace(0, max(1, m.size - n), w).astype(int)
    m = np.pad(m, (0, n))
    win = np.hanning(n)
    s = np.abs(np.fft.rfft(np.stack([m[i:i + n] for i in at]) * win, axis=1)) ** 2
    f = np.geomspace(lo, hi, h + 1)
    k = f * n / SR
    c = np.cumsum(np.pad(s, ((0, 0), (1, 0))), axis=1)
    kk = np.arange(c.shape[1])
    out = np.zeros((h, w))
    for y in range(h):
        a, b = k[y], max(k[y + 1], k[y] + 1)
        out[y] = [(np.interp(b, kk, c[i]) - np.interp(a, kk, c[i])) for i in range(w)]
    d = 10 * np.log10(out + 1e-12)
    top = d.max()
    return colour(np.clip((d - top + rng_db) / rng_db, 0, 1))[::-1]


def tile(name, x):
    img = np.zeros((TH, TW, 3)) + .08
    hs = int(TH * .68)
    img[18:18 + hs] = spectrogram(x, TW, hs)
    for f in (100, 1000, 10000):
        y = 18 + int(hs * (1 - np.log(f / 30) / np.log(20000 / 30)))
        img[y, ::6] = .8
    hw = TH - 20 - hs
    m = x[0]
    b = np.array_split(m, TW)
    for i, s in enumerate(b):
        if s.size:
            y0 = int((1 - np.clip(s.max(), -1, 1)) / 2 * (hw - 1)); y1 = int((1 - np.clip(s.min(), -1, 1)) / 2 * (hw - 1))
            img[TH - hw + y0:TH - hw + y1 + 1, i] = (.5, .75, .9)
    return img, name


def numbers(name, x, loop):
    rms = np.sqrt(np.mean(x ** 2)); pk = np.max(np.abs(x))
    n = x.shape[1]
    f = np.fft.rfftfreq(n, 1 / SR)
    p = np.sum(np.abs(np.fft.rfft(x)) ** 2, axis=0)
    cent = np.sum(f * p) / np.sum(p)
    be = [10 * np.log10(p[(f >= a) & (f < b)].sum() / p.sum() + 1e-9) for a, b in zip(BANDS, BANDS[1:])]
    seam = ""
    if loop:
        d = np.diff(x, axis=1)
        jump = np.max(np.abs(x[:, 0] - x[:, -1])) / (np.percentile(np.abs(d), 99.9) + 1e-9)
        dd = np.diff(d, axis=1)
        slope = np.max(np.abs((x[:, 1] - x[:, 0]) - (x[:, 0] - x[:, -1]))) / (np.percentile(np.abs(dd), 99.9) + 1e-9)
        seam = "seam %.2f/%.2f%s" % (jump, slope, "  <-- CHECK" if max(jump, slope) > 1.3 else "")
    print("%-15s %5.1fs %6.1f LUFS pk %.2f crest %4.1f dB cent %5.0f | %s | %s" % (
        name[:15], n / SR, lufs(x), pk, 20 * np.log10(pk / rms), cent, " ".join("%4.0f" % v for v in be), seam))


files = []
for a in names or sorted(glob.glob(os.path.join(WAV, "*.wav"))):
    files.append(a if a.endswith(".wav") else os.path.join(WAV, a + ".wav"))
print("%-15s bands (dB of total): %s Hz" % ("", " ".join(str(b) for b in BANDS)))
tiles = []
for p in files:
    x, sr = read(p)
    loop = b"smpl" in open(p, "rb").read(200)
    nm = os.path.basename(p)[:-4]
    numbers(nm, x, loop)
    tiles.append(tile(nm, x))
rows = -(-len(tiles) // COLS)
sheet = np.zeros((rows * (TH + 6), COLS * (TW + 6), 3), np.float32)
for i, (im, _) in enumerate(tiles):
    y, z = i // COLS * (TH + 6), i % COLS * (TW + 6)
    sheet[y:y + TH, z:z + TW] = im
buf = oiio.ImageBuf(np.ascontiguousarray(sheet))
for i, (_, nm) in enumerate(tiles):
    pass
out = os.path.join(SHOTS, "audio_%s.png" % opt.get("out", "sheet"))
buf.set_write_format("uint8")
buf.write(out)
print(os.path.abspath(out))
