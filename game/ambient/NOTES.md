# ambient/ - life and air near the ground
`ambient.gd` runs everything (`off` for measuring, `cpu_ms`). No other module needs to call it.
- `plumes.gd`: chimney, factory and field fire smoke, snow off ridges (`smoke.gdshader`, strips); dust devils, peak caps (`plume.gdshader`). Places come from `spots.bin`: run `tools/gd run res://ambient/bake.tscn` again when settlements or heights change.
- `flocks.gd` + `flock.gdshader`: 7 bird groups, 3 herds, placed ahead of the camera, flee from the jet. Quality sets how many.
- `near_air.gd`: `motes.gdshader` (pollen, leaves, sand, snow) and `drift.gdshader` (sand and snow over the ground), by biome.
- `wash.gd`: lingering dust and tree-top leaves after a low pass. The short burst is vfx/jet_vfx.gd, spray is water/wake.gd.
- `air_traffic.gd` + `contrail.gdshader`: airliner with trail (weather 0, 1), three paragliders by the alp lake.

## Motion vectors
The picture goes through MetalFX temporal. Opaque things moved only by shader uniforms get no motion vectors and are wiped out in front of a still background. So flocks and motes keep their clocks in the node basis, which the engine also knows for the last frame. Do the same for anything new. See-through things write none; make them large or bright enough.
Wind paths are added up in script (`_way`), never wind * time, or a weather change makes them race.

## Tests (none of them saves settings)
`test/zoo.tscn [-- --flee]` species; `test/pass.tscn [-- --pick=crow]` low passes; `test/still.tscn [-- --pick=liner,fire]` still camera; `test/life.tscn` real game through weathers, qualities, night, pause, restart, menu, with script time. Views: `tools/views/ambient_life.txt`, `ambient_air.txt`.

## Measured
GPU (3 runs, two samples each): noon 0.06-0.11, town 0.13-0.19, desert 0.06-0.09, ridge 0.10-0.20, fields 0.09-0.12, autumn 0.04-0.15 ms. Script about 0.05 ms on average, 0.32 ms at most.
## Weak
Animals are simple shapes. Birds are small from the cockpit. Pollen is only just visible. Field fire smoke is lumpy from close by.
