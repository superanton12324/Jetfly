# Sound
`audio.tscn` + `audio.gd` (one director, no other scripts). All sounds are synthesised by numpy; nothing is recorded or downloaded.
- Loops (table LOOPS) get a target gain and pitch each frame from JetState and the camera (`_engine`, `_air`, `_parts`, `_cockpit`, `_world`).
- Cameras chase/close/wing/cockpit fly along. Any other camera hears the jet as it was when the sound left it (`_arrived`): this gives
  delay, Doppler, silence before a supersonic jet and the boom. The boom starts when many moments arrive at once.
- One-shots: `sfx(name, dB, pitch, delay, bus)`, 14 voices. Menu: group "ui_sound", `play_ui("hover"|"click"|"back"|"start"|"medal")`.
- Challenges: signals of group "challenge_info", `exposure` (radar ticks, lock tone), `rule.gun.firing` and `rule.hits`.
- Sky: signal `lightning` gives thunder after distance/340 s. Waterfalls: water/falls.json and audio/falls.json.
- Buses: Master (limiter) < Engine < JetOut; Effects < Air, World; Music; UI. Volumes follow Settings vol_* (v^1.7 plus a trim in `_volumes`).
- Balance: change the factors in the `_want(...)` lines, the trims in `_volumes`, MUSIC and UI_GAIN.
## Rebuild (python = Blender's python3.13, in audio/synth)
`build.py [engine|fx|world|name ...]` wav; `music.py [menu roam challenge]` then `tools/gd blender -P audio/synth/encode.py` ogg;
`falls.py` after map changes; then `tools/gd import`.
## Check
`tools/gd run res://audio/test/mix_test.tscn --headless -- --part=0..2` records the live mix of about 30 situations without a loudspeaker;
`tools/gd run res://audio/test/life.tscn --headless -- --only=audio,jet,challenges` walks through all modes and prints what plays;
`analyse.py files... --out=name` prints levels, bands and loop seams and draws spectrograms to shots/audio_<name>.png.
`synth/check_music.py` prints pitch classes, loudness over time and the seam of a decoded ogg.
## Weak
- Nobody has listened to it. Balance is set by loudness numbers only.
- Not seen in a live run: canopy, thunder, touchdown with the real jet, volume sliders, the pages of the real menu.
- All wav and ogg files together are 54 MB; the imported ones are about a fifth of the wav size.
- The canopy and the parked, silent engine have no state in JetState yet: rpm 0 sounds as idle.
- `prop_engine`, `prop_wash`, `fan_buzz`: propeller aircraft and airliner, mixed in audio.gd `_engine()` by `craft.sound`.
