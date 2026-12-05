"""Builds the copy's RoadNetwork module from MAIN's src/Shared/RoadNetwork.lua (read only) + the expansion block.

  python "[update 2 tree/map-update/tools/assemble_roadnetwork.py"

main's text is kept byte for byte; two things change:
  1. src/parts/RoadNetwork.expansion.lua is inserted right after the drawbridge edge (the last edge main adds), so
     every old edge keeps its index (1..538) and the lookup tables below include the new ones;
  2. the WorldBounds line gets the new bounds.
Output: map-update/src/ReplicatedStorage/Shared/RoadNetwork.lua (what tools/push.lua puts into the copy)."""
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
MAIN = os.path.join(ROOT, "src", "Shared", "RoadNetwork.lua")
PART = os.path.join(HERE, "..", "src", "parts", "RoadNetwork.expansion.lua")
OUT = os.path.join(HERE, "..", "src", "ReplicatedStorage", "Shared", "RoadNetwork.lua")

ANCHOR = 'addEdge("RW_BS", "RW_BN", { kind = "highway", road = "Ring" })\n'
OLD_BOUNDS = "RoadNetwork.WorldBounds = { min = V(-2300, -60, -1550), max = V(3600, 960, 2950) }\n"
NEW_BOUNDS = (
    "-- MAP UPDATE (local copy): was { min = V(-2300, -60, -1550), max = V(3600, 960, 2950) } (RoadNetwork.Expansion.OldBounds)\n"
    "RoadNetwork.WorldBounds = { min = V(-3700, -60, -4700), max = V(4700, 960, 2950) }\n"
)


def main():
    src = io.open(MAIN, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    part = io.open(PART, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    assert src.count(ANCHOR) == 1, "anchor (drawbridge edge) not found once in main's RoadNetwork"
    assert src.count(OLD_BOUNDS) == 1, "WorldBounds line not found once in main's RoadNetwork"
    i = src.index(ANCHOR) + len(ANCHOR)
    out = src[:i] + "\n" + part.rstrip("\n") + "\n" + src[i:]
    out = out.replace(OLD_BOUNDS, NEW_BOUNDS)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    io.open(OUT, "w", encoding="utf-8", newline="\n").write(out)
    print("wrote", os.path.relpath(OUT, ROOT), len(out), "bytes; main", len(src), "bytes; block", len(part), "bytes")


if __name__ == "__main__":
    sys.exit(main())
