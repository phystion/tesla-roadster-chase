"""CLAUDE.md + HANDOVER.md + NOTES.md: the closer world is built whole (2026-11-21 18:47Z .. 11-22 01:5xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "THE CLOSER WORLD IS BUILT WHOLE: THE MAINLAND TRIMMED, NEON HARBOR AND SUMMIT CITY BACK IN THEIR CLOSER PLACES "
    "WITH BUILDINGS (2026-11-21 18:47Z .. 11-22 01:5xZ, several lock takes; `reports\\L.md` steps C, D, E; all four "
    "`layouts\\*.lua` are the fourth layout now = `layouts_v4\\`). THE USER PUBLISHED TWICE ON 11-21 (after Coral Key's "
    "move ~18:45Z, and again after ~19:00Z with Neon Harbor in but before its crash-prop pass); everything after is "
    "NOT published. MAINLAND: `20_terrain` \"reshape\" 534 tiles (the empty west and east ends are sea), Westway and "
    "Eastway laid again to (-7950, 0) and (11900, 576), `Map.MXLand.RoadBlocks` deleted and the road-block line gone "
    "from RoadNetwork; ELEVEN roadside stops now (3 on the Westway). WEST (Neon Harbor, ring box x -15,300 .. -10,900, "
    "z -3,600 .. 0; the Westway's sea bridge 3,643 studs; about 1 min 24 s from the old map's edge at the stock 120 "
    "studs/s): 1,855 terrain tiles + 155 reshaped, 116 chains, 18 exit / merge sides, lights 104 poles at 27 "
    "junctions, 20 stop signs, 290 sidewalk parts, `FillNH` 403 buildings in a NEW `57_fill.lua` style \"harbor\" "
    "(cold dark walls, cold neon; pack buildings at 0.5 .. 0.74: the first tries came to 127,000 parts), 542 palms, "
    "764 roadside trees. EAST (Summit City, ring box x 15,000 .. 19,600, z -1,700 .. 2,100, ridge along x 17,300, snow; "
    "the Eastway's sea bridge 3,136 studs; about 1 min 40 s): 1,638 tiles + 196 reshaped, 60 chains (579 segments), 9 "
    "sides, lights 28 poles at 7 junctions, 20 stop signs, 151 sidewalk parts, `FillEW` 152 + `FillEE` 157 buildings "
    "in a NEW style \"summit\" (low and mid rise, pale stone and dark timber; `57_fill.lua`'s seed now takes a tag's "
    "second letter so the two flanks are not twins), 882 roadside trees; ITS KERB TREES WERE REMOVED (240 stood in "
    "the lanes: `57_fill.lua`'s kerb line is wrong for the east's grids, not fixed). SCRIPTS (read back to `src\\`, "
    "packed): `Shared/RoadNetwork` 223,491 bytes (2,457 nodes, 2,740 edges, 56 slip sides, WorldBounds x -19,212 .. "
    "24,212), `Shared/ChaseConfig` MaxCars 3000, `UI/MapData` 76,490 (NEON HARBOR, SUMMIT CITY in `UI/MinimapPOI`, the "
    "bridges' names in `UI/MapRoadNames`). CHECKS BY CODE: the planner 2,565 cars, 88 tours, 0 dropped, 0 forced turns; "
    "`90_check` road 0 off level in both regions (the only blocked car boxes: slip noses at the links' ends), every "
    "chain end reached from Downtown (the farthest 22,444 studs = 187 s at 120), the border closed round the whole "
    "world (gap 0); terrain over a road: the same 39 points on 3 old roads as before; breakables 11,294 units; ride "
    "walls 1,981 buildings (`80_ridewalls.lua` knows FillNH / FillEW / FillEE); within 1,024 studs: Downtown 13,146 "
    "parts / 171 lights, Coral Key 10,393 / 92, Jackpot City 6,936 / 124, Neon Harbor 6,630 / 107, Summit City 5,756 "
    "/ 81 and 6,142 / 84. Workspace 185,789 parts / 360,965 instances / 3,438 lights (it was 125,756 before the west "
    "and east). The bank session built `Map.Banks` (2) meanwhile and took `FillJ.J_025` / `FillC.C_231` out. NOT RUN: "
    "`94_map_check`, `verify_all`. NOT DONE: the Summit ring's tunnel tube, falling snow, banks / stores / quests in "
    "the two new cities, the Northern Causeway. Written and reviewed, not run: `62_roadstunts.lua` (seven new stunt "
    "pieces), `66_quests_mx.lua` (six more quests). Nothing driven by anyone.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"THE CLOSER WORLD IS BUILT WHOLE" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **18:5xZ, READ THIS FIRST: "
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 01:5xZ, READ THIS FIRST (it overrides the lines below about what is not built): " + TEXT
                              + "**\n  NEXT: `62_roadstunts.lua` dry / apply on the mainland (after 61 and 63; undo it before either runs again), "
                              "`66_quests_mx.lua` dry / apply, `verify_all`, then the user's look; the second instance may be working from "
                              "`prompts\\second-instance-reference-buildings.md` (files only).\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## THE CLOSER WORLD IS WHOLE (2026-11-22 01:31-01:5xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
