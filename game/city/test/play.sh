#!/bin/bash
# The city in the real game: city/test/play.sh <what> [--planes=light] [...]   what = runs, crash, landing, fast, again
cd "$(dirname "$0")/../.." || exit 1
RES=${RES:-960x540} tools/gd run res://city/test/game.tscn -- --shot=x --wait=100000 --quit=280 --mode=menu --loading --do="$1" "${@:2}" 2>&1 | grep -E "^ok|^FAIL|ERROR|GAME|timeout|\[[012]\]" | grep -v RID | awk '!seen[$0]++' | cut -c1-240
