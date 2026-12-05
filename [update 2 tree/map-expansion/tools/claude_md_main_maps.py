"""Adds the Coast-fork ground fix and the mainland's maps + street kit stage to this job's PUBLISH STATE bullet in the
project's CLAUDE.md (once; bytes and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "FIXED IN THE MAIN PLACE, NOT PUBLISHED (~14:3xZ, under the lock; the user, driving: \"the intersection im at "
    "right now between cost bridge and coast highway the ground sticks out and it shouldnt\"): the grass laid that "
    "morning beside the narrowed highways stood as a berm up to 1.8 over the road (1.4 over the Coast highway's deck "
    "at the Coast Bridge fork, x 3,032 .. 3,212, z 2,098 .. 2,114): 6,681 terrain columns lowered beside the Midway, "
    "the Bayline and CoastBridgeStub0 by `[update 2 tree\\map-expansion\\tools\\fix_grass_berm.lua` (dry / apply / "
    "undo; before in `ServerStorage.MXRemoved.BermFix` / `ForkLump`). New whole-network check "
    "`tools\\terrain_over_roads.lua` (terrain through or above a road surface): after the fix 39 points on 3 roads, "
    "none this job's (SummitRoad 31 at +0.4, Spoke0 / Spoke3 4 each at -0.1). Rule met: a smooth-terrain column's "
    "surface = the top cell's CENTRE + 4 x its occupancy. "
    "BUILT + PUSHED, NOT PUBLISHED (15:02-15:04Z, under the lock; builders by a subagent from "
    "`contracts\\H_maps_kit_main.md`, read line by line; record: NOTES.md \"THE MAPS AND THE STREET KIT FOLLOW THE "
    "MAINLAND\"): THE MAPS KNOW THE MAINLAND; JACKPOT CITY AND THE TOWNS HAVE LIGHTS, STOP SIGNS AND SIDEWALKS. "
    "`75_map.lua` is regional (markers `--[[MXB]]` .. `--[[MXE]]` south, `--[[MXMB]]` .. `--[[MXME]]` main; run it "
    "per region after every stage): `UI/MapData` 32,651 -> 45,416 bytes (bounds x -10,712 .. 15,412, z -10,312 .. "
    "10,712; water +317, sand +125, urban +1), `UI/MinimapPOI` + JACKPOT CITY (a name only; the three towns have no "
    "names yet), `UI/MapRoadNames` + Eastway, Westway, North Spur, Mesa Road, Halo Spur, The Strip (the old map "
    "already has a \"Mesa Rd\" = West3 beside the new \"Mesa Road\"); the same in "
    "`ServerStorage.MT2Assets.MapOriginals`. `45_signals.lua` / `50_sidewalks.lua` build from `W.Grids` per region "
    "(folders `Map.MXLand.Signals<tag>` / `StopSigns<tag>` / `Sidewalks<tag>`): Jackpot City 30 poles at 8 junctions "
    "+ 3 stop signs, the towns 1 / 1 / 11 stop signs (none at their 4-way crossings: the game's own rule), sidewalks "
    "49 / 29 / 29 / 55 parts; the Midway's old stop line across the Eastway is out (`10_clear.lua` \"paint\", in "
    "`ServerStorage.MXRemoved.MainBeds`). `94_map_check` (main): every new place on the canvas, tiles 235 -> 329, "
    "frames 3,021 -> 3,464 (its older formula line prints \"WRONG ... 0.66 px\": it does not know the least width). "
    "Breakables 6,145 tags (5,477 units), ride walls 408, Studio = disk 292 / 292, Workspace 55,875 parts / 128,465 "
    "instances. Scripts read back through `tools\\receiver.py` (port 58763, any script name). Not seen on screen. "
    "WRITTEN, NOT BUILT (16:2xZ, when this session was moved to the user's second account): `layouts\\west.lua` "
    "(Neon Harbor; `reports\\I.md`) and `layouts\\east.lua` (Summit City; `reports\\J.md` if present) by two "
    "subagents, UNREVIEWED, never run in Studio: `[update 2 tree\\map-expansion\\HANDOVER.md` says how far each is. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
