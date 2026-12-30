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
