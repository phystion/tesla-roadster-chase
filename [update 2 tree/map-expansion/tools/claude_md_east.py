"""Adds the east stage (Summit City's frame) to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes
and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "BUILT IN THE MAIN PLACE, NOT PUBLISHED, DO NOT PUBLISH (16:43-16:48Z, under the lock; layout by a Fable subagent "
    "from `contracts\\J_east_frame.md`, read line by line; record: NOTES.md \"THE EAST'S FRAME IS IN THE MAIN "
    "PLACE\"): THE EAST'S FRAME: SUMMIT CITY. Region \"east\" (`layouts\\east.lua`). New ground: 3,117 terrain tiles, "
    "ALL SNOW (the east land x 19,000 .. 28,800, z -7,300 .. 3,300) with a north-south ridge along x 23,500, 90 "
    "high. `Map.Roads.MXEast` (60 chains, 71,784 studs, 2,901 parts, 492 lights): the ring road ERing (box x 21,200 "
    ".. 25,800, z -3,900 .. -100; its south side climbs over the ridge at 6 %, its north side runs through it level "
    "in an open cutting 90 deep, marked `W.Tunnels` for a later tunnel), two flank grids of 3 avenues x 9 streets, "
    "three streets over the ridge (the boulevard z -2,000 among them, up to 12.3 %), a crest road at y 90, one "
    "switchback on the east flank (7.5 % at most, no AI traffic), 9 exit / merge sides (56 in all, 1,134 lane "
    "pieces), and THE EASTWAY'S SEA BRIDGE (7,488 studs from the Eastway's end MXEW_31 (14150, 120) to the ring's "
    "west side; the Eastway's end wall is in `ServerStorage.MXRemoved.EastBeds`). `Shared/RoadNetwork` block `-- MX "
    "EAST` (233,045 bytes; 2,609 nodes, 2,892 edges; WorldBounds x -29,612 .. 29,612, z -10,312 .. 10,712); "
    "`ChaseConfig.Traffic.MaxCars` 3000 (the planner: 2,775 cars, 88 routes, 0 dropped; adding a region leaves a few "
    "one-car street routes empty, the old Birch+Maple+Pine among them: one shared random stream). THE BORDER NOW "
    "RUNS ROUND THE WHOLE WORLD AS BUILT (89 runs, 145,311 studs). The maps: `UI/MapData` 63,810 bytes, SUMMIT CITY "
    "in `UI/MinimapPOI`, the bridge named Eastway, the ring \"Summit Loop\" (the subagent's name, not the user's); "
    "the maps do not show snow. Lights 28 poles at 7 junctions, 20 stop signs, 151 sidewalk parts "
    "(`Map.MXLand.Signals` / `StopSigns` / `Sidewalks` + EW, EE, ER); no sidewalk on the ridge's roads. Checks by "
    "code: road samples 20,742, 0 off level; 70 chain ends reached (the farthest 29,082 studs = 153 s at 190 "
    "studs/s); border gap 0; no terrain over a road of this job on the whole network; breakables 6,559 units; ride "
    "walls 408; Studio = disk 292 / 292; within 1,024 of a flank's middle 510 parts, 84 lights; Workspace 63,602 "
    "parts / 157,316 instances / 3,300 lights. NOT DONE there: buildings, trees, the tunnel tube, falling snow. "
    "Nothing driven; two edit-view stills (`stills\\east_summit_city_*.jpg`). OPEN for the next contracts "
    "(`reports\\J.md`): the approved picture lands the Northern Causeway in the ring's cutting and Bayshore East on "
    "the crest, where exit lanes have no room. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
