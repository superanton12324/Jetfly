# Jetfly

A free jet game for Mac, Windows and Linux: take off from an air base and fly over alps, fjords, a red canyon, a desert, lagoons, towns and Brasswick, a big city with its own airport.

![A jet over the Alps](media/alps.jpg)

| | |
|---|---|
| ![In the cockpit](media/cockpit.jpg) | ![Brasswick at night](media/city.jpg) |

- **Flight School**: twelve lessons with Alvar "Gasket" Krogh, a retired crop duster at war with a goose.
- **Combat School**: seven lessons with gun, missiles, bombs and flares, against plywood beetles.
- **Aircraft**: five to fly, the largest an airliner.
- **Free Roam**: secret places, stunts, events, a story in letters, new paint and coloured smoke. The logbook keeps score.
- **Challenges**: 16 courses with medals. **Combat**: five waves of enemies.

## Download
**[Get the newest version](https://github.com/superanton12324/Jetfly/releases/latest)**

| System | File | Needs |
|---|---|---|
| Mac | `Jetfly-mac.zip` | Apple silicon (M1 or newer), macOS 13 or later |
| Windows | `Jetfly-windows.zip` | 64-bit Windows 10 or 11, a graphics card with Vulkan and about 4 GB of its own memory |
| Linux | `Jetfly-linux.tar.gz` | 64-bit x86, the same kind of graphics card |

Made and tested on an M1 Pro. The Windows and Linux versions are built from the same game, but nobody has tried them on a real PC yet. If something is wrong, please [write it here](https://github.com/superanton12324/Jetfly/issues).

**Mac:** unpack it and move Jetfly to your Applications folder, or it cannot update itself. The app is not signed by a registered Apple developer, so macOS stops it the first time. Try to open it once, then go to System Settings > Privacy & Security and choose Open Anyway.

**Windows:** unpack the whole folder to a place of your own, not Program Files, and start `Jetfly.exe`. The game is not signed, so Windows may show a blue warning: choose More info, then Run anyway.

**Linux:** `tar -xzf Jetfly-linux.tar.gz`, then start `./Jetfly.x86_64`.

The first start prepares the graphics for your computer and can take several minutes. Later starts are quick.

## Updates
The game asks GitHub for a newer version when it starts, fetches it in the background and puts it in when you close the game. Nothing about you is sent. Turn it off under Settings > Flying > Update by itself.

## Play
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
    tools/export.sh mac        # or windows, or linux; the file lands in build/

`game/*/NOTES.md` explains each part. Some working files are left out because of their size: the source maps of the world, the bakes of the jet and the raw voice recordings. The finished files made from them are included.

## Credits and rights
Everything in the game was made for it, with code, Blender and Godot. Ideas and tools from others, and the terms for the synthetic voice (free, non-commercial use only, built with Meta Llama 3), are in [THIRD_PARTY.md](game/THIRD_PARTY.md) and under Credits in the game.
