"""Two helpers for flat outlines."""
import numpy as np
def inside_poly(p, l):
    r = np.zeros(len(p), bool)
    for a, b in zip(l[:-1], l[1:]):
        k = (a[1] > p[:, 1]) != (b[1] > p[:, 1])
        if a[1] != b[1]: r ^= k & (p[:, 0] < (b[0] - a[0])*(p[:, 1] - a[1])/(b[1] - a[1]) + a[0])
    return r
def nearest(p, loops, ka):
    """Closest point on any outline; ka = metres per turn."""
    k = np.array((1., ka)); best = np.full(len(p), 1e9); out = p.copy()
    for l in loops:
        for a, b in zip(l[:-1], l[1:]):
            d = (b - a)*k; t = np.clip(((p - a)*k @ d)/max(d @ d, 1e-12), 0, 1); q = a + (b - a)*t[:, None]; e = np.linalg.norm((p - q)*k, axis=1); m = e < best; best[m] = e[m]; out[m] = q[m]
    return out
