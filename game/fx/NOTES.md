# Post effects and ray-traced light
- `postfx.tscn` / `postfx.gd`: finds the WorldEnvironment (group world_env), adds two effects behind the sky's in the same Compositor, reads Settings, sky and jet.
- `fx_gpu.gd`: base class (shaders, textures, passes, camera, resize, freeing). `fx_pre.gd` + `gpu/pre.comp`: just before the transparent pass, marks what is solid and what moves on its own.
- `fx_post.gd`: after the transparent pass, so water has its own depth. Order: rays, motion blur, bloom, sun and light shafts, compose.
- `lens.gdshader`: canvas layer -1 under the HUD: sun flare, corners, g effects, sound barrier flash, grain. Blending only, no copy of the picture.

## Ray-traced light (`gpu/trace.comp`, half size)
- Diffuse rays through the depth buffer: contact shade and bounced light within 260 m, blended over time, filtered twice (`smooth.comp`), laid on in `apply.comp`.
- Mirror rays through the terrain height map (seen points take the real picture), then sky. For the jet (a box around it) everywhere; for wet and polished ground near the base.
- Godot's SSR runs only low over the base (`_near_ground`), because it and the normal buffer cost 1 to 2 ms. SSAO and SSIL stay off: they need the same normal buffer, and our rays do the job for less.

## For other modules
Roughness under 0.35 gives clear mirrors, over 0.55 none. Metal: METALLIC 0.8 to 1 with roughness 0.2 to 0.4. Wet ground 0.05 to 0.15. Moving objects need normal MODEL_MATRIX motion or they blur wrongly.

## Tests
- `tour.tscn`: before/after sheets and GPU ms in the whole game, arguments at the top of `tour.gd`. `life.tscn`: menu, restart, resize, quality levels, module out and in.
- Test words: `-blur -bloom -rays -lens -light -full -mirror -heat`, `show1..3` = open share, bounce, mirror.
- `test.tscn`, `probe.gd`: older test range and engine buffer probe.

## State
Heat haze is off (HEAT_HAZE in postfx.gd): it has not been seen in a picture. Not checked: menu look, sound barrier flash, red-out, cost at quality 0, 1, 3 and in fullscreen.
