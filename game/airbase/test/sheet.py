# Tiles pictures: blender's python sheet.py out.png cols width a.png b.png ... (uses Blender's own image code)
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index('--') + 1:]; out, cols, w = a[0], int(a[1]), int(a[2]); ims = []
for f in a[3:]:
    i = bpy.data.images.load(f); i.scale(w, int(w * i.size[1] / i.size[0])); p = np.empty(len(i.pixels), np.float32); i.pixels.foreach_get(p); ims.append(p.reshape(i.size[1], w, 4))
h = ims[0].shape[0]; rows = -(-len(ims) // cols); s = np.zeros((rows * h, cols * w, 4), np.float32); s[..., 3] = 1
for k, p in enumerate(ims): r = rows - 1 - k // cols; c = k % cols; s[r * h:(r + 1) * h, c * w:(c + 1) * w] = p
o = bpy.data.images.new('s', cols * w, rows * h); o.pixels.foreach_set(s.ravel()); o.filepath_raw = out; o.file_format = 'PNG'; o.save()
