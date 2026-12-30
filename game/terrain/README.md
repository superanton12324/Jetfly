# Terrain

`terrain.tscn` draws the ground and publishes the light map `g_sun_vis` for everybody.

## Light: use this in your shaders
```glsl
#include "res://core/world.gdshaderinc"
#include "res://terrain/terrain_light.gdshaderinc"
varying vec2 v_light;
void vertex() { ... v_light = terrain_light(world_pos); }   // per vertex or per object is enough for small things
void fragment() { AO = v_light.y; ... }
void light() { DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * v_light.x * LIGHT_COLOR / PI; }
```
- `sun_visibility(vec3 world_pos)`: 1 lit, 0 behind a mountain, soft edges. Correct at any altitude, so clouds, jets and tree tops work too.
- `sky_visibility(vec3 world_pos)`: open sky, 0..1. Use as AO.
- The terrain does not cast into the shadow maps, so a normal lit material in a mountain's shadow stays sunlit unless you multiply by `v_light.x`.
- Without the terrain module both functions return about 1.
- Read `g_sun_vis` only through this include; its encoding may change.
- The map follows the brightest visible DirectionalLight3D, and is refreshed over a few frames when it turns.

## Paved areas on the base
Lay surfaces 3 to 10 cm above the ground at 40 m. Close to the camera the ground is exactly `World.height_at`. Farther away the
ground inside the base's flat rectangle sinks by 0.04 % of the distance (4 cm at 100 m, 2 m at 5 km), less than a pixel, so nothing flickers.

## Heights
The ground is `World.height_at` (bilinear) on slopes under about 20 degrees near the camera. Steeper ground is averaged over about 5 m so crests
are not jagged, and gets a few metres at most of rock relief on slopes over 35 degrees within 250 m. Far levels are averaged over their cell width.
Dense forest (aux.a) is raised by up to 11 m and changes from forest floor to tree crowns between 1.5 and 3 (3.5 for the height) km.
Past the world edge the ground is a flat sea floor at -70 m; the sea should go on out there at level 0.
