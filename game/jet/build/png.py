"""Minimal PNG writer for numpy arrays (rows top first)."""
import numpy as np, zlib, struct
def write(path, a, level=6):
    a = np.ascontiguousarray(a); h, w = a.shape[:2]; ch = 1 if a.ndim == 2 else a.shape[2]
    raw = np.empty((h, w*ch + 1), np.uint8); raw[:, 0] = 1            # Sub filter
    r = a.reshape(h, w, ch); f = r.copy(); f[:, 1:] = r[:, 1:] - r[:, :-1]; raw[:, 1:] = f.reshape(h, -1)
    c = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2, 4: 6}[ch], 0, 0, 0)) + c(b'IDAT', zlib.compress(raw.tobytes(), level)) + c(b'IEND', b''))
def srgb(x): x = np.clip(x, 0, 1); return np.where(x < .0031308, x*12.92, 1.055*np.power(x, 1/2.4) - .055)
