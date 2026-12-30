"""Speaks every line of ../lines.json with one designed voice and turns it into cockpit radio.
  PY=<VoiceStudio>/project/.venv/bin/python     (numpy, scipy, librosa, requests, mlx_whisper; nothing is downloaded)
  $PY school/voice/build.py speak [id ...]      raw/<id>.flac, needs VoiceStudio running on port 3900; skips lines that have not changed
  $PY school/voice/build.py listen [id ...]     transcribes new takes; then speak again for those that were wrong
  $PY school/voice/build.py radio [id ...]      raw -> ../ogg/<id>.ogg
  $PY school/voice/build.py check [id ...]      every ogg against its line: words, length, silence, clipping, loudness
The voice was described in words only ("male, elderly, british accent", seed 41). That one designed clip, raw/_reference.flac, keeps it the same in all lines.
Takes this script makes are removed from the app's history again, by their own id; nothing else in the app is touched."""
import difflib, fcntl, glob, hashlib, io, json, os, re, subprocess, sys, time
import numpy as np
import guard
os.environ["HF_HUB_OFFLINE"] = "1"
HERE = os.path.dirname(os.path.abspath(__file__)); RAW = HERE + "/raw/"; OGG = HERE + "/../ogg/"
API = "http://127.0.0.1:3900"
REF_TEXT = "Good morning, Sprout! My name is Krogh! Forty-one years I sprayed potatoes, and not one of them complained! Now push that lever forward. No, FORWARD! That's it! Ha ha! Listen to that!"
MOOD = {"shout": {"speed": 1.04}, "plain": {"speed": 1.0}, "warm": {"speed": 0.95}}
WHISPER = os.path.expanduser("~") + "/Documents/HTML/VoiceStudio/models/models--mlx-community--whisper-large-v3-mlx/snapshots/*"
FF = "/opt/homebrew/bin/ffmpeg"
SR = 24000
lines = json.load(open(HERE + "/../lines.json"))
state_file = RAW + "takes.json"
state = json.load(open(state_file)) if os.path.exists(state_file) else {}
_num = {"41": "forty one", "12": "twelve", "2": "two", "90": "ninety", "9": "nine", "3": "three", "500": "five hundred", "4": "four", "1": "one", "6": "six", "80": "eighty", "100": "hundred"}

def words(t):
    t = t.lower().replace("’", "'").replace("%", " percent").replace("-", " ")
    t = re.sub(r"\d+", lambda m: _num.get(m.group(), m.group()), t)
    return re.sub(r"[^a-z ]", "", t).split()

def score(want, got):
    """1 = the same letters in the same order; spelling of names and joined words cost little."""
    return difflib.SequenceMatcher(None, "".join(words(want)), "".join(words(got)), autojunk=False).ratio()

def load(path, sr=SR):
    b = subprocess.run([FF, "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(sr), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, np.float32).copy()

def hear(y16):
    import mlx_whisper
    return mlx_whisper.transcribe(y16, path_or_hf_repo=glob.glob(WHISPER)[0], language="en", temperature=0.0, condition_on_previous_text=False)["text"].strip()

def trim(y, sr=SR):
    n = sr // 100
    e = np.sqrt(np.convolve(y ** 2, np.ones(n) / n, "same"))
    on = np.where(e > max(e.max() * 0.025, 0.002))[0]
    return y[max(on[0] - sr // 40, 0):on[-1] + sr // 12] if len(on) else y

SEEDS = (41, 7, 88, 123, 205)
PAUSE = 2.0                       # seconds of rest between lines: the owner uses this Mac

class Turn:
    """One heavy job at a time: the same lock as tools/gd, so never beside Godot or Blender."""
    def __enter__(self):
        self.f = open(HERE + "/../../locks/a", "a"); fcntl.flock(self.f, fcntl.LOCK_EX)
    def __exit__(self, *_):
        fcntl.flock(self.f, fcntl.LOCK_UN); self.f.close()

def keep(): json.dump(state, open(state_file, "w"), indent=0)
def key_of(l): return hashlib.md5((l["t"] + l["m"]).encode()).hexdigest()[:10]

def speak(todo):
    """Makes the takes that are missing or were heard wrong (then with the next seed). To stop it: create raw/_stop."""
    import requests
    ref = open(RAW + "_reference.flac", "rb").read()
    for l in todo:
        s = state.get(l["id"], {})
        if s.get("key") != key_of(l): s = {"key": key_of(l), "try": -1}
        elif os.path.exists(RAW + l["id"] + ".flac") and (s.get("score") is None or s["score"] >= 0.93 or s.get("final")): continue
        n = s.get("try", 0) + 1
        if n >= len(SEEDS): seed = max(s["all"], key=lambda k: s["all"][k]); s["final"] = True      # none was perfect: the best one again
        else: seed = SEEDS[n]
        if os.path.exists(RAW + "_stop"): print("stopped by raw/_stop"); return
        form = {"text": l["t"], "language": "en", "ref_text": REF_TEXT, "seed": seed, "num_step": 32, "speed": MOOD[l["m"]]["speed"]}
        files = {k: (None, str(v)) for k, v in form.items()}
        files["ref_audio"] = ("krogh.flac", ref, "audio/flac")
        with Turn():
            guard.check(API)                                     # never remove this line, see guard.py
            t0 = time.time()
            r = requests.post(API + "/generate", files=files, timeout=600)
            if not r.ok: sys.exit(f"ERROR {l['id']} {r.status_code} {r.text[:200]}")
            mine = r.headers.get("x-audio-id")
            # The app keeps 200 takes and throws out the oldest: ours must never push out the owner's
            if not mine or not requests.delete(f"{API}/history/{mine}", timeout=30).ok: sys.exit("could not remove our own take, stopped")
            open(RAW + "_take.wav", "wb").write(r.content)
            y = trim(load(RAW + "_take.wav"))
            subprocess.run([FF, "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", RAW + l["id"] + ".flac"], input=y.astype(np.float32).tobytes(), check=True)
        s.update({"try": n, "seed": int(seed), "score": None}); state[l["id"]] = s; keep()
        print(f"{l['id']:14s} seed {seed} {time.time() - t0:4.0f}s  {len(y) / SR:4.1f}s {len(l['t']) * SR / len(y):4.1f} chars/s", flush=True)
        time.sleep(PAUSE)
    print("SPEAK done")

def listen(todo):
    """Transcribes takes that have not been heard yet. Run speak again afterwards for the ones that were wrong."""
    wrong = 0
    for l in todo:
        s = state.get(l["id"])
        if not s or s.get("score") is not None: continue
        if os.path.exists(RAW + "_stop"): print("stopped by raw/_stop"); return
        with Turn():
            y = load(RAW + l["id"] + ".flac", 16000); got = hear(y)
        pace = len(l["t"]) * 16000 / len(y)
        s["score"] = round(score(l["t"], got) - (0.1 if pace < 8 or pace > 24 else 0.0), 3); s["heard"] = got
        s.setdefault("all", {})[str(s["seed"])] = s["score"]; keep()
        if s["score"] < 0.93: wrong += 1; print("WRONG", l["id"], s["score"], "::", l["t"], "::", got, flush=True)
        time.sleep(1.0)
    print("LISTEN done, wrong:", wrong)

def loudness(y):
    """Mean level of the parts where he speaks, dB."""
    n = SR // 20; k = len(y) // n
    e = (y[:k * n].reshape(k, n) ** 2).mean(1)
    return 10 * np.log10(e[e > e.max() * 0.03].mean() + 1e-12)

CALM = 13.0                       # letters a second he may speak; 15 to 18 was far too fast for the player, 11.5 a little too slow

def slow(y, text):
    """Slower speech at the same pitch, and a breath between sentences."""
    rate = float(np.clip(CALM * len(y) / SR / len(text), 0.72, 1.0))
    if rate < 0.98:
        y = np.frombuffer(subprocess.run([FF, "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", f"atempo={rate:.3f}", "-f", "f32le", "-"],
            input=y.astype(np.float32).tobytes(), capture_output=True, check=True).stdout, np.float32).copy()
    n = SR // 50; k = len(y) // n
    e = np.sqrt((y[:k * n].reshape(k, n) ** 2).mean(1)); still = e < e.max() * 0.03
    out = []; at = 0; run = 0
    for i, q in enumerate(still):
        if q: run += 1; continue
        if run >= 7 and at < (i - run) * n:                      # 0.14 s of quiet is the end of a sentence
            mid = (i - run // 2) * n; out += [y[at:mid], np.zeros(int(SR * 0.19))]; at = mid
        run = 0
    return np.concatenate(out + [y[at:]])

def radio(todo):
    from scipy.signal import butter, sosfilt
    import soundfile as sf                                       # this ffmpeg has no vorbis encoder
    band = butter(4, [330, 3300], "band", fs=SR, output="sos"); hiss = butter(2, [700, 3600], "band", fs=SR, output="sos"); bite = butter(2, [1100, 2500], "band", fs=SR, output="sos")
    for l in todo:
        y = slow(load(RAW + l["id"] + ".flac"), l["t"])
        rng = np.random.default_rng(int(hashlib.md5(l["id"].encode()).hexdigest()[:8], 16))
        y = sosfilt(band, y); y = y + 0.5 * sosfilt(bite, y)
        y /= 10 ** (loudness(y) / 20)
        n = SR // 100                                            # leveller: quiet words up, shouts down
        e = np.sqrt(np.convolve(y ** 2, np.ones(4 * n) / (4 * n), "same") + 1e-4)
        y = np.tanh(y * np.clip((1.0 / e) ** 0.45, 0.5, 2.6) * 0.9)
        a, b = int(SR * 0.09), int(SR * 0.16)                    # key click before, squelch tail after
        out = np.concatenate([np.zeros(a), y, np.zeros(b)])
        noise = sosfilt(hiss, rng.standard_normal(len(out)))
        lvl = np.full(len(out), 0.030); lvl[:a // 2] = np.linspace(0.22, 0.03, a // 2)
        tail = np.concatenate([np.linspace(0.05, 0.30, b // 4), np.full(b // 2, 0.30), np.linspace(0.30, 0.0, b - b // 4 - b // 2)]); lvl[-b:] = tail
        out = out + noise * lvl
        f = SR // 250; out[:f] *= np.linspace(0, 1, f); out[-f:] *= np.linspace(1, 0, f)
        out *= 10 ** ((-19.0 - loudness(out)) / 20)
        peak = np.abs(out).max()
        if peak > 0.85: out = np.where(np.abs(out) > 0.6, np.sign(out) * (0.6 + 0.25 * np.tanh((np.abs(out) - 0.6) / 0.25)), out)
        sf.write(OGG + l["id"] + ".ogg", out.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print("radio", len(todo))

def check(todo):
    bad = 0; loud = []; total = 0.0
    for l in todo:
        p = OGG + l["id"] + ".ogg"
        if not os.path.exists(p): print("MISSING", l["id"]); bad += 1; continue
        y = load(p); y16 = load(p, 16000); sec = len(y) / SR; total += sec
        s = 1.0
        if "--quick" not in sys.argv:
            with Turn(): s = score(l["t"], hear(y16))
            time.sleep(0.5)
        n = SR // 20; k = len(y) // n; e = (y[:k * n].reshape(k, n) ** 2).mean(1); still = e < e.max() * 0.004
        gap = run = 0
        for q in still: run = run + 1 if q else 0; gap = max(gap, run)
        clip = int((np.abs(y) > 0.985).sum()); L = loudness(y); loud.append(L); pace = len(l["t"]) / sec
        why = [w for w, c in (("words %.2f" % s, s < 0.88), ("pace %.1f" % pace, pace < 6.5 or pace > 23), ("silence %.1fs" % (gap * 0.05), gap * 0.05 > 1.3), ("clipping %d" % clip, clip > 0), ("level %.1f" % L, abs(L + 19) > 1.5)) if c]
        if why: bad += 1; print("BAD", l["id"], ", ".join(why), "::", l["t"], "::", hear(y16), flush=True)
    print(f"CHECK files={len(todo)} bad={bad} minutes={total / 60:.1f} level={np.mean(loud):.1f} +- {np.std(loud):.1f} dB")

if __name__ == "__main__":
    ids = [a for a in sys.argv[2:] if not a.startswith("--")]
    {"speak": speak, "listen": listen, "radio": radio, "check": check}[sys.argv[1]]([l for l in lines if not ids or l["id"] in ids])
