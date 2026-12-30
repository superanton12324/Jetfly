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
`build.py speak` must NEVER run without the guard in `voice/guard.py`. VoiceStudio keeps 200 takes and deletes the oldest beyond that, for good.
The guard counts the takes before every request and stops at 190 or when it cannot count. The script removes only takes whose id came back from its own request, and stops if that fails.
Start it as `nice -n 15 $PY school/voice/build.py speak`: one line at a time, 2 s rest, same lock as tools/gd. Clean stop: create `voice/raw/_stop` (never kill it in the middle of a request, that leaves our take in the app).

## Files
`school.gd` runs a lesson (challenge mode, ids `school_1`..`school_12`, `school_c1`..`school_c7`), `lessons.gd` the lessons as data, `goals.gd` when a step is done, `coach.gd` typical mistakes, `radio.gd` what he says and when,
`shooting.gd` range and corked rockets, `turnip.gd` biplane and geese, `props.gd` meshes, `hud.gd` subtitles and keys, `ui/` pages and emblem, `save.gd` `user://school.cfg`, `lines.json` all lines.
In a lesson's `say`, a line with `*` is a story: it waits until all instructions have been said.

## Tests (tools/gd script res://school/test/...)
`parse.gd`; `pupils.gd -- [--who=good,clumsy,idle] [--lesson=n] [--talk]` flies every lesson; `river.gd` clearance in lesson 4; `taxi.gd` steering on the ground;
`pages.gd` menu by keyboard and gamepad; `cost.tscn` (perf) what it costs; `life.gd -- --test --mode=menu --only=jet,challenges,hud,menu,audio,explore,school` restart, crash, pause, card, menu. `look.tscn` (run) sets up pictures. Tests must set the paths of SchoolSave AND ExploreSave.

## Second round (30 December)
Flight school has twelve lessons, flown in the order 1, 2, 3, 9, 4, 5, 6, 7, 8, 10, 11, 12 (ids keep their meaning, so old grades stay). The switch at the top of the page shows Combat School.
| | Lesson | Teaches |
|-|-|-|
|9| Eyes on Stalks | cameras, look back, free look, round map, photo |
|10| Smoke, Horn and Paperwork | smoke, horn, radio call, logbook, R |
|11| Who Turned Off the Sky | night: lanterns, storm, landing between the lamps (sets time and weather without saving, puts them back) |
|12| A Hundred and Fifty Passengers | the airliner: nose wheel, flaps, wheels by hand (fleet.gd `flown()` gives her) |
|c1| The Garden Shed Offensive | gun, ground |
|c2| Moving Potatoes | gun, air |
|c3| The Rocket Does the Walking | missiles |
|c4| Things That Fall Down | bombs |
|c5| Somebody Is Shooting at Me | flares, hard turns, staying low |
|c6| Behind You | dogfight |
|c7| Operation Potato Salad | everything, and home |

`more_lessons.gd` holds these as data, `range.gd` the weapons and targets (it lives on the challenges node, so HUD and sound find it as in Combat), `foe.gd` targets, `junk.gd` their models, `fireworks.gd`, `tricks.gd` lent smoke and horn.

All 354 lines have a recording since 1.2.1. A line without one is shown as text, also with subtitles off (`hud.gd _mute`).
To record new ones: open VoiceStudio (port 3900), read the guard's rules above, then from `game/`, with `PY=~/Documents/HTML/VoiceStudio/project/.venv/bin/python`: `nice -n 15 $PY school/voice/build.py speak`, `listen`, `speak` again for the wrong ones, `radio`, `check`, and `tools/gd import`.
**Speed.** `CALM` in `build.py` is how fast the recordings are (13 letters a second: 15 to 18 was far too fast for the player, 11.5 a little slow). The player's "Talking speed" (`pace` in `save.gd`, 70 to 150 %) plays them faster or slower at the same pitch; `test/pace.tscn` measures it.

Tests: `pupils.gd` takes `--lesson=9,c1` and `--school=flight|combat`; `album.tscn` makes contact sheets of the targets (`--what=foes`) and of what the player sees (`--what=play`). A good pupil gets gold in all 19, a clumsy one passes all 11 new ones.

### Every control and the lesson that teaches it 
| Action | Lesson | | Action | Lesson |
|-|-|-|-|-|
| turn_left, turn_right | 2 | | camera_next | 9 |
| pitch_up, pitch_down | 1, 3, 4 | | look_back | 9, c6 |
| roll_left, roll_right | 5 | | free_look | 9 |
| yaw_left, yaw_right (nose wheel) | 12 | | fire | 7, c1, c2 |
| throttle_up | 1, 3 | | missile | c3 (missile), c4 (bomb) |
| throttle_down | 3, 6 | | weapon_next | c3, c4 (horn in 10) |
| afterburner | 3 | | flare | 7, c5 (smoke in 10) |
| brake | 6, 3 (in the air) | | restart | 10 |
| gear | 1, 6 (automatic), 12 by hand | | pause | 10 |
| flaps | 12 | | H (photo, not in controls.gd) | 9 |
Also: round map 9, radio call and logbook 10, night and storm 11, changing aircraft 12. There is no autopilot and no replay.

### Changed outside game/school
`challenges/rules/combat.gd` (tick split into `_fight`, `_steer`, `_cleared`, `_shot_down`, `_going`, `_bomb_fell`; gamepad LB = next weapon, RB = flares), `challenges/challenges.gd` (`gunner`; `begin()` leaves school ids alone), `audio/audio.gd` (gun sound from `gunner`), `flight/pilot.gd` (rudder weaker with speed on the ground), `flight/controls.gd` (two gamepad texts), `ui/hud/guide.gd` (arrow to enemies without a name tag), `ui/hud/combat.gd` (`heading`, `left_text`).

Not tested: gun sound by ear, LB and RB with a real gamepad.
