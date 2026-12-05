"""tools/h1_lots.py (contract H1): Highstep's part-built buildings as lots, read from the district's own data
(tools/z4b_data/z4b_blocks.json, the same numbers as layouts/east.lua's W.Z4b): per building its front's distance to the
nearest sidewalk, its gaps to its row neighbours, what stands within its footprint grown by 5, and the rows (consecutive
buildings of one block facing one way): the input of the rebuild's merge rule. Prints a summary.
    python -I tools/h1_lots.py
"""
import json
import math
import os
import collections

HERE = os.path.dirname(os.path.abspath(__file__))
Z = json.load(open(os.path.join(HERE, "z4b_data", "z4b_blocks.json")))
B = Z["buildings"]
own = [b for b in B if b["kind"] in ("chalet", "hall", "inn", "barn")]


def rect(b, grow=0.0, front=0.0):
    f = (b["fx"], b["fz"])
    u = (-f[1], f[0])
    hw, hd = b["w"] / 2 + grow, b["d"] / 2 + grow
    c = (b["cx"], b["cz"])
    # the front edge at c + f * hd (+ front)
    pts = []
    for su, sf in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        ext = hd + (front if sf > 0 else 0)
        pts.append((c[0] + u[0] * hw * su + f[0] * ext * sf, c[1] + u[1] * hw * su + f[1] * ext * sf))
    return pts


def sat(p, q):
    for poly in (p, q):
        n = len(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            ax, az = b[1] - a[1], a[0] - b[0]
            pa = [x * ax + z * az for x, z in p]
            qa = [x * ax + z * az for x, z in q]
            if max(pa) < min(qa) or max(qa) < min(pa):
                return False
    return True


walks = [w["poly"] for w in Z["walks"]]


def dist_to_walks(b):
    # the distance from the front edge's middle outward to the first sidewalk polygon (rays every 0.5 to 12)
    f = (b["fx"], b["fz"])
    c = (b["cx"] + f[0] * b["d"] / 2, b["cz"] + f[1] * b["d"] / 2)
    for k in range(0, 25):
        s = k * 0.5
        p = (c[0] + f[0] * s, c[1] + f[1] * s)
        for w in walks:
            # point in polygon
            inside = False
            n = len(w)
            for i in range(n):
                a, bb = w[i], w[(i + 1) % n]
                if (a[1] > p[1]) != (bb[1] > p[1]):
                    x = a[0] + (p[1] - a[1]) * (bb[0] - a[0]) / (bb[1] - a[1])
                    if x > p[0]:
                        inside = not inside
            if inside:
                return s
    return None


d_walk = collections.Counter()
for b in own:
    s = dist_to_walks(b)
    d_walk["none" if s is None else ("0" if s < 0.6 else ("<4" if s < 4 else "<12"))] += 1
print("front to the nearest sidewalk (outward):", dict(d_walk))

# rows: neighbours in one block facing one way, by distance along the row
by_block = collections.defaultdict(list)
for b in own:
    by_block[b["block"]].append(b)
pairs = []
for blk, bs in by_block.items():
    for i, a in enumerate(bs):
        for b in bs[i + 1:]:
            if a["fx"] * b["fx"] + a["fz"] * b["fz"] < math.cos(math.radians(12)):
                continue
            u = (-a["fz"], a["fx"])
            dx, dz = b["cx"] - a["cx"], b["cz"] - a["cz"]
            along = dx * u[0] + dz * u[1]
            across = dx * a["fx"] + dz * a["fz"]
            frontA = a["d"] / 2
            frontB = across + b["d"] / 2
            gap = abs(along) - (a["w"] + b["w"]) / 2
            if gap < 40 and abs(frontB - frontA) < 4 and abs(a["y"] - b["y"]) < 0.5:
                pairs.append((a["id"], b["id"], round(gap, 1), round(frontB - frontA, 1), blk))
gaps = collections.Counter(int(p[2] // 4) * 4 for p in pairs)
print("neighbour pairs (same block, facing within 12 deg, fronts within 4, same shelf):", len(pairs))
print("gaps (binned by 4):", sorted(gaps.items()))
# what stands near each lot
props = Z["props"]
trees = Z["trees"]
near = collections.Counter()
for b in own:
    r5 = rect(b, 5)
    n = 0
    for t in trees:
        p = [(t["x"] - 1, t["z"] - 1), (t["x"] + 1, t["z"] - 1), (t["x"] + 1, t["z"] + 1), (t["x"] - 1, t["z"] + 1)]
        if sat(r5, p):
            n += 1
    near["trees within 5: %d" % min(n, 3)] += 1
print(dict(near))
print("kinds:", collections.Counter(b["kind"] for b in own), "storeys:", collections.Counter(b.get("storeys") for b in own))
print("blocks:", len(by_block))
