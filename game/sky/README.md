# Sky, light and weather

**Haze and clouds are applied once, by a compositor pass that runs after the opaque pass and before the transparent pass.**
- Opaque materials (also alpha scissor/hash): do nothing. Do not add fog of any kind.
- Small transparent things near the camera (trails, flames, glass): do nothing.
- Large transparent surfaces (water, when it is drawn in the transparent pass): call `veil()` on the final colour, once.
- Godot's own fog stays off.

Shaders: `#include "res://core/world.gdshaderinc"` first, then `#include "res://sky/haze.gdshaderinc"`.

| Function | Use |
|---|---|
| `float cloud_shadow(vec3 world_pos)` | multiply the direct sun light with it, e.g. in `light()` or with your own sun visibility |
| `vec3 sky_color(vec3 dir)` | sky with clouds in any direction, no sun disc; for reflections and traced rays that miss |
| `vec4 haze(vec3 from, vec3 to)` | haze along a ray that is not a camera ray: `c = c * (1.0 - h.a) + h.rgb` |
| `vec3 veil(vec3 color, vec2 screen_uv, vec3 cam, vec3 world_pos)` | only for large transparent surfaces |

Globals: `g_sun_dir` points to the light that rules now (sun, at night the moon). `g_sun_color` is its colour times energy in Godot
light units: a white surface facing it gets exactly this radiance. `g_night`, `g_wetness` and `g_rain` go from 0 to 1.

Scene values are already pre-exposed: by day sunlit white is about 2.5, by night the moon gives about 0.1, and a lamp that should glow
needs an emission of 2 to 10 at any hour. Tonemapping (AgX) and automatic exposure are set here; `fx` adds effects but no exposure.

`Sky` node (group `sky`): signal `lightning(position: Vector3, strength: float)` for thunder.
`WorldEnvironment` is in group `world_env`; append to `compositor.compositor_effects` and keep the ones that are there.
