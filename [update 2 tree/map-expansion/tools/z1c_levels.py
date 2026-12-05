# tools/z1c_levels.py (contract Z1c): the second half of tools/z1c_blocks.py (run by it, in its globals): each block's
# levels (terraces), how each stretch of a lot's edge meets its street (nothing, a paved bank, the sidewalk thickened
# down, a retaining wall), THE QUARTERDECK, THE MARKET and its ramp, the pavings, and the ground data.
#
# THE RULE FOR A LOT'S EDGE (the relief rule's point 4; the street's node height y beside it, the lot's level L; the
# sidewalk's top y + 0.8, the lot's ground L - 0.2):
#   |L - y| <= 1                  nothing: the lot's ground 0 .. 2 under the sidewalk's top (the flat city's 1.0 kerb)
#   lot higher, L - y <= 3.5      a paved BANK: the lot's ground eases down to the street's over 2.5 x its height
#   street higher, y - L <= 3     the sidewalk THICKENED down to 0.3 into the lot's ground: its own retaining wall
#   more                          a RETAINING WALL: solid, 6 thick on the lot's side of its edge, from 1.2 under the
#                                 lower side's ground to 1 over the higher side's top (a parapet)
CELL = 8.0            # the terrace search's step along a block's long axis
MIN_TERRACE = 72.0    # a terrace at least this long (a building's depth and more)
MAX_TERRACES = 4
CUT_COST = 120.0      # a terrace's cut wall: this, + its length x 3
BANK_MAX = 3.5        # a lot higher than its street by more than 1 and up to this: a bank
THICK_MAX = 3.0       # a street higher than its lot by more than 1 and up to this: the sidewalk thickened
BANK_SLOPE = 2.5      # a bank's run per stud of height
FIXED = {"B03": 6.0, "B07": -12.0}  # THE QUARTERDECK (raised) and THE MARKET (sunk)
KIND_GROUND = {"court": "Cobblestone", "yard": "Cobblestone", "carpark": "Asphalt", "garden": "Grass", "pocket": "Grass", "square": "Pavement"}


def frange(a, b, s):
    out, v = [], a
    while v <= b + 1e-9:
        out.append(round(v, 2))
        v += s
    return out


def treatment(L, y):
    """how a lot at level L meets a street at y: (kind, excess over the step)"""
    d = L - y
    if abs(d) <= STEP_OK:
        return None, 0.0
    if d > 0:
        return ("bank" if d <= BANK_MAX else "wall"), d - STEP_OK
    return ("thick" if -d <= THICK_MAX else "wall"), -d - STEP_OK


def edge_cost(L, y, ds):
    kind, e = treatment(L, y)
    base = 0.02 * abs(L - y) * ds  # (a tie-breaker: the level nearest its streets)
    if kind is None:
        return base
    if kind in ("bank", "thick"):
        return base + ds * (1.0 + 0.4 * e)
    return base + ds * (3.0 + e)


def chord_at(poly, t, u):
    """the lot's cross-section on the line dot(p, t) = u: its segments (pairs of points) inside the lot"""
    n = (-t[1], t[0])
    hits = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        da, db = dot(a, t) - u, dot(b, t) - u
        if (da > 0) != (db > 0) and abs(da - db) > 1e-12:
            s = da / (da - db)
            p = lerp(a, b, s)
            hits.append((dot(p, n), p))
    hits.sort()
    return [(hits[i][1], hits[i + 1][1]) for i in range(0, len(hits) - 1, 2)]


def plan_terraces(b):
    if b["id"] in FIXED:
        return [(-1e9, 1e9, FIXED[b["id"]])], "fixed"
    t, lot = b["axis"], b["lot"]
    us = [dot(p, t) for p in lot]
    u0, u1 = min(us), max(us)
    nC = max(1, int(math.ceil((u1 - u0) / CELL)))
    S = b["samples"]
    ys = [s[1] for s in S]
    Ls = frange(math.floor(min(ys)) - 1, math.ceil(max(ys)) + 1, 0.25)
    cost_c = [[0.0] * nC for _ in Ls]
    for (p, y, ds, wi) in S:
        c = min(nC - 1, max(0, int((dot(p, t) - u0) / CELL)))
        for li, L in enumerate(Ls):
            cost_c[li][c] += edge_cost(L, y, ds)
    P = []
    for li in range(len(Ls)):
        acc = [0.0]
        for c in range(nC):
            acc.append(acc[-1] + cost_c[li][c])
        P.append(acc)

    def tcost(i, j):
        best = (1e18, 0.0)
        for li, L in enumerate(Ls):
            v = P[li][j] - P[li][i]
            if v < best[0] - 1e-9:
                best = (v, L)
        return best
    minc = int(math.ceil(MIN_TERRACE / CELL))
    INF = 1e18
    best = [[INF] * (nC + 1) for _ in range(MAX_TERRACES + 1)]
    back = [[None] * (nC + 1) for _ in range(MAX_TERRACES + 1)]
    best[0][0] = 0.0
    cutc = {}
    for i in range(1, nC):
        segs = chord_at(lot, t, u0 + i * CELL)
        cutc[i] = CUT_COST + 3 * sum(length(sub(q, p)) for p, q in segs)
    for k in range(1, MAX_TERRACES + 1):
        for j in range(1, nC + 1):
            for i in range(0, j):
                if best[k - 1][i] >= INF:
                    continue
                if j - i < minc and not (i == 0 and j == nC):
                    continue
                tc, L = tcost(i, j)
                v = best[k - 1][i] + tc + (cutc[i] if i > 0 else 0.0)
                if v < best[k][j]:
                    best[k][j] = v
                    back[k][j] = (i, L)
    kbest = min(range(1, MAX_TERRACES + 1), key=lambda k: best[k][nC])
    out, j, k = [], nC, kbest
    while k > 0:
        i, L = back[k][j]
        out.append((u0 + i * CELL if i > 0 else -1e9, u0 + j * CELL if j < nC else 1e9, L))
        j, k = i, k - 1
    out.reverse()
    return out, "terraces %d" % len(out)


def terrace_of(b, p):
    u = dot(p, b["axis"])
    for i, (a, c, L) in enumerate(b["terraces"]):
        if a <= u < c:
            return i, L
    return len(b["terraces"]) - 1, b["terraces"][-1][2]


for b in BLOCKS:
    b["terraces"], b["how"] = plan_terraces(b)

# ------------------------------------------------------------------------------------------------- each lot edge's treatment
WALLS = []    # {a, b, n (into the lot), thick, bottom, top0, top1, block, run, side}
EDGES_T = {}  # block -> [ { a, b, n, y0, y1, kind: wall | bank | thick, L, w } ]: what the ground follows
run_id = [0]
for b in BLOCKS:
    EDGES_T[b["id"]] = []
    for wi in b["pieces"]:
        wk = WALKS[wi]
        q = wk["q"]
        l0, l1, k0, k1 = q[3], q[2], q[0], q[1]
        L_ = length(sub(l1, l0))
        if L_ < 0.5:
            continue
        inward = unit(sub(lerp(l0, l1, 0.5), lerp(k0, k1, 0.5)))  # (street -> lot)
        t = unit(sub(k1, k0)) if length(sub(k1, k0)) > 0.1 else unit(sub(l1, l0))
        Lk = length(sub(k1, k0))

        def yat(p, wk=wk, k0=k0, t=t, Lk=Lk):
            s = dot(sub(p, k0), t) / Lk if Lk > 0.1 else 0.5
            s = min(1.0, max(0.0, s))
            return wk["h0"] + (wk["h1"] - wk["h0"]) * s - WALKUP
        n = max(1, int(math.ceil(L_ / 1.0)))
        segs = []
        for i in range(n):
            pa, pb = lerp(l0, l1, i / n), lerp(l0, l1, (i + 1) / n)
            pm = lerp(pa, pb, 0.5)
            ti, L = terrace_of(b, pm)
            kind, e = treatment(L, yat(pm))
            segs.append((pa, pb, yat(pa), yat(pb), ti, L, kind))
        # the sidewalk thickened where its lot lies lower by a little: down to 0.3 into the lowest such lot ground
        lows = [s for s in segs if s[6] == "thick"]
        if lows:
            need = max(max(wk["h0"], wk["h1"]) - (s[5] - 0.2) + 0.3 for s in lows)
            wk["thick"] = max(wk["thick"], need)
            wk["deep"] = True
        i = 0
        while i < len(segs):
            if segs[i][6] is None:
                i += 1
                continue
            j = i
            while j + 1 < len(segs) and segs[j + 1][6] == segs[i][6] and segs[j + 1][4] == segs[i][4]:
                j += 1
            pa, pb = segs[i][0], segs[j][1]
            ya, yb = segs[i][2], segs[j][3]
            L, kind = segs[i][5], segs[i][6]
            if kind == "wall":
                lot_high = L > ya
                if lot_high:
                    top0 = top1 = L - 0.2 + PARAPET
                    bottom = min(ya, yb) - 0.2 - BURY
                else:
                    top0, top1 = ya + WALKUP + PARAPET, yb + WALKUP + PARAPET
                    bottom = L - 0.2 - BURY
                WALLS.append({"a": pa, "b": pb, "n": inward, "thick": WALL_T, "bottom": bottom, "top0": top0, "top1": top1, "block": b["id"],
                              "side": "lot" if lot_high else "street", "lot": L, "ya": ya, "yb": yb, "piece": wi})
            w = 0.0
            if kind == "bank":
                w = max(4.0, BANK_SLOPE * (L - max(ya, yb)))
            EDGES_T[b["id"]].append({"a": pa, "b": pb, "n": inward, "y0": ya, "y1": yb, "kind": kind, "L": L, "w": w, "piece": wi})
            i = j + 1
    # the terraces' cut walls (a step over 1 between two terraces; up to 3.5 a bank across)
    t = b["axis"]
    b["cuts"] = []
    for k in range(1, len(b["terraces"])):
        u = b["terraces"][k][0]
        La, Lb = b["terraces"][k - 1][2], b["terraces"][k][2]
        d = abs(La - Lb)
        kind = None if d <= STEP_OK else ("bank" if d <= BANK_MAX else "wall")
        b["cuts"].append({"u": u, "lo": La, "hi": Lb, "kind": kind, "w": max(4.0, BANK_SLOPE * d) if kind == "bank" else 0.0})
        if kind == "wall":
            for pa, pb in chord_at(b["lot"], t, u):
                WALLS.append({"a": pa, "b": pb, "n": t, "thick": WALL_T, "centred": True, "bottom": min(La, Lb) - 0.2 - BURY,
                              "top0": max(La, Lb) - 0.2 + PARAPET, "top1": max(La, Lb) - 0.2 + PARAPET, "block": b["id"], "side": "terrace",
                              "lot": max(La, Lb)})
# the runs: walls of one block whose ends meet, one Model each in the place (the ride-wall pass measures each as a building)
for w in WALLS:
    w["run"] = None
for b in BLOCKS:
    mine = [w for w in WALLS if w["block"] == b["id"] and w["side"] != "terrace"]
    for w in mine:
        if w["run"] is None:
            run_id[0] += 1
            w["run"] = run_id[0]
            stack = [w]
            while stack:
                x = stack.pop()
                for y in mine:
                    if y["run"] is None and (length(sub(x["b"], y["a"])) < 0.3 or length(sub(x["a"], y["b"])) < 0.3):
                        y["run"] = x["run"]
                        stack.append(y)
    for w in WALLS:
        if w["block"] == b["id"] and w["side"] == "terrace":
            run_id[0] += 1
            w["run"] = run_id[0]

# ------------------------------------------------------------------------------------------------- THE MARKET's ramp (B07)
# a ramp 20 wide from the middle of the market's longest street side, square into the court, from the sidewalk's top down
# to the court's paving at 9 % at most (vertical curves at both ends), a wall along each of its sides from the court's
# floor to 1 over the ramp
MK = BY_ID["B07"]
ML = FIXED["B07"]
side = max((wi for wi in MK["pieces"]), key=lambda wi: length(sub(WALKS[wi]["q"][2], WALKS[wi]["q"][3])))
wq = WALKS[side]
l0, l1 = wq["q"][3], wq["q"][2]
mid = lerp(l0, l1, 0.5)
k_mid = lerp(wq["q"][0], wq["q"][1], 0.5)
into = unit(sub(mid, k_mid))  # (from the street into the lot)
top_start = (wq["h0"] + wq["h1"]) / 2  # the sidewalk's top at the ramp's mouth
floor_top = ML + 0.6                    # the court's paving top
RAMP_G, RAMP_W = 0.09, 20.0
drop = top_start - floor_top
from z1c_lib import ramp_g as _rg, VCK as _VCK  # noqa: E402
Dr = None
for D in frange(40, 400, 1):
    g = _rg(D, drop)
    if g is not None and g <= RAMP_G:
        Dr = D
        break
g = _rg(Dr, drop)
T = g / _VCK
prof = []
n = int(math.ceil(Dr / 8.0))
for i in range(n + 1):
    u = Dr * i / n
    if u <= T:
        y = top_start - _VCK * u * u / 2
    elif u >= Dr - T:
        y = floor_top + _VCK * (Dr - u) ** 2 / 2
    else:
        y = top_start - (g * T / 2 + g * (u - T))
    prof.append((u, y))
RAMP = {"block": "B07", "start": mid, "dir": into, "w": RAMP_W, "len": Dr, "grade": g, "profile": prof, "side": 2.0, "piece": side,
        "floor": floor_top, "top": top_start}
# (the market's wall has a gap where the ramp leaves the sidewalk: the wall pieces on that piece's edge are cut round it)
cut_half = RAMP_W / 2 + RAMP["side"]
keep = []
for w in WALLS:
    if w.get("piece") == side and w["block"] == "B07":
        a, b2 = w["a"], w["b"]
        t = unit(sub(b2, a))
        ua, ub = dot(sub(a, mid), t), dot(sub(b2, mid), t)
        lo, hi = min(ua, ub), max(ua, ub)
        parts = []
        if lo < -cut_half:
            parts.append((lo, min(hi, -cut_half)))
        if hi > cut_half:
            parts.append((max(lo, cut_half), hi))
        Lw = length(sub(b2, a))
        for p0, p1 in parts:
            w2 = dict(w)
            pa, pb = add(mid, mul(t, p0)), add(mid, mul(t, p1))
            if ua > ub:
                pa, pb = pb, pa
            w2["a"], w2["b"] = pa, pb
            # (the cut piece's tops and street heights where its new ends are along the old piece)
            sa, sb = dot(sub(pa, a), t) / Lw, dot(sub(pb, a), t) / Lw
            w2["top0"] = w["top0"] + (w["top1"] - w["top0"]) * sa
            w2["top1"] = w["top0"] + (w["top1"] - w["top0"]) * sb
            if "ya" in w:
                w2["ya"] = w["ya"] + (w["yb"] - w["ya"]) * sa
                w2["yb"] = w["ya"] + (w["yb"] - w["ya"]) * sb
            keep.append(w2)
    else:
        keep.append(w)
WALLS = keep

# ------------------------------------------------------------------------------------------------- pavings (parts): the car parks, THE
# QUARTERDECK, THE MARKET; each terrace of a block its own, at its level + 0.6 (the courts, yards and gardens are the ground
# itself: paved terrain or grass)
def clip_terrace(b, a, c):
    poly = list(b["lot"])
    t = b["axis"]
    from z1c_lib import clip_halfplane as _clip  # noqa: E402
    if a > -1e8:
        poly = _clip(poly, mul(t, a), t, True)
    if c < 1e8 and len(poly) >= 3:
        poly = _clip(poly, mul(t, c), t, False)
    return poly


def inset_poly(poly, d):
    """a polygon moved in by d (each side's line moved in, corners by the meeting)"""
    n = len(poly)
    sgn = 1 if poly_area(poly) > 0 else -1
    lines = []
    for k in range(n):
        a, b2 = poly[k], poly[(k + 1) % n]
        dd = unit(sub(b2, a))
        if length(sub(b2, a)) < 0.5:
            continue
        nrm = (-dd[1] * sgn, dd[0] * sgn)
        lines.append((add(a, mul(nrm, d)), add(b2, mul(nrm, d))))
    out = []
    for k in range(len(lines)):
        p1, p2 = lines[k - 1]
        q1, q2 = lines[k]
        r, s = sub(p2, p1), sub(q2, q1)
        den = cross(r, s)
        if abs(den) < 1e-9:
            out.append(lerp(p2, q1, 0.5))
        else:
            out.append(add(p1, mul(r, cross(sub(q1, p1), s) / den)))
    return out


PAVINGS = []
for b in BLOCKS:
    if b["kind"] not in ("carpark", "square") and b["id"] != "B07":
        continue
    for k, (a, c, L) in enumerate(b["terraces"]):
        poly = clip_terrace(b, a, c)
        if len(poly) < 3:
            continue
        poly2 = inset_poly(poly, 1.0)
        if len(poly2) >= 3 and simple(poly2) and poly_area(poly2) * poly_area(poly) > 0:
            poly = poly2
        if not simple(poly):
            continue
        tris = ear_clip(poly)
        kind = "square" if b["kind"] == "square" else ("market" if b["id"] == "B07" else "carpark")
        PAVINGS.append({"block": b["id"], "terrace": k, "kind": kind, "level": L, "top": L + 0.6, "poly": poly, "tris": tris})

# ------------------------------------------------------------------------------------------------- the summary
wall_len = sum(length(sub(w["b"], w["a"])) for w in WALLS)
tallest = max((max(w["top0"], w["top1"]) - w["bottom"]) for w in WALLS) if WALLS else 0
res = {
    "blocks": [{"id": b["id"], "kind": b["kind"], "kerb": b["kerb"], "lot": b["lot"], "c": b["c"], "axis": b["axis"], "span": b["span"], "area": b["area"],
                "terraces": [[r2(t0) if abs(t0) < 1e8 else t0, r2(t1) if abs(t1) < 1e8 else t1, L] for t0, t1, L in b["terraces"]], "how": b["how"],
                "cuts": b["cuts"], "ymin": b["ymin"], "ymax": b["ymax"], "pieces": b["pieces"], "ground": KIND_GROUND.get(b["kind"], "Pavement")} for b in BLOCKS],
    "walks": WALKS, "walls": WALLS, "edges": EDGES_T, "abutments": ABUTS, "parapets": PARAPETS, "ramp": RAMP, "pavings": PAVINGS,
    "corner": {"%d,%d" % k: v for k, v in CORNER.items()}, "U": U, "V": V, "pulled": PULLED,
    "consts": {"step_ok": STEP_OK, "wall_t": WALL_T, "switch": GROUND_SWITCH, "parapet": PARAPET, "bury": BURY, "abut_t": ABUT_T,
               "bank_max": BANK_MAX, "thick_max": THICK_MAX, "bank_slope": BANK_SLOPE},
}
with open(os.path.join(DATA, "z1c_blocks.json"), "w") as fh:
    json.dump(res, fh)
kinds_len = {}
for bid, lst in EDGES_T.items():
    for e in lst:
        kinds_len[e["kind"]] = kinds_len.get(e["kind"], 0) + length(sub(e["b"], e["a"]))
for b in sorted(BLOCKS, key=lambda b: b["id"]):
    ws = [w for w in WALLS if w["block"] == b["id"]]
    tall = max([max(w["top0"], w["top1"]) - w["bottom"] for w in ws] or [0])
    print("%s %-8s %-12s levels %-30s walls %3d (%5.0f long, the tallest %4.1f)" % (b["id"], b["kind"], b["how"], " / ".join("%.2f" % L for _, _, L in b["terraces"]),
          len(ws), sum(length(sub(w["b"], w["a"])) for w in ws), tall))
print("edges by treatment (studs):", {k: round(v) for k, v in kinds_len.items()})
print("walls %d pieces, %.0f studs, runs %d, the tallest %.1f; thickened walks %d; walks %d (pulled %s); pavings %d (%d triangles); the market's ramp %.0f long at %.1f %%" % (
    len(WALLS), wall_len, run_id[0], tallest, sum(1 for w in WALKS if w.get("deep")), len(WALKS), PULLED, len(PAVINGS), sum(len(p["tris"]) for p in PAVINGS),
    RAMP["len"], 100 * RAMP["grade"]))
