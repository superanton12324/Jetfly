#!/bin/bash
# Honest cost at five places with and without the city: city/test/perf.sh [more flags, like --set=time_of_day:22]
cd "$(dirname "$0")/../.." || exit 1
ALL=sky,terrain,water,vegetation,airbase,landmarks,settlements,ambient,explore,fx,jet,challenges,hud,menu,audio,school
while read -r name cam look; do
	for o in "$ALL,city" $ALL; do
		[ -n "$WITH" ] && [ "$o" = "$ALL" ] && continue
		echo "$name $([ "$o" = "$ALL" ] && echo without || echo with) $(tools/gd perf res://main/main.tscn -- --only=$o --cam=$cam --look=$look --perf=3 --wait=150 --quit=60 "$@" < /dev/null 2>&1 | grep PERF)"
	done
done <<'V'
street -4684,45,14350 -4684,60,12600
over -4684,320,14700 -4684,60,12600
park -4684,150,12400 -4684,100,13600
skyline -4684,500,4000 -4684,150,12600
base 60,30,900 0,10,-900
V
