"""The app keeps 200 takes and deletes the oldest when there are more. On 30 Dec 2026 our first tests cost the owner 31 old takes.
Before every request: count the takes, stop at 190 or when they cannot be counted. The service lists only 50, so the sound files in
data/outputs are counted (read only); the list from the service must also answer and must not be larger."""
import os, re, sys
MOST = 190
OUTPUTS = os.path.expanduser("~") + "/Documents/HTML/VoiceStudio/data/outputs"

def count(api):
    import requests
    r = requests.get(api + "/history", timeout=30); r.raise_for_status()
    listed = len(r.json())
    files = sum(1 for f in os.listdir(OUTPUTS) if re.fullmatch(r"[0-9a-f]{8}\.wav", f))
    if listed == 0 or files < listed: raise RuntimeError(f"counts do not fit: {files} files, {listed} listed")
    return files

def check(api):
    try: n = count(api)
    except Exception as e: sys.exit(f"GUARD: cannot count the takes ({e}), stopped")
    if n >= MOST: sys.exit(f"GUARD: {n} takes in the app's history, stopped at {MOST}")
    return n
