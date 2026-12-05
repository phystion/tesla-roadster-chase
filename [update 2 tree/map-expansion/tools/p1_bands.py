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
# ROUND 4 (P1b, 2026-11-24): trunks are their TRUE solids (p1_obstacles.TRUE_TRUNKS). `python -I p1_bands.py --keep
# p1_data/round3/bands.json` keeps each of round 3's bands and re-judges its edges; a band moves only when that frees more
# than REBAND_MIN studs and REBAND_SHARE of the side (writes p1_data/rebanded.json).
REBAND_MIN = 20.0
REBAND_SHARE = 0.05
# a moved band's building-side edge at least this far in from the sidewalk's outer edge. Building fronts are in no table.
# 2.0 was tried: Summit City's kerb pines stand mid-sidewalk (about 7 out on 12), so a band behind them must come within
# 1 .. 2 of the building line: 2.0 gave Summit 150 people, 1.0 gives 210. Kept at round 3's BACK = 1.0 (round 3's bands
# held ~29,000 studs within 2.0 of the building line and the second survey found no front there; its one prefab front,
# NH_357_F4b, stood 2.6+ into the walk and is closed now). See reports/P1.md ROUND 4.
REBAND_BACK = 1.0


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
        if p1_obstacles.EXACT:
            # (ROUND 5: see below; the body point's height where the part's centre is along the edge)
            f = max(0.0, min(1.0, ((o.c[0] - A[0]) * ux + (o.c[2] - A[2]) * uz) / L))
            y = A[1] + (B[1] - A[1]) * f + TOP + p1_obstacles.LIFT
            gy = g[1] + 0.5
            if y + gy < o.lo[1] or y - gy > o.hi[1]:
                continue
            ys = [y - gy + k * (2 * gy) / 16 for k in range(17)]
            pts = section_prism(o, ys, (y - gy, y + gy))
            if not pts:
                continue
            pl = []
            for wx0, wz0 in pts:
                for wx, wz in ((wx0 - g[0], wz0 - g[2]), (wx0 + g[0], wz0 - g[2]), (wx0 - g[0], wz0 + g[2]), (wx0 + g[0], wz0 + g[2])):
                    pl.append(((wx - A[0]) * ux + (wz - A[2]) * uz, (wx - A[0]) * nx + (wz - A[2]) * nz - hw))
            # (the blocked shape's hull CLIPPED to this edge's own length: a long part lying across or slanting past
            # the walk blocks only the strip it covers along THIS edge, not its whole width)
            poly = clip_along(hull(pl), 0.0, L)
            if not poly:
                continue
            out.append((min(p[1] for p in poly), max(p[1] for p in poly), o))
            continue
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
        if o.kind == "near":
            pts = section(o, (hx, hy, hz), (y - 0.5, y, y + 0.5))
            if not pts:
                continue
            al, ah, ll, lh = math.inf, -math.inf, math.inf, -math.inf
            for wx, wz in pts:
                a = (wx - A[0]) * ux + (wz - A[2]) * uz
                lat = (wx - A[0]) * nx + (wz - A[2]) * nz - hw
                al, ah = min(al, a), max(ah, a)
                ll, lh = min(ll, lat), max(lh, lat)
            if ah < 0 or al > L:
                continue
        out.append((ll, lh, o))
    return out


def hull(pts):
    pts = sorted(set((round(p[0], 4), round(p[1], 4)) for p in pts))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def clip_along(poly, a0, a1):
    # a convex polygon (along, lateral) clipped to a0 <= along <= a1
    def clip(poly, keep, edge):
        out = []
        n = len(poly)
        for i in range(n):
            p, q = poly[i], poly[(i + 1) % n]
            pi, qi = keep(p), keep(q)
            if pi:
                out.append(p)
            if pi != qi and q[0] != p[0]:
                t = (edge - p[0]) / (q[0] - p[0])
                out.append((edge, p[1] + (q[1] - p[1]) * t))
        return out
    if len(poly) < 3:
        return [p for p in poly if a0 - 1e-9 <= p[0] <= a1 + 1e-9]
    poly = clip(poly, lambda p: p[0] >= a0, a0)
    if not poly:
        return []
    return clip(poly, lambda p: p[0] <= a1, a1)


def section_prism(o, ys, slab):
    # ROUND 5: the part's prism (p1_obstacles.Obst.prism: a box, or a wedge's half) cut by the planes y = ys, plus its
    # vertices inside the slab: world (x, z) points whose hull is the part's footprint over the body's heights
    V, E, _ = o.prism()
    out = [(v[0], v[2]) for v in V if slab[0] <= v[1] <= slab[1]]
    for Y in ys:
        for i, j in E:
            p, q = V[i], V[j]
            if (p[1] - Y) * (q[1] - Y) <= 0 and p[1] != q[1]:
                t = (Y - p[1]) / (q[1] - p[1])
                out.append((p[0] + (q[0] - p[0]) * t, p[2] + (q[2] - p[2]) * t))
    return out


def section(o, h, ys, slab=None):
    # the points where the oriented box (half h)'s 12 edges cross the planes y = ys (world x, z), and its corners inside
    # the slab (y0, y1) if given
    corners = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                lx, ly, lz = sx * h[0], sy * h[1], sz * h[2]
                corners[(sx, sy, sz)] = (o.c[0] + o.R[0][0] * lx + o.R[0][1] * ly + o.R[0][2] * lz,
                                         o.c[1] + o.R[1][0] * lx + o.R[1][1] * ly + o.R[1][2] * lz,
                                         o.c[2] + o.R[2][0] * lx + o.R[2][1] * ly + o.R[2][2] * lz)
    edges = []
    for k, p in corners.items():
        for ax in range(3):
            if k[ax] == -1:
                q = list(k)
                q[ax] = 1
                edges.append((p, corners[tuple(q)]))
    out = []
    if slab:
        for p in corners.values():
            if slab[0] <= p[1] <= slab[1]:
                out.append((p[0], p[2]))
    for Y in ys:
        for p, q in edges:
            if (p[1] - Y) * (q[1] - Y) <= 0 and p[1] != q[1]:
                t = (Y - p[1]) / (q[1] - p[1])
                out.append((p[0] + (q[0] - p[0]) * t, p[2] + (q[2] - p[2]) * t))
            elif p[1] == q[1] == Y:
                out.append((p[0], p[2]))
                out.append((q[0], q[2]))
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
    # ROUND 4 (P1b): --keep <bands.json> = keep those bands (round 3's), re-judged with the true trunks
    keep, pinned, stay, moved, narrowed = None, set(), [], [], []
    if "--keep" in sys.argv:
        kp = sys.argv[sys.argv.index("--keep") + 1]
        with open(kp, encoding="utf-8") as f:
            keep = json.load(f)
        pp = os.path.join(os.path.dirname(os.path.abspath(kp)), "proof_off.json")
        # (ROUND 5: --nopin: P1_near holds the parts round 3's first-survey blockers stood for, so those sides may move too)
        if os.path.exists(pp) and "--nopin" not in sys.argv:
            with open(pp, encoding="utf-8") as f:
                why = json.load(f).get("why", {})
            for leg, w_ in why.items():
                if w_ == "blocker":
                    ch_, sd_, _ = leg.split("|")
                    pinned.add(ch_ + "|" + sd_)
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
        key_ = r["chain"] + "|" + r["side"]
        L_all = sum(ed["L"] for ed in edges)
        if keep is not None and key_ in keep:
            # ROUND 4 (P1b): round 3's band where it stands (its lines are the ones the Studio survey passed), its edges
            # judged again with the TRUE trunks; moved only when a band elsewhere frees REBAND_MIN more (and the side had
            # no leg round 3's survey blockers closed: those blockers are not in the tables any more)
            kb = keep[key_]
            kc, khb = kb["c"], kb["hb"]
            free_keep = sum(ed["L"] for ed in edges if free_for(ed["iv"], kc, khb))
            c = lo_c = KERB_IN + MIN_HB
            hi_c = w - REBAND_BACK - MIN_HB
            bestFree = -1.0
            while c <= hi_c + 1e-9:
                fr = sum(ed["L"] for ed in edges if free_for(ed["iv"], c, MIN_HB))
                bestFree = max(bestFree, fr)
                c += STEP
            # (ROUND 5: first a NARROWER band inside the kept one, where that frees more: its lines stay inside the strip
            # round 3's people walked and the Studio survey saw; only then is a move weighed against it)
            nb = None
            if khb > MIN_HB + 1e-9 and free_keep + 1e-6 < L_all:
                lo_k, hi_k = kc - khb, kc + khb
                best_s = None
                cc = lo_k + MIN_HB
                while cc <= hi_k - MIN_HB + 1e-9:
                    fr = sum(ed["L"] for ed in edges if free_for(ed["iv"], cc, MIN_HB))
                    kk = (round(fr, 3), -abs(cc - kc))
                    if best_s is None or kk > best_s[0]:
                        best_s = (kk, cc)
                    cc += STEP
                if best_s and best_s[0][0] > free_keep + 1e-6:
                    nc, nhb = best_s[1], MIN_HB
                    while nc - (nhb + STEP) >= lo_k - 1e-9 and nc + (nhb + STEP) <= hi_k + 1e-9 and sum(ed["L"] for ed in edges if free_for(ed["iv"], nc, nhb + STEP)) + 1e-6 >= best_s[0][0]:
                        nhb += STEP
                    nb = (round(nc, 2), round(nhb, 2), best_s[0][0])
            gain = bestFree - (nb[2] if nb else free_keep)
            if key_ in pinned or gain <= max(REBAND_MIN, REBAND_SHARE * L_all):
                if nb:
                    narrowed.append((key_, round(nb[2] - free_keep, 1)))
                    kc, khb, free_keep = nb
                off = [ed["pos"] for ed in edges if not free_for(ed["iv"], kc, khb)]
                stay.append((key_, round(free_keep - kb["free"], 1)))
                out[key_] = {"c": kc, "hb": khb, "off": off, "free": round(free_keep, 1), "len": round(L_all, 1), "edges": len(edges), "w": w, "kept": True, "free3": kb["free"], "off3": kb["off"]}
                tot["sides"] += 1
                tot["len"] += L_all
                tot["free"] += free_keep
                tot["off"] += len(off)
                continue
            moved.append((key_, round(gain, 1)))
        # (ROUND 4: a band moved off round 3's keeps REBAND_BACK from the building side: building fronts are not in the tables)
        back = REBAND_BACK if (keep is not None and key_ in keep) else BACK
        lo_c, hi_c = KERB_IN + MIN_HB, w - back - MIN_HB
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
        while hb + STEP <= MAX_HB + 1e-9 and c - (hb + STEP) >= KERB_IN and c + (hb + STEP) <= w - back:
            free = sum(ed["L"] for ed in edges if free_for(ed["iv"], c, hb + STEP))
            if free + 1e-6 < free0:
                break
            hb += STEP
        off = [ed["pos"] for ed in edges if not free_for(ed["iv"], c, hb)]
        L = sum(ed["L"] for ed in edges)
        out[r["chain"] + "|" + r["side"]] = {"c": round(c, 2), "hb": round(hb, 2), "off": off, "free": round(free0, 1), "len": round(L, 1), "edges": len(edges), "w": w}
        if keep is not None and key_ in keep:
            out[key_]["kept"] = False
            out[key_]["free3"] = keep[key_]["free"]
            out[key_]["off3"] = keep[key_]["off"]
        tot["sides"] += 1
        tot["len"] += L
        tot["free"] += free0
        tot["off"] += len(off)
    with open(os.path.join(HERE, "p1_data", "bands.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=0)
    print("chain sides %d, edge length %.0f, free under the band %.0f (%.1f %%), edges taken out %d" % (tot["sides"], tot["len"], tot["free"], 100 * tot["free"] / max(tot["len"], 1), tot["off"]))
    if keep is not None:
        with open(os.path.join(HERE, "p1_data", "rebanded.json"), "w", encoding="utf-8") as f:
            json.dump({"moved": dict(moved), "pinned": sorted(pinned), "narrowed": dict(narrowed)}, f, indent=0)
        print("ROUND 4/5: bands kept %d (pinned by round 3's survey blockers %d; narrowed inside themselves %d, freeing %.0f), moved %d (freeing %.0f studs more than their kept band would)" % (
            len(stay), len(pinned), len(narrowed), sum(g for _, g in narrowed), len(moved), sum(g for _, g in moved)))


if __name__ == "__main__":
    main()
