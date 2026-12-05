r"""tools/z3b_goes.py (contract Zb / Z3b, 2026-11-23): what 72_district_C.lua's "clear" would move, counted on the place's
dump (tools/z3b_place_dump.py of the main place's local copy): the road folders of the chains that go, the fill buildings,
palms and roadside trees, sidewalk pieces and signal / stop-sign poles inside the district's outline (the layout's
W.Z3b.seam); and what else stands inside (never moved). For reports/Z3b.md; 72 "dry" gives the real counts in the place.

    python -I tools/z3b_goes.py <place.json> <z3b_dump.json> <out_dir>
"""
import collections
import json
import os
import sys

PL = json.load(open(sys.argv[1]))
D1 = json.load(open(sys.argv[2]))
Z = json.load(open(os.path.join(sys.argv[3], "z3b_district.json")))
S = D1["z3b"]["seam"]
SEAM = [(S[i], S[i + 1]) for i in range(0, len(S), 2)]
GONE = set(Z["gone"])


def inside(poly, p):
    ins = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


own = PL["owners"]
road_parts = collections.Counter()
road_lights = 0
inside_parts = collections.Counter()
for p in PL["parts"]:
    o = own[p[0]]
    bits = o.split(".")
    if o.startswith("Roads.MXSouth.") and bits[2] in GONE:
        road_parts[bits[2]] += 1
        continue
    if inside(SEAM, (p[3], p[5])):
        inside_parts[".".join(bits[:2])] += 1
for l in PL["lights"]:
    bits = l[4].split(".")
    if l[4].startswith("Roads.MXSouth.") and len(bits) > 2 and bits[2] in GONE:
        road_lights += 1
fill = [m for m in PL["models"] if m["folder"] == "FillC" and inside(SEAM, (m["rect"][0], m["rect"][1]))]
trees = collections.Counter(t["folder"] for t in PL["trees"] if inside(SEAM, (t["x"], t["z"])))
poles = collections.Counter(f["kind"] for f in PL["furniture"] if inside(SEAM, (f["x"], f["z"])))
fill_lights = 0
for l in PL["lights"]:
    if l[4].startswith("MXBuildings.FillC.") and inside(SEAM, (l[1], l[3])):
        fill_lights += 1
print("road folders that go: %d, their parts in the dump's box: %d, lights %d" % (len(road_parts), sum(road_parts.values()), road_lights))
print("  " + ", ".join("%s %d" % (k, v) for k, v in sorted(road_parts.items())))
print("fill buildings inside: %d (%d parts, %d lights by the dump)" % (len(fill), sum(m["parts"] for m in fill), sum(m["lights"] for m in fill)))
print("trees inside by folder: %s" % dict(trees))
print("poles inside by kind: %s" % dict(poles))
print("parts inside the outline by folder (the gone roads apart):")
for k, v in inside_parts.most_common():
    print("  %s %d" % (k, v))
