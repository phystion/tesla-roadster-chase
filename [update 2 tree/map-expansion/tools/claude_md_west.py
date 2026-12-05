"""Adds the west stage (Neon Harbor's frame) to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes
and CRLF kept) and takes out the "written, not built" line that the move left there."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
OLD_A = b"WRITTEN, NOT BUILT (16:2xZ, when this session was moved"
OLD_B = b"says how far each is. "
ADD = (
    "BUILT IN THE MAIN PLACE, NOT PUBLISHED, DO NOT PUBLISH (16:35-16:41Z, on the user's second account, under the "
    "lock; layout by a Fable subagent from `contracts\\I_west_frame.md`, read line by line; record: NOTES.md \"THE "
    "WEST'S FRAME IS IN THE MAIN PLACE\"; the user that hour: \"use fable high to build this too not opus agents\" = "
    "this job's subagents are Fable at high effort from now on): THE WEST'S FRAME: NEON HARBOR. Region \"west\" "
    "(`layouts\\west.lua`). New ground: 3,975 terrain tiles (the west land x -28,700 .. -20,200, z -6,600 .. 3,000, "
    "the sea to x -30,208). `Map.Roads.MXWest` (116 chains, 97,921 studs, 2,855 parts, 590 lights): the ring road "
    "WRing (box x -25,700 .. -21,300, z -3,600 .. 0), 8 avenues x 11 streets of long narrow blocks with a central "
    "park (no street between avenues 4-6 and streets 4-8), one diagonal avenue across the grid (ten chains `WDiag...`; "
    "at its skew crossings one deck runs through and the other starts 0.05-0.10 lower under it), 14 links and 3 dock "
    "roads on the ring by exit / merge lanes (18 sides; 47 in all, 953 lane pieces), and THE WESTWAY'S SEA BRIDGE "
    "(12,114 studs from the Westway's end MXWW_41 (-9400, 0) to the ring's east side; the Westway's end wall is in "
    "`ServerStorage.MXRemoved.WestBeds`). `Shared/RoadNetwork` block `-- MX WEST` (2,033 nodes, 2,271 edges; "
    "WorldBounds x -29,612 .. 15,412, z -10,312 .. 10,712); `ChaseConfig.Traffic.MaxCars` 2600 (the planner: 2,353 "
    "cars, 77 routes, 0 dropped; the bridge at `density = 0.35`). The border runs round the west land (72 runs, "
    "120,810 studs; 22 of the mainland's west pieces in `MXRemoved.WestBounds`). The maps: `UI/MapData` 54,544 bytes "
    "with bounds x -29,612, NEON HARBOR in `UI/MinimapPOI`, the bridge named Westway. Lights 104 poles at 27 "
    "junctions, 20 stop signs, 290 sidewalk parts (`Map.MXLand.SignalsNH` / `StopSignsNH` / `SidewalksNH`; "
    "`50_sidewalks.lua` now reads a grid's `diagonal.cuts`); none of the three on the diagonal's own junctions or "
    "along it. Checks by code: road samples 27,921, 0 off level; 120 chain ends reached from Downtown (the farthest "
    "29,760 studs = 157 s at 190 studs/s); border gap 0; no terrain over a road of this job; breakables 6,067 units; "
    "ride walls 408; Studio = disk 292 / 292; within 1,024 of Neon Harbor's middle 562 parts, 78 lights; Workspace "
    "60,119 parts / 143,986 instances. NOT DONE there: buildings, trees, piers, the underground level. Nothing "
    "driven; one edit-view still of a skew joint (`stills\\west_neon_harbor_diagonal_at_street8.jpg`). "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    a = d.find(OLD_A)
    if a >= 0:
        b = d.index(OLD_B, a) + len(OLD_B)
        d = d[:a] + d[b:]
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
