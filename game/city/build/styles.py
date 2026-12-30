# Facade styles. The number of a style is its place in the list; the shader reads the table as arrays.
from kit import srgb
STONE, DAM, CORR, PLASTER, TILES, SLATE, PAINT, BRICK, PLANK, LOG, THATCH, ROCK, GALV, GRAVEL, ROAD, CARVED = range(16)      # textures of landmarks/tex
OFFICE, HOMES, HOTEL, NONE = 0, 1, 2, 3
S = []; ID = {}
def style(name, wall, tex, bay, floor, ww, wh, recess=.25, glass="28343c", shine=.35, pier=0., spandrel=None, panes=(2, 2), use=OFFICE, vary=.12, band=0, trim=None, shop=1.):
    """wall, spandrel, trim, glass: sRGB. ww, wh: share of a bay and a floor that is window. pier: metres the upright strips stand out. band: a ledge every so many floors.
    vary: how much the wall colour differs from house to house. shine: how much the glass mirrors."""
    ID[name] = len(S)
    S.append({"a": [*srgb(wall), tex], "b": [bay, floor, ww, wh], "c": [recess, shine, pier, band], "d": [*srgb(spandrel or wall), use], "e": [*srgb(glass), vary], "f": [*srgb(trim or wall), shop], "g": [panes[0], panes[1], 0, 0]})
# stone and brick towers of the 1930s
style("limestone", "c2b59b", CARVED, 2.9, 3.7, .50, .62, .35, pier=.35, spandrel="6f675c", vary=.10, trim="cfc4ac", band=0)
style("buff", "b39a72", BRICK, 2.7, 3.6, .48, .60, .30, pier=.30, spandrel="7a6549", vary=.14, trim="cdbd9b")
style("white_deco", "cfcabd", CARVED, 2.6, 3.7, .52, .64, .35, pier=.45, spandrel="575a58", vary=.06, trim="dcd8cc")
style("granite", "8f8b84", STONE, 3.3, 3.9, .46, .60, .40, vary=.12, trim="a39f97", band=6)
style("rust_deco", "8d5f45", BRICK, 2.7, 3.6, .48, .62, .30, pier=.32, spandrel="3e302a", vary=.15, trim="b89f7c")
# homes
style("red_brick", "87473a", BRICK, 2.7, 3.25, .40, .56, .22, use=HOMES, vary=.22, trim="b3a184", panes=(1, 2))
style("brown_brick", "6b4a3c", BRICK, 2.8, 3.3, .42, .56, .22, use=HOMES, vary=.20, trim="8d7a66", panes=(1, 2))
style("yellow_brick", "b09468", BRICK, 3.0, 3.2, .44, .54, .20, use=HOMES, vary=.18, trim="c9b998", panes=(2, 2))
style("white_brick", "bdb6a8", BRICK, 3.4, 3.0, .56, .50, .16, use=HOMES, vary=.12, trim="cbc6bb", panes=(3, 1))
style("project", "8a5444", BRICK, 3.2, 2.8, .46, .46, .14, use=HOMES, vary=.10, trim="9b8b7b", panes=(2, 1), shop=0.)
style("brownstone", "6a4433", STONE, 2.2, 3.7, .46, .60, .30, use=HOMES, vary=.25, trim="6b4636", panes=(1, 2), shop=0.)
# workshops
style("cast_iron", "b9b2a3", PLASTER, 3.1, 4.3, .74, .74, .45, vary=.35, trim="c5bfb1", panes=(2, 2), pier=.25, spandrel="9c9588")
style("warehouse", "7d4a3a", BRICK, 5.0, 4.4, .72, .58, .35, vary=.22, trim="8f7a68", panes=(5, 4))
style("factory", "a39a8a", DAM, 6.0, 4.6, .88, .60, .30, vary=.12, panes=(6, 4), glass="3a4a48")
# glass
style("blue_glass", "3b4a56", GALV, 1.5, 3.9, .95, .95, .06, "17303f", .75, spandrel="1d2c38", vary=.10, panes=(1, 1))
style("green_glass", "4d5c58", GALV, 1.6, 3.9, .94, .74, .08, "1b3a37", .65, spandrel="33524d", vary=.10, panes=(1, 1))
style("bronze", "231d18", GALV, 1.4, 3.8, .84, .72, .16, "231a12", .55, pier=.18, spandrel="1b1613", vary=.05, panes=(1, 1))
style("clear_glass", "9aa4a8", GALV, 1.5, 4.1, .96, .92, .05, "4a6472", .85, spandrel="7e949f", vary=.08, panes=(1, 1))
style("gold_glass", "6a5636", GALV, 1.6, 3.8, .94, .80, .06, "4e3a1a", .8, spandrel="58452a", vary=.08, panes=(1, 1))
style("silver_fins", "a9adb0", GALV, 1.5, 3.9, .62, .97, .45, "20282e", .5, pier=.45, spandrel="2c3338", vary=.06, panes=(1, 1))
style("night_glass", "15191d", GALV, 1.5, 4.0, .96, .94, .05, "0e151b", .9, spandrel="0e1418", vary=.05, panes=(1, 1))
# concrete and later stone
style("ribbon", "a6a196", DAM, 6.0, 3.7, 1.0, .46, .22, vary=.16, panes=(4, 1), trim="b5b0a6")
style("grid", "9a948a", DAM, 3.9, 3.7, .74, .70, .75, vary=.14, panes=(2, 1), trim="a9a399")
style("marble_fins", "cbc8c0", PLASTER, 1.7, 3.8, .46, .96, .50, pier=.5, spandrel="3b3f42", vary=.05, panes=(1, 1), trim="d5d2ca")
style("balcony", "b9b6ae", PLASTER, 4.2, 3.1, .82, .80, .9, "30424c", .5, use=HOMES, vary=.12, panes=(3, 1), spandrel="6f7f86")
style("hotel", "a88f77", PLASTER, 2.6, 3.2, .52, .56, .20, use=HOTEL, vary=.15, trim="c2ad92", panes=(1, 1), band=8)
style("terracotta", "a3654a", TILES, 1.9, 3.8, .56, .78, .30, vary=.14, pier=.2, spandrel="5b3a2c", panes=(1, 1), trim="b27a5f")
style("dark_brick", "3f3632", BRICK, 3.6, 3.5, .66, .68, .30, use=HOMES, vary=.15, panes=(3, 2), trim="2b2725")
style("bunker", "8c8375", DAM, 7.0, 5.0, .10, .80, .8, vary=.10, panes=(1, 1), use=NONE, shop=0.)
style("shed", "77807f", CORR, 6.0, 6.0, .0, .0, .1, vary=.35, use=NONE, shop=0.)
style("church", "8d8371", STONE, 5.2, 9.5, .34, .66, .5, "3a2c34", .2, use=NONE, vary=.10, trim="a0967f", panes=(2, 6), shop=0.)
style("civic", "bcb29c", CARVED, 4.6, 6.2, .42, .62, .55, vary=.06, trim="cbc2ae", panes=(2, 3), shop=0.)
assert len(S) <= 40
