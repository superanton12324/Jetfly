# Puts pictures side by side: sheet_shots.py out.png columns a.png b.png ... (all the same size, half scale)
import sys, zlib, numpy as np, struct
def rd(p):
    b = open(p, "rb").read(); i = 8; z = b""
    while i < len(b):
        n = int.from_bytes(b[i:i+4], "big"); t = b[i+4:i+8]
        if t == b"IHDR": w, h, _, ct = struct.unpack(">IIBB", b[i+8:i+18])
        if t == b"IDAT": z += b[i+8:i+8+n]
        i += n + 12
    c = 4 if ct == 6 else 3; raw = np.frombuffer(zlib.decompress(z), np.uint8).reshape(h, w * c + 1); out = np.zeros((h, w * c), np.uint8)
    for y in range(h):
        f, r = raw[y, 0], raw[y, 1:]; up = out[y - 1] if y else np.zeros(w * c, np.uint8)
        if f == 0: out[y] = r
        elif f == 2: out[y] = r + up
        elif f == 1: out[y] = np.cumsum(r.reshape(w, c), 0, dtype=np.uint8).reshape(-1)
        else:
            o = bytearray(w * c); u = up.tolist(); rr = r.tolist()
            for x in range(w * c):
                a = o[x - c] if x >= c else 0; q = u[x - c] if x >= c else 0; v = u[x]
                if f == 3: pr = (a + v) >> 1
                else:
                    e = a + v - q; pa, pb, pc = abs(e - a), abs(e - v), abs(e - q); pr = a if pa <= pb and pa <= pc else (v if pb <= pc else q)
                o[x] = (rr[x] + pr) & 255
            out[y] = np.frombuffer(bytes(o), np.uint8)
    return out.reshape(h, w, c)[..., :3]
P = [rd(p) for p in sys.argv[3:]]; k = int(sys.argv[2])
while len(P) % k: P.append(np.zeros_like(P[0]))
I = np.vstack([np.hstack(P[r:r + k]) for r in range(0, len(P), k)]); h, w, _ = I.shape
ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(np.concatenate([np.zeros((h, 1), np.uint8), I.reshape(h, -1)], 1).tobytes(), 4)) + ch(b"IEND", b""))
