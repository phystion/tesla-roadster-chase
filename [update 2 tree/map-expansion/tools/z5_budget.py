# tools/z5_budget.py (contract Z5, phase 2): THE BUDGET OFFLINE. Every part and light DOUBLE HELIX lays, counted the way
# its builders make them (city2/40_roads.lua: a deck chord is ONE box part when both its sections are square and in line
# (L.isBox), else two triangles = four wedges; a street lamp every lampStep a side outside the lamp gaps, 3 parts + 1
# light (C.lamp); paint is SurfaceGui frames, not parts. 72_district_H.lua: sidewalks (walkPiece3's count), retaining
# walls (1, or 2 with a sloped top), parapets, pavings, the plaza, its paths, the fountain (30), THE RING (2 per segment
# over the ground), the buildings (the catalogue's own parts; the kit's by tools/z5_kit.luau's real build), trees (Fall
# Tree1 2 / Tree3 3), benches (3); 45_signals: the 8 light poles (6 parts, no light) and the stop signs (2)), each at its
# place, summed within 1,024 studs of the district's seven circles and added to what the place holds there today WITHOUT
# what stands inside the district's edge (the planning session's measure, contract Z5 "Measured" 2). Writes
# tools/z5_data/budget.json (the picture's numbers).
#   python -I z5_budget.py
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z5_geo as G   # noqa: E402

DATA = os.path.join(HERE, "z5_data")
g = json.load(open(os.path.join(DATA, "gen.json"), encoding="utf-8"))
kit = {r["id"]: r for r in json.load(open(os.path.join(DATA, "kit_estimates.json"), encoding="utf-8"))}
CAP_P, CAP_L, R = 12500, 165, 1024.0
# today, within 1,024, WITHOUT everything inside the district's edge (parts, lights): contract Z5, "Measured" 2
BASE = {"THE RING": (847, 34), "DOCK BRIDGE": (1014, 55), "LAB BRIDGE": (863, 40), "CAPE BRIDGE": (886, 41),
        "GARDEN BRIDGE": (1109, 55), "the north fork": (1348, 60), "the south fork": (1331, 60)}
TODAY = {"THE RING": (2343, 104), "DOCK BRIDGE": (2170, 112), "LAB BRIDGE": (2282, 113), "CAPE BRIDGE": (2360, 115),
         "GARDEN BRIDGE": (2307, 109), "the north fork": (2066, 97), "the south fork": (2123, 96)}
TOP = 0.4

items = []   # (x, z, parts, lights, kind)


def add(x, z, p, l, kind):
    items.append((x, z, p, l, kind))


# ------------------------------------------------------------------------------------------------ roads (40_roads)
def laid(c):
    pts = [(p[0], p[2]) for p in c["p"]]
    if c.get("t0"):
        while len(pts) > 2 and G.dist(pts[0], pts[1]) < c["t0"] + 0.5:
            pts.pop(1)
        pts[0] = G.add(pts[0], G.mul(G.unit(G.sub(pts[1], pts[0])), c["t0"]))
    if c.get("t1"):
        while len(pts) > 2 and G.dist(pts[-1], pts[-2]) < c["t1"] + 0.5:
            pts.pop(-2)
        pts[-1] = G.add(pts[-1], G.mul(G.unit(G.sub(pts[-2], pts[-1])), c["t1"]))
    return pts


def in_any(d, gaps):
    return any(a <= d <= b for a, b in gaps)


road = {"decks": 0, "lamps": 0}
for c in g["chains"]:
    pts = laid(c)
    secs = G.sections(pts)
    n = len(pts)
    arc = [0.0]
    for i in range(n - 1):
        arc.append(arc[-1] + G.dist(pts[i], pts[i + 1]))
    total = arc[-1]
    ws = c.get("ws") or [c["w"]] * n
    for i in range(n - 1):
        w1, w2 = ws[i], ws[i + 1]
        k = 1 if G.is_box(secs[i], secs[i + 1]) else 4
        if abs(w1 - w2) >= 0.01:
            k += 8
        m = G.lerp(pts[i], pts[i + 1], 0.5)
        add(m[0], m[1], k, 0, "road deck")
        road["decks"] += k
    # lamps: lampGaps per side (the chain's own, junction marks, stop lines), every lampStep a side
    lg = [list(r) for r in (c.get("lg") or [])]
    js = c.get("j") or []
    jlist = [js[i:i + 1][0] for i in range(len(js))] if js and isinstance(js[0], dict) else []
    for j in jlist:
        at = arc[j["i"] - 1]
        lg.append([at - j["half"] - 16, at + j["half"] + 16])
    if c.get("s0"):
        lg.append([-1, 14])
    if c.get("s1"):
        lg.append([total - 14, total + 1])
    step = c["ls"]
    for side, start in ((1, step / 2), (-1, step)):
        d = start
        while d < total:
            if not in_any(d, lg):
                for i in range(n - 1):
                    if arc[i] <= d <= arc[i + 1]:
                        u = (d - arc[i]) / max(1e-9, arc[i + 1] - arc[i])
                        p = G.lerp(pts[i], pts[i + 1], u)
                        r = G.right_of(G.unit(G.sub(pts[i + 1], pts[i])))
                        w = ws[i] + (ws[i + 1] - ws[i]) * u
                        q = G.add(p, G.mul(r, side * (w / 2 + 3)))
                        add(q[0], q[1], 3, 1, "street lamp")
                        road["lamps"] += 1
                        break
            d += step

# the light poles of the two crossings (45_signals: 4 a crossing, 6 parts, no light) and the stop signs (2 parts) at the
# district's own junctions where a road gives way (tools/z5_gen.py's junction report: 12 approaches)
for key in ("XM", "XC"):
    j = g["junctions"][key]
    for dx, dz in ((-23.5, -29.5), (23.5, -29.5), (-23.5, 29.5), (23.5, 29.5)):
        add(j["x"] + dx, j["z"] + dz, 6, 0, "light pole")
STOPS = {"FN": 1, "FS": 1, "RCN": 2, "RMN": 2, "RMS": 2, "LT": 1, "CT": 1, "DK": 1, "GD": 1}
for key, k in STOPS.items():
    j = g["junctions"][key]
    for _ in range(k):
        add(j["x"], j["z"], 2, 0, "stop sign")


# ------------------------------------------------------------------------------------------------ 72_district_H's own
def walk_count(poly, hs):
    if len(poly) != 4:
        return 2 * (len(poly) - 2)
    k0, k1, l1, l0 = poly
    Lk = G.dist(k0, k1)
    if Lk < 0.1:
        return 2
    t = G.unit(G.sub(k1, k0))
    nrm = (-t[1], t[0])
    if G.dot(G.sub(l0, k0), nrm) < 0:
        nrm = (t[1], -t[0])
    w0, w1 = G.dot(G.sub(l0, k0), nrm), G.dot(G.sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return 4
    u0, u1 = G.dot(G.sub(l0, k0), t), G.dot(G.sub(l1, k0), t)
    if abs(hs[1] - hs[0]) >= 0.01 and (abs(u0) > 0.5 or abs(u1 - Lk) > 0.5):
        return 4
    return 1 + (1 if abs(u0) > 0.05 else 0) + (1 if abs(u1 - Lk) > 0.05 else 0)


for w in g["walks"]:
    c = (sum(p[0] for p in w["poly"]) / len(w["poly"]), sum(p[1] for p in w["poly"]) / len(w["poly"]))
    add(c[0], c[1], walk_count(w["poly"], w["hs"]) if w["whole"] else 2 * (len(w["poly"]) - 2), 0, "sidewalk")
for w in g["walls"]:
    m = G.lerp(w["a"], w["b"], 0.5)
    add(m[0], m[1], 2 if abs(w["top0"] - w["top1"]) > 0.05 else 1, 0, "retaining wall")
for p in g["parapets"]:
    m = G.lerp(p["a"], p["b"], 0.5)
    add(m[0], m[1], 1, 0, "parapet")
for pv in g["pavings"]:
    c = (sum(p[0] for p in pv["poly"]) / 4, sum(p[1] for p in pv["poly"]) / 4)
    add(c[0], c[1], 1, 0, "paving")
pl = g["plaza"]
add(pl["c"][0], pl["c"][1], 1 + len(g["paths"]) + 30, 0, "plaza, paths, fountain")
rg = g["ring"]
rm = (rg["rOut"] + rg["rIn"]) / 2
segs = sum(1 for a in range(0, 360, rg["step"]) if max(rg["hc"] + rm * math.sin(math.radians(a)), rg["hc"] + rm * math.sin(math.radians(a + rg["step"]))) >= -2)
add(rg["x"], rg["z"], 2 * segs, 0, "THE RING")
bparts = {"Pack": 0, "Kit": 0, "KitAtCap": 0}
for b in g["buildings"]:
    if b["kind"] == "Pack":
        p = int(b["parts"])
        bparts["Pack"] += p
    else:
        p = kit[b["id"]]["parts"]
        bparts["Kit"] += p
        bparts["KitAtCap"] += kit[b["id"]]["partsAtCap"]
    add(b["x"], b["z"], p, 0, "building " + b["kind"])
for t in g["trees"]:
    add(t["x"], t["z"], 2 if t["model"] == "Tree1" else 3, 0, "tree")
for bn in g["benches"]:
    add(bn["x"], bn["z"], 3, 0, "bench")

# ------------------------------------------------------------------------------------------------ what stays inside
# (the measure's "without the inside" took out every unit whose centre is inside the edge; these of them STAY: the
# beltway's 21 highway lamps on its inner side, the four barrier-end pieces at C2JE, AeroEast's stop sign there)
MEAS = json.load(open(os.path.join(DATA, "measured.json"), encoding="utf-8"))
stay = [0, 0]
for u in MEAS["units"]:
    if not u.get("inside"):
        continue
    keep = ("City2/BeltN" in u["path"] or "City2/BeltS" in u["path"] or "RoadFixes/Ends" in u["path"]
            or (u["name"] == "StopSign" and abs(u["c"][0] - g["keepStop"][0]) < 3 and abs(u["c"][2] - g["keepStop"][1]) < 3))
    if keep:
        add(u["c"][0], u["c"][2], int(u["parts"]), int(u["lights"]), "stays inside the edge")
        stay[0] += int(u["parts"])
        stay[1] += int(u["lights"])

# ------------------------------------------------------------------------------------------------ the circles
out = {"circles": [], "totals": {}}
own = [i for i in items if i[4] != "stays inside the edge"]
tot_p = sum(i[2] for i in own)
tot_l = sum(i[3] for i in own)
kinds = {}
for i in own:
    k = i[4].split(" ")[0] if i[4].startswith("building") else i[4]
    kinds.setdefault(i[4], [0, 0])
    kinds[i[4]][0] += i[2]
    kinds[i[4]][1] += i[3]
lines = []
lines.append("DOUBLE HELIX lays %d parts and %d lights in all (roads: %d deck parts, %d street lamps); inside the edge %d parts / %d lights stay (the beltway's lamps, its barrier ends, the stop sign at C2JE)" % (tot_p, tot_l, road["decks"], road["lamps"], stay[0], stay[1]))
for k, (p, l) in sorted(kinds.items(), key=lambda kv: -kv[1][0]):
    lines.append("  %-24s %6d parts %4d lights" % (k, p, l))
lines.append("buildings: Pack %d parts; kit %d at the district's caps (%d at the kit's own)" % (bparts["Pack"], bparts["Kit"], bparts["KitAtCap"]))
lines.append("within 1,024 (horizontal) of each circle: today / today without the inside / AFTER (the caps 12,500 parts, 165 lights)")
worst_p, worst_l = 0, 0
for name, cx, cz in g["circles"]:
    np_ = sum(i[2] for i in items if (i[0] - cx) ** 2 + (i[1] - cz) ** 2 <= R * R)
    nl = sum(i[3] for i in items if (i[0] - cx) ** 2 + (i[1] - cz) ** 2 <= R * R)
    b0 = BASE[name]
    after = (b0[0] + np_, b0[1] + nl)
    worst_p, worst_l = max(worst_p, after[0]), max(worst_l, after[1])
    out["circles"].append({"name": name, "x": cx, "z": cz, "today": TODAY[name], "base": b0, "new": [np_, nl], "after": after})
    lines.append("  %-14s (%5.0f, %6.0f): today %5d / %3d; without the inside %5d / %3d; the district's own %5d / %3d -> AFTER %5d / %3d" % (
        name, cx, cz, TODAY[name][0], TODAY[name][1], b0[0], b0[1], np_, nl, after[0], after[1]))
lines.append("the most after: %d parts (cap 12,500: %d to spare), %d lights (cap 165: %d to spare)" % (worst_p, CAP_P - worst_p, worst_l, CAP_L - worst_l))
out["totals"] = {"parts": tot_p, "lights": tot_l, "kinds": kinds, "buildings": bparts, "road": road, "worst": [worst_p, worst_l]}
json.dump(out, open(os.path.join(DATA, "budget.json"), "w", encoding="utf-8"), indent=1)
print("\n".join(lines))
open(os.path.join(DATA, "z5_budget_last.txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
