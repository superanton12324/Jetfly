#!/bin/bash
# Pictures of the places: explore/test/sheets.sh <name> <view,view,...>   -> shots/explore_<name>.jpg
cd "$(dirname "$0")/../.." || exit 1
tools/gd run res://water/test/sheet.tscn -- --views=res://shots/explore_views.txt --pick="$2" --sheet="shots/explore_$1.jpg" --cols=2 --w=800 --only=sky,terrain,water,vegetation,airbase,landmarks,settlements,city,ambient,fx,explore ${3:-} 2>&1 | grep -E "ERROR|SHEET|at:" | grep -v RID | head -12
