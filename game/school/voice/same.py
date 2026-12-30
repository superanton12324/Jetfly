"""Is it the same man in all lines? Pitch and timbre (mean MFCC) of each take against the middle of all takes; prints the odd ones."""
import glob, os, sys
import librosa, numpy as np
R = os.path.dirname(os.path.abspath(__file__)) + "/raw/"
ids, f, m = [], [], []
for p in sorted(glob.glob(R + "[a-z]*.flac")):
    y, sr = librosa.load(p, sr=16000)
    q = librosa.yin(y, fmin=60, fmax=400, sr=sr); e = librosa.feature.rms(y=y)[0][:len(q)]
    q = q[:len(e)][e > e.max() * 0.25]
    c = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=14)[1:]
    ids.append(os.path.basename(p)[:-5]); f.append(12 * np.log2(np.median(q) / 100)); m.append(c[:, :len(e)][:, e[:c.shape[1]] > e.max() * 0.2].mean(1))
f = np.array(f); m = np.array(m); z = (m - np.median(m, 0)) / (m.std(0) + 1e-6); d = np.sqrt((z ** 2).mean(1))
print(f"SAME n={len(ids)} pitch {100 * 2 ** (np.median(f) / 12):.0f} Hz, spread of lines {f.std():.1f} semitones, timbre distance mean {d.mean():.2f} max {d.max():.2f}")
for i in np.argsort(-(np.abs(f - np.median(f)) / f.std() + d / d.std()))[:10]: print(f"  {ids[i]:14s} pitch {f[i] - np.median(f):+.1f} st  timbre {d[i]:.2f}")
