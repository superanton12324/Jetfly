#!/bin/bash
# fleet/test/shot.sh <plane> <name> [args for stand.gd]  -> shots/fleet_<plane>_<name>.png
cd "$(dirname "$0")/../.."; p=$1; n=$2; shift 2
RES=${RES:-1200x675} tools/gd run res://fleet/test/stand.tscn -- --plane=$p --shot=shots/fleet_${p}_$n.png --wait=${W:-6} "$@" 2>&1 | grep -vE "^Godot|^Metal|^$|^SHOT.*OK"
