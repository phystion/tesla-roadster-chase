"""CLAUDE.md + HANDOVER.md + NOTES.md: Summit City's kerb pines, the kerb-tree fix (2026-11-22 ~08:1xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "SUMMIT CITY HAS KERB PINES; THE FILL BUILDER'S KERB TREES ARE PLANNED ON THE SIDEWALKS (2026-11-22 ~08:1xZ, "
    "window `instance:c4r-f2c`, under the lock; code by an OPUS subagent at high effort from "
    "`contracts\\T_fill_kerb_trees.md`, read; report `reports\\T.md`; NOT published). WHAT THE AGENT FOUND: the 240 "
    "trees removed from Summit City on 11-22 did NOT stand in the lanes (each stood on a sidewalk 4 studs from the "
    "road's edge; the road check's \"7 across\" is where it puts its car box): a Tree1's trunk mesh carries solid "
    "branches up to 17 studs out, which reached over the lanes. The three towns' kerb trees are planted the same way "
    "(not checked, not changed). `57_fill.lua` now: kerb trees planned on the sidewalk strips themselves (a copy of "
    "`50_sidewalks.lua`'s strip logic: keep the two in step), 6.5 in from the deck's edge, none at a crossing's "
    "corner, across the diagonal avenue, on a `TAKEN` lot or within 6 of a deck; at planting each stands on the "
    "`Sidewalk` part a ray finds and is dropped if a road part is within 6, something stands there, or its solid parts "
    "reach over its street's lanes at a car's height (125 rays at the tree, tried at four turns); the \"summit\" "
    "style plants the game's pines (`ServerStorage.MapProps.NorthPole.Pine1` / `Pine2`) or nothing; new modes "
    "\"trees\" / \"dry-trees\" replant only a grid's kerb trees; the building plan of every grid is unchanged "
    "(proved offline). The planning session's own changes: a pine's scale 0.3 .. 0.42 (the prototypes stand 95 and "
    "109 tall); `TAKEN` + the lots offered to the bank session in Neon Harbor (NH_166 bank, NH_208, NH_256) and "
    "Summit City (EW_033 bank, EW_044, EE_045); `build\\map\\breakables.lua` `TREES` + `Pine1`, `Pine2` (before: "
    "`backups\\2026-11-21-map-expansion-stage1\\pre_pines\\`). BUILT: `Map.MXLand.PalmsEW` and `PalmsEE` = 164 pines "
    "each (29 .. 49 tall, 2 parts each), none dropped at planting; all 328 tagged Breakable (breakables 11,202 units); "
    "the east's road check: the only blocked car boxes are slip noses. NOT replanted: Neon Harbor's palms (542 stand; "
    "the new plan would be 816) and every other grid. Not seen, not driven.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"SUMMIT CITY HAS KERB PINES" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 08:0xZ: "
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 08:1xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## SUMMIT CITY'S KERB PINES; THE KERB-TREE FIX (2026-11-22 ~08:1xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
