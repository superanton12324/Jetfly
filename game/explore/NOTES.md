# explore/ : things worth finding
Story (light, told in postcards): **the Lantern Post**, a one-plane air mail line. Its pilot, Mina Tarp, flew the yellow *Dandelion*
between all regions until a storm scattered her last mail bag. Eighteen stops, eighteen letters never delivered. The places they were meant for are still odd.
Each find gives one letter: a joke, and a pointer to the next place. When enough are found she answers herself.

First 5 minutes: right after take-off a big yellow concrete arrow lies in the grass north of the runway (stop zero). It points to the next stop,
and every stop has such an arrow, with a lamp at night. Stunts name themselves the first time you do one by accident. A radio invites you to an event.
After an hour: some regions done, a chain of stunts through the canyon, the horn, coloured smoke, two or three liveries, and hints that need night, storm,
a certain hour, height, a radio beacon or flying upside down.
Pull to every region: two or three secrets and at least one stunt each. The last secret needs twelve letters and a night.
Rules: nothing here blocks or slows the jet. Solid things are few and marked by light. Free roam only.

## Files
- `catalog.gd` every text and number: 21 secrets, 24 stunts, 4 events, 20 rewards. `sites.json` places, written by `place.gd` (the three in Brasswick by hand: put them back if you run it) (rules: roads, lots, trees, landmarks, 160 m from courses).
- `explore.gd` director and mode changes. `secrets.gd` builds and moves the places, `check()` finds them. `stunts.gd` gates and chains. `events.gd` one event at a time (first after 100 s, then every 150-260 s) and the goose escort.
- `rewards.gd` paint (material overrides on the player's jet only), smoke, rings, confetti. `hud.gd` messages. `ui/` logbook page. `save.gd` progress.
- `shape.gd` mesh kit, `shaders/`, `synth/build.py` makes `wav/`. Colour alpha up to 0.5 = glow at night, 1 = none.
- Progress: `user://explore.cfg`. With Shot.active or `--test`: `user://test_explore.cfg`.
- Keys in free roam: 3 or D-pad up = smoke, 2 or left stick press = horn (weapon keys, which do nothing there).

## Tests
- `test/proof.tscn` every secret found, and only under its conditions; every event completed from 3 places; script cost.
- `test/fly_stunts.gd` all stunts flown with the real flight model and a jet-sized box. `test/life.tscn --tour=play` whole game. `test/book.tscn --tour=book,paused` logbook with keys and gamepad.
- `test/sheets.sh name view,view` pictures (views from `test/views.gd`). First line of each file has the command.
- In tests always `Settings.set_value(key, v, false)`: without false it writes the player's settings.cfg.

## Hooks in other modules
main/main.gd (WORLD_MODULES), ui/menu.gd (page, `--screen`, A and B for ui_accept/ui_cancel), ui/menu/main_screen.gd and pause_screen.gd (item), ui/hud/map.gd (found marks), ui/menu/test/tour.gd (step counts).

## Weak
- Scarecrow match at night costs 0.4 ms GPU at 80 m (its lamp), 0.1 ms or less from 550 m. Places have no collision: the jet flies through them.
- Stunts proven with flight help on, not off. The volcano's rings can sit in cloud. Goose escort and Dandelion can pass through hills when you fly very low.

## Brasswick
Three secrets (duck, moon, suitcases) and seven stunts (gate_house, promise, ash_strait, toll, signal, lantern, stadium). Gates and streets are plain numbers in `stunts.gd`; if the city plan changes, run `test/fly_stunts.gd`: it loads the city's collision and flies them all.
