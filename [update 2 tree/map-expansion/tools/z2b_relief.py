r"""tools/z2b_relief.py (contract Z2b, relief revision 2026-11-23, contracts/G1_relief_rule.md): STARBURST'S GROUND BESIDE ITS
STREETS. From the roads with their heights (tools/z2b_gen.py) and the blocks (tools/z2b_blocks.py):
- streetY(p): the street's height (its node's y: the deck's top is 0.4 over it) at a point of a deck's edge, read along that
  edge between its sections' corners (exactly as 40_roads.lua's decks stand: no bank, so a section's corners are at its
  centre's height);
- every sidewalk piece with its corners' heights (each piece follows its street: its top 0.8 over the street's y);
- each block's LEVEL (its paving's top 0.6 over it, a garden's grass 0.2 under it), the RETAINING WALLS where a block's
  lot meets its sidewalk ring off its level (a solid wall 5 thick on the lot's edge, from 1.2 under the lower ground to 1
  over the higher top), and the special pieces' data (THE MOUND on the circus' island, THE PIT's ramp, THE KICKER's
  marks).
    import z2b_relief as RL
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B  # noqa: E402
from z2b_geom import deck_edge, dist, sub, add, mul, unit, dot, lerp  # noqa: E402

TOP = 0.4
WALK_TOP = 0.8  # (a sidewalk's top over its street's y)
PAVE_TOP = 0.6  # (a paving's top over its block's level)
WALL_T = 5.0
WALL_MIN = 0.3  # (a lot more than this off its sidewalk gets a wall)

# ------------------------------------------------------------------------------------------------------------- streets
EDGES = []  # (x0, z0, y0, x1, z1, y1, chain)
for c in G.CH:
    ys = [p[1] for p in c["pts"]]
    for side in (1, -1):
        pl = deck_edge(c, side)
        if len(pl) != len(ys):
            continue
        for i in range(len(pl) - 1):
            EDGES.append((pl[i][0], pl[i][1], ys[i], pl[i + 1][0], pl[i + 1][1], ys[i + 1], c["name"]))
for c in G.BUILT["chains"]:
    if c["name"] in G.BYNAME and any(x is c for x in G.CH):
        continue
    if c["name"] in ("JStrip", "JSt1_0", "JSt1_1", "JDriveW2", "JCourtE2"):
        continue
    xs = [p[0] for p in c["pts"]]
    zs = [p[2] for p in c["pts"]]
    if max(xs) < -500 or min(xs) > 1500 or max(zs) < -5700 or min(zs) > -4000:
        continue
    for side in (1, -1):
        pl = deck_edge(c, side)
        for i in range(len(pl) - 1):
            EDGES.append((pl[i][0], pl[i][1], c["pts"][min(i, len(c["pts"]) - 1)][1], pl[i + 1][0], pl[i + 1][1],
                          c["pts"][min(i + 1, len(c["pts"]) - 1)][1], c["name"]))


def _seg(px, pz, e):
    x0, z0, y0, x1, z1, y1, _ = e
    dx, dz = x1 - x0, z1 - z0
    L2 = dx * dx + dz * dz
    t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, ((px - x0) * dx + (pz - z0) * dz) / L2))
    qx, qz = x0 + dx * t, z0 + dz * t
    return math.hypot(px - qx, pz - qz), y0 + (y1 - y0) * t


def streetY(p):
    """the street's y at a point on (or by) a deck's edge: the nearest edge's height there"""
    best, y = math.inf, 0.0
    for e in EDGES:
        if min(e[0], e[3]) - 3 > p[0] or max(e[0], e[3]) + 3 < p[0] or min(e[1], e[4]) - 3 > p[1] or max(e[1], e[4]) + 3 < p[1]:
            continue
        d, h = _seg(p[0], p[1], e)
        if d < best:
            best, y = d, h
    if best >= 0.6:
        # (a turning court's rim: the court is level at its lane's end)
        for c in G.CH:
            ct = c.get("court")
            if ct and abs(math.hypot(p[0] - ct["at"][0], p[1] - ct["at"][1]) - ct["r"]) < 0.6:
                return c["pts"][-1][1]
    assert best < 0.6, "no deck's edge at (%.1f, %.1f): %.2f" % (p[0], p[1], best)
    return y


# ------------------------------------------------------------------------------------------------------------- blocks
STEP = 1.0  # (a lot may sit up to this off its sidewalk with no wall: a kerb's step)
LEVEL_OVERRIDE = {"island": 0.0, "in4": -8.0}  # (THE PIT: the inner wedge between Queen and Jack Avenue, sunk under all its streets)
KERB_Y = {}  # block id -> [y at each kerb point]
LEVEL = {}
for b in B.BLOCKS:
    ys = [streetY(p) for p in b["kerb"]]
    KERB_Y[b["id"]] = ys
    if b["id"] in LEVEL_OVERRIDE:
        LEVEL[b["id"]] = LEVEL_OVERRIDE[b["id"]]
        continue
    # the level that keeps the most of the ring within a step of it (the lot meets most of its streets at their level:
    # buildings front those; walls where the rest runs higher or lower), the nearer to the mean on a tie
    n = len(ys)
    L = [dist(b["kerb"][i], b["kerb"][(i + 1) % n]) for i in range(n)]
    mean = sum((ys[i] + ys[(i + 1) % n]) / 2 * L[i] for i in range(n)) / sum(L)
    best = None
    for cand in sorted(set(round(v, 1) for v in ys)):
        score = 0.0
        for i in range(n):
            a, c2 = ys[i] - cand, ys[(i + 1) % n] - cand
            if abs(a) <= STEP and abs(c2) <= STEP:
                score += L[i]
        key = (round(score), -abs(cand - mean))
        if best is None or key > best[0]:
            best = (key, cand)
    LEVEL[b["id"]] = best[1]


def band_range(bid):
    ys = KERB_Y[bid]
    return min(ys), max(ys)


# ------------------------------------------------------------------------------------------------------------- sidewalks
WALKS3 = []  # [block id, [(x, top, z) ...]]: each piece's corners with its top (the street's y + 0.8)


def _rect_piece(q):
    """a quad whose inner side runs parallel to its kerb at one offset, square at both ends (a plain rectangle)"""
    if len(q) != 4:
        return False
    k0, k1, l1, l0 = q
    Lk = dist(k0, k1)
    if Lk < 0.1:
        return False
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    return abs(w0 - w1) < 0.01 and abs(u0) < 0.01 and abs(u1 - Lk) < 0.01


for b in B.BLOCKS:
    ys = KERB_Y[b["id"]]
    n = len(b["kerb"])
    run = None  # (the rectangle being grown: its four corners and their y)
    for i, q in enumerate(b["walks"]):
        j = (i + 1) % n
        hs = [ys[i], ys[j], ys[j], ys[i]] if len(q) == 4 else [ys[i], ys[j], ys[i]]
        if run and _rect_piece(q) and dist(run[0][1], q[0]) < 0.01 and dist(run[0][2], q[3]) < 0.01:
            # (in line with the last one and at its grade: the same rectangle grown)
            a, c = run[0][0], q[1]
            t1 = unit(sub(run[0][1], a))
            t2 = unit(sub(c, q[0]))
            g1 = (run[1][1] - run[1][0]) / dist(a, run[0][1])
            g2 = (hs[1] - hs[0]) / dist(q[0], c)
            if dot(t1, t2) > 1 - 1e-7 and abs(g1 - g2) < 1e-4:
                run = ([a, c, q[2], run[0][3]], [run[1][0], hs[1], hs[2], run[1][3]])
                continue
        if run:
            WALKS3.append([b["id"], [(run[0][k][0], run[1][k] + WALK_TOP, run[0][k][1]) for k in range(4)]])
            run = None
        if _rect_piece(q):
            run = (list(q), list(hs))
        else:
            WALKS3.append([b["id"], [(q[k][0], hs[k] + WALK_TOP, q[k][1]) for k in range(len(q))]])
    if run:
        WALKS3.append([b["id"], [(run[0][k][0], run[1][k] + WALK_TOP, run[0][k][1]) for k in range(4)]])


# ------------------------------------------------------------------------------------------------------------- the pieces
# THE MOUND: the circus' island raised round the Lucky Star: a plaza of radius 58 at +6 (its paving's top 6.6) in a stone
# ring wall (58 .. 61), reached by a spiral ramp (61 .. 85, 24 wide) climbing 6 at 9 % from the island's paving round to a
# level landing that opens onto the plaza (the ring wall has its gap there)
MOUND = {"c": (G.O[0], G.O[1]), "r": 58.0, "wall": 3.0, "y": 6.0, "rIn": 61.0, "rOut": 85.0, "side": 3.0,
         "a0": 200.0, "grade": 0.09, "landing": 14.0}


def mound_ramp():
    """the ramp's centre-line pieces: (azimuth, y of its paving's top over the island's paving) every 5 degrees from its
    foot (a0); a vertical curve of two pieces at each end; then the level landing"""
    m = MOUND
    rc = (m["rIn"] + m["rOut"]) / 2
    step = 5.0
    ds = rc * math.radians(step)
    g = [0.03, 0.06]
    pts = [(m["a0"], 0.0)]
    y, a = 0.0, m["a0"]
    while y < m["y"] - 1e-9:
        k = len(pts) - 1
        gi = g[k] if k < len(g) else m["grade"]
        left = m["y"] - y
        if left <= ds * (0.06 + 0.03) + 1e-9:
            gi = 0.06 if left > ds * 0.03 + 1e-9 else 0.03
        dy = min(gi * ds, left)
        y += dy
        a += step
        pts.append((a, round(y, 3)))
    land = []
    a2 = a
    while a2 < a + m["landing"] - 1e-9:
        a2 += step
        land.append((a2, m["y"]))
    return pts, land


RAMP_PTS, RAMP_LAND = mound_ramp()
MOUND["a1"] = RAMP_PTS[-1][0]
MOUND["a2"] = RAMP_LAND[-1][0] if RAMP_LAND else MOUND["a1"]

# THE PIT: the car park in the inner wedge between Queen and Jack Avenue (in4) sunk to -8 (its paving's top -7.4), walls
# round it (the generic walls: every street round it is higher), a straight ramp 24 wide down from the causeway's sidewalk
# (radially in at the wedge's middle azimuth): pieces 10 long, a vertical curve at each end, 9.5 % between
PIT = {"block": "in4", "az": (G.RAYS[4] + G.RAYS[5]) / 2, "w": 24.0, "grade": 0.095, "side": 2.0}


def inpoly(poly, p):
    ins = False
    n = len(poly)
    for i in range(n):
        a, c = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (c[1] > p[1]) and p[0] < a[0] + (c[0] - a[0]) * (p[1] - a[1]) / (c[1] - a[1]):
            ins = not ins
    return ins


def nearest_kerb(b, p):
    return min(b["kerb"], key=lambda k: dist(k, p))


def pit_ramp():
    b = [x for x in B.BLOCKS if x["id"] == PIT["block"]][0]
    th = math.radians(PIT["az"])
    d = (math.sin(th), -math.cos(th))  # (outward)
    r = G.R1 - G.W1 / 2
    while not inpoly(b["lot"], (G.O[0] + d[0] * r, G.O[1] + d[1] * r)):
        r -= 0.25
    top = streetY(nearest_kerb(b, (G.O[0] + d[0] * (r + 6), G.O[1] + d[1] * (r + 6)))) + WALK_TOP
    floor = LEVEL[b["id"]] + PAVE_TOP
    pts = [(r, top)]
    y = top
    gs = [0.03, 0.06]
    k = 0
    while y > floor + 1e-9:
        left = y - floor
        gi = gs[k] if k < len(gs) else PIT["grade"]
        if left <= 10 * (0.06 + 0.03) + 1e-9:
            gi = 0.06 if left > 10 * 0.03 + 1e-9 else 0.03
        dy = min(gi * 10, left)
        y -= dy
        pts.append((pts[-1][0] - 10, round(y, 3)))
        k += 1
    return d, pts


PIT_DIR, PIT_PTS = pit_ramp()

# THE KICKER: Chip Lane's crest (z2b_gen KICK): five stripes across the lane past the crest, red and white (painted)
KICKER = None
for c in G.CH:
    if c["name"] == G.KICK["lane"]:
        kp = [(q[0], q[2]) for q in c["pts"]]
        ks = [0.0]
        for i in range(1, len(kp)):
            ks.append(ks[-1] + dist(kp[i - 1], kp[i]))

        def along(t, kp=kp, ks=ks, c=c):
            for i in range(len(kp) - 1):
                if ks[i] <= t <= ks[i + 1]:
                    u = (t - ks[i]) / (ks[i + 1] - ks[i])
                    return lerp(kp[i], kp[i + 1], u), c["pts"][i][1] + (c["pts"][i + 1][1] - c["pts"][i][1]) * u, unit(sub(kp[i + 1], kp[i]))
            return kp[-1], c["pts"][-1][1], unit(sub(kp[-1], kp[-2]))
        marks = []
        for k in range(1, 6):
            at, y, t = along(G.KICK["at"] + 6 * k)
            nrm = (-t[1], t[0])
            hw = c["width"] / 2 - 2
            marks.append([at[0] - nrm[0] * hw, at[1] - nrm[1] * hw, at[0] + nrm[0] * hw, at[1] + nrm[1] * hw, round(y + TOP, 3), "red" if k % 2 else "white"])
        KICKER = {"lane": c["name"], "crest": along(G.KICK["at"])[0], "crestY": along(G.KICK["at"])[1], "marks": marks}


# ------------------------------------------------------------------------------------------------------------- walls
def walls():
    """every stretch of a lot's edge more than a step off its sidewalk: [block, x0, z0, x1, z1, bottom0, bottom1, top0, top1,
    run]; the Pit's ramp keeps its gap"""
    out = []
    run = 0
    for b in B.BLOCKS:
        if b["id"] == "island":
            continue
        ys = KERB_Y[b["id"]]
        lv = LEVEL[b["id"]]
        n = len(b["kerb"])
        prev = False
        for i in range(n):
            j = (i + 1) % n
            if b["deadEdges"][i]:
                prev = False
                continue
            a, c = b["inner"][i], b["inner"][j]
            if dist(a, c) < 0.05:
                continue
            m0, m1 = ys[i] - lv, ys[j] - lv
            if max(abs(m0), abs(m1)) <= STEP:
                prev = False
                continue
            if not prev:
                run += 1
            prev = True
            lot_top = lv + PAVE_TOP
            bot = [min(ys[i] - 0.2, lv - 0.2) - 1.2, min(ys[j] - 0.2, lv - 0.2) - 1.2]
            top = [max(ys[i] + WALK_TOP, lot_top) + 1.0, max(ys[j] + WALK_TOP, lot_top) + 1.0]
            out.append([b["id"], a[0], a[1], c[0], c[1], round(bot[0], 3), round(bot[1], 3), round(top[0], 3), round(top[1], 3), run])
    # (the Pit's ramp: its mouth through the wall along the causeway)
    th = PIT_DIR
    r0 = PIT_PTS[0][0]
    cx, cz = G.O[0] + th[0] * r0, G.O[1] + th[1] * r0
    nrm = (-th[1], th[0])
    half = PIT["w"] / 2
    keep = []
    for w in out:
        if w[0] != PIT["block"]:
            keep.append(w)
            continue
        pa, pb = (w[1], w[2]), (w[3], w[4])
        ua = dot(sub(pa, (cx, cz)), nrm)
        ub = dot(sub(pb, (cx, cz)), nrm)
        va = dot(sub(pa, (cx, cz)), th)
        vb = dot(sub(pb, (cx, cz)), th)
        if (abs(va) > 8 and abs(vb) > 8) or abs(ub - ua) < 1e-9:
            keep.append(w)
            continue
        lo_, hi_ = min(ua, ub), max(ua, ub)
        if hi_ <= -half or lo_ >= half:
            keep.append(w)
            continue
        for k0, k1 in ((lo_, -half), (half, hi_)):
            if k1 - k0 > 0.5:
                t0 = (k0 - ua) / (ub - ua)
                t1 = (k1 - ua) / (ub - ua)
                if t0 > t1:
                    t0, t1 = t1, t0
                q0, q1 = lerp(pa, pb, t0), lerp(pa, pb, t1)
                keep.append([w[0], q0[0], q0[1], q1[0], q1[1], w[5] + (w[6] - w[5]) * t0, w[5] + (w[6] - w[5]) * t1,
                             w[7] + (w[8] - w[7]) * t0, w[7] + (w[8] - w[7]) * t1, w[9]])
    return keep


def merge_walls(ws):
    out = []
    for w in ws:
        if out:
            v = out[-1]
            if v[0] == w[0] and v[9] == w[9] and abs(v[3] - w[1]) < 0.01 and abs(v[4] - w[2]) < 0.01:
                d1 = unit((v[3] - v[1], v[4] - v[2]))
                d2 = unit((w[3] - w[1], w[4] - w[2]))
                L1 = math.hypot(v[3] - v[1], v[4] - v[2])
                L2 = math.hypot(w[3] - w[1], w[4] - w[2])
                same = dot(d1, d2) > 1 - 1e-7
                # (the wall is a box with a flat top and bottom: one as long as both only where both tops and bottoms agree)
                flat_ok = max(abs(v[7] - w[7]), abs(v[8] - w[8]), abs(v[7] - w[8])) < 0.5 and max(abs(v[5] - w[5]), abs(v[6] - w[6])) < 0.5
                if same and flat_ok and L1 + L2 < 120:
                    out[-1] = [v[0], v[1], v[2], w[3], w[4], min(v[5], w[5]), min(v[6], w[6]), max(v[7], w[7]), max(v[8], w[8]), v[9]]
                    continue
        out.append(list(w))
    return out


WALLS = merge_walls(walls())


# ------------------------------------------------------------------------------------------------------------- the ground
def in_mound(x, z):
    """(where, ground y): 'plaza' / 'ramp' / 'landing', else (None, None)"""
    m = MOUND
    r = math.hypot(x - m["c"][0], z - m["c"][1])
    if r <= m["r"]:
        return "plaza", m["y"] - 0.2
    if r < m["r"] or r > m["rOut"] + 1e-9:
        return None, None
    a = math.degrees(math.atan2(x - m["c"][0], -(z - m["c"][1]))) % 360
    da = (a - m["a0"]) % 360
    if da <= m["a1"] - m["a0"] and r >= m["rIn"] - 1e-9:
        aa = m["a0"] + da
        for k in range(len(RAMP_PTS) - 1):
            if RAMP_PTS[k][0] <= aa <= RAMP_PTS[k + 1][0]:
                u = (aa - RAMP_PTS[k][0]) / (RAMP_PTS[k + 1][0] - RAMP_PTS[k][0])
                return "ramp", RAMP_PTS[k][1] + (RAMP_PTS[k + 1][1] - RAMP_PTS[k][1]) * u - 0.2
    if m["a1"] - m["a0"] < da <= m["a2"] - m["a0"]:
        return "landing", m["y"] - 0.2
    return None, None


def in_pit_ramp(x, z):
    """the ground under THE PIT's ramp (1 under its top), else None"""
    th = PIT_DIR
    v = (x - G.O[0]) * th[0] + (z - G.O[1]) * th[1]
    nrm = (-th[1], th[0])
    u = (x - G.O[0]) * nrm[0] + (z - G.O[1]) * nrm[1]
    if abs(u) > PIT["w"] / 2:
        return None
    r0, r1 = PIT_PTS[0][0], PIT_PTS[-1][0]
    if not (r1 <= v <= r0):
        return None
    for k in range(len(PIT_PTS) - 1):
        a, c = PIT_PTS[k], PIT_PTS[k + 1]
        if c[0] <= v <= a[0]:
            t = (a[0] - v) / (a[0] - c[0])
            return a[1] + (c[1] - a[1]) * t - 1.0
    return None


BLK = {b["id"]: b for b in B.BLOCKS}


def ground(x, z, deck_bed=1.4):
    """the district's ground at (x, z), as the layout's W.height gives it (None outside the seams): in a lot its level 0.2
    under (the paving on it; THE MOUND's plaza, ramp and landing and THE PIT's ramp their own); on a sidewalk its street's
    y 0.2 under; on a deck 1.4 under"""
    if not (-300 < x < 1300 and -5480 < z < -4200):
        return None
    for b in B.BLOCKS:
        if inpoly(b["lot"], (x, z)):
            if b["id"] == "island":
                where, y = in_mound(x, z)
                if where:
                    return y
            if b["id"] == PIT["block"]:
                y = in_pit_ramp(x, z)
                if y is not None:
                    return y
            return LEVEL[b["id"]] - 0.2
    best, y, half = math.inf, 0.0, 0.0
    for c in G.CH:
        if c.get("again"):
            continue
        p = c["pts"]
        for i in range(len(p) - 1):
            e = (p[i][0], p[i][2], p[i][1], p[i + 1][0], p[i + 1][2], p[i + 1][1], c["name"])
            d, h = _seg(x, z, e)
            if d < best:
                best, y, half = d, h, c["width"] / 2
    if best > 40:
        # (no district deck near: the main layout's own rule, the plain's level; 1.2 under it on a standing deck)
        for c in G.BUILT["chains"]:
            if c["name"] in ("JSt1_0", "JSt1_1", "JDriveW2", "JCourtE2"):
                continue
            p = c["pts"]
            for i in range(len(p) - 1):
                d, h = _seg(x, z, (p[i][0], p[i][2], 0, p[i + 1][0], p[i + 1][2], 0, c["name"]))
                if d < c["width"] / 2 - 5:
                    return -1.4
        return -0.2
    if best <= half:
        return y - deck_bed
    return y - 0.2


if __name__ == "__main__":
    for b in B.BLOCKS:
        lo, hi = band_range(b["id"])
        print("%-7s %-8s band y %6.2f .. %6.2f, level %6.2f" % (b["id"], b["kind"], lo, hi, LEVEL[b["id"]]))
    print("walls %d pieces in %d runs, up to %.1f high" % (len(WALLS), len(set(w[9] for w in WALLS)), max(max(w[7] - w[5], w[8] - w[6]) for w in WALLS)))
    print("the Mound's ramp %d pieces, a0 %.0f a1 %.0f a2 %.0f" % (len(RAMP_PTS) - 1, MOUND["a0"], MOUND["a1"], MOUND["a2"]))
    print("the Pit's ramp", PIT_PTS[0], "->", PIT_PTS[-1], len(PIT_PTS) - 1, "pieces")
    print("the Kicker", KICKER["crest"], len(KICKER["marks"]), "marks")
