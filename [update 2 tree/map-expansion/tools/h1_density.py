"""tools/h1_density.py (contract H1): the parts within 1,024 of a point round Highstep, as a model, to know the real
headroom for the city-kit buildings (the rule: at most 12,500 within 1,024 of any point).

THE MODEL: the place dump of the east before Highstep (tools/z4b_data/place_east.json, 21,749 parts with their owners)
less what Highstep's "clear" took out (72_district_E.lua's plan(): every fill building whose middle is inside the
outline, the kerb pines and sidewalk pieces inside it but on the seam's kept strips, the roadside trees inside it, the
five road folders that went) plus what Highstep laid (tools/z4b_data/z4b_blocks.json: terrace walls and piers, the
sidewalks (1,594 parts over the 605 pieces), the pavings, 311 pines of 2 parts, the props as built (fence panels of 12,
benches 3, lamps 3, stalls 3, the rest 1), the bell tower 15 and the fountain 17, the 349 part-built buildings as
chalet() makes them and the 35 catalogue ones with their pack's part count). Not in it: the 23 new road chains and the
streets over the ridge laid again (their parts unknown offline): the model's maximum on the builder's own "check" grid is
CALIBRATED to the measured 8,503 by one constant (the roads' share), added everywhere.
Then the rebuild (tools/h1_data/rebuild_plan.json): the old buildings' parts out, the kit buildings' in, at their middles.
    python -I tools/h1_density.py [plan.json]
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z4b_design as DZ  # noqa: E402  (the outline POLY)

PLACE = json.load(open(os.path.join(HERE, "z4b_data", "place_east.json")))
Z = json.load(open(os.path.join(HERE, "z4b_data", "z4b_blocks.json")))
PLANF = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "h1_data", "rebuild_plan.json")
PLAN = json.load(open(PLANF)) if os.path.exists(PLANF) else None
MEASURED = 8503
POLY = DZ.POLY
KEEP = [(15778, 15790, -1362, 1762), (15790, 16170, -1362, -1350), (15790, 16170, -1015, -955), (15790, 16170, 160, 240), (15790, 16170, 1355, 1415),
        (15790, 16170, 1750, 1762)]
GONE_ROADS = {"EWAv3", "EWSt3_2", "EWSt4_2", "EWSt6_2", "EWSt7_2"}


def inside(x, z):
    c = False
    n = len(POLY)
    for i in range(n):
        a, b = POLY[i], POLY[(i + 1) % n]
        if (a[1] > z) != (b[1] > z):
            xx = a[0] + (z - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
            if xx > x:
                c = not c
    return c


def kept(x, z):
    return any(k[0] - 1 <= x <= k[1] + 1 and k[2] - 1 <= z <= k[3] + 1 for k in KEEP)


models = {m["name"]: m for m in PLACE["models"]}
owners = PLACE["owners"]
pts = []  # (x, z, n)
removed = 0
for p in PLACE["parts"]:
    o = owners[p[0]]
    x, z = p[3], p[5]
    seg = o.split(".")
    if seg[0] == "MXBuildings" and seg[1].startswith("Fill") and len(seg) >= 3:
        m = models.get(seg[2])
        if m and inside(m["rect"][0], m["rect"][1]):
            removed += 1
            continue
    if o.startswith("MXLand.PalmsEW") and inside(x, z) and not kept(x, z):
        removed += 1
        continue
    if o.startswith("MXLand.Roadsideeast") and inside(x, z):
        removed += 1
        continue
    if o.startswith("MXLand.SidewalksEW") and inside(x, z) and not kept(x, z):
        removed += 1
        continue
    if seg[0] == "Roads" and len(seg) >= 3 and seg[2] in GONE_ROADS:
        removed += 1
        continue
    pts.append((x, z, 1))
base_dump = len(pts)
# Highstep's own parts
walks = Z["walks"]
per_walk = 1594 / len(walks)
for w in walks:
    xs = [q[0] for q in w["poly"]]
    zs = [q[1] for q in w["poly"]]
    pts.append((sum(xs) / len(xs), sum(zs) / len(zs), per_walk))
for wl in Z["walls"]:
    pts.append(((wl["a"][0] + wl["b"][0]) / 2, (wl["a"][1] + wl["b"][1]) / 2, 1))
for pr in Z["piers"]:
    pts.append((pr["p"][0], pr["p"][1], 1))
for pv in Z["pavings"]:
    if "box" in pv and pv["box"]:
        pts.append((pv["box"]["c"][0], pv["box"]["c"][1], 1))
    else:
        for t in pv.get("tris", []):
            pts.append(((t[0][0] + t[1][0] + t[2][0]) / 3, (t[0][1] + t[1][1] + t[2][1]) / 3, 2))
for t in Z["trees"]:
    pts.append((t["x"], t["z"], 2))
for p in Z["props"]:
    if p["kind"] == "fence":
        a, b = p["a"], p["b"]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        pts.append(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, max(1, math.ceil(L / 12))))
    else:
        n = {"bench": 3, "lamp": 3, "stall": 3}.get(p["kind"], 1)
        pts.append((p["x"], p["z"], n))
for s in Z["structs"]:
    pts.append((s["x"], s["z"], 15 if s["kind"] == "belltower" else 17))
PACKP = {"building_01": 40, "building_02": 11, "building_03": 22, "building_04": 35, "building_07": 28, "building_09": 33, "building_12": 38}
old_bld = []
for b in Z["buildings"]:
    if b["kind"] == "pack":
        pts.append((b["cx"], b["cz"], PACKP.get(b["model"], 30)))
    else:
        st = b.get("storeys") or 1
        n = 6 if b["kind"] == "barn" else 10 + (2 if st >= 2 else 0) + (4 if b["kind"] == "hall" else 2 if b["kind"] == "inn" else 0)
        old_bld.append((b["cx"], b["cz"], n, b["id"]))
GRID = [(x, z) for x in range(15000, 19601, 200) for z in range(-1600, 2001, 200)]


def within(c, items):
    s = 0.0
    for it in items:
        if (it[0] - c[0]) ** 2 + (it[1] - c[1]) ** 2 <= 1024 * 1024:
            s += it[2]
    return s


best, bestAt = -1, None
values = {}
for c in GRID:
    v = within(c, pts) + within(c, old_bld)
    values[c] = v
    if v > best:
        best, bestAt = v, c
# the place's own check measured its most, 8,503, at (16200, 400) (stage_readback/highstep_done.lua): the model there
# is lifted to it (the new roads and what the dump lacks), and that lift added everywhere (on the safe side)
MEASURED_AT = (16200, 400)
offset = MEASURED - values[MEASURED_AT]
print("the dump: %d parts kept of %d (%d taken out by Highstep's clear); Highstep's land, props and buildings added" % (base_dump, len(PLACE["parts"]), removed))
print("the model's most within 1,024 on the check's grid: %.0f at %s; at the measured most %s: %.0f, measured %d: the lift %+.0f" % (
    best, bestAt, MEASURED_AT, values[MEASURED_AT], MEASURED, offset))
if PLAN:
    newb = [(b["x"], b["z"], b["parts"]) for b in PLAN["buildings"]]
    keptIds = set(i for k in PLAN["kept"] for i in k)
    oldOut = [(x, z, n) for (x, z, n, i) in old_bld if i not in keptIds]
    after, afterAt = -1, None
    for c in GRID:
        v = values[c] - within(c, oldOut) + within(c, newb) + offset
        if v > after:
            after, afterAt = v, c
    tot = sum(b["parts"] for b in PLAN["buildings"])
    print("AFTER THE REBUILD (%d kit buildings, %d parts; the old %d): the most within 1,024 %.0f at %s (the rule: 12,500)" % (len(newb), tot, sum(n for (_, _, n) in oldOut),
                                                                                                after, afterAt))
    # the kit buildings' parts the rule allows in all, at the same layout, scaled: headroom
    print("headroom to 12,500 at that point: %.0f" % (12500 - after))
