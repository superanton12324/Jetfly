#!/bin/bash
# jet/build/shot.sh <name> [args for jet_test]
n=$1; shift
RES=${RES:-1200x675} tools/gd run res://jet/test/jet_test.tscn -- --shot=shots/jet_$n.png --wait=${W:-12} "$@" 2>&1 | grep -vE "^Godot|^Metal|^$|^SHOT.*OK"
