# Brasswick, the big city (game/city)
State 31 Dec 2026 (1.3.0): complete and in the game (main/main.gd WORLD_MODULES). Read this first when you take over.

## Where
Long island x -5700..-3670, z 10470..14470, rivers on both sides, "Eastbank" x -2912..-1050, "Northside" z 10062..10140, airport on the south shore. Ground is flat at 6.0 (`CityField.LEVEL`), streets drawn at 6.05.
Avenues x = -5612 + 232k (k 0..8), streets z = 10560 + 80j (j 0..48); Eastbank x = -2834 + 232k, z = 11200 + 80j. All numbers: build/plan.py. `field.gd` (class CityField) tells the rest of the game: paved(), over(), named(), inside(), to_threshold(), the runway.
Airport: runway 09/27, middle (-1650, 6, 14600), 2600 x 45 m, taxiway z 14478, apron north of it, ten parked Marmalades (data/liner.res).

## Build (P = /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13)
1. `$P city/build/land.py` shapes the world maps from the backups in world/base/city_before/ (rerunnable, that folder is not in git), then `$P water/find_shore.py`, `tools/gd script res://world/keep_places.gd`, `tools/gd run res://settlements/bake.tscn`. Only needed when the ground changes.
2. `city/test/rebuild.sh` = build/bake.py (houses, streets, bridges; runs shore.py, life.py, write.py) + bake.gd -> data/*.res, *.bin. About 15 s. Adverts: `tools/gd run -s res://city/build/signs.gd`.
Files: kit.py mesh kit, styles.py facade styles, towers.py (27) + low.py (25+) designs, props.py small models, bridges.py.
After a change of the look of the city on the menu map raise VERSION in ui/menu/map_bake.gd.

Suburbs: build/suburb.py (called by land.py) plans streets up the hills east of Eastbank and north of Northside and about 1190 lots along them. They go into world/maps/land.json as town "brasswick" and settlements/ builds them in the style of Kingsford. land.py makes the hills there gentler, takes wood and fields away and lets streams follow the new ground.

## How it is drawn (city.gd)
- Windows (facade.gdshader): the seed of a house chooses its rhythm (even, pairs, wide and narrow, threes), blank corners, arches, frames, a lower top floor and taller second floor. Curtains, blinds, cooling boxes and bricked-up windows differ from window to window. Glass towers: panes tilt and differ in tone, floors of machines have louvres. Style numbers in styles.py are only the start.
- Row houses have a narrower back wing, chimneys, skylights, some roof gardens (low.py house(), roof things).
- To find faulty pixels: just before the last ALBEDO guard set `glow` to a loud colour when `!(dot(ALBEDO, vec3(1.0)) >= 0.0)` and ALBEDO to black, then look from several places. Faults found so: exp() of a negative room depth, coverage above 1, reflection above 1.
- Facade masses of all 12600 houses in 2048 m cells, always drawn: they are the far skyline, about 20 draw calls. Windows, rooms, shops, night lights come from facade.gdshader (interior mapping within 420 m).
- Details (ledges, parapets) 512 m cells to 1150 m, painted parts to 2200 m, small models and cars as MultiMeshes. Traffic moves in the vertex shader with a 48 s light cycle (traffic.gdshaderinc). Glow cards and head lights are hidden by day.
- Own sun shadow from a height picture (sun.gd, sun.glsl), only computed while the sun moves.
- life.gd: boats with wakes, three helicopters, airship, steam, airport lamps, parked airliners; all have collision.
- Lamps and rooms go on by `lamps_on()` in city.gdshaderinc, before g_night does.
- Water around the city is dark grey-green: water_kind() in water/water_common.gdshaderinc.
- Test flag: `--cityskip=mass,ground,props,solid,trees,life,shadow` or a kind with `!`, like `--cityskip=car!,far!`.

## Tests
- `tools/gd script res://city/test/land.gd` landings and take-offs with all aircraft (960), and what of the courses is near the city.
- `city/test/play.sh runs|crash|landing|fast|again [--planes=light] [--lines=avenue]` the real game. NOT `--only`, that is a module filter of main.gd. Frames of about 200 ms there are the test saving a picture.
- `city/test/perf.sh` cost at five places with and without the city. `city/test/shot.sh res://city/test/views.txt NAME` pictures.
- `tools/gd script res://city/test/same_bake.gd` settlements unchanged.

## Things learnt
- Speed must be compared with an older copy measured at the same time: on battery the Mac gave 21 ms where it gave 14 ms before, with old and new alike.
- The flight model puts a sloping plane under the jet; at a quay with 50 m of water beside it that plane reached up to the wheels. In the city it is flat now (flight_model.gd, CityField.over).
- Coming in too low over the water ended in the sea wall: CityField.to_threshold holds the simple flying mode above it.

## Ten good spots for stunts, secrets and challenge gates (x, y, z)
1. The Gate House, a tower with a passage over an avenue: (-4684, 48, 13340), 42 m wide, fly north or south, flown at 195 m/s.
2. The Promise, bronze ring on its islet: (-5790, 68, 14080), inner radius 37 m, fly north or south.
3. Under Ash Strait Bridge (suspension): (-6200, 25, 11520), deck at 44 to 50, towers x -6610 and -5790.
4. Under Tollkeepers Bridge: (-3190, 22, 13520), deck 38 to 43, towers x -3530 and -3080.
5. Under Ironmonger Bridge: (-3190, 20, 12320), deck 40, piers x -3560, -3310, -3050.
6. Halfmoon Bridge: under it (-3190, 20, 11040) or between deck (38) and arch (118): (-3302, 75, 11040). Hangers there: only a gate for knife flight along it, not across.
7. Signal Square, adverts on all sides: (-4900, 40, 12970).
8. Lantern Way, the diagonal: from (-4880, 60, 13034) to (-5148, 60, 12560), then out over the park.
9. Tanners Park stadium, dive in and out: (-2200, 30, 11560), rim about 35 m high.
10. Lift bridge in the north: (-4684, 60, 10325); docks with cranes: (-2938, 28, 13850), booms at 45 m; heliport on the pier (-3645, 5, 12735).
Good secrets: roof of The Plumb Line (-4568, 458, 12600), Tallow Tower (-4568, 390, 13000), lakes of Orchard Common.
Moving boats cross spots 3 to 5: keep gates above 20 m.
Flown by the test with the light fighter: 1 to 5, the way under 6, 8. Not flown yet: the gate between deck and arch of 6, 7, 9, 10.

## Handover 30 Dec 2026, 14:50: state, what is left, faults
Clean end: data/* is newer than every build script, settlements/baked.bin was baked from the present maps, nothing is half edited, nothing is committed.
Last results on these files: 16 courses 48 of 48 flights, playtest/land 360 of 360, city landings 960 of 960, stunts all flown and secrets proof all ok (both before the last change of the spawn place), fleet/test/fly_all failed=0.
GPU ms with / without the city at 1600x900: street 13.2 / 11.4, over the towers 13.9 / 12.9 (night 14.2, just over the budget), park 11.6 / 10.9, skyline 8.5 km away 12.5 / 12.0, base 11.7 / 11.7. Video memory 2663 / 2471 MB (budget about 2600).
Backups of the maps from before the city: game/world/base/city_before/ (ignored by git, exists only on this Mac; land.py needs it, do not delete). Raw bake: game/world/base/city_raw/, made again by rebuild.sh.
Proof that the maps outside are untouched: `$P city/test/same_maps.py` (run in game/). Outside the site 0 points of height, water, aux, biome and land maps differ; only the shore distance (1765 points, close to the site) and the openness of the sea for waves (5051 points of 512 x 512) do.

Left, most important first:
1. Listen to amb_city in the game: it is built, imported and wired in audio/audio.gd, but nobody has heard it.
2. Freezes: two single frames of 446 and 1042 ms in the line "promise" without new programs; 6 later passes were clean. The Mac had almost no free memory then. Look again on a rested Mac (`play.sh runs --lines=promise --nopics`).
3. Night above the towers 14.2 ms and 60 MB too much video memory.
4. One landing to the west at night by the light fighter flew past and turned away; at least 5 repeats were fine. Cause not known.
5. Towers throw no long shadow on the park and the land beyond about 900 m.
6. Looked at only once or not at all: storm close to the streets, dawn, low quality setting, city sights in the other cameras.
7. Stunts, secrets and gates at the ten spots above.
Faults seen that are not from code of the city, not repaired: camera_rig.gd:141 "axis must be normalized" after a crash; a multimesh_set_buffer error once from ui/hud/pen.gd:70 (not checked whether it also comes without the city).
