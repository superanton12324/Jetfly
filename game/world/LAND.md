# LAND: gullies, streams, roads, towns (steps 1 and 2 done)
Build order after a new build.py, all with Blender's python: copy maps/height.bin to base/height.bin; `land_shape.py` (gullies, ribs, talus, floodplains -> base/natural.bin, 26 s);
`land.py` (55 s: streams, roads, lots, then beds, lots and road benches cut into the ground; writes height.bin, height_max.bin, land_a.bin, land_b.bin, land.json); `routes.py`;
water/find_falls.py; water/find_shore.py; `tools/gd script res://world/keep_places.gd`; landmarks/test/check.gd.
Do NOT rerun landmarks/bake.gd for land changes: it moves 10 places and challenges use them. The ground at landmarks never changes, so keep_places.gd only renews the map key.
Parts: land.c (helpers, compiled with clang), land_base, land_streams, land_roads, land_towns, land_shape. Picture: land_preview.py out.png x z span [px]. Game views: views.txt.

land.json, besides BRIEF.md
- Lots: front = local -Z after rotation `yaw` round +Y = (-sin yaw, -cos yaw), towards the street; "harbour" lots face the water. Farms and cabins have town "". Ground under a lot is level (corner difference: median 0.7 m).
- roads "fixed": true (and "landmark") are drawn by landmarks: do not draw them again. "town" = a street. y = ground; on bridges [i0, i1] y = deck, at least 1.6 m above the water.
- streams stop at culverts and go on behind them; "widths" per point. culverts "length" and "ends" [[x, y, z], [x, y, z]] = the two heads. outfalls "width". Power points = masts.
- Beds lie about 0.4 m under the water level. Deep closed bowls (desert) are sinks: their wadis just end.
- land_b R: up to 0.5 in gardens, more only in the middle of Kingsford and Saltmouth.

Limits kept: change at most 12 m; 0 inside the airfield fence, in landmark circles + 60 m, under landmark bridges and in fly-through openings.

Weak
- About 3 % of main road is steeper than 15 % (canyon climb near 14100, 6300, up to 50 %), and about 7 % of tracks.
- No road: canyon bridge and fjord bridge (cliffs at both ends), observatory, viaduct, fjord hamlets, harbour island, lighthouse. The castle has only a short track of its own.
- Sundal lies on a slope: some lots there are up to 10 m uneven. 5 % of stream points (steep torrents) have ground more than 1 m above the level; the ribbon follows the ground there.
- Waterfalls (find_falls.py) do not sit on the streams. Small loops in the lower river terraces near Kingsford.
