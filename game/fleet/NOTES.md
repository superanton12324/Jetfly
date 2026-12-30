# Fleet: five aircraft to fly
`fleet.gd` (list, numbers, who may fly what) and `plane.gd` (all values, defaults = light fighter, which flies exactly as before) are read by
flight_model.gd (`k`), jet.gd (`craft`), camera_rig.gd, jet_vfx.gd, audio.gd, gun.gd, combat.gd, hud.gd. `Settings "aircraft"` = the choice.
- Light fighter: jet/ (JetVisual). The others: `PlaneVisual` with `id`, reads `models/<id>.glb`, `data/<id>.json` (moving parts, places), `textures/<id>_*`.
- Change: `Game.jet.set_aircraft(id)`, in flight `change_to(id)`. Page: ui/menu/aircraft_screen.gd, hangar: ui/menu/stage.gd, files in the background: loader.gd.
- Medal challenges and lessons: light fighter only (`Fleet.allowed`). Combat: every armed one. Start speeds are scaled in jet.reset.
## Build
`fleet/build/make.sh <id> [draft]` = Blender (airlib, paintlib, common + <id>.py) and import, about 1 min.
Written in game axes (-Z nose, +Y up), stations in metres from the nose, `Z(st)`.
## Test
- `tools/gd script res://fleet/test/fly_all.gd -- --plane=<id>`: flight model only: take-off, speed, turns, hands off, 360 sloppy landings with simple steering, 8 with realistic. One aircraft at a time, about 1 min.
- `RES=960x540 tools/gd run res://fleet/test/game.tscn -- --shot=x --wait=100000 --quit=145 --mode=menu --do=<part> --planes=...`: the whole game. Parts: menu, player
  (keys: choose, start, change from pause, longest frame), choose (mouse, gamepad), fly, land, swap (memory, crash, restart), modes, combat, close (pictures), cockpit, livery. Pictures: shots/fg_*.
- Add `--loading` when looking for freezes. Tests skip the loading screen and with it main/warmup.gd, so without it programs are compiled in the menu and the result says nothing about a player.
- `livery` and `saved.gd` write in user://: only with `HOME=<empty folder>`.
- `fleet/test/shot.sh <id> <name> --jcam=..`: picture stand. `--aircraft=<id>` works with every scene.
## Parked aircraft
`Mats.skin(id, true)` uses the small pictures without bumps. Nothing uses it yet.
## Left
- The menu shows metres for turn and climb, also when knots and feet are chosen.
- Cabin windows of the airliner do not glow at night. The HUD map and the airliner's route on its screens are for show.
- playtest/play flight and turn fail, as they did in 1.0.1: they hold S to lift the nose, which is the brake in the simple steering.
