"""Musical checks: share of energy per pitch class, loudness over time, seam of a decoded file.  python check_music.py file.wav ..."""
import sys
from dsp import *
N = "C C# D Eb E F F# G Ab A Bb B".split()
for p in sys.argv[1:]:
    x, _ = read(p); n = x.shape[1]; w = 16384
    m = x.mean(axis=0); f = np.fft.rfftfreq(w, 1 / SR)
    ok = (f > 110) & (f < 2200)
    pc = np.round(69 + 12 * np.log2(np.maximum(f, 1) / 440)).astype(int) % 12
    ch = np.zeros(12)
    for i in range(0, n - w, w // 2):
        s = np.abs(np.fft.rfft(m[i:i + w] * np.hanning(w))) ** 2
        ch += np.bincount(pc[ok], s[ok], 12)
    print(p.split("/")[-1], "%.2f s" % (n / SR), "%.1f LUFS peak %.2f" % (lufs(x), np.abs(x).max()))
    print("  pitch classes %:", " ".join("%s %.1f" % (a, b) for a, b in zip(N, 100 * ch / ch.sum())))
    k = 5 * SR
    print("  loudness per 5 s:", " ".join("%.0f" % lufs(x[:, i:i + k]) for i in range(0, n - k + 1, k)))
    j = np.concatenate([x[:, -2400:], x[:, :2400]], axis=1); d = np.abs(np.diff(j, n=2, axis=1)).max(axis=0)
    a = np.abs(np.diff(x, n=2, axis=1)).max(axis=0)
    print("  bend at the seam %.4f, 99.9%% of the piece %.4f; correlation L/R %.2f" % (d[2380:2420].max(), np.percentile(a, 99.9), np.corrcoef(x)[0, 1]))
