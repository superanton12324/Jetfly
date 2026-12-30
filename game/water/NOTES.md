# Water
- `water.gd`: sea (nested grids round the camera, 13 levels), lakes (mesh from water.bin), rivers (ribbons from layout.json, cut where they reach open sea), falls, streams, rocks, wake, spindrift. `wave_height(x, z)` gives the long waves for floating things, read back from the GPU and a few frames old.
- `ocean_fft.gd` + `ocean_*.glsl`: 3 cascades of 256 x 256 waves (tiles 1024, 149, 17 m). `_set_sea(wind)` sets fetch, swell, energy and breaking limit. LEN stands in both ocean_fft.gd and water_common.gdshaderinc.
- `water_common.gdshaderinc`: light, water colour per landscape, terrain ray. `water_surface.gdshaderinc`: `shade_water` (refraction, absorption, traced reflection, glitter, foam, haze).
- `sea.gdshader`: waves, breakers, run-up on the beach, surf on rock, river mouths, reefs and weed. `inland.gdshader`: lakes. `river.gdshader`: made-up bed with bars, pools, riffles and standing waves; colours are the tables in water.gd (`river_kind`).
- `streams.gd`: World.land.streams in 1 km cells, made on worker threads out to 5.2 km, levels follow the file at start. `drains.gd`: culverts, outfalls, plumes, settling tanks.
- `rocks.gd`: boulders where a river falls more than 2.8 %. `mist.gdshader` holds the rainbow, 42 degrees round the point opposite the sun.

## After a change of the world
1. `find_falls.py` picks the lips in falls.json. 2. `find_shore.py` bakes tex/shore.bin (distance to the shore) and tex/open.bin (how open the sea is).

## Transparent pass and depth
The surface is drawn in the transparent pass and writes depth: later effects see the water, earlier ones the sea floor. Haze comes from `veil()`.
Far surfaces, streams and plumes are pulled towards the eye, so coarse far terrain does not cover them. wave_time wraps at 3600 s: periods must divide it.

## Cost (GPU ms, `test/cost2.txt`, 1600x900, scale 0.67, quality 2, rays high)
Sea at 50 m 2.8, storm 3.0, beach 3.1, lagoon from 1200 m 2.5, mirror lake 2.4, river 1.0. Before session 4: 2.1-2.5 at worst.

## Tests
`test/sheet.tscn --views=<file>` pictures, `--cost=Water` cost, `--water_info` wave heights and places. `test/cycle.tscn` roam, restart, pause, menu. `test/bow.tscn` prints cameras that see a rainbow. After a change of weather wait 110 frames or more.

## Weak
- River foam up close is spotty; the falls follow the rock and never fall free. Storm waves in sheltered bays are moderate.
- Water level for physics is flat: storm crests of 8 m are not in World.surface_at. Trees can stand in a settling tank.
