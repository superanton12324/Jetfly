#!/bin/bash
# all of the city again from its sources (20 s)
cd "$(dirname "$0")/../.." || exit 1
/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 city/build/bake.py | tail -${1:-3} && tools/gd script res://city/bake.gd 2>&1 | grep -v "^$\|Engine"
