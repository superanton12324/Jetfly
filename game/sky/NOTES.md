# Sky: how it is built
- `sky.gd` hour, sun path, weather, light, exposure, lightning. `snap()` jumps to the settings at once, `cpu_ms` is its own cost.
- `sky_gpu.gd` compositor effect before the transparent pass. Order: air tables (only on change), cloud field work (a few slices per frame),
  sky map strip, haze volume 112x64x48, cloud march at half size, blend with last frame, composite.
- `meter.gd` compositor effect after the transparent pass; feeds the exposure.
- `gpu/*.comp` are read as text and compiled at start. An export preset must include `*.comp`.
- Cloud field: one 24.6 km tile in three volumes: shape 512x512x64, skip map 128x128x16, light depth 256x256x32. Two sets, for weather changes.
  Shapes are in `gpu/field.comp`, light and fine detail in `gpu/clouds.comp`, weather numbers in the WEATHER table in `sky.gd`.
- Nothing is baked to files; all is made at start.
- Test: `tools/gd run res://sky/test/tour.tscn -- --only=sky,terrain --sheet=shots/sky_x.png --views="x,+y,z>x,+y,z@hour,weather/..."`, with `--cost` or `--fly=250`.
- `g_veil_far` is a 3D sampler: it must always hold a 3D texture. sky.gd sets an empty one in `_init` and the real one when the GPU work is ready.

## Weak or not done
- GPU cost only roughly measured (about 0.7 to 1 ms at 1600x900 over terrain alone, other jobs running); quality levels never compared.
- Close clouds look soft and evenly white when lit from behind the camera. Fine detail: `carve()` in clouds.comp.
- Not checked: a jet in front of clouds, live weather change (6 s blend), lightning, shadow splits on the jet and buildings, restart and menu.
- SDFGI and SSIL not tried. The exposure does not follow the cockpit specially. Overcast sky is rather even.
- From 12 km the edge of the sea plane shows below the horizon haze.
## Session 3
- `wind` is public. `CLOCK` in sky.gd bends the hours, so 8 and 17 have a low warm sun and 20 is dusk. AgX contrast 1.4, weaker noon, brighter moon.
- Storm: the sky under closed clouds takes the end colour of the haze volume (`closed_sky`, `haze_end` in common.comp), no white band. Ground and sea beyond 18 km dissolve in the horizon; `veil()` does the same, keep both alike. `g_sky_a.x` is now 1 to 2.
- `swap_fields` and `_resize` were made safer for live changes, by reading only. Still never run: live weather change, lightning, live quality change, restart.
## Session 4 (ambient)
- Cirrus: `gpu/cirrus.comp` makes one 65 km tile at start (heads with tails traced along a smooth wind). Straight stretched noise (as in material-maker) was tried first and looked worse.
- Cumulus: flat feet, turrets, small young heaps, darker bases, more shade (`field.comp`, `clouds.comp`). Weather 0 now has a few.
- Air: `floor.comp` also maps fog places, desert dust and damp air; `haze.comp` uses them for lake fog, jungle mist, sand haze, sea haze, rain curtains and showers. New uniform `P.more` (morning fog, showers, wind).
- Storm: `gap_grey` and `closed_sky` hide the bright band at the horizon. Light under closed clouds is nearly grey.
- Colour: AgX contrast 1.28, saturation 1.22, part of the fill light from the sunlit ground, stronger fill at low sun.
- `wind` is public (Vector2); `_v.wind` still works.
- Rain curtains start 1.2 km away. Storm and low sun get more exposure and sky light (`_expose`, `ambient_light_energy` in `_update`): the light meter follows the sky, so shaded ground needs the lift. Both end at 34-40 degrees of sun height.
- Morning (`early` in sky.gd): valley and lake fog, jungle mist only where the ground is below about 280 m (higher up it showed bands from the haze slices), a low dust layer over the desert. Noon has none of it.
- Heaps have a firm core (`field.comp`, `m`), or thin rims fall apart into crumbs that look like popcorn from above.
- `snap()` redoes unfinished cloud fields.
- Measured (sky and terrain, 3 runs each, before session 4 / now): noon 8.23 / 8.26 ms, cumulus 7.81 / 7.82, storm 9.57 / 9.59. Script about 0.07 ms, with a rare single frame of 1-3 ms (cause not looked for).
- Weak: cloud sides are steep seen from the same height; storm is flat and curtains hardly show; a weather change takes over 3 s, so quick switches still show the old weather. tools/views/look.txt was not compared with photographs.
