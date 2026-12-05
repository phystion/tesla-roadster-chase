# tools/z5_overlap.py (contract Z5, phase 2): NOTHING NEW IN A THING THAT STAYS (offline proof). Every unit the planning
# session measured in the box round the district (tools/z5_data/measured.json: centre, size, yaw) that "clear" does NOT
# move, against everything the district lays (its decks as laid with their trims, sidewalks, retaining walls, pavings,
# the plaza, building footprints, trees, benches, THE RING's feet): a footprint overlap (2D boxes) where the heights
# overlap too. Writes tools/z5_data/z5_overlap_last.txt.
#   python -I z5_overlap.py
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z5_geo as G   # noqa: E402

DATA = os.path.join(HERE, "z5_data")
g = json.load(open(os.path.join(DATA, "gen.json"), encoding="utf-8"))
M = json.load(open(os.path.join(DATA, "measured.json"), encoding="utf-8"))
OUT = [tuple(p) for p in g["outline"]]
GONE = set(g["goneChains"])
CUT_X = g["cutX"]
GOES = {b["name"] for b in g["goesBuildings"]}
OLDJ = [tuple(v) for v in g["oldJunctions"].values()] if isinstance(g["oldJunctions"], dict) else [tuple(v) for v in g["oldJunctions"]]
KEEP = tuple(g["keepStop"])


def moved(u):
    """what 72_district_H.lua "clear" takes (its plan(), the same rules)"""
    p = u["path"]
    x, z = u["c"][0], u["c"][2]
    parts = p.split("/")
    if len(parts) >= 4 and parts[1] == "Roads" and parts[2] == "City2":
        if parts[3] in GONE:
            return True
        if parts[3] in ("OuterN", "OuterS") and x > CUT_X + 0.5:
            return True
    if p.endswith("City2Land/Signals") and (u.get("attrs") or {}).get("SignalJunction") in g["goneSignals"]:
        return True
    if p.endswith("City2Land/StopSigns"):
        b = (u.get("attrs") or {}).get("Base")
        bx, bz = (float(b.split(",")[0]), float(b.split(",")[2])) if b else (x, z)
        if abs(bx - KEEP[0]) < 3 and abs(bz - KEEP[1]) < 3:
            return False
        return any(math.hypot(bx - j[0], bz - j[1]) <= 45 for j in OLDJ)
    if p.endswith("City2Land/Woods"):
        return bool(u.get("inside"))
    if "City2Buildings" in p and u["name"] in GOES:
        return True
    return False


def box_poly(cx, cz, sx, sz, yaw):
    a = math.radians(yaw or 0)
    ux, uz = math.cos(a), -math.sin(a)
    vx, vz = math.sin(a), math.cos(a)
    hx, hz = sx / 2, sz / 2
    return [(cx + ux * hx * s + vx * hz * t, cz + uz * hx * s + vz * hz * t) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


stays = []
for u in M["units"]:
    if moved(u):
        continue
    stays.append((u, box_poly(u["c"][0], u["c"][2], u["s"][0], u["s"][2], u.get("yaw", 0)), u["c"][1] - u["s"][1] / 2, u["c"][1] + u["s"][1] / 2))
for b in M["buildings"]:
    if b["name"] in GOES:
        continue
    cx, cz = float(b["px"]), float(b["pz"])
    stays.append(({"path": "Map/City2Buildings/" + b["folder"], "name": b["name"]}, box_poly(cx, cz, float(b["sx"]), float(b["sz"]), float(b["yaw"])),
                  float(b["py"]), float(b["py"]) + float(b["sy"])))

new = []   # (poly, y0, y1, what)


def laid(c):
    pts = [(p[0], p[2]) for p in c["p"]]
    ys = [p[1] for p in c["p"]]
    if c.get("t0"):
        L0 = G.dist(pts[0], pts[1])
        ys[0] += (ys[1] - ys[0]) * c["t0"] / L0
        pts[0] = G.add(pts[0], G.mul(G.unit(G.sub(pts[1], pts[0])), c["t0"]))
    if c.get("t1"):
        L1 = G.dist(pts[-1], pts[-2])
        ys[-1] += (ys[-2] - ys[-1]) * c["t1"] / L1
        pts[-1] = G.add(pts[-1], G.mul(G.unit(G.sub(pts[-2], pts[-1])), c["t1"]))
    return pts, ys


for c in g["chains"]:
    pts, ys = laid(c)
    secs = G.sections(pts)
    for i in range(len(pts) - 1):
        h = c["w"] / 2
        q = [G.sec_point(secs[i], -h), G.sec_point(secs[i], h), G.sec_point(secs[i + 1], h), G.sec_point(secs[i + 1], -h)]
        new.append((q, min(ys[i], ys[i + 1]) - 1.6, max(ys[i], ys[i + 1]) + 0.4, "deck of " + c["n"]))
for w in g["walks"]:
    new.append((w["poly"], min(w["hs"]) - w["t"], max(w["hs"]), "sidewalk of " + w["ch"]))
for w in g["walls"]:
    a, b, o = w["a"], w["b"], w["out"]
    q = [tuple(a), tuple(b), (b[0] + o[0] * w["thick"], b[1] + o[1] * w["thick"]), (a[0] + o[0] * w["thick"], a[1] + o[1] * w["thick"])]
    new.append((q, w["bottom"], max(w["top0"], w["top1"]), "retaining wall of " + w["chain"]))
for pv in g["pavings"]:
    new.append((pv["poly"], pv["top"] - 1.8, pv["top"], "paving " + pv["name"]))
for b in g["buildings"]:
    fx, fz = b["fx"], b["fz"]
    ux, uz = -fz, fx
    hw, hd = b["w"] / 2, b["d"] / 2
    q = [(b["x"] + ux * hw * s + fx * hd * t, b["z"] + uz * hw * s + fz * hd * t) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    new.append((q, b["pad"] - 2, b["pad"] + 60, "building " + b["id"]))
for t in g["trees"]:
    new.append((box_poly(t["x"], t["z"], 3, 3, 0), t["y"], t["y"] + 30, "tree"))
for bn in g["benches"]:
    new.append((box_poly(bn["x"], bn["z"], 5, 2, 0), bn["y"], bn["y"] + 3, "bench"))
rg = g["ring"]
for sz in (-1, 1):
    zf = rg["z"] + sz * math.sqrt(((rg["rOut"] + rg["rIn"]) / 2) ** 2 - rg["hc"] ** 2)
    new.append((box_poly(rg["x"], zf, rg["depth"], 8, 0), -2, 6, "THE RING's foot"))

hits = []
for q, y0, y1, what in new:
    bbq = (min(p[0] for p in q), max(p[0] for p in q), min(p[1] for p in q), max(p[1] for p in q))
    for u, poly, uy0, uy1 in stays:
        bbu = (min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly))
        if bbq[1] < bbu[0] or bbu[1] < bbq[0] or bbq[3] < bbu[2] or bbu[3] < bbq[2]:
            continue
        if y1 < uy0 or uy1 < y0:
            continue
        try:
            area = G.convex_overlap_area(list(q), poly)
        except Exception:
            area = 0.0
        if area > 0.25:
            hits.append((what, u["path"] + "/" + u["name"], area, u.get("c")))
lines = ["things that stay (measured, not moved by \"clear\"): %d; pieces of the new build tested: %d; overlaps (over 0.25 studs2, heights meeting): %d" % (
    len(stays), len(new), len(hits))]
agg = {}
for what, thing, area, c in hits:
    key = (what.split(" of ")[0] if " of " in what else what.split(" ")[0], thing)
    a = agg.setdefault(key, [0, 0.0, c])
    a[0] += 1
    a[1] += area
for (what, thing), (n, area, c) in sorted(agg.items(), key=lambda kv: -kv[1][1]):
    lines.append("  %-16s in %-46s x%d, %.1f studs2%s" % (what, thing, n, area, "" if not c else " at (%.0f, %.0f, %.0f)" % (c[0], c[1], c[2])))
text = "\n".join(lines)
print(text)
open(os.path.join(DATA, "z5_overlap_last.txt"), "w", encoding="utf-8").write(text + "\n")
