#!/bin/bash
# fleet/build/make.sh <plane> [draft]   builds model and paint, imports them
cd "$(dirname "$0")/../.."
tools/gd blender -P fleet/build/$1.py -- $2 2>&1 | grep -E "PACK|MESH|TEXELS|SAVED|LIB|rror|Trace|line |assert"
fleet/build/import_settings.sh; tools/gd import 2>&1 | grep -iE "error.*fleet|fleet.*error"; true
