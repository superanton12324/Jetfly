# Menu
`ui/menu.tscn` + `ui/menu.gd`: CanvasLayer that owns Esc/Start in every mode, the screen stack, fades, pause, results and the first-flight hint.
- `screen.gd` base page: build(), open(), layout(size), on_back(), on_step(). Pages: main, roam, challenges, settings, controls, pause, result.
- `widget.gd` base of all selectable things (one highlight for mouse, keys, gamepad). item, row, tabs, pin, challenge_row, control_row.
- `stage.gd` the 3D picture behind: jet at marker `HeroHangarJet` (looked for every 0.5 s; until found the runway), or a live view of a place. `shift` = middle of the free part of the screen. Camera moves in SHOTS, in jet space.
- `map.gdshader` relief map: whole world baked once to user://map_<hash>.jpg (`map_bake.gd`, new hash when the heights change; raise VERSION after a shader change), course crops drawn live (`map_view.gd`).
- `device_view.gd` drawings of keyboard, mouse, gamepad; texts come from flight/controls.gd.
- `hint.gd` first flight only; `user://menu.cfg` remembers it and the last choices.
- Look: `ui/shared/style.gd` (shared with the HUD).

## Test
`tools/gd run res://ui/menu/test/tour.tscn -- --shot=x --wait=100000 --quit=140 --mode=menu --only=terrain,jet,menu --tour=pages,play --name=a`
walks through all pages with key events and writes shots/menu_a_*.png. Single pages: `--mode=menu --screen=settings --tab=1`.
Tests (Shot.active) never save settings or choices.
Parts of the tour: pages, play, cuts (camera moves), light (hangar before and after a trip).

## Weak or left
- Jet and floor in the hangar sometimes look washed out (belly brighter than the top). Turning spot shadows off did not change it. Good: shots/menu_p_home.png, bad: shots/menu_s_k0.png.
- Not tried: a real gamepad, mouse clicks, real sound, full screen at 3024x1964, cost in ms.
- The settings preview shows the jet, not a scene chosen for each setting.

## Session 3, stopped half way
- All text is English. Combat has its own page (combat_screen.gd) and HUD layer (ui/hud/combat.gd). Look at both once: HUD tour cases lock, locked, away.
- Hangar light fixed: probes do not see the lamps (LAMP_LAYER in buildings.gd) and are taken again by moving 1 mm.
- Tour parts mouse, gamepad, sizes print CHECK lines. The first gamepad run failed on every button, cause not found.
- Not done: menu cost in ms, pages in other window sizes.
