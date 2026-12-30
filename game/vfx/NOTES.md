# Effects: state and what is left
Scenes (no setup needed beyond what is listed):
- `jet_vfx.tscn`: child of the jet, `bind(state)`. flight/jet.gd already does this. Afterburner, nozzle glow and light, wing/root vapour, Mach cone, tip vortices, exhaust smoke, contrail above about 5.7 km, tyre smoke, dust and leaves on low passes. It sees `state.crashed` and plays the explosion itself; clears on `Game.mode_changed`, on un-crash and on jumps over 200 m.
- `explosion.tscn`: `explode(pos, on_water, velocity := ZERO)`, `clear()`, `auto_free`. Do not also call it from flight/.
- `ring_burst.tscn`: `play(radius)` or `burst(color, radius)`, frees itself. challenges/ring.gd already calls `play`.
- `target_hit.tscn`: place it, then `play(size)`: 1 = a round strikes, 3 = target falls. NOT hooked up yet: challenges/rules/targets.gd has its own `_puff`.
Not made here on purpose: spray on water (water/wake.gd), rain (sky), heat haze (fx).

How it works: `pool.gd` = particles computed in the shader from launch values (no simulation, exact at any speed); `ribbon.gd` = trails from stored world points; `shaders/` = the materials, light from `fx_light.gdshaderinc`.
Motion vectors: everything transparent writes none, so motion blur sees the background's motion there. Only the wreck pieces are opaque.

Rebuild textures (20-30 s per book):
  clang++ -O3 -ffast-math -std=c++20 vfx/bake/fluid.cpp -o <tmp>/fluid ; <tmp>/fluid explosion|puff|column|spray|noise|scorch <raw dir> 128
  tools/gd script vfx/bake/pack.gd -- <raw dir> [names, comma separated; noise is called noise3]
Test: `vfx/test/test.gd` (options at the top; `--batch=file` runs many cases, `--hide` hides the effects for timing).

Left, in order:
Measured (one run each, 1600x900, sky+terrain+jet model): vapour +0.6 ms GPU, afterburner +0.55 ms.
1. Timing of a close crash, dust, tyre smoke and the Mach cone; script time per frame. 2. Desert dust is separate balls and hardly shows from the chase camera: more, softer, flatter puffs. 3. Look at leaves, snow dust, cockpit view, contrail close up. 4. Check in the full game with fx motion blur on.
