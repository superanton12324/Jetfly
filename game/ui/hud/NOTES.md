# In-flight display (ui/hud.tscn, CanvasLayer 2)
- hud.gd: reads Game.jet.state, camera mode, aim_dir, group "challenge_info"; landing guide; H hides (photo mode).
- pen.gd + line.gdshader: all lines in one MultiMesh, drawn twice (dark edge, line). MSDF figures.
- symbols.gd: ladder, flight path marker, tapes, landing needles/gates. Outside and cockpit layout.
- guide.gd: aim circle, next point arrow, gun pipper. panel.gd: warnings, crash, challenge, region names.
- map.gd: round map using ui/menu/map_bake.gd (menu's file); plain dark disc if it is missing.
- Uses ui/shared/style.gd. Reads landmarks/places.json if present (name free; x,z or pos).
## Test
tools/gd run res://ui/hud/test.tscn -- --only=sky,terrain,hud --att=pitch,roll,heading --at=x,height,z
  --view=chase|cockpit --case=land|warn|crash|chal --shot=shots/hud_x.png
Prints "HORIZON max error px": symbols.project() against Camera3D.unproject_position().
## Weak
- No free camera in photo mode. Cockpit symbols are fixed in size and place, not matched to the jet's HUD glass.
- Region reveal and H key not seen in a picture. Night tested only once.
