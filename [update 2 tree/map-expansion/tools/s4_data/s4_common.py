# s4_common.py  (contract S4, phase 1, 2026-11-24): the measured place and the district as data, for the S4 tools.
# Read-only on everything it loads (the coordinator's measure, the Z5 job's own data). Python 3.13, `python -I`.
#   GRID       the 64 points of reports/S4_measured_in_studio.txt: (x, z, parts today, lights today)
#   THINGS     stage_readback/S4_districtH_things.lua (JSON rows: what Map.MXBuildings / MXLand.DistrictH holds)
#   LAYOUT     tools/z5_data/layout_dump.json (the built layout's chains, walks, lots, buildings, trees ...)
#   GEN        tools/z5_data/gen.json (the chains' lamp steps, junctions and stop ends)
#   KITEST     tools/z5_data/kit_estimates.json (each kit building's parts at the district's cap and at the kit's own)
#   lamps()    the district's 80 street lamps, placed by city2/40_roads.lua's own rule (lamp step, gaps, sides)
import json
import math
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", ".."))
REACH = 1024.0
CAP_PARTS, CAP_LIGHTS = 12500, 165


def _read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def load_grid():
    txt = _read(os.path.join(MX, "reports", "S4_measured_in_studio.txt"))
    head = re.search(r"x\s+z(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)", txt)
    zs = [int(v) for v in head.groups()]
    pts = []
    for m in re.finditer(r"^\s+(\d{5})\s+((?:\d+/\d+\s*){8})$", txt, re.M):
        x = int(m.group(1))
        cells = re.findall(r"(\d+)/(\d+)", m.group(2))
        for z, (p, l) in zip(zs, cells):
            pts.append((float(x), float(z), int(p), int(l)))
    assert len(pts) == 64, len(pts)
    return pts


GRID = load_grid()
THINGS = json.loads(_read(os.path.join(MX, "stage_readback", "S4_districtH_things.lua")))
LAYOUT = json.loads(_read(os.path.join(MX, "tools", "z5_data", "layout_dump.json")))
GEN = json.loads(_read(os.path.join(MX, "tools", "z5_data", "gen.json")))
KITEST = {k["id"]: k for k in json.loads(_read(os.path.join(MX, "tools", "z5_data", "kit_estimates.json")))}

# THE LOTS (the measure: Map.MXLand.DistrictH.Pavings "Lot")
LOTS = {
    "bank": {"c": (12192.0, -4624.0), "w": 50.0, "d": 80.0, "door": (12192.0, -4584.0), "front": (0.0, 1.0)},
    "shop1": {"c": (12384.0, -4479.0), "w": 50.0, "d": 50.0, "door": (12384.0, -4504.0), "front": (0.0, -1.0)},
    "shop2": {"c": (11800.0, -4479.0), "w": 50.0, "d": 50.0, "door": (11800.0, -4504.0), "front": (0.0, -1.0)},
}


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def within(p, q, r=REACH):
    return dist(p, q) <= r


# ---- the street lamps, by city2/40_roads.lua's rule (lines 104-258): along each chain's arc (3D, as the layer sums it),
# side +1 from lampStep / 2, side -1 from lampStep, every lampStep; none inside a lamp gap: a crossing the chain runs
# through (its node, +- half + 16), a stop end (14 from the end); at w / 2 + 3 off the middle line, on the side's right.
def lamps():
    gen = {c["n"]: c for c in GEN["chains"]}
    # the junctions a chain runs through (C.world fills ch.junctions from the network: a node of this chain, not its
    # first or last, that another chain also has): half = that chain's half width + 2 (gen.json's own `j` rows say 28
    # for a 52-wide crossing)
    owners = {}
    for ch in LAYOUT["chains"]:
        for k, nd in enumerate(ch["nodes"]):
            owners.setdefault(nd, []).append((ch["name"], k, ch["width"]))
    out = []
    for ch in LAYOUT["chains"]:
        g = gen[ch["name"]]
        pts = ch["pts"]
        n = len(pts)
        arc = [0.0]
        for i in range(n - 1):
            a, b = pts[i], pts[i + 1]
            arc.append(arc[-1] + math.dist(a, b))
        total = arc[-1]
        gaps = []
        seen = set()
        for j in g.get("j") or []:
            at = arc[j["i"] - 1]
            gaps.append((at - j["half"] - 16, at + j["half"] + 16))
            seen.add(j["i"] - 1)
        for k, nd in enumerate(ch["nodes"]):
            if k in seen or k >= n:
                continue
            others = [o for o in owners.get(nd, []) if o[0] != ch["name"]]
            if others and 0 < k < n - 1:
                half = max(o[2] for o in others) / 2 + 2
                gaps.append((arc[k] - half - 16, arc[k] + half + 16))
            elif others and k in (0, n - 1):
                # (a chain's end at a junction: 40_roads' stop ends or end gaps keep 14 clear; a through chain there is
                # the other's crossing, counted on that chain)
                half = max(o[2] for o in others) / 2 + 2
                if k == 0:
                    gaps.append((-1, half + 16))
                else:
                    gaps.append((total - half - 16, total + 1))
        if g.get("s0"):
            gaps.append((-1, 14))
        if g.get("s1"):
            gaps.append((total - 14, total + 1))
        step = g.get("ls") or 160
        w = ch["width"]
        nxt = {1: step / 2, -1: step}
        for i in range(n - 1):
            A0, A1 = arc[i], arc[i + 1]
            ln = A1 - A0
            if ln < 0.05:
                continue
            a, b = pts[i], pts[i + 1]
            tx, tz = (b[0] - a[0]) / ln, (b[2] - a[2]) / ln
            tl = math.hypot(tx, tz) or 1.0
            tx, tz = tx / tl, tz / tl
            rx, rz = -tz, tx
            for side in (1, -1):
                while nxt[side] < A1:
                    d = nxt[side]
                    if d >= A0 and not any(g0 <= d <= g1 for (g0, g1) in gaps):
                        u = (d - A0) / ln
                        x = a[0] + (b[0] - a[0]) * u + side * rx * (w / 2 + 3)
                        z = a[2] + (b[2] - a[2]) * u + side * rz * (w / 2 + 3)
                        y = a[1] + (b[1] - a[1]) * u
                        out.append({"x": x, "z": z, "y": y, "chain": ch["name"], "side": side, "at": d})
                    nxt[side] += step
    # (40_roads' cull: a lamp under a raised deck that reaches it; at the four bridges the lower boulevard's lamps
    # within 60 of the crossing: the design's "no lamp under a bridge")
    keep = []
    for L in out:
        under = False
        for br in LAYOUT["bridges"]:
            if L["chain"] == br["lower"] and math.hypot(L["x"] - br["x"], L["z"] - br["z"]) < 60:
                under = True
        if not under:
            keep.append(L)
    return keep


def kit_rows():
    rows = []
    for r in THINGS:
        if r["f"] == "MXBuildings.DistrictH" and r.get("kind") == "Kit":
            k = KITEST[r["n"]]
            rows.append({"id": r["n"], "x": r["x"], "z": r["z"], "parts": r["parts"], "own": k["partsAtCap"],
                         "storeys": k["storeys"], "w": k["w"], "d": k["d"]})
    return rows


def in_poly(x, z, poly):
    inside = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z):
            xi = x1 + (z - z1) * (x2 - x1) / (z2 - z1)
            if xi > x:
                inside = not inside
    return inside


def court_trees():
    # the trees standing on a court's paving (the "court trees" Bowline's builder dropped first)
    courts = [[(c["q"][2 * i], c["q"][2 * i + 1]) for i in range(4)] for c in LAYOUT["pavings"] if c["kind"] == "court"]
    out = []
    for t in LAYOUT["trees"]:
        x, z = t[0], t[1]
        if any(in_poly(x, z, q) for q in courts):
            out.append({"x": x, "z": z, "model": t[3], "parts": 3 if t[3] == "Tree3" else 2})
    return out


if __name__ == "__main__":
    L = lamps()
    print("grid points", len(GRID), "worst", max(GRID, key=lambda g: g[2]))
    print("street lamps rebuilt by 40_roads' rule:", len(L), "(the measure: 80)")
    by = {}
    for l in L:
        by[l["chain"]] = by.get(l["chain"], 0) + 1
    print(by)
    print("kit buildings", len(kit_rows()), "court trees", len(court_trees()))
