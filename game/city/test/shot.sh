#!/bin/bash
# city/test/shot.sh <views file> <name> [more args]: a sheet of pictures in shots/city/<name>.jpg
cd "$(dirname "$0")/../.." || exit 1; mkdir -p shots/city; v=$1; n=$2; shift 2
RES=${RES:-1280x720} tools/gd run res://water/test/sheet.tscn -- --views=$v --sheet=shots/city/$n.jpg --cols=${COLS_:-2} --w=${W:-960} --only=${ONLY:-sky,terrain,water,vegetation,airbase,landmarks,settlements,city,ambient,fx} "$@" 2>&1 | grep -v "^$\|Godot Engine\|Metal\|^  *at:.*rendering" | head -${LINES_:-30}
