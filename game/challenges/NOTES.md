# challenges/  (builder notes, max 30 lines)

## Public functions (stable; menu and hud read these)
- preload "res://challenges/catalog.gd" (ChallengeCatalog): all() -> Array[Dictionary], find(id), reload(),
  gate_positions(id) -> PackedVector3Array, medal_for(c, value), better(c, a, b), format_time(t),
  format_result(c, value), medal_line(c, "gold"), MEDAL_NAMES, MEDAL_COLORS, MEDAL_RANK, TYPE_NAMES, REGION_NAMES
  entry keys: id title desc type type_name region region_name difficulty metric unit medals speed start
- preload "res://challenges/progress.gd": best(id) -> {value, medal, tries, splits} or {}, medal(id),
  medal_counts(), finished_count(), is_unlocked(id), unlock_text(id)
- Group "challenge_info" (challenges.gd): active title objective time score progress total next_point has_next
  message message_time exposure countdown aim_point has_aim best_value show_time
  signals countdown_tick(n), checkpoint(index, total, delta), gate_missed(index), target_hit(left)
- Game.challenge_finished(id, {success time score value medal medal_rank best new_best splits reason next_goal details})
- Input action "fire" (Enter, left mouse) is added by challenges.gd.

## Files and rebuild
catalog.gd, progress.gd, challenges.gd (runner), course.gd (line and rings), rules/, courses.json (baked).
Rebuild gates, starts and time medals after map or catalog changes:  tools/gd script res://challenges/validate.gd -- --bake
Life cycle test (start, crash, restart, menu):  tools/gd script res://challenges/test/lifecycle.gd
Score medals and the target range medals come from catalog.gd, not from courses.json (courses.json lists others).

## Weak
- 30 Dec: crests bend down with 0.7 g of push ("crest" in a course's hints overrides it, arches 1.0); before, every pilot flew over the rings after a hill. Alpine Valley has a new line over the pass. All baked with new medal times.
- Beginner pilot completes all 16, clean on all but ring_canyon (one miss). Expert (340 m/s) crashes in ring_alps and ring_fjord and never ends targets: it does not slow down.
- test/help_probe.gd shows where rings are missed and how much the ground help pulled.
- Formation and target medals are estimates. Nobody has judged by hand whether the courses are fun.
