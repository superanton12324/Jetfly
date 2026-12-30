# school/ : learning to fly from a man who should not be teaching it
**Alvar "Gasket" Krogh**, 41 years a crop duster in *Turnip*, a purple and white biplane. He answered an advert for somebody to spray the hangar,
took the wrong door, was handed a headset, and has been too proud to say so since. Everything is measured in potatoes, tractors and soup.
At war with the geese by the runway, led by **Margaret**, who took his sandwich in April. He swears in vegetables, shouts because Turnip had no silencer,
and goes quiet when he is moved. He calls every pupil Sprout. Soft spot: no pupil has ever stayed for lesson two, and he has not flown Turnip for six years.
Jokes that grow: Margaret (theft, talks, treaty, escort), the soup on the radio, Form 12 ("Did the pupil return? Yes / No"), the manual he holds upside down.

| | Lesson | The one thing | Where | Gold wants |
|-|-|-|-|-|
|1| Wake the Stove | engine, take-off | runway | straight run, no help |
|2| Look Where You Are Going | turning | north of the base | middle of each balloon, steady height |
|3| Big Stove, Little Stove | speed: fast, faster, slow | farmland | brisk climb, steady slow flight |
|4| Hedge Height | flying low along the river | Green River | under 60 m, no climbing out |
|5| The Other Way Up | roll and loop | above the base | straight loop, little height lost |
|6| Bring Back My Aeroplane | approach and landing | runway | soft, in the middle |
|7| Goose Season Is Closed | gun and flares | the plain | few rounds, no corks |
|8| Form 12 | everything, then somebody needs you | base and hills | calm hands; gives the paint "Prize Turnip" |

Marks are moored balloons shaped like turnips. Every step: he says it, the HUD shows the key for the device in use, the game waits, he sees what goes wrong.
Never stuck: help after a while, then stronger help, hold T (left stick) to skip any time; after four failures at the same place he does the step himself. Nobody at the controls for 80 s: the game pauses.
A crash puts you back at the step's start in under three seconds. R does the same; Restart in the pause menu starts the lesson again.
Gold needs a flight without a crash. Skipping half the steps or more gives "Attended", not a pass. All lessons are open from the start.

## Voice: read before running voice/build.py
`build.py speak` must NEVER run without the guard in `voice/guard.py`. VoiceStudio keeps 200 takes and deletes the oldest beyond that; the first tests cost the owner 31 old takes, for good.
The guard counts the takes before every request and stops at 190 or when it cannot count. The script removes only takes whose id came back from its own request, and stops if that fails.
Start it as `nice -n 15 $PY school/voice/build.py speak`: one line at a time, 9 s rest, same lock as tools/gd. Clean stop: create `voice/raw/_stop` (never kill it in the middle of a request, that leaves our take in the app).

## Files
`school.gd` runs a lesson (challenge mode, ids `school_1`..`school_8`), `lessons.gd` the lessons as data, `goals.gd` when a step is done, `coach.gd` typical mistakes, `radio.gd` what he says and when,
`shooting.gd` range and corked rockets, `turnip.gd` biplane and geese, `props.gd` meshes, `hud.gd` subtitles and keys, `ui/` pages and emblem, `save.gd` `user://school.cfg`, `lines.json` all lines.
In a lesson's `say`, a line with `*` is a story: it waits until all instructions have been said.

## Tests (tools/gd script res://school/test/...)
`parse.gd`; `pupils.gd -- [--who=good,clumsy,idle] [--lesson=n] [--talk]` flies every lesson; `river.gd` clearance in lesson 4; `taxi.gd` steering on the ground;
`pages.gd` menu by keyboard and gamepad; `cost.tscn` (perf) what it costs; `life.gd -- --test --mode=menu --only=jet,challenges,hud,menu,audio,explore,school` restart, crash, pause, card, menu. `look.tscn` (run) sets up pictures. Tests must set the paths of SchoolSave AND ExploreSave.

## Handover (30 December, stopped half way on request)
**Done and in the game:** the 8 old lessons, checked with the default steering (`arcade`). Hooks for the combat school in shared files (list below). No new lesson is in the menu, no new line in `lines.json`, no recording made.
**Written, parses, never run in play:** `range.gd` (weapons, targets, corked rockets for combat lessons; extends challenges/rules/combat.gd), `foe.gd` (13 targets), `junk.gd` (their models, nobody has looked at them yet), `fireworks.gd`, `tricks.gd` (lent smoke and horn). Nothing loads them, `range.gd` calls functions `school.gd` does not have yet.
**Designed only:** `plan/lessons_plan.txt` (7 combat lessons, lessons 9 to 12, new goal kinds, grading) and `plan/lines_plan.txt` (all new lines, first draft). The game does not read `plan/`.

### What is left, in this order
1. `school.gd`: make a `range.gd` node per combat lesson (`c.stage` = new Node3D under the challenges node, `info().rule = range`, `range.g = info()`, `range.c = {"speed": 200}`, `range.school = self`, `prepare()`); on each step `begin_step`, each tick `step_all`, each frame `frame`, on leaving `clear_step` and rule = null. challenges.gd `begin()` already leaves `school_` ids alone. Add the functions listed at the end of lessons_plan.txt.
2. `goals.gd`, `coach.gd`, `hud.gd`: the new kinds. `lessons.gd`: `list(combat)`, `is_combat(id)`, `find` and `index` for both schools; put the lessons in one by one, each only when its pupil test passes. Ids school_1 to school_8 keep their meaning; school_9 is flown between 3 and 4.
3. school_12 needs the airliner: exception in fleet/fleet.gd `allowed()` and `flown()`. school_11 sets time and weather with save=false and puts them back. ui/hud/hud.gd `_landing` shows the landing guide only for school_6 and school_8: add 11, 12, c7.
4. Menu: "Combat School" beside "Flight School", one page script for both, progress, minutes, what you learn, "recommended next"; pause text and card. Then `test/pages.gd`, `test/life.gd`, `ui/menu/test/tour.gd` and playtest count menu steps and must be changed.
5. main/warmup.gd: explosion, combat/missiles.gd, the paint shader on junk meshes, fireworks. Check with playtest/hitch (limit 120 ms).
6. Pupils for all lessons, pictures of every lesson, cost, all 16 courses.
7. Voice last. Lines into `lines.json`, open VoiceStudio (port 3900), then from `game/`, with `PY=~/Documents/HTML/VoiceStudio/project/.venv/bin/python`: `nice -n 15 $PY school/voice/build.py speak`, then `listen`, `check`, `speak` again for the wrong ones, `radio`, and `tools/gd import`. Takes in the app before this work: 169; the guard stops at 190, and there are about 150 new lines, so watch that every take is removed again.

### Every control and the lesson that teaches it (plan = not built)
| Action | Lesson | | Action | Lesson |
|-|-|-|-|-|
| turn_left, turn_right | 2 | | camera_next | plan 9 |
| pitch_up, pitch_down | 1, 3, 4 | | look_back | plan 9, c6 |
| roll_left, roll_right | 5 | | free_look | plan 9 |
| yaw_left, yaw_right (nose wheel) | plan 12 | | fire | 7, plan c1, c2 |
| throttle_up | 1, 3 | | missile | plan c3 (missile), c4 (bomb) |
| throttle_down | 3, 6 | | weapon_next | plan c3, c4 (horn in 10) |
| afterburner | 3 | | flare | 7, plan c5 (smoke in 10) |
| brake | 6, plan 3 (in the air) | | restart | plan 10 |
| gear | 1, 6 (automatic), plan 12 by hand | | pause | plan 10 |
| flaps | plan 12 | | H (photo, not in controls.gd) | plan 9 |
Also planned: round map 9, radio call and logbook 10, night and storm 11, changing aircraft 12. There is no autopilot and no replay.

### Changed outside game/school
`challenges/rules/combat.gd` (tick split into `_fight`, `_steer`, `_cleared`, `_shot_down`, `_going`, `_bomb_fell`; gamepad LB = next weapon, RB = flares), `challenges/challenges.gd` (`gunner`; `begin()` leaves school ids alone), `audio/audio.gd` (gun sound from `gunner`), `flight/pilot.gd` (rudder weaker with speed on the ground), `flight/controls.gd` (two gamepad texts), `ui/hud/guide.gd` (arrow to enemies without a name tag), `ui/hud/combat.gd` (`heading`, `left_text`).

### Known faults
* On the ground, turn key or full rudder held for 12 s at a third of the throttle, or both together for 2 s, still tips the jet over at 31 to 39 m/s (`test/taxi.gd`). It did so before too; half rudder is cured. Not at full throttle.
* The controls list says the mouse wheel changes speed; with the default steering it does nothing.
* Starting Combat from the menu gave one frame of 143 ms at the change (hitch.gd); the start of school_7 gave none.

### Tested at this point
Headless: `parse.gd`, `pupils.gd` (8 lessons, good, clumsy, idle), `life.gd`, `pages.gd`, challenges `combat_test.gd`, `lifecycle.gd` (16 challenges), `validate.gd` (11 flown courses; courses.json untouched): 0 problems.
In a window: menu, then Combat, and menu, then school_7, 32 s each with nobody flying: no script errors.
Not tested: gun sound in lesson 7 by ear, LB and RB with a real gamepad, the new arrow and texts in the combat HUD by eye.
