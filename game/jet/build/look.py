import sys, os, numpy as np
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import png
o=[]
for n in sys.argv[2:]:
    a=np.load(f'{H}/work/{n}.npy').astype(np.float32)[::-1,:,:3]; k=max(1,a.shape[0]//1024); a=a[::k,::k]
    if 'albedo' in n: a=png.srgb(a)
    o.append(a)
png.write(sys.argv[1], (np.clip(np.concatenate(o,1),0,1)*255).astype(np.uint8))
