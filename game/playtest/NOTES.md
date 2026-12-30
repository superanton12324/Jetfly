# Play test
Starts the whole game (main/main.tscn) and plays it with simulated key and mouse events.
- `playtest/play keys,mouse,pause` runs parts and prints ok/FAIL, every engine error (LOG), Danish letters in visible text (DANISH) and frames over 60 ms.
- Parts: turn (A and D), keys, mouse (menu to the air), pause, flight (take-off to full stop), spawns, crash (ground, water, building, landmark, tree), cycle (menu and back, growth), challenge (fly, finish, fail, result), all (starts each challenge).
- One job may last 150 s: `flight` or `challenge` alone, the short ones together. `REAL=1` plays in real time, otherwise 30 game frames a second as fast as the Mac can. `--pics` saves shots/playtest_*.png, `RES=960x540` for larger ones.
- The game runs in its test mode (Shot.active): no mouse capture, no pause on lost focus, settings not saved; `pilot.test_mouse` lets motion events through. Its own HOME keeps the player's files safe.
- Buttons are found by node, so texts may change. A new menu order or page must be changed here too.
- `tree_cost.gd`: cost of one tree check.

Not covered: gamepad, real mouse capture, fullscreen, window focus, first-flight hint, exported app.
