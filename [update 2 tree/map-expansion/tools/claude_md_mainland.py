"""Adds the mainland stage (new ground, Halo City's move, the mainland's roads, road data, border) to this job's
PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "BUILT IN THE MAIN PLACE, NOT PUBLISHED, DO NOT PUBLISH (13:54-14:05Z, under the lock, one take a step; builders by "
    "Opus subagents from `contracts\\D_halo_move.md` and `E_mainland_frame.md`, read line by line; the whole record: "
    "NOTES.md \"THE MAINLAND BUILD HAS BEGUN\" and \"THE MAINLAND'S FRAME IS IN THE MAIN PLACE\"): THE MAINLAND'S FRAME "
    "AND HALO CITY'S MOVE. Builders now take a region (`_G.MX_REGION = \"main\"`, unset = south; `layout.lua` loads "
    "`layouts\\south.lua` / `layouts\\main.lua`). (1) New ground: 4,705 terrain tiles (land x -9,800 .. 14,600, z -9,500 "
    ".. 2,290 round the old map, the sea round it; 14 tiles merged with the old backdrop mountains, kept in "
    "`ServerStorage.MXRemoved.MainTerrain`). (2) HALO CITY MOVED AS BUILT by (+2,048, 0, -5,120) "
    "(`35_halo_move.lua`: 3,227 things = every building, landmark, signal, the 55 road chains inside its beltway, 364 "
    "trees; its centre is now (10948, -4544), `C2JW` (8998, 0, -4544), `C2BS_33` (10948, 0, -3070)); in scripts: "
    "`Shared/RoadNetwork` 605 CITY2 nodes shifted + new node `C2MW_61` (6950, 0, 576) = the Midway's end, "
    "`Shared/Missions/Places` 32 places (the Spire, THREAD THE NEEDLE, HALO LAP, the Sky Ferry's ends), `UI/MapData` "
    "207 items + `HaloCity = {10948, -4544}` (and its MapOriginals copy); texts before in "
    "`ServerStorage.MXRemoved.HaloMove`; `[update 2 tree\\city2\\layout.lua` still describes the OLD place: City 2's "
    "own builders must not be run again for anything inside the beltway. Its old hill is level ground (299 tiles "
    "reshaped). The Halo Bridge starts at its own node `MXHB_01` (8900, 0, 2050). (3) `Map.Roads.MXMain` (74 chains, "
    "81,326 studs, 2,374 parts, 511 lights): EASTWAY (on from the Midway along z 576 to the east shore), HALO BRIDGE "
    "NORTH, HALO SPUR (Eastway -> the beltway's south side), MESA ROAD (Halo's west junction -> Jackpot City), NORTH "
    "SPUR (the Ring's north side at RN_N -> the north cape), WESTWAY (forks off the Coast highway at C003 where it "
    "bends south, to the west shore); JACKPOT CITY's streets (the Strip x 400, z -7,400 .. -4,200) and three towns' "
    "streets; 29 exit / merge sides in `Map.Roads.SlipRoads` (620 parts; south's 18 + 11). (4) `Shared/RoadNetwork` "
    "block `-- MX MAIN` (1,759 nodes, 1,910 edges, 61 junctions with lights, WorldBounds x -10,712 .. 15,412, z "
    "-10,312 .. 10,712); the five new trunks carry `density = 0.35`; `ChaseConfig.Traffic.MaxCars` 2000; the planner: "
    "1,781 cars, 66 routes, 0 dropped, the 61 older routes identical. (5) A closed sea border round the mainland and "
    "Coral Key (48 runs); ALL THE OLD EDGE WALLS ARE OUT (1,569 parts of Map.EdgeWall / EdgeWallNorth / EdgeBlock / "
    "the old Bounds, in `ServerStorage.MXRemoved.MainWalls` / `MainBeds`). Checks by code: road samples 23,631, 0 off "
    "level; 97 chain ends reached from Downtown; border gap 0; the move's own check clean; breakables 6,099 tags, ride "
    "walls 408; Studio = disk 292 / 292; Workspace 55,498 parts / 127,253 instances. NOT DONE: the maps do not know the "
    "new land (`UI/MapData` bounds end at x -2,300 / z -1,550); no signals, signs, sidewalks, buildings, houses or "
    "props in Jackpot City and the towns; tunnels; trees; the east and west lands. Nothing driven or seen. Seen by "
    "the traffic tool, not this job's: car overlaps at Halo City's lights (its own plan). "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
