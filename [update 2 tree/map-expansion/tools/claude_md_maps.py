"""Adds the maps step to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "THE MAPS (same day, 11:4xZ, under the lock): `UI/MapData` bounds x -2300 .. 15412, z -1550 .. 10712, with the south "
    "sea, the island's beach, the city's paving, the sample's footprints and `CoralKey` between `--[[MXB]]` .. "
    "`--[[MXE]]`; `UI/MinimapPOI` DISTRICTS + CORAL KEY (a name only: no badge); `UI/MapRoadNames` NAMES + Coast Bridge, "
    "Halo Bridge, Coral Loop; the same in `ServerStorage.MT2Assets.MapOriginals`; by "
    "`[update 2 tree\\map-expansion\\75_map.lua` (its \"undo\" takes it out; run it again after every stage). "
    "`94_map_check.lua` before -> after: tiles 132 -> 176, frames 2,486 -> 2,687, the whole-world zoom PC 0.088 -> "
    "0.047, phone 0.061 -> 0.027 (a highway 1.1 px there); not seen on screen. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
