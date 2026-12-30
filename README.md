# Jetfly

A jet game for the Mac: take off from an air base and fly over alps, fjords, a red canyon, a desert, lagoons, towns and Brasswick, a big city with its own airport.

![The menu](game/ui/icon/menu.jpg)

- **Flight School**: twelve lessons with Alvar "Gasket" Krogh, a retired crop duster at war with a goose.
- **Combat School**: seven lessons with gun, missiles, bombs and flares, against plywood beetles.
- **Aircraft**: five to fly, the largest an airliner.
- **Free Roam**: secret places, stunts, events, a story in letters, new paint and coloured smoke. The logbook keeps score.
- **Challenges**: 16 courses with medals. **Combat**: five waves of enemies.

## Play
Needs a Mac with Apple silicon and macOS 13 or later. Made and tested on an M1 Pro only.

1. Download `Jetfly-mac.zip` from Releases and unpack it.
2. The app is not signed by a registered Apple developer, so macOS stops it the first time. Try to open it once, then go to System Settings > Privacy & Security and choose Open Anyway.
3. The first start prepares the graphics for your Mac and can take several minutes. Later starts are quick.

| Key | Does |
|---|---|
| A / D | turn |
| W / S | nose down / up |
| Left / right arrow | roll |
| Shift | more speed |
| Space or Z | brake |
| Tab | boost |
| C | change camera |
| R / Esc | restart / pause |

All keys and the gamepad layout are under Controls in the menu.

## Work on it
Godot 4.8. The first command imports everything and takes a while.

    cd game
    godot --headless --path . --import
    godot --path .
    tools/export_mac.sh        # builds build/Jetfly.app

`game/*/NOTES.md` explains each part. Some working files are left out because of their size: the source maps of the world, the bakes of the jet and the raw voice recordings. The finished files made from them are included.

## Credits and rights
Everything in the game was made for it, with code, Blender and Godot. Ideas and tools from others, and the terms for the synthetic voice (free, non-commercial use only), are in `game/THIRD_PARTY.md`.
