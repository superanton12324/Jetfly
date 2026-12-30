"""Music wav (scratch folder) -> audio/music/*.ogg:  tools/gd blender -P audio/synth/encode.py -- [quality kbit]"""
import aud, os, sys
SRC = "/private/tmp/claude-501/s/606012889289/scratchpad/agents/audio/music"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "music")
for n in ("menu", "roam", "challenge"):
    p = os.path.join(SRC, n + ".wav")
    if os.path.exists(p):
        aud.Sound(p).write(os.path.join(OUT, n + ".ogg"), 48000, aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 192000, 4096)
        print("wrote", n)
