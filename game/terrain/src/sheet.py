# Contact sheet of the layers, lit from the side: sheet.py <dir of raw png> <out.png>
import sys, zlib, numpy as np
D, O = sys.argv[1], sys.argv[2]
from make_textures import png
def rd(p):
    b = open(p, "rb").read(); i = 8; z = b""
    while i < len(b):
        n = int.from_bytes(b[i:i+4], "big")
        if b[i+4:i+8] == b"IDAT": z += b[i+8:i+8+n]
        i += n + 12
    return np.frombuffer(zlib.decompress(z), np.uint8).reshape(1024, 4097)[:, 1:].reshape(1024, 1024, 4) / 255.
T = []
which = [int(x) for x in sys.argv[3:]] or range(20)
for k in which:
    a, b = rd(f"{D}/{k:02d}_a.png")[::2, ::2], rd(f"{D}/{k:02d}_b.png")[::2, ::2]; nx, ny = b[..., 0] * 2 - 1, b[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx**2 - ny**2, 0, 1))
    l = np.clip(-.6 * nx - .4 * ny + .69 * nz, 0, 1); T.append(np.dstack([(a[..., :3] * .7 * (l + .25)[..., None] * b[..., 3:]) ** .4545, np.ones(l.shape)]))
C = min(5, len(T)); T += [T[0] * 0] * (-len(T) % C)
png(O, np.vstack([np.hstack(T[r:r + C]) for r in range(0, len(T), C)]))
