# P1 ROUND 3 (2026-11-24, PEDS EVERYWHERE 2026-11-24): each chain side's WALKING BAND, clear of the kerb furniture.
# The user, told people walk through kerb trees, poles and Jackpot City's retaining walls: "Yes, fix them".
# For every chain side the generator would walk (tools/p1_data/chains.json + the generator's own rule, p1_walks.SIDE_OK),
# every obstacle of the new land (stage_readback/P1_obstacles*.lua: trunks, poles, retaining walls, posts, masts) near
# each of its edges is turned into the strip of the sidewalk it blocks for a walking body: the survey's own test
# (p1_obstacles.Obst.body_hit: the part's box grown 0.8 / 1.9 / 0.8 in its own frame against the body point 3.8 over the
# ped's level), as the box's 8 corners in the edge's frame (along, out from the kerb), kept when its height range holds
# the body point and its along range meets the edge. The band (centre c out from the kerb, half width hb) is chosen per
# chain side: inside the sidewalk part (from KERB_IN out to the sidewalk's width less BACK, clear of the building side),
# at least MIN_HB = 0.8 half wide (1.6 wide), where the most edge length is free; then widened while nothing more is lost
# (up to MAX_HB). An edge whose free strip does not hold the band goes in that side's `off` list.
# Writes tools/p1_data/bands.json: "chain|L" -> { c, hb, off = [edge places], free, len, edges }.
#   python -I p1_bands.py
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom
import p1_obstacles

HERE = os.path.dirname(os.path.abspath(__file__))
KERB_IN = 1.0  # the band's kerb-side edge at least this far in from the kerb (a body off every carriageway by 1, the proof's rule)
BACK = 1.0  # and its building-side edge this far in from the sidewalk's outer edge
MIN_HB = 0.8
MAX_HB = 2.0
STEP = 0.1
TOP = 0.4  # ROAD_TOP


def blocked_intervals(edge, side, obst_grid, hw):
    """Lateral intervals (out from the kerb) a body may not stand in anywhere along this edge."""
    A, B = edge["A"], edge["B"]
    dx, dz = B[0] - A[0], B[2] - A[2]
    L = math.hypot(dx, dz)
    ux, uz = dx / L, dz / L
    sg = 1 if side == "L" else -1
    nx, nz = -uz * sg, ux * sg
    mx, mz = (A[0] + B[0]) / 2, (A[2] + B[2]) / 2
    out = []
    for o in obst_grid.near(mx, mz, L / 2 + hw + 40):
        # 8 corners of the grown local box in the world
        g = p1_obstacles.GROW
        hx, hy, hz = o.s[0] / 2 + g[0], o.s[1] / 2 + g[1], o.s[2] / 2 + g[2]
        al, ah, ll, lh, yl, yh = math.inf, -math.inf, math.inf, -math.inf, math.inf, -math.inf
        for sx in (-hx, hx):
            for sy in (-hy, hy):
                for sz in (-hz, hz):
                    wx = o.c[0] + o.R[0][0] * sx + o.R[0][1] * sy + o.R[0][2] * sz
                    wy = o.c[1] + o.R[1][0] * sx + o.R[1][1] * sy + o.R[1][2] * sz
                    wz = o.c[2] + o.R[2][0] * sx + o.R[2][1] * sy + o.R[2][2] * sz
                    a = (wx - A[0]) * ux + (wz - A[2]) * uz
                    lat = (wx - A[0]) * nx + (wz - A[2]) * nz - hw
                    al, ah = min(al, a), max(ah, a)
                    ll, lh = min(ll, lat), max(lh, lat)
                    yl, yh = min(yl, wy), max(yh, wy)
        if ah < 0 or al > L:
            continue
        # the body point's height along this edge where the box is (the road's level + top + 3.8)
        f = max(0.0, min(1.0, ((al + ah) / 2) / L))
        y = A[1] + (B[1] - A[1]) * f + TOP + p1_obstacles.LIFT
        if y < yl - 0.5 or y > yh + 0.5:
            continue
        out.append((ll, lh, o))
    return out


def free_for(intervals, c, hb):
    lo, hi = c - hb, c + hb
    for a, b, _ in intervals:
        if b > lo and a < hi:
            return False
    return True


def main():
    net = p1_geom.load_net()
    nodes = net["nodes"]
    import p1_walks
    with open(os.path.join(HERE, "p1_data", "chains.json"), encoding="utf-8") as f:
        rows = json.load(f)
    obs = p1_obstacles.load()
    grid = p1_obstacles.Grid(obs)
    chainNodes = {c["name"]: c["nodes"] for c in net["chains"]}
    edgeOf = {}
    for e in net["edges"]:
        edgeOf[(e["a"], e["b"])] = e
    out = {}
    tot = {"sides": 0, "len": 0.0, "free": 0.0, "off": 0}
    for r in rows:
        if not p1_walks.side_ok(r):
            continue
        w = p1_walks.width_of(r)
        nl = chainNodes.get(r["chain"])
        if not nl:
            continue
        edges = []
        for i in range(len(nl) - 1):
            e = edgeOf.get((nl[i], nl[i + 1]))
            if not e or e["road"] != r["chain"]:
                continue
            A, B = nodes[e["a"]], nodes[e["b"]]
            L = math.hypot(B[0] - A[0], B[2] - A[2])
            if L < 1e-6:
                continue
            ed = {"A": A, "B": B, "L": L, "pos": i + 1}
            ed["iv"] = blocked_intervals(ed, r["side"], grid, e["width"] / 2)
            edges.append(ed)
        if not edges:
            continue
        lo_c, hi_c = KERB_IN + MIN_HB, w - BACK - MIN_HB
        best = None
        c = lo_c
        while c <= hi_c + 1e-9:
            free = sum(ed["L"] for ed in edges if free_for(ed["iv"], c, MIN_HB))
            key = (round(free, 3), -abs(c - w / 2))
            if best is None or key > best[0]:
                best = (key, c)
            c += STEP
        if best is None:
            # (no band fits the sidewalk at all: every edge off)
            out[r["chain"] + "|" + r["side"]] = {"c": w / 2, "hb": MIN_HB, "off": [ed["pos"] for ed in edges], "free": 0, "len": sum(ed["L"] for ed in edges), "edges": len(edges)}
            continue
        c = best[1]
        free0 = best[0][0]
        hb = MIN_HB
        while hb + STEP <= MAX_HB + 1e-9 and c - (hb + STEP) >= KERB_IN and c + (hb + STEP) <= w - BACK:
            free = sum(ed["L"] for ed in edges if free_for(ed["iv"], c, hb + STEP))
            if free + 1e-6 < free0:
                break
            hb += STEP
        off = [ed["pos"] for ed in edges if not free_for(ed["iv"], c, hb)]
        L = sum(ed["L"] for ed in edges)
        out[r["chain"] + "|" + r["side"]] = {"c": round(c, 2), "hb": round(hb, 2), "off": off, "free": round(free0, 1), "len": round(L, 1), "edges": len(edges), "w": w}
        tot["sides"] += 1
        tot["len"] += L
        tot["free"] += free0
        tot["off"] += len(off)
    with open(os.path.join(HERE, "p1_data", "bands.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=0)
    print("chain sides %d, edge length %.0f, free under the band %.0f (%.1f %%), edges taken out %d" % (tot["sides"], tot["len"], tot["free"], 100 * tot["free"] / max(tot["len"], 1), tot["off"]))


if __name__ == "__main__":
    main()
