"""Shared tools for the sound synthesis. All filters work through the FFT, so loops stay seamless."""
import os, struct
import numpy as np

SR = 48000
HERE = os.path.dirname(os.path.abspath(__file__))
WAV = os.path.join(HERE, "..", "wav")
TMP = "/private/tmp/claude-501/s/606012889289/scratchpad/agents/audio"


def rng(seed):
    return np.random.default_rng(seed)


def db(x):
    return 10.0 ** (x / 20.0)


def t_axis(n):
    return np.arange(n) / SR


def stereo(x):
    return np.stack([x, x]) if x.ndim == 1 else x


def pan(x, p):
    """Equal power, p from -1 (left) to 1 (right)."""
    a = (np.clip(p, -1, 1) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.189


# --- filters: complex responses of causal biquads, applied with the FFT ---
def bq(f, kind, f0, q=0.7071, gain=0.0):
    w0 = 2 * np.pi * min(f0, SR * 0.49) / SR
    c, s = np.cos(w0), np.sin(w0)
    al = s / (2 * q)
    A = 10 ** (gain / 40)
    if kind == "lp":
        b = [(1 - c) / 2, 1 - c, (1 - c) / 2]; a = [1 + al, -2 * c, 1 - al]
    elif kind == "hp":
        b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]; a = [1 + al, -2 * c, 1 - al]
    elif kind == "bp":
        b = [al, 0, -al]; a = [1 + al, -2 * c, 1 - al]
    elif kind == "pk":
        b = [1 + al * A, -2 * c, 1 - al * A]; a = [1 + al / A, -2 * c, 1 - al / A]
    elif kind == "hs":
        r = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)]
        a = [(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r]
    else:
        r = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r)]
        a = [(A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r]
    z = np.exp(-2j * np.pi * f / SR)
    return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)


def chain(f, specs):
    h = np.ones_like(f, dtype=complex)
    for s in specs:
        h = h * bq(f, *s)
    return h


def filt(x, *specs, loop=True):
    """Filter along the last axis. loop=True wraps around; otherwise the start is silent."""
    n = x.shape[-1]
    m = n if loop else n + SR
    f = np.fft.rfftfreq(m, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x, m) * chain(f, specs), m)[..., :n]


def noise(n, r, shape=None, ch=1):
    """Periodic noise. shape: function of frequency that gives the amplitude spectrum."""
    f = np.fft.rfftfreq(n, 1 / SR)
    g = np.ones_like(f) if shape is None else shape(np.maximum(f, 1e-3))
    g = np.where(f < 12, 0, g)
    out = []
    for _ in range(ch):
        s = (r.normal(size=f.size) + 1j * r.normal(size=f.size)) * g
        x = np.fft.irfft(s, n)
        out.append(x / (np.std(x) + 1e-12))
    return out[0] if ch == 1 else np.stack(out)


def wide(n, r, shape, corr=0.35):
    """Stereo noise with some common signal in the middle."""
    a = noise(n, r, shape, 2)
    m = noise(n, r, shape)
    return a * np.sqrt(1 - corr) + m * np.sqrt(corr)


def hump(f, fc, lo, hi):
    """Spectrum hump: rises with lo dB/oct below fc and falls with hi dB/oct above it."""
    o = np.log2(f / fc)
    return db(-((np.log2(2.0 ** (-o * 1.5) + 2.0 ** (o * 1.5)) - 1) / 1.5) * np.where(o < 0, lo, hi))


def slow(n, r, rate, ch=1):
    """Periodic slow random curve, mean 0 and deviation 1, with content up to `rate` Hz."""
    m = 1 + int(rate * n / SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    out = []
    for _ in range(ch):
        s = np.zeros(f.size, complex)
        k = np.arange(1, m + 2)
        s[k] = (r.normal(size=k.size) + 1j * r.normal(size=k.size)) * np.exp(-0.5 * (k / m) ** 2 * 1.5)
        x = np.fft.irfft(s, n)
        out.append(x / (np.std(x) + 1e-12))
    return out[0] if ch == 1 else np.stack(out)


def tone(n, f0, r, jitter=0.0, rate=3.0, phase=None):
    """Periodic sine near f0 with slow random phase wander (jitter in cycles)."""
    k = round(f0 * n / SR)
    ph = 2 * np.pi * (k * np.arange(n) / n + (r.random() if phase is None else phase))
    if jitter > 0:
        ph = ph + 2 * np.pi * jitter * slow(n, r, rate)
    return np.sin(ph)


def sat(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def steepen(p, beta):
    """Nonlinear propagation (Burgers, Hopf-Lax form): loud parts overtake and form shocks.
    p: periodic, zero mean, deviation about 1. beta: samples of advance per unit pressure."""
    n = p.size
    p = p - p.mean()
    phi = np.cumsum(p)
    w = int(beta * np.max(np.abs(p))) + 2
    best = np.full(n, -1e18)
    for d in range(-w, w + 1):
        np.maximum(best, np.roll(phi, -d) - d * d / (2.0 * beta), out=best)
    q = best - np.roll(best, 1)
    return q - q.mean()


# --- reverb ---
def make_ir(sec, r, rt_low=2.0, rt_high=0.8, pre=0.012, early=8, bright=6000, spread=0.05):
    """Stereo impulse response: early reflections plus noise whose highs die faster."""
    n = int(sec * SR)
    t = t_axis(n)
    f = np.fft.rfftfreq(n, 1 / SR)
    out = np.zeros((2, n))
    edges = [30, 120, 300, 700, 1500, 3000, 6000, 12000, 20000]
    for b in range(len(edges) - 1):
        lo, hi = edges[b], edges[b + 1]
        g = 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 8) / np.sqrt(1 + (f / hi) ** 8)
        fr = b / (len(edges) - 2)
        rt = rt_low * (rt_high / rt_low) ** fr
        lvl = 1 / np.sqrt(1 + (lo / bright) ** 2)
        for c in range(2):
            w = np.fft.irfft(np.fft.rfft(r.normal(size=n)) * g, n)
            out[c] += w * 10 ** (-3 * t / rt) * lvl
    p = int(pre * SR)
    rise = np.clip(t / spread, 0, 1) ** 0.7 if spread > 0 else 1.0
    out = np.roll(out * rise, p, axis=1)
    out[:, :p] = 0
    out /= np.sqrt(np.sum(out ** 2) / 2)
    for i in range(early):
        d = p + int(r.uniform(0.002, 0.07) * SR)
        out[int(r.integers(2)), d:d + 3] += np.array([0.25, 0.5, 0.25]) * r.choice([-1, 1]) * 0.35 * (1 - i / early / 1.5)
    out[:, -SR // 20:] *= np.linspace(1, 0, SR // 20)
    return out


def conv(x, ir, loop=True):
    x = stereo(x)
    n = x.shape[1]
    if loop:
        k = np.zeros((2, n))
        for s in range(0, ir.shape[1], n):       # wrap long tails around
            c = ir[:, s:s + n]
            k[:, :c.shape[1]] += c
        return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(k), n)
    m = n + ir.shape[1]
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)


# --- one-shot helpers ---
def env(n, a, d, curve=1.0, hold=0.0):
    """Attack a seconds, then exponential fall to -60 dB in d seconds."""
    t = t_axis(n)
    up = np.clip(t / max(a, 1e-4), 0, 1)
    up = up * up * (3 - 2 * up)
    return up * 10 ** (-3 * np.clip((t - a - hold) / d, 0, None) ** curve)


def fade(x, a=0.002, b=0.02):
    n = x.shape[-1]
    na, nb = max(1, int(a * SR)), max(1, int(b * SR))
    w = np.ones(n)
    w[:na] = np.linspace(0, 1, na)
    w[-nb:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nb))
    return x * w


def add(buf, x, at, gain=1.0, loop=False):
    """Mix x into buf at a time in seconds."""
    i = int(round(at * SR))
    n = buf.shape[-1]
    if loop:
        m = x.shape[-1]
        i %= n
        while m > 0:
            c = min(m, n - i)
            buf[..., i:i + c] += x[..., x.shape[-1] - m:x.shape[-1] - m + c] * gain
            m -= c
            i = 0
        return
    c = min(x.shape[-1], n - i)
    if c > 0:
        buf[..., i:i + c] += x[..., :c] * gain


# --- measuring and writing ---
def _k_weight(x):
    n = x.shape[-1]
    f = np.fft.rfftfreq(n, 1 / SR)
    h = bq(f, "hs", 1682.0, 0.7072, 4.0) * bq(f, "hp", 38.1, 0.5003)
    return np.fft.irfft(np.fft.rfft(x) * h, n)


def lufs(x):
    """Integrated loudness, BS.1770 with gating."""
    x = stereo(x)
    y = _k_weight(x)
    w = min(int(0.4 * SR), y.shape[1]); hop = max(1, w // 4)
    c = np.cumsum(np.concatenate([[0], np.sum(y ** 2, axis=0)]))
    i = np.arange(0, y.shape[1] - w + 1, hop)
    e = (c[i + w] - c[i]) / w
    l = -0.691 + 10 * np.log10(e + 1e-15)
    k = l > -70
    if not k.any():
        return -99.0
    g = -0.691 + 10 * np.log10(e[k].mean()) - 10
    k &= l > g
    return float(-0.691 + 10 * np.log10(e[k].mean()))


def limit(x, ceil=0.89, loop=True, look=0.004, rel=0.08):
    """Look-ahead peak limiter without a seam."""
    p = np.max(np.abs(stereo(x)), axis=0)
    if p.max() <= ceil:
        return x
    n = p.size
    need = np.minimum(1.0, ceil / np.maximum(p, 1e-9))
    w = int(look * SR)
    pad = np.concatenate([need[-4 * SR:], need, need[:4 * SR]]) if loop and n > 4 * SR else need
    blk = 48
    m = pad.size // blk * blk
    b = pad[:m].reshape(-1, blk).min(axis=1)
    kk = w // blk + 2
    b2 = np.min(np.stack([np.roll(b, s) for s in range(-kk, kk + 1)]), axis=0)
    a = np.exp(-blk / (rel * SR))
    g = np.empty_like(b2); cur = 1.0
    for i, v in enumerate(b2):
        cur = min(v, 1 - (1 - cur) * a)
        g[i] = cur
    ker = np.hanning(2 * kk + 1); ker /= ker.sum()
    g = np.minimum(np.convolve(np.pad(g, kk, mode="edge"), ker, "valid"), 1.0)
    full = np.interp(np.arange(pad.size), np.arange(g.size) * blk + blk / 2, g)
    if pad.size != n:
        full = full[4 * SR:4 * SR + n]
    return np.clip(x * full, -ceil, ceil)


def level(x, target, ceil=0.89, loop=True):
    """Set loudness (LUFS), then keep peaks under the ceiling."""
    for _ in range(3):
        x = limit(x * db(target - lufs(x)), ceil, loop)
    return x


def peak(x, p=0.89):
    return x * (p / np.max(np.abs(x)))


def resample(x, a, b):
    """Through the FFT, so loops stay loops. Only for lengths that fit both rates."""
    n = x.shape[-1]; m = int(round(n * b / a))
    s = np.fft.rfft(x)
    k = min(n, m) // 2
    o = np.zeros(x.shape[:-1] + (m // 2 + 1,), complex)
    o[..., :k] = s[..., :k]
    return np.fft.irfft(o, m) * m / n


def write(name, x, loop=False, folder=WAV, rate=48000):
    os.makedirs(folder, exist_ok=True)
    x = np.atleast_2d(x)
    if rate != 48000:
        if not loop:
            x = np.pad(x, ((0, 0), (0, -x.shape[1] % 48000)))
        x = np.clip(resample(x, 48000, rate), -.97, .97)
    SR = rate
    ch, n = x.shape
    r = rng(1)
    d = (r.random(x.shape) - r.random(x.shape)) / 32768.0
    pcm = np.clip(np.round((x + d) * 32767), -32768, 32767).astype("<i2").T.tobytes()
    fmt = struct.pack("<HHIIHH", 1, ch, SR, SR * ch * 2, ch * 2, 16)
    body = b"fmt " + struct.pack("<I", 16) + fmt
    if loop:
        smpl = struct.pack("<9I", 0, 0, 1000000000 // SR, 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
        body += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    body += b"data" + struct.pack("<I", len(pcm)) + pcm
    with open(os.path.join(folder, name + ".wav"), "wb") as fh:
        fh.write(b"RIFF" + struct.pack("<I", 4 + len(body)) + b"WAVE" + body)
    print("%-16s %5.1f s %dch  %6.1f LUFS  peak %.2f %s" % (name, n / SR, ch, lufs(x if rate == 48000 else resample(x, rate, 48000)), np.max(np.abs(x)), "loop" if loop else ""))


def read(path):
    b = open(path, "rb").read()
    i = 12
    ch = sr = None
    while i < len(b) - 8:
        k, s = b[i:i + 4], struct.unpack("<I", b[i + 4:i + 8])[0]
        if k == b"fmt ":
            _, ch, sr = struct.unpack("<HHI", b[i + 8:i + 16])
        if k == b"data":
            x = np.frombuffer(b[i + 8:i + 8 + s], "<i2").reshape(-1, ch).T / 32768.0
            return (x if sr == SR else resample(x, sr, SR)), SR
        i += 8 + s + (s & 1)
