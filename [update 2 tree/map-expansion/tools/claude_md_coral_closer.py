"""CLAUDE.md + HANDOVER.md + NOTES.md: Coral Key rebuilt closer (2026-11-21 18:36-18:5xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "CORAL KEY IS REBUILT CLOSER (18:36-18:5xZ, one lock take; layouts by a Fable subagent, contract "
    "`contracts\\L_cities_closer.md`, report `reports\\L.md`; the user had approved the picture, then at ~18:40Z: \"we "
    "only have 10 minutes to ship, make sure its shippable ... then let the car instance run\"): the island, its ring "
    "road, grid and both sea bridges moved by (-800, 0, -1600) (the Coast Bridge 4,258 studs = about 36 s at the stock "
    "120 studs/s, was 50 s; the Halo Bridge 3,414). Done with the builders' own undo / apply: `57_fill` C, sidewalks, "
    "signals, slip roads, `40_roads`, `20_terrain` (2,319 tiles) out and in again from `layouts\\south.lua` = "
    "`layouts_v4\\south.lua`; `60_world` \"net\" + \"slip\" (RoadNetwork 151,407 bytes, 205 new nodes, 84 chains, 18 "
    "sides; the mainland's road-block line kept); slip roads laid again (29 sides); `75_map` south + main (MapData "
    "56,641 bytes); lights 76 poles at 19 junctions, 8 stop signs, 180 sidewalk parts; `FillC` 483 buildings (13 "
    "that stood into a sidewalk removed); the coordinator's two Coral Key quest people moved with it in "
    "`Shared/Missions/Places` (`spot_coral_north` (7426, 6208), `spot_coral_east` (7783, 6083): each stands on a "
    "sidewalk at 0.80, a road ahead); roadside trees planted again (1,600, 291 removed on roads, bays, stops), the "
    "6 roadside stops built again; breakables 7,952 units; ride walls 1,296 tags; the planner 1,682 cars, 67 tours, "
    "0 dropped. Workspace 125,756 parts / 242,699 instances. THE MAINLAND'S TRIM, NEON HARBOR AND SUMMIT CITY ARE NOT "
    "BUILT: `layouts\\main.lua` is the AS-BUILT third layout again (the fourth is `layouts_v4\\main.lua`), "
    "`layouts\\west.lua` / `east.lua` are the fourth's and unbuilt; the Westway and Eastway stay closed by "
    "`Map.MXLand.RoadBlocks`. `verify_all` was cut short by HttpService's request limit: the five changed scripts' "
    "sizes equal disk; it listed the bank session's six scripts as differing (its own unpushed work). The bank lot "
    "offered in Coral Key is now centre (7329, 6137). Nothing driven.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"CORAL KEY IS REBUILT CLOSER" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **18:30Z: THE USER REFUSED THE PAID CITY KIT"
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **18:5xZ, READ THIS FIRST: " + TEXT + "**\n  NEXT for the closer world: `reports\\L.md` steps C (10-14), D, E, with `layouts_v4\\main.lua` copied into `layouts\\` first;\n  undo `63_stops` before the Eastway is laid again, and delete trees on bay aprons after `58_roadside`.\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## CORAL KEY CLOSER; THE SHIP DEADLINE (2026-11-21 18:36-18:5xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
