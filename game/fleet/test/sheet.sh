#!/bin/bash
# fleet/test/sheet.sh out.png a.png b.png [c.png d.png]  -> 2 or 4 pictures in one
o=$1; shift; i=(); for f in "$@"; do i+=(-i "$f"); done
if [ $# -eq 2 ]; then l="[0][1]vstack"; else l="[0][1]hstack[a];[2][3]hstack[b];[a][b]vstack"; fi
ffmpeg -loglevel error -y "${i[@]}" -filter_complex "$l" "$o"
