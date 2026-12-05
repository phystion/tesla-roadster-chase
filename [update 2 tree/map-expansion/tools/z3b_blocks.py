r"""tools/z3b_blocks.py (contract Zb / Z3b, 2026-11-23): SEA FAN's BLOCKS from its streets (tools/z3b_gen.py's
z3b_district.json): every face of the street plan inside the district (bounded by the new streets, avenue 3, the ring road's
links and the ring road), its kerb (the decks' edges), its sidewalk ring (14 along the spine and avenue 3, 12 along the
streets, 8 along the lane, none along a link or the ring road), its lot (inside the ring), the block's kind and what
stands on it: 57_fill's catalogue buildings each turned to the street it fronts (L / U groups and pairs round paved
courts), pavings, lawns, palms, the furnished SQUARE, the lagoon's promenades and lido, the bridges' walkways. Writes
z3b_blocks.json next to the district file. Modelled on contract Z1b's tools/z1b_blocks.py (its face walk, offsets,
sidewalk cut and ear clipping are that file's); the kinds, the placing and the square are this district's.

    python -I tools/z3b_blocks.py <out_dir> <catalogue.json> <south_dump.json> <place_dump.json>
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import (add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, rect, polar, angle_of,  # noqa: E402
                      deck, in_quad)

OUT = sys.argv[1]
CAT = json.load(open(sys.argv[2]))
S = json.load(open(sys.argv[3]))
PL = json.load(open(sys.argv[4]))
Z = json.load(open(os.path.join(OUT, "z3b_district.json")))
F = tuple(Z["F"])
LAG = Z["lagoon"]
R1, R2, RL = Z["R1"], Z["R2"], Z["RL"]
rng = random.Random(3233)

WALK = {52: 14, 36: 12, 24: 8}
STAND = {c["name"]: c for c in S["chains"]}


def lagoon_dist(p):
    t, r = angle_of(F, p)
    if abs(t) <= LAG["span"]:
        return abs(r - LAG["r"])
    e = polar(F, LAG["r"], math.copysign(LAG["span"], t))
    return length(sub(p, e))


def wet(p, extra=0.0):
    return lagoon_dist(p) < LAG["half"] + extra


# ------------------------------------------------------------------------------------------------- the heights (contract G1)
# every new street's points carry its node heights (tools/z3b_gen.py's profiles); avenue 3, the links and the ring road stand
# at the sea's level (0). A sidewalk's top is its street's deck top + 0.4 (0.8 over the node); the ground by a street, a
# building's pad and a paving's ground are 0.2 under the node (as the flat district's -0.2 by its streets at 0).
def hkey(p):
    return (round(p[0], 3), round(p[1], 3))


HMAP = {}
for ch in Z["chains"]:
    for p, y in zip(ch["pts"], ch["ys"]):
        HMAP[hkey(p)] = y


def hv(p):
    return HMAP.get(hkey(p), 0.0)


SLINES = {s["name"]: [(tuple(s["pts"][i]), tuple(s["pts"][i + 1]), s["ys"][i], s["ys"][i + 1]) for i in range(len(s["pts"]) - 1)]
          for s in Z["streets"]}


def street_y(name, p):
    """the node height of street `name` at its centreline point nearest p (0 for a standing street)"""
    segs = SLINES.get(name)
    if not segs:
        return 0.0
    best, by = 1e18, 0.0
    for a, b, ya, yb in segs:
        d, u = seg_dist(p, a, b)
        if d < best:
            best, by = d, ya + (yb - ya) * u
    return by


def nearest_y(p, names):
    """the node height of the nearest of the given streets' centrelines at p"""
    best, by = 1e18, 0.0
    for name in names:
        for a, b, ya, yb in SLINES.get(name, []):
            d, u = seg_dist(p, a, b)
            if d < best:
                best, by = d, ya + (yb - ya) * u
    if best == 1e18:
        return 0.0
    return by


REL = Z["relief"]
CUT_HALF = REL["cut_half"]


def in_cut_zone(p):
    """over Lagoon Way's cutting where Pearl Lane bridges it"""
    t, r = angle_of(F, p)
    return abs(p[1] - F[1]) < CUT_HALF and p[0] < F[0] and abs(r - RL) < 40


# THE CUTTING: Lagoon Way runs due west from F (z = F's) below the land on both sides from the spine's junction plateau to
# the outer crescent's; its sidewalks' inner edges (CUT["edge"] off its middle line) carry the retaining walls, CUT["wall"]
# thick into the land (the terrain's 4-stud step stands inside them); nothing of a lot within CUT["keep"] of the middle line
AXW = next(ch["width"] for ch in Z["chains"] if ch["street"] == "Axis")
CUT = {"r0": 480.0, "r1": 935.0, "edge": AXW / 2 + WALK[AXW], "wall": 6.5}
CUT["keep"] = CUT["edge"] + CUT["wall"] + 2.0


def in_cut_band(p, extra=0.0):
    """within the cutting's walls (and `extra` beyond them), between the radii where Lagoon Way runs below the land"""
    if p[0] >= F[0]:
        return False
    r = length(sub(p, F))
    return CUT["r0"] <= r <= CUT["r1"] and abs(p[1] - F[1]) < CUT["edge"] + CUT["wall"] + extra


# ------------------------------------------------------------------------------------------------- the street plan
NODES = {}
EDGES = []
JNAMES = {j["name"] for j in Z["junctions"]}
KEEP = set(Z["seam_nodes"].values()) | set(Z["links"].values())


def add_edge(u, v, pts, half, walk, street, margin=0.0):
    NODES[u], NODES[v] = tuple(pts[0]), tuple(pts[-1])
    EDGES.append({"u": u, "v": v, "pts": [tuple(p) for p in pts], "half": list(half), "walk": walk, "street": street, "margin": margin})


for ch in Z["chains"]:
    pts = [tuple(p) for p in ch["pts"]]
    names = ch["nodes"]
    halfs = [w / 2 for w in ch["widths"]] if ch.get("widths") else [ch["width"] / 2] * len(pts)
    walk = 14 if ch["street"] == "Spine" else WALK[ch["width"]]
    cuts = [0] + [i for i in range(1, len(pts) - 1) if names[i] in JNAMES or names[i] in KEEP] + [len(pts) - 1]
    for a, b in zip(cuts[:-1], cuts[1:]):
        add_edge(names[a], names[b], pts[a:b + 1], halfs[a:b + 1], walk, ch["street"])


def stand_pts(name, n0, n1):
    c = STAND[name]
    i0, i1 = c["nodes"].index(n0), c["nodes"].index(n1)
    step = 1 if i1 >= i0 else -1
    return [(c["pts"][i][0], c["pts"][i][2]) for i in range(i0, i1 + step, step)], [c["nodes"][i] for i in range(i0, i1 + step, step)]


# avenue 3 (the seam): its four pieces between the five nodes, its west sidewalk re-laid with the district (14)
av3 = ["MXC_6478_5120", "MXC_6478_5585", "MXC_6478_6050", "MXC_6478_6515", "MXC_6478_6980"]
for a, b in zip(av3[:-1], av3[1:]):
    pts, _ = stand_pts("CAv3", a, b)
    add_edge(a, b, pts, [26, 26], 14, "Av3")
# the links: no sidewalk, the lot 12 off their decks (grass)
for lk in ("CLink0", "CLink1", "CLink2", "CLink3", "CLink10", "CLink12", "CLink14"):
    c = STAND[lk]
    pts = [(p[0], p[2]) for p in c["pts"]]
    add_edge(c["nodes"][0], c["nodes"][-1], pts, [c["width"] / 2] * len(pts), 0, lk, margin=12)
# the ring road from link 2's node (MXCR_06) west and round to link 3's (MXCR_48): the lot 70 off its middle line
ring = STAND["CRing"]
rn = ring["nodes"][:-1]
rp = [(p[0], p[2]) for p in ring["pts"][:-1]]
i0, i1 = rn.index("MXCR_06"), rn.index("MXCR_48")
seq = []
k = i0
while True:
    seq.append(k)
    if k == i1:
        break
    k = (k - 1) % len(rn)
stops = {"MXCR_06", "MXCR_02", "MXCR_63", "MXCR_61", "MXCR_59", "MXCR_52", "MXCR_48"}
cur = [seq[0]]
for k in seq[1:]:
    cur.append(k)
    if rn[k] in stops:
        add_edge(rn[cur[0]], rn[cur[-1]], [rp[i] for i in cur], [33] * len(cur), 0, "Ring", margin=37)
        cur = [k]

# THE CROSSING (no junction: Pearl Lane bridges Lagoon Way's cutting): both edges split at the point where their middle
# lines cross, at a node of the plan only (XC), so the four blocks round it are faces as at a junction; their sidewalks do
# not turn there: each runs straight on through it (the lane's over the cutting, the axis's under the bridge)
XC = "XC_LANE_AXIS"


def split_at_crossing():
    x = None
    for ea in EDGES:
        if ea["street"] != "Lane" or x is not None:
            continue
        for eb in EDGES:
            if eb["street"] != "Axis" or x is not None:
                continue
            for i in range(len(ea["pts"]) - 1):
                a1, a2 = ea["pts"][i], ea["pts"][i + 1]
                for k in range(len(eb["pts"]) - 1):
                    b1, b2 = eb["pts"][k], eb["pts"][k + 1]
                    r_, s_ = sub(a2, a1), sub(b2, b1)
                    den = cross(r_, s_)
                    if abs(den) < 1e-9:
                        continue
                    t_ = cross(sub(b1, a1), s_) / den
                    u_ = cross(sub(b1, a1), r_) / den
                    if -1e-9 <= t_ <= 1 + 1e-9 and -1e-9 <= u_ <= 1 + 1e-9 and x is None:
                        x = add(a1, mul(r_, t_))
    assert x is not None, "Pearl Lane and Lagoon Way do not cross"
    # (a point of either street within 1e-3 of it is the crossing itself)
    for e in EDGES:
        if e["street"] in ("Lane", "Axis"):
            for p in e["pts"]:
                if length(sub(p, x)) < 1e-3:
                    x = p
    for e in list(EDGES):
        if e["street"] not in ("Lane", "Axis"):
            continue
        pts = e["pts"]
        hit = [m for m, p in enumerate(pts) if length(sub(p, x)) < 1e-9]
        if hit:
            m = hit[0]
            if m == 0:
                e["u"] = XC
                continue
            if m == len(pts) - 1:
                e["v"] = XC
                continue
            p0, p1 = pts[: m + 1], pts[m:]
            h0, h1 = e["half"][: m + 1], e["half"][m:]
        else:
            j = next((k for k in range(len(pts) - 1) if seg_dist(x, pts[k], pts[k + 1])[0] < 1e-6), None)
            if j is None:
                continue
            p0, p1 = pts[: j + 1] + [x], [x] + pts[j + 1:]
            h0, h1 = e["half"][: j + 1] + [e["half"][j]], [e["half"][j]] + e["half"][j + 1:]
        EDGES.append({"u": XC, "v": e["v"], "pts": p1, "half": h1, "walk": e["walk"], "street": e["street"], "margin": e["margin"]})
        e["v"], e["pts"], e["half"] = XC, p0, h0
    NODES[XC] = x
    n_at = sum((e["u"] == XC) + (e["v"] == XC) for e in EDGES)
    assert n_at == 4, "the crossing joins %d edge ends, not 4" % n_at
    return x


XC_P = split_at_crossing()

# ------------------------------------------------------------------------------------------------- faces
out_edges = {}
for ei, e in enumerate(EDGES):
    out_edges.setdefault(e["u"], []).append((ei, 1))
    out_edges.setdefault(e["v"], []).append((ei, -1))


def half_edge_pts(ei, sgn):
    e = EDGES[ei]
    return (e["pts"], e["half"]) if sgn == 1 else (e["pts"][::-1], e["half"][::-1])


def leave_angle(ei, sgn):
    pts, _ = half_edge_pts(ei, sgn)
    d = sub(pts[1], pts[0])
    return math.atan2(d[1], d[0])


for n in out_edges:
    out_edges[n].sort(key=lambda h: leave_angle(*h))
used = set()
FACES = []
for ei in range(len(EDGES)):
    for sgn in (1, -1):
        if (ei, sgn) in used:
            continue
        face, h, guard = [], (ei, sgn), 0
        while h not in used:
            used.add(h)
            face.append(h)
            e = EDGES[h[0]]
            v = e["v"] if h[1] == 1 else e["u"]
            lst = out_edges[v]
            k = lst.index((h[0], -h[1]))
            h = lst[(k - 1) % len(lst)]
            guard += 1
            assert guard < 2000
        FACES.append(face)


def face_poly(face):
    pts, half, walk, marg, strs = [], [], [], [], []
    for ei, sgn in face:
        p, h = half_edge_pts(ei, sgn)
        for k in range(len(p) - 1):
            pts.append(p[k])
            half.append((h[k], h[k + 1]))
            walk.append(EDGES[ei]["walk"])
            marg.append(EDGES[ei]["margin"])
            strs.append(EDGES[ei]["street"])
    return pts, half, walk, marg, strs


def inside(poly, p):
    ins = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def edge_dist(poly, p):
    return min(seg_dist(p, poly[i], poly[(i + 1) % len(poly)])[0] for i in range(len(poly)))


faces = []
for f in FACES:
    pts, half, walk, marg, strs = face_poly(f)
    faces.append((poly_area(pts), f, pts, half, walk, marg, strs))
sign_inner = 1 if sum(1 for t in faces if t[0] > 0) > sum(1 for t in faces if t[0] < 0) else -1
inner = [t for t in faces if t[0] * sign_inner > 0 and "Ring" not in t[6] or (t[0] * sign_inner > 0 and set(t[6]) & {"Beach", "Outer"})]
# (a face of the district: west of avenue 3's line; the big outer face and the faces east of avenue 3 drop out)
inner = [t for t in inner if max(p[0] for p in t[2]) <= 6478.01 and t[0] * sign_inner > 0]


def inset(pts, half, extra, sign):
    n = len(pts)
    lines = []
    for k in range(n):
        a, b = pts[k], pts[(k + 1) % n]
        d = unit(sub(b, a))
        nrm = (-d[1] * sign, d[0] * sign)
        ha, hb = half[k][0] + extra[k], half[k][1] + extra[k]
        lines.append((add(a, mul(nrm, ha)), add(b, mul(nrm, hb)), d, k))

    def meet(L1, L2):
        p1, p2 = L1[0], L1[1]
        q1, q2 = L2[0], L2[1]
        r, s = sub(p2, p1), sub(q2, q1)
        den = cross(r, s)
        if abs(den) < 1e-9 * max(1.0, length(r) * length(s)):
            return lerp(p2, q1, 0.5)
        t = cross(sub(q1, p1), s) / den
        return add(p1, mul(r, t))

    for _ in range(4 * n):
        m = len(lines)
        if m < 3:
            return [], []
        verts = [meet(lines[k - 1], lines[k]) for k in range(m)]
        gone = None
        for k in range(m):
            if dot(sub(verts[(k + 1) % m], verts[k]), lines[k][2]) <= 0:
                gone = k
                break
        if gone is None:
            return verts, [L[3] for L in lines]
        lines.pop(gone)
    return [], []


def simple(poly):
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            c, d = poly[j], poly[(j + 1) % n]
            r, s = sub(b, a), sub(d, c)
            den = cross(r, s)
            if abs(den) < 1e-12:
                continue
            t = cross(sub(c, a), s) / den
            u = cross(sub(c, a), r) / den
            if 1e-6 < t < 1 - 1e-6 and 1e-6 < u < 1 - 1e-6:
                return False
    return True


def dedupe(poly, srcs=None, eps=0.3):
    out, os_ = [], []
    for i, p in enumerate(poly):
        if not out or length(sub(p, out[-1])) > eps:
            out.append(p)
            os_.append(srcs[i] if srcs else None)
    if len(out) > 2 and length(sub(out[0], out[-1])) <= eps:
        out.pop()
        os_.pop()
    return out, os_


def dp(pts, tol):
    if len(pts) <= 2:
        return list(pts)
    a, b = pts[0], pts[-1]
    best, bi = -1, 0
    for i in range(1, len(pts) - 1):
        d = seg_dist(pts[i], a, b)[0]
        if d > best:
            best, bi = d, i
    if best <= tol:
        return [a, b]
    return dp(pts[:bi + 1], tol)[:-1] + dp(pts[bi:], tol)


BLOCKS = []
for area, f, pts, half, walk, marg, strs in inner:
    kerb, _ = inset(pts, half, [0] * len(pts), sign_inner)
    lot, lsrc = inset(pts, half, [w if w > 0 else m for w, m in zip(walk, marg)], sign_inner)
    lot, lsrc = dedupe(lot, lsrc)
    ok = len(lot) >= 3 and simple(lot) and poly_area(lot) * sign_inner > 0
    BLOCKS.append({"face": f, "centre": pts, "half": half, "walk": walk, "marg": marg, "strs": strs, "kerb": kerb,
                   "lot": lot if ok else None, "lot_street": [strs[k] for k in lsrc] if ok else None,
                   "streets": sorted(set(strs)), "area": abs(poly_area(pts))})

# ------------------------------------------------------------------------------------------------- which block is which
def sig(b):
    return frozenset(s for s in b["streets"])


def side_of(b):
    zs = [p[1] for p in b["centre"]]
    return "N" if sum(zs) / len(zs) < F[1] else "S"


KIND = {}
for i, b in enumerate(BLOCKS):
    s = set(b["streets"])
    n = side_of(b)
    two = lambda x: x + n  # noqa: E731
    k = None
    if s == {"Spine", "Av3"}:
        k = "square"
    elif "Ring" in s:
        k = "verge" if "Beach" in s else "big"
    elif s >= {"Spine", "Axis", "Lane"}:
        k = "in0"
    elif "Spine" in s and "Lane" in s:
        k = "in35"
    elif "Spine" in s and "Av3" in s:
        k = "corner"
    elif "Lane" in s and "Axis" in s:
        k = "out0"
    elif "Lane" in s:
        k = "out35"
    elif "Axis" in s and "Beach" in s:
        k = "water"
    elif "Beach" in s:
        k = "head"
    b["slot"] = (k + n) if k not in ("square",) else k
# THE KINDS (no two neighbours alike: checked below); each slot's kind and its group (L / U / pair round a court)
PLAN = {
    "square": "square",
    "in0N": "court", "in0S": "deco",
    "in35N": "terrace", "in35S": "carpark",
    "out0N": "carpark", "out0S": "garden",
    "out35N": "yard", "out35S": "court",
    "cornerN": "court", "cornerS": "deco",
    "waterN": "lido", "waterS": "waterfront",
    "headN": "lagoonhead", "headS": "lagoonhead",
    "bigN": "hotelrow", "bigS": "resort",
    "verge" + "N": "verge", "verge" + "S": "verge",
}
for b in BLOCKS:
    b["kind"] = PLAN.get(b["slot"], "verge" if b["slot"].startswith("verge") else None)
    assert b["kind"], "a block with no kind: %s %s" % (b["slot"], b["streets"])

# neighbours (a street piece between them)
edge_faces = {}
for i, b in enumerate(BLOCKS):
    for ei, sgn in b["face"]:
        edge_faces.setdefault(ei, []).append(i)
nbrs = {i: set() for i in range(len(BLOCKS))}
for ei, lst in edge_faces.items():
    for a in lst:
        for c in lst:
            if a != c:
                nbrs[a].add(c)
SAME = []
for i, b in enumerate(BLOCKS):
    b["id"] = "B%02d" % (i + 1)
for i, b in enumerate(BLOCKS):
    b["neighbours"] = sorted(BLOCKS[j]["id"] for j in nbrs[i])
    for j in nbrs[i]:
        if j > i and BLOCKS[j]["kind"] == b["kind"] and b["kind"] != "verge":
            SAME.append((b["id"], BLOCKS[j]["id"], b["kind"]))


# neighbouring blocks of ONE SHAPE (the pilot's rule, verges too): each block's kerb polygon against each neighbour's, by
# area and by perimeter (a mirror image has both the same): within 3 % of each other in both = one shape
def perim(poly):
    return sum(length(sub(poly[(k + 1) % len(poly)], poly[k])) for k in range(len(poly)))


SAME_SHAPE = []
for i, b in enumerate(BLOCKS):
    for j in nbrs[i]:
        if j > i:
            a1, a2 = abs(poly_area(b["kerb"])), abs(poly_area(BLOCKS[j]["kerb"]))
            p1, p2 = perim(b["kerb"]), perim(BLOCKS[j]["kerb"])
            if abs(a1 - a2) <= 0.03 * max(a1, a2) and abs(p1 - p2) <= 0.03 * max(p1, p2):
                SAME_SHAPE.append((b["id"], BLOCKS[j]["id"], round(a1), round(a2)))

# ------------------------------------------------------------------------------------------------- obstacles: what stands and stays
# the ring road's slip lanes, avenue 3's lamps, the links' and the ring's lamps (from the place dump): nothing of ours within
OBST = []
names = PL["owners"]
for p in PL["parts"]:
    o = names[p[0]]
    if o.startswith("Roads.SlipRoads") or (o.startswith("Roads.MXSouth.") and o.split(".")[2] in ("CAv3", "CLink0", "CLink1", "CLink2", "CLink3", "CLink10", "CLink12", "CLink14", "CRing")
                                           and p[2] in ("Pole", "Deck", "Barrier")):
        x, z = p[3], p[5]
        if 4600 <= x <= 6560 and 4700 <= z <= 7400:
            R = p[6:15]
            sx, sz = p[15], p[17]
            hx = abs(R[0]) * sx / 2 + abs(R[2]) * sz / 2
            hz = abs(R[6]) * sx / 2 + abs(R[8]) * sz / 2
            OBST.append((x - hx, x + hx, z - hz, z + hz, o.split(".")[1] if o.startswith("Roads.SlipRoads") else o.split(".")[2], p[2]))


def obst_near(p, r):
    for b in OBST:
        if b[0] - r <= p[0] <= b[1] + r and b[2] - r <= p[1] <= b[3] + r:
            return b
    return None


# ------------------------------------------------------------------------------------------------- sidewalks
def dp_keep(p, tol, ys):
    """dp's vertices, and every vertex where the height bends (its height off the straight line between its neighbours by
    0.005 or more: a vertical curve's vertices stay, so a sidewalk piece never spans a bend of its street's profile)"""
    keep = set(map(tuple, dp(p, tol)))
    for i in range(1, len(p) - 1):
        a, b = length(sub(p[i], p[i - 1])), length(sub(p[i + 1], p[i]))
        y_lin = ys[i - 1] + (ys[i + 1] - ys[i - 1]) * a / max(a + b, 1e-9)
        if abs(ys[i] - y_lin) >= 0.005:
            keep.add(tuple(p[i]))
    return [q for q in p if tuple(q) in keep]


BRIDGE_STREETS = {ch["street"] for ch in Z["chains"] if ch.get("bridge")}


def band_splits(p, h, street):
    """p with a point added wherever a bridge's street enters or leaves the lagoon's band (2 past its bank top), or Pearl
    Lane the cutting's walls: a sidewalk piece is a bridge's walk (a parapet, no ground under it) or not, never half of each"""
    def state(q):
        return (street in BRIDGE_STREETS and lagoon_dist(q) < LAG["half"] + 2.0, street == "Lane" and in_cut_band(q))
    out, oh, forced = [p[0]], [h[0]], set()
    for i in range(len(p) - 1):
        a, b2 = p[i], p[i + 1]
        n_ = max(1, int(length(sub(b2, a)) / 2.0))
        prev = state(a)
        for k in range(1, n_ + 1):
            q = lerp(a, b2, k / n_)
            s = state(q)
            if s != prev:
                lo_, hi_ = (k - 1) / n_, k / n_
                for _ in range(30):
                    m_ = (lo_ + hi_) / 2
                    if state(lerp(a, b2, m_)) == prev:
                        lo_ = m_
                    else:
                        hi_ = m_
                x = lerp(a, b2, (lo_ + hi_) / 2)
                if length(sub(x, out[-1])) > 1.0 and length(sub(x, b2)) > 1.0:
                    out.append(x)
                    oh.append(h[i])
                    forced.add(tuple(x))
                prev = s
        out.append(b2)
        oh.append(h[i + 1])
    return out, oh, forced


def face_simple(face, tol):
    """the face's outline simplified (dp_keep), each segment with its street's node heights at its two ends (yseg: at the
    crossing XC the lane's and the axis's ends differ: no joint there)"""
    pts, half, walk, marg, yseg, strs = [], [], [], [], [], []
    for ei, sgn in face:
        p, h = half_edge_pts(ei, sgn)
        st = EDGES[ei]["street"]
        p, h, forced = band_splits(p, h, st)
        hy = [street_y(st, q) for q in p]
        keep = set(map(tuple, dp_keep(p, tol, hy))) | forced
        keep = [q for q in p if tuple(q) in keep]
        idx = [p.index(q) for q in keep]
        for k in range(len(idx) - 1):
            pts.append(p[idx[k]])
            yseg.append((hy[idx[k]], hy[idx[k + 1]]))
            half.append((h[idx[k]], h[idx[k + 1]]))
            walk.append(EDGES[ei]["walk"])
            marg.append(EDGES[ei]["margin"])
            strs.append(st)
    return pts, half, walk, marg, yseg, strs


def corners(pts, half, extra, sign, cap):
    n = len(pts)
    lines = []
    for k in range(n):
        a, b = pts[k], pts[(k + 1) % n]
        d = unit(sub(b, a))
        nrm = (-d[1] * sign, d[0] * sign)
        lines.append((add(a, mul(nrm, half[k][0] + extra[k])), add(b, mul(nrm, half[k][1] + extra[k]))))
    out = []
    for k in range(n):
        p1, p2 = lines[k - 1]
        q1, q2 = lines[k]
        r, s = sub(p2, p1), sub(q2, q1)
        den = cross(r, s)
        if abs(den) < 1e-9 * max(1.0, length(r) * length(s)):
            x = lerp(p2, q1, 0.5)
        else:
            x = add(p1, mul(r, cross(sub(q1, p1), s) / den))
        v = pts[k]
        if length(sub(x, v)) > cap:
            x = add(v, mul(unit(sub(x, v)), cap))
        out.append(x)
    return out


def ear_clip(poly):
    pts = list(poly)
    if poly_area(pts) < 0:
        pts.reverse()
    tris, guard = [], 0
    while len(pts) > 3 and guard < 20000:
        guard += 1
        n = len(pts)
        cut = False
        for i in range(n):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
            if cross(sub(b, a), sub(c, b)) <= 1e-9:
                continue
            if any(inside([a, b, c], q) for q in pts if q not in (a, b, c)):
                continue
            tris.append([a, b, c])
            pts.pop(i)
            cut = True
            break
        if not cut:
            break
    if len(pts) == 3:
        tris.append(pts)
    return tris


def split_walk(q):
    k0, k1, l1, l0 = q
    L = length(sub(k1, k0))
    if L < 0.1:
        return [("tri", [k0, l1, l0])]
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    if dot(sub(l0, k0), nrm) < 0:
        nrm = (t[1], -t[0])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return [("tri", [k0, k1, l1]), ("tri", [k0, l1, l0])]
    w = (w0 + w1) / 2
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    a, b = max(0.0, u0), min(L, u1)
    out = []
    if b - a > 0.05:
        out.append(("box", [add(k0, mul(t, a)), add(k0, mul(t, b)), add(add(k0, mul(t, b)), mul(nrm, w)), add(add(k0, mul(t, a)), mul(nrm, w))]))
    if u0 > 0.05:
        out.append(("rtri", [add(k0, mul(t, u0)), k0, l0]))
    elif u0 < -0.05:
        out.append(("rtri", [add(k0, mul(nrm, w)), k0, l0]))
    if u1 < L - 0.05:
        out.append(("rtri", [add(k0, mul(t, u1)), k1, l1]))
    elif u1 > L + 0.05:
        out.append(("rtri", [add(k1, mul(nrm, w)), k1, l1]))
    return out


def split_walk3(q, h0, h1):
    """split_walk's parts with a height at every vertex: the piece's top runs level across its two mitred ends (the kerb
    corner and the inner corner of one end at that end's height, h0 at k0 / l0, h1 at k1 / l1); a box between them climbs
    from h0 to h1 along the kerb (its top a plane, level across); a right-angled end piece is level at its end's height.
    So every joint between two pieces of a ring is one level line: no step."""
    k0, k1, l1, l0 = q
    L = length(sub(k1, k0))

    def P(p, y):
        return [p[0], y, p[1]]

    def two():
        return [("tri", [P(k0, h0), P(k1, h1), P(l1, h1)]), ("tri", [P(k0, h0), P(l1, h1), P(l0, h0)])]
    if L < 0.1:
        return [("tri", [P(k0, h0), P(l1, h1), P(l0, h0)])]
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    if dot(sub(l0, k0), nrm) < 0:
        nrm = (t[1], -t[0])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return two()
    w = (w0 + w1) / 2
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    a, b = max(0.0, u0), min(L, u1)
    if b - a <= 0.05:
        return two()
    out = [("box", [P(add(k0, mul(t, a)), h0), P(add(k0, mul(t, b)), h1), P(add(add(k0, mul(t, b)), mul(nrm, w)), h1),
                    P(add(add(k0, mul(t, a)), mul(nrm, w)), h0)])]
    if u0 > 0.05:
        out.append(("rtri", [P(add(k0, mul(t, u0)), h0), P(k0, h0), P(l0, h0)]))
    elif u0 < -0.05:
        out.append(("rtri", [P(add(k0, mul(nrm, w)), h0), P(k0, h0), P(l0, h0)]))
    if u1 < L - 0.05:
        out.append(("rtri", [P(add(k0, mul(t, u1)), h1), P(k1, h1), P(l1, h1)]))
    elif u1 > L + 0.05:
        out.append(("rtri", [P(add(k1, mul(nrm, w)), h1), P(k1, h1), P(l1, h1)]))
    return out


def seg_hits_band(a, b):
    """True when the segment a-b passes within the cutting's walls"""
    for k in range(11):
        if in_cut_band(lerp(a, b, k / 10.0)):
            return True
    return False


DECKQ = []
for ch in Z["chains"]:
    p3 = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    DECKQ += deck(p3, ch["width"] if not ch.get("widths") else max(ch["widths"]), ch.get("trim0"), ch.get("trim1"), False)[2]
for nm in ("CAv3", "CLink0", "CLink1", "CLink2", "CLink3", "CLink10", "CLink12", "CLink14"):
    c = STAND[nm]
    DECKQ += deck([(p[0], 0.0, p[2]) for p in c["pts"]], c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False))[2]


def into_deck(q):
    best = 0.0
    for d in DECKQ:
        if not sat(q, d, 0):
            continue
        for p in q:
            if inside(d, p):
                best = max(best, edge_dist(d, p))
    return best


WALKQ = []
PULLED = [0, 0]
LEFT = []
def offset_line(a, b, off, sign):
    d = unit(sub(b, a))
    nrm = (-d[1] * sign, d[0] * sign)
    return add(a, mul(nrm, off)), d


def meet_line(p, d, q, e):
    """where the line p + s d meets the line q + t e"""
    den = cross(d, e)
    s = cross(sub(q, p), e) / den
    return add(p, mul(d, s))


def at_xc(p):
    return length(sub(p, XC_P)) < 1e-6


for b in BLOCKS:
    pts, half, walk, marg, yseg, wstr = face_simple(b["face"], 0.6)
    n = len(pts)
    kc = corners(pts, half, [0] * n, sign_inner, 400)
    lc = corners(pts, half, walk, sign_inner, 400)
    for k in range(n):
        if walk[k] <= 0:
            continue
        q = [kc[k], kc[(k + 1) % n], lc[(k + 1) % n], lc[k]]
        # (its top: 0.8 over its street's node height at each mitred end, level across: tools/z3b_blocks.py split_walk3)
        h0, h1 = yseg[k][0] + 0.8, yseg[k][1] + 0.8
        # at the crossing the piece runs straight on to the other street's middle line (no corner turned there)
        xc_end = False
        a_, b_ = pts[k], pts[(k + 1) % n]
        for end, other in ((0, (k - 1) % n), (1, (k + 1) % n)):
            node = a_ if end == 0 else b_
            if not at_xc(node):
                continue
            xc_end = True
            oa, ob = pts[other], pts[(other + 1) % n]
            e = unit(sub(ob, oa))
            kp, dk = offset_line(a_, b_, half[k][0], sign_inner)
            lp, dl = offset_line(a_, b_, half[k][0] + walk[k], sign_inner)
            if end == 0:
                q[0], q[3] = meet_line(kp, dk, XC_P, e), meet_line(lp, dl, XC_P, e)
            else:
                q[1], q[2] = meet_line(kp, dk, XC_P, e), meet_line(lp, dl, XC_P, e)
        if abs(poly_area(q)) > 2 and simple(q):
            d = 0.0 if xc_end else into_deck(q)
            if d > 0.3:
                for _ in range(6):
                    w0, w1 = length(sub(q[3], q[0])), length(sub(q[2], q[1]))
                    if min(w0, w1) < d + 1.5:
                        q = None
                        break
                    q = [add(q[0], mul(unit(sub(q[3], q[0])), d + 0.25)), add(q[1], mul(unit(sub(q[2], q[1])), d + 0.25)), q[2], q[3]]
                    d = into_deck(q)
                    if d <= 0.3:
                        break
                if q is None or d > 0.3:
                    PULLED[1] += 1
                    LEFT.append({"block": b["id"], "q": [kc[k], kc[(k + 1) % n], lc[(k + 1) % n], lc[k]], "d": d})
                    continue
                PULLED[0] += 1
            mid = lerp(lerp(q[0], q[1], 0.5), lerp(q[2], q[3], 0.5), 0.5)
            # a bridge's walk (a parapet on its inner edge): over the lagoon, or Pearl Lane's over the cutting
            over_cut = wstr[k] == "Lane" and (seg_hits_band(q[0], q[1]) or seg_hits_band(q[3], q[2]))
            WALKQ.append({"q": q, "block": b["id"], "parts": split_walk(q), "parts3": split_walk3(q, h0, h1), "h": [h0, h1],
                          "street": wstr[k], "bridge": wet(mid, 2.0) or over_cut, "cut": over_cut})

# ------------------------------------------------------------------------------------------------- buildings
PACK = [p for p in CAT["protos"] if p["pack"] and not p.get("missing")]
# BUILDINGS AT THEIR PROPER SCALE (the coordinator's rule of 2026-11-23, after the user's "the houses you added are so small
# make sure all models and buildings are properly scaled"): no Pack design under x0.62 (its door 10 .. 10.7 at x1: 6.2+),
# no Prefab under x0.9; a spot too small for a Pack design at x0.62 (74+ across) takes a small-footprint Prefab at full
# scale (M, G, A, B), never a shrunk one. Fewer, properly sized buildings with paved courts and lawns between them.
PACK_MIN, PACK_MAX = 0.62, 0.72
PREFAB_MIN, PREFAB_MAX = 0.9, 1.0
DOOR = {"Pack": 10.0, "Prefab": 11.3}  # (the smallest door of each kind at x1, as measured in the place)
PREFAB = [p for p in CAT["protos"] if not p["pack"] and p["name"] in ("M", "G", "A", "B") and not p.get("missing")]
MAX_PREFABS = 10  # (each 108 .. 225 parts: a filler where no Pack design fits, never more than this many)
PLACED = []
used = {}
LOW, TALL, HOTEL = 70, 100, 130  # the frontages; the corners and the spine's fronts facing the square; the hotels
SETBACK = 1.0


def foot(c, f, w, d):
    ux, uz = -f[1], f[0]
    return rect(c[0], c[1], ux, uz, w / 2, d / 2)


def clear_of_world(fp, gap=4.0):
    pts = fp + [lerp(fp[0], fp[2], 0.5)] + [lerp(fp[i], fp[(i + 1) % 4], 0.5) for i in range(4)]
    for q in pts:
        if wet(q, 6):
            return False
        if obst_near(q, gap):
            return False
        if in_cut_band(q, 2.0):
            return False
    # (the cutting's band crossing the footprint between its sample points)
    if any(seg_hits_band(fp[i], fp[(i + 1) % 4]) for i in range(4)):
        return False
    return True


def fits(poly, fp, margin=0.5, gap=2.5):
    if not all(inside(poly, q) and edge_dist(poly, q) >= margin for q in fp):
        return False
    for q in poly:
        if inside(fp, q):
            return False
    for o in PLACED:
        if sat(o["fp"], fp, gap):
            return False
    return clear_of_world(fp)


def pick(maxw, maxd, maxh, minw, prefer_wide=True, prefabs=True):
    """the catalogue's candidates for a spot maxw wide, maxd deep, maxh tall: Pack designs at x0.62 .. 0.72 first, then
    (while fewer than MAX_PREFABS stand) the small Prefabs at x0.9 .. 1; never a smaller scale"""
    cands = []
    for p in PACK:
        w0, d0, h0 = p["attrs"]["Width"], p["attrs"]["Depth"], p["attrs"]["Height"]
        s = min(PACK_MAX, maxw / w0, maxd / d0, maxh / h0)
        if s < PACK_MIN or w0 * s < minw:
            continue
        s = max(PACK_MIN, s * rng.uniform(0.93, 1.0))
        score = (w0 * s) / maxw * (1 if prefer_wide else 0.4) + 0.6 * (d0 * s) / maxd + rng.uniform(0, 0.45) - 0.3 * used.get(p["name"], 0)
        cands.append((score, p, s))
    if prefabs and sum(1 for x in PLACED if x["kind"] == "Prefab") < MAX_PREFABS:
        for p in PREFAB:
            w0, d0, h0 = p["attrs"]["Width"], p["attrs"]["Depth"], p["attrs"]["Height"]
            s = min(PREFAB_MAX, maxw / w0, maxd / d0, maxh / h0)
            if s < PREFAB_MIN or w0 * s < minw:
                continue
            cands.append((-1.0 + rng.uniform(0, 0.3) - 0.3 * used.get(p["name"], 0), p, s))
    cands.sort(key=lambda t: -t[0])
    return cands


def ray_depth(poly, a, n):
    best = 1e9
    far = add(a, mul(n, 5000))
    for i in range(len(poly)):
        c, d = poly[i], poly[(i + 1) % len(poly)]
        r, s = sub(far, a), sub(d, c)
        den = cross(r, s)
        if abs(den) < 1e-12:
            continue
        t = cross(sub(c, a), s) / den
        u = cross(sub(c, a), r) / den
        if 1e-6 < t <= 1 and 0 <= u <= 1:
            best = min(best, t * 5000)
    for k in range(1, 200):
        q = add(a, mul(n, k * 2.0))
        if wet(q, 8):
            best = min(best, k * 2.0 - 2.0)
            break
    return best


DROP_MAX = 2.0  # (a building's front is level: on a climbing street its ends stand at most this far off the sidewalk)


def drop_ok(street, ctr, f, w, d, b=None):
    """the front level at its door's street height: its two ends within DROP_MAX of the street's height beside them; and
    no other street's sidewalk within 4 of the footprint more than DROP_MAX off that height (a corner building on a
    climbing side street would stand below that sidewalk, sunk against it)"""
    ux = (-f[1], f[0])
    door = add(ctr, mul(f, d / 2))
    y0 = street_y(street, door)
    if not all(abs(street_y(street, add(door, mul(ux, s * w / 2))) - y0) <= DROP_MAX for s in (1, -1)):
        return False
    if b is None:
        return True
    fp = foot(ctr, f, w, d)
    samples = []
    for i in range(4):
        for t in (0.0, 0.25, 0.5, 0.75):
            samples.append(lerp(fp[i], fp[(i + 1) % 4], t))
    pts, halfs, walks, strs = b["centre"], b["half"], b["walk"], b["strs"]
    n = len(pts)
    for k in range(n):
        st = strs[k]
        if st == street or walks[k] <= 0:
            continue
        reach = max(halfs[k]) + walks[k] + 4.0
        a_, c_ = pts[k], pts[(k + 1) % n]
        for p in samples:
            if seg_dist(p, a_, c_)[0] < reach and abs(street_y(st, p) - y0) > DROP_MAX:
                return False
    return True


def put(b, p, s, ctr, f, w, d, corner, group, street):
    fp = foot(ctr, f, w, d)
    kind = p["attrs"].get("Kind", "Pack" if p["pack"] else "Prefab")
    lo_ = PACK_MIN if kind == "Pack" else PREFAB_MIN
    assert s >= lo_ - 1e-9, "a %s at x%.3f: under its least scale" % (p["name"], s)
    bd = {"model": p["name"], "kind": kind, "scale": round(s, 4), "c": ctr, "f": f, "w": w, "d": d, "h": p["attrs"]["Height"] * s, "parts": p["parts"],
          "door": round(DOOR[kind] * s, 2), "fp": fp, "block": b["id"], "corner": corner, "group": group, "street": street}
    PLACED.append(bd)
    used[p["name"]] = used.get(p["name"], 0) + 1
    return bd


def nearest_street(b, p):
    best, nm = 1e9, None
    pts, strs = b["centre"], b["strs"]
    for k in range(len(pts)):
        d = seg_dist(p, pts[k], pts[(k + 1) % len(pts)])[0]
        if d < best:
            best, nm = d, strs[k]
    return nm


FRONTS = {"Spine", "Outer", "Beach", "Axis", "Lane", "Av3"} | set(Z["inner"]) | set(Z["outer"])


def street_sides(b):
    """the lot's outline as SIDES: runs of its edges that face one street and turn less than 25 degrees at each vertex
    (a curved street's chords are one side): [{street, pts (open polyline), length}] in the lot's order"""
    lot = b["lot"]
    n = len(lot)
    st = [nearest_street(b, lerp(lot[k], lot[(k + 1) % n], 0.5)) for k in range(n)]
    # start at a vertex where the street changes or the outline turns sharply
    def turn(k):
        a, v, c = lot[k - 1], lot[k], lot[(k + 1) % n]
        e1, e2 = unit(sub(v, a)), unit(sub(c, v))
        return math.degrees(math.acos(max(-1, min(1, dot(e1, e2)))))
    breaks = [k for k in range(n) if st[k - 1] != st[k] or turn(k) > 25]
    if not breaks:
        breaks = [0]
    sides = []
    for bi, k0 in enumerate(breaks):
        k1 = breaks[(bi + 1) % len(breaks)]
        pts, k = [lot[k0]], k0
        while True:
            k = (k + 1) % n
            pts.append(lot[k])
            if k == k1:
                break
        L = sum(length(sub(pts[i + 1], pts[i])) for i in range(len(pts) - 1))
        sides.append({"street": st[k0], "pts": pts, "length": L, "k0": k0, "k1": k1})
    return sides


def point_at(pts, s):
    run = 0.0
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        if run + L >= s:
            return lerp(pts[i], pts[i + 1], (s - run) / L if L > 0 else 0)
        run += L
    return pts[-1]


def along_side(b, side, maxd_share, maxh, group, gap=(3, 12), maxd_cap=110, start=3.0, end_keep=3.0, minw=28, depth_min=30, limit=None, prefabs=True):
    """buildings side by side along one side of the lot (a straight or a curved street), each turned to the street where
    it stands: its front the chord between the side's points at its two ends, set back from the curve's bulge"""
    lot = b["lot"]
    pts, L = side["pts"], side["length"]
    sgn = sign_inner
    pos = start
    made = []
    tries = 0
    while pos < L - end_keep - minw and tries < 400:
        tries += 1
        if limit is not None and len(made) >= limit:
            break
        done = False
        a0 = point_at(pts, pos)
        a1 = point_at(pts, min(L, pos + 40))
        t0 = unit(sub(a1, a0))
        nrm0 = (-t0[1] * sgn, t0[0] * sgn)
        depth_room = ray_depth(lot, add(lerp(a0, a1, 0.5), mul(nrm0, 0.5)), nrm0)
        maxd = min(maxd_cap, depth_room * maxd_share)
        if maxd < depth_min:
            pos += 10
            continue
        for score, p, s in pick(min(175, L - pos - end_keep), maxd, maxh, minw, prefabs=prefabs):
            w, d = p["attrs"]["Width"] * s, p["attrs"]["Depth"] * s
            q0, q1 = point_at(pts, pos), point_at(pts, pos + w)
            t = unit(sub(q1, q0))
            nrm = (-t[1] * sgn, t[0] * sgn)
            # (the curve between the two ends bulges past the chord: set back by the most it does)
            bulge = 0.0
            for k in range(1, 8):
                m = point_at(pts, pos + w * k / 8)
                bulge = max(bulge, dot(sub(m, q0), nrm))
            ctr = add(lerp(q0, q1, 0.5), mul(nrm, d / 2 + SETBACK + max(0.0, bulge)))
            f = mul(nrm, -1)
            if length(sub(q1, q0)) < w - 0.5 and abs(length(sub(q1, q0)) - w) > 6:
                continue
            if fits(lot, foot(ctr, f, w, d)) and drop_ok(side["street"], ctr, f, w, d, b):
                made.append(put(b, p, s, ctr, f, w, d, False, group, side["street"]))
                pos += w + rng.uniform(*gap)
                done = True
                break
        if not done:
            pos += 8
    return made


def corner_at(b, k, maxh, group, depth_share=0.5, cap=130):
    """a building set into lot corner k (60 .. 125 degrees between two straight-ish sides), fronting the longer side"""
    lot = b["lot"]
    n = len(lot)
    sgn = sign_inner
    a, v, c = lot[k - 1], lot[k], lot[(k + 1) % n]
    e1, e2 = unit(sub(v, a)), unit(sub(c, v))
    ang = math.degrees(math.acos(max(-1, min(1, dot(mul(e1, -1), e2)))))
    if not (60 <= ang <= 125):
        return None
    L1, L2 = length(sub(v, a)), length(sub(c, v))
    if min(L1, L2) < 24:
        return None
    if L2 >= L1:
        t = e2
        nrm = (-t[1] * sgn, t[0] * sgn)
    else:
        t = mul(e1, -1)
        nrm = (t[1] * sgn, -t[0] * sgn)
    f = mul(nrm, -1)
    depth_room = ray_depth(lot, add(v, mul(t, 20)), nrm)
    maxd = min(cap, depth_room * depth_share)
    maxw = min(cap, max(L1, L2) * 0.7, 165)
    if maxd < 30 or maxw < 30:
        return None
    for score, p, s in pick(maxw, maxd, maxh, 30, prefabs=False):
        w, d = p["attrs"]["Width"] * s, p["attrs"]["Depth"] * s
        off = 1.0
        if ang < 88:
            off += d / math.tan(math.radians(ang))
        ctr = add(add(v, mul(t, off + w / 2)), mul(nrm, d / 2 + 1))
        st_ = nearest_street(b, lerp(v, add(v, mul(t, 30)), 0.5))
        if fits(lot, foot(ctr, f, w, d)) and drop_ok(st_, ctr, f, w, d, b):
            return put(b, p, s, ctr, f, w, d, True, group, st_)
    return None


GROUPS = []


def place_block(b):
    kind = b["kind"]
    lot = b["lot"]
    if not lot or kind in ("square", "verge"):
        return []
    n = len(lot)
    before = len(PLACED)
    sides = [sd for sd in street_sides(b) if sd["street"] in FRONTS and sd["length"] >= 40]
    sides.sort(key=lambda sd: -sd["length"])
    tall = lambda sd: TALL if sd["street"] == "Spine" else LOW  # noqa: E731

    def corners_first(h, share=0.42):
        # (only where two streets meet: never at a corner on a link or the ring road)
        for k in range(n):
            a, v, c = lot[k - 1], lot[k], lot[(k + 1) % n]
            if nearest_street(b, lerp(a, v, 0.5)) in FRONTS and nearest_street(b, lerp(v, c, 0.5)) in FRONTS:
                corner_at(b, k, h, kind, share)

    # (every building is 68 .. 100 deep at its proper scale: the shares below give it the room; what is left between the
    # rows is the block's court, yard, car park or garden)
    if kind == "court":
        # a U round a paved court: corners, then every street side (the court keeps the middle)
        corners_first(TALL if "Spine" in b["streets"] else 80, 0.5)
        for sd in sides:
            along_side(b, sd, 0.5, tall(sd), "U")
    elif kind == "deco":
        # a perimeter block: every street side built, a garden in the middle
        corners_first(TALL if "Spine" in b["streets"] else 80, 0.5)
        for sd in sides:
            along_side(b, sd, 0.5, tall(sd), "U", gap=(2, 8))
    elif kind == "terrace":
        # a terrace: a continuous row on every street side, narrow gaps, no court
        for sd in sides:
            along_side(b, sd, 0.62, tall(sd), "row", gap=(1.5, 5))
    elif kind == "yard":
        # a PAIR round a yard: the two longest sides, facing out across the yard between them
        for sd in sides[:2]:
            along_side(b, sd, 0.5, LOW, "pair", gap=(4, 10))
    elif kind == "carpark":
        # the two longest street sides built, the middle asphalt and bays
        for sd in sides[:2]:
            along_side(b, sd, 0.5, tall(sd), "row", gap=(3, 10))
    elif kind == "garden":
        for sd in sides[:2]:
            along_side(b, sd, 0.5, LOW, "row", gap=(16, 30), prefabs=False)
    elif kind == "waterfront":
        for sd in sides:
            along_side(b, sd, 0.9, LOW, "row", gap=(4, 12), maxd_cap=95)
    elif kind == "lido":
        # the crescent's side (east of the lagoon) built as the waterfront; west of it the lido: sand, umbrellas, palms
        for sd in sides:
            mid = point_at(sd["pts"], sd["length"] / 2)
            t, r = angle_of(F, mid)
            if r < LAG["r"]:
                along_side(b, sd, 0.9, LOW, "row", gap=(4, 12), maxd_cap=95)
    elif kind == "lagoonhead":
        # its streets built, the lagoon's head a park inside them
        corners_first(80, 0.5)
        for sd in sides:
            along_side(b, sd, 0.5, LOW, "row", gap=(4, 14), maxd_cap=95)
    elif kind == "hotelrow":
        # THE HOTEL ROW: the outer crescent's side built as a row of hotels (tall), the rest pool decks and a car park
        corners_first(HOTEL, 0.5)
        for sd in sides:
            if sd["street"] == "Outer":
                along_side(b, sd, 0.6, HOTEL, "pair", gap=(14, 26), maxd_cap=120, minw=60)
            else:
                along_side(b, sd, 0.45, LOW, "row", gap=(6, 14))
    elif kind == "resort":
        # THE RESORT: big wings (an L) on the outer crescent and its corner with Plover Way, lawns and a pool court behind
        # them, a car park at the east end by link 3
        corners_first(HOTEL, 0.55)
        for sd in sides[:2]:
            along_side(b, sd, 0.55, HOTEL if sd["street"] == "Outer" else TALL, "L", gap=(16, 30), maxd_cap=130, minw=70)
    return PLACED[before:]


for b in BLOCKS:
    made = place_block(b)
    b["buildings"] = len(made)
    groups = sorted(set(x["group"] for x in made))
    if b["kind"] in ("court", "deco") and len(made) >= 3:
        GROUPS.append((b["id"], "U round a %s" % ("paved court" if b["kind"] == "court" else "garden"), len(made)))
    elif b["kind"] == "yard" and len(made) >= 2:
        GROUPS.append((b["id"], "pair round a yard", len(made)))
    elif b["kind"] == "resort" and len(made) >= 2:
        GROUPS.append((b["id"], "L round a pool court", len(made)))
    elif b["kind"] == "hotelrow" and len(made) >= 2:
        GROUPS.append((b["id"], "pairs round pool decks", len(made)))

# ------------------------------------------------------------------------------------------------- pavings, lawns, sand
PAVING, GRASS, SAND, POOLS = [], [], [], []


def clip_half(poly, n, c):
    """the polygon cut to the half plane dot(p, n) >= c (Sutherland-Hodgman with one edge)"""
    out = []
    m = len(poly)
    for i in range(m):
        a, b2 = poly[i], poly[(i + 1) % m]
        da, db = dot(a, n) - c, dot(b2, n) - c
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            out.append(lerp(a, b2, da / (da - db)))
    return out


def lot_under(b, inset_extra=-4):
    """the lot's outline carried 4 under the sidewalks' inner edge (a paving's edge hides under the sidewalk); none within
    the cutting's walls (the band along Lagoon Way cut off: lawn there)"""
    pts, half, walk, marg, _, _ = face_simple(b["face"], 0.6)
    under = corners(pts, half, [(w + inset_extra) if w > 0 else m for w, m in zip(walk, marg)], sign_inner, 400)
    poly, _ = dedupe(under, None, 0.5)
    if not (simple(poly) and poly_area(poly) * sign_inner > 0):
        return None
    ring_ = poly + [poly[0]]
    red = dp(ring_, 2.0)[:-1]
    if len(red) >= 3 and simple(red):
        poly = red
    if "Axis" in b["streets"] and any(in_cut_band(p, 8.0) for p in poly):
        cz = sum(p[1] for p in poly) / len(poly)
        if cz < F[1]:
            poly = clip_half(poly, (0.0, -1.0), -(F[1] - CUT["keep"]))
        else:
            poly = clip_half(poly, (0.0, 1.0), F[1] + CUT["keep"])
        poly, _ = dedupe(poly, None, 0.5)
        if len(poly) < 3 or not simple(poly):
            return None
    return poly


for b in BLOCKS:
    lot = b["lot"]
    if not lot:
        continue
    k = b["kind"]
    if k in ("court", "yard", "carpark"):
        poly = lot_under(b)
        if poly:
            PAVING.append({"block": b["id"], "kind": k, "tris": ear_clip(poly), "poly": poly})
    elif k == "resort":
        # its lawns (terrain) and, east of x 6,160, its car park (the lot cut there)
        GRASS.append({"block": b["id"], "poly": dp(lot + [lot[0]], 1.0)[:-1]})
        poly = lot_under(b)
        if poly:
            cp = clip_half(poly, (1.0, 0.0), 6160.0)
            if len(cp) >= 3 and simple(cp):
                PAVING.append({"block": b["id"], "kind": "carpark", "tris": ear_clip(cp), "poly": cp})
    elif k in ("deco", "terrace", "garden", "lagoonhead", "verge", "square", "hotelrow"):
        GRASS.append({"block": b["id"], "poly": dp(lot + [lot[0]], 1.0)[:-1]})
    elif k == "lido":
        SAND.append({"block": b["id"], "poly": dp(lot + [lot[0]], 1.0)[:-1]})

# THE HOTEL ROW's pool decks: behind each hotel on the outer crescent, a deck as wide as it, 46 deep, its pool in the middle
for x in PLACED:
    blk = next(b for b in BLOCKS if b["id"] == x["block"])
    if blk["kind"] not in ("hotelrow", "resort") or x["street"] != "Outer" or x["w"] < 45:
        continue
    f = x["f"]
    back = mul(f, -1)
    c = add(x["c"], mul(back, x["d"] / 2 + 2 + 23))
    w, d = min(x["w"], 70), 46
    fp = foot(c, f, w, d)
    if all(inside(blk["lot"], q) and edge_dist(blk["lot"], q) > 2 for q in fp) and clear_of_world(fp, 6) and not any(
            o is not x and sat(o["fp"], fp, 2) for o in PLACED):
        POOLS.append({"block": blk["id"], "c": c, "f": f, "w": w, "d": d, "pool": [w - 14, 22], "hotel": PLACED.index(x)})

# the car parks' bays: rows across the paving's longest straight side, 10 wide, 22 deep, an aisle of 29 between pairs
BAYS = []
for pv in PAVING:
    if pv["kind"] != "carpark":
        continue
    poly = pv["poly"]
    k = max(range(len(poly)), key=lambda i: length(sub(poly[(i + 1) % len(poly)], poly[i])))
    a, b2 = poly[k], poly[(k + 1) % len(poly)]
    t = unit(sub(b2, a))
    nrm = (-t[1] * sign_inner, t[0] * sign_inner)
    for row in range(10):
        off = 18 + row * 51
        for col in range(90):
            p0 = add(add(a, mul(t, 14 + col * 10)), mul(nrm, off))
            p1 = add(p0, mul(nrm, 22))
            if not (inside(poly, p0) and inside(poly, p1) and edge_dist(poly, p0) > 5 and edge_dist(poly, p1) > 5):
                continue
            if any(inside(o["fp"], p0) or inside(o["fp"], p1) or edge_dist(o["fp"], p0) < 3 or edge_dist(o["fp"], p1) < 3 for o in PLACED):
                continue
            if obst_near(p0, 3) or obst_near(p1, 3):
                continue
            BAYS.append({"block": pv["block"], "a": p0, "b": p1})

# ------------------------------------------------------------------------------------------------- THE SQUARE (furnished)
SQ = next(b for b in BLOCKS if b["kind"] == "square")
SQC = polar(F, 190, 0)  # the square's middle: on the Strip's line, 222 west of avenue 3's middle line (the Strip looks at it)
PROPS = []
SQUARE = {"c": SQC, "plaza": 74, "fountain": 24, "paths": [], "bandshell": None}
# the paths: the fan's own rays carried into the square (12 wide) from the plaza's rim to the spine's sidewalk, and one 16 wide
# east to avenue 3's sidewalk (the Strip's view into the square); none due west: THE BANDSHELL stands there, facing the plaza
EDGE_IN = R1 - 26 - 14  # the spine's inner sidewalk edge (radius from F)
for t in [Z["angles"][n] for n in Z["inner"]]:  # Ibis 62, Pelican 35, Heron -27, Egret -52
    d = unit(sub(polar(F, EDGE_IN, t), SQC))
    SQUARE["paths"].append({"a": add(SQC, mul(d, SQUARE["plaza"] - 2)), "b": polar(F, EDGE_IN + 2, t), "w": 12})
SQUARE["paths"].append({"a": add(SQC, (SQUARE["plaza"] - 2, 0.0)), "b": (6438.0 + 2.0, SQC[1]), "w": 16})
# the bandshell: its stage's front 28 past the plaza's rim to the west, facing east (the fountain, avenue 3, the Strip)
BS = add(SQC, (-(SQUARE["plaza"] + 28 + 22), 0.0))
SQUARE["bandshell"] = {"c": BS, "f": (1.0, 0.0), "w": 56, "d": 44}
# lamps along the paths every 50 (each side, 4 past the path's edge), benches between them facing the path
for pth in SQUARE["paths"]:
    a, b2 = pth["a"], pth["b"]
    L = length(sub(b2, a))
    t = unit(sub(b2, a))
    nrm = (-t[1], t[0])
    k = 1
    while 25 + 50 * (k - 1) < L - 18:
        s = 25 + 50 * (k - 1)
        for side in (1, -1):
            q = add(add(a, mul(t, s)), mul(nrm, side * (pth["w"] / 2 + 4)))
            PROPS.append({"kind": "lamp" if k % 2 == 1 else "bench", "p": q, "face": mul(nrm, -side), "square": True})
        k += 1
# round the plaza's rim: eight benches facing the fountain, eight lamps between them
for k in range(16):
    ang = 2 * math.pi * k / 16 + math.pi / 16
    if k % 2 == 0:
        q = add(SQC, (math.cos(ang) * 58, math.sin(ang) * 58))
        PROPS.append({"kind": "bench", "p": q, "face": unit(sub(SQC, q)), "square": True})
    else:
        q = add(SQC, (math.cos(ang) * 66, math.sin(ang) * 66))
        PROPS.append({"kind": "lamp", "p": q, "face": unit(sub(SQC, q)), "square": True})
# (none where the bandshell stands, none in a path)
PROPS = [pp for pp in PROPS if length(sub(pp["p"], BS)) > 40 and all(seg_dist(pp["p"], pth["a"], pth["b"])[0] > pth["w"] / 2 + 1.5 for pth in SQUARE["paths"])]

# ------------------------------------------------------------------------------------------------- palms
TREES = []
BSFP = foot(SQUARE["bandshell"]["c"], SQUARE["bandshell"]["f"], SQUARE["bandshell"]["w"] + 16, SQUARE["bandshell"]["d"] + 16)


def tree_ok(q, keep_build=8, keep_edge=6, poly=None, spacing=14):
    if poly is not None and (not inside(poly, q) or edge_dist(poly, q) < keep_edge):
        return False
    if wet(q, 4):
        return False
    if obst_near(q, 6):
        return False
    if in_cut_band(q, 5.0):
        return False
    for o in PLACED:
        if inside(o["fp"], q) or edge_dist(o["fp"], q) < keep_build:
            return False
    for pl in POOLS:
        fp = foot(pl["c"], pl["f"], pl["w"], pl["d"])
        if inside(fp, q) or edge_dist(fp, q) < 4:
            return False
    if inside(BSFP, q):
        return False
    for pp in PROPS:
        if length(sub(pp["p"], q)) < 6:
            return False
    for pth in SQUARE["paths"]:
        if seg_dist(q, pth["a"], pth["b"])[0] < pth["w"] / 2 + 5:
            return False
    if length(sub(q, SQC)) < SQUARE["plaza"] + 8:
        return False
    for t in TREES:
        if length(sub(t["p"], q)) < spacing:
            return False
    return True


def scatter(poly, step, keep, kind, spacing=14):
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    x = min(xs) + step / 2
    while x < max(xs):
        z = min(zs) + step / 2
        while z < max(zs):
            q = (x + rng.uniform(-step * 0.3, step * 0.3), z + rng.uniform(-step * 0.3, step * 0.3))
            if tree_ok(q, 8, keep, poly, spacing):
                TREES.append({"p": q, "kind": kind})
            z += step
        x += step


# the square's palm avenues: a row each side of every path, every 30, 12 past its edge (between the lamps and benches)
for pth in SQUARE["paths"]:
    a, b2 = pth["a"], pth["b"]
    L = length(sub(b2, a))
    t = unit(sub(b2, a))
    nrm = (-t[1], t[0])
    s = 12.0
    while s < L - 10:
        for side in (1, -1):
            q = add(add(a, mul(t, s)), mul(nrm, side * (pth["w"] / 2 + 12)))
            if tree_ok(q, 8, 8, SQ["lot"], 12):
                TREES.append({"p": q, "kind": "Palm"})
        s += 30
for b in BLOCKS:
    if not b["lot"]:
        continue
    k = b["kind"]
    if k == "square":
        scatter(b["lot"], 54, 10, "Palm", 18)
    elif k in ("garden", "lagoonhead"):
        scatter(b["lot"], 44, 9, "Palm")
    elif k in ("deco", "terrace", "court", "yard"):
        scatter(b["lot"], 70, 10, "Palm")
    elif k == "hotelrow":
        scatter(b["lot"], 40, 10, "Palm")
    elif k == "lido":
        scatter(b["lot"], 60, 9, "Palm")
    elif k == "verge":
        scatter(b["lot"], 70, 10, "Palm")

# the lagoon's banks: a palm every ~44 along each bank top, 6 back from it, where the ground is a lot (not a street)
for side in (-1, 1):
    r = LAG["r"] + side * (LAG["half"] + 6)
    span = LAG["span"]
    L = math.radians(2 * span) * r
    nst = int(L / 44)
    for i in range(nst + 1):
        q = polar(F, r, -span + 2 * span * i / max(1, nst))
        if tree_ok(q, 8, 0, None, 12) and any(b["lot"] and inside(b["lot"], q) and edge_dist(b["lot"], q) > 5 for b in BLOCKS):
            TREES.append({"p": q, "kind": "Palm"})
# benches along the lagoon's banks (facing the water), every ~90, where they stand on a lot
for side in (-1, 1):
    r = LAG["r"] + side * (LAG["half"] + 7)  # (7 past the bank's top: a bench clear of its slope)
    L = math.radians(2 * LAG["span"]) * r
    nst = int(L / 90)
    for i in range(nst + 1):
        t = -LAG["span"] + 2 * LAG["span"] * (i + 0.5) / max(1, nst + 1)
        q = polar(F, r, t)
        ok = any(b["lot"] and inside(b["lot"], q) and edge_dist(b["lot"], q) > 3 for b in BLOCKS) and not obst_near(q, 4)
        # (none by a bridge's approach: its embankment rises beside it)
        ok = ok and all(min(seg_dist(q, ch["pts"][i], ch["pts"][i + 1])[0] for i in range(len(ch["pts"]) - 1)) > ch["width"] / 2 + 12 + 24
                        for ch in Z["chains"] if ch.get("bridge"))
        ok = ok and all(not inside(o["fp"], q) and edge_dist(o["fp"], q) > 4 for o in PLACED)
        ok = ok and all(length(sub(t_["p"], q)) > 6 for t_ in TREES)
        if ok:
            PROPS.append({"kind": "bench", "p": q, "face": unit(sub(polar(F, LAG["r"], t), q))})
# the lido's umbrellas (crashable: the breakables pass knows a BeachUmbrella) on its sand by the water
for b in BLOCKS:
    if b["kind"] != "lido" or not b["lot"]:
        continue
    got = 0
    for k in range(600):
        q = (rng.uniform(min(p[0] for p in b["lot"]), max(p[0] for p in b["lot"])), rng.uniform(min(p[1] for p in b["lot"]), max(p[1] for p in b["lot"])))
        t_, r_ = angle_of(F, q)
        if r_ < LAG["r"]:
            continue
        if inside(b["lot"], q) and edge_dist(b["lot"], q) > 10 and lagoon_dist(q) < LAG["half"] + 60 and not wet(q, 3):
            if all(length(sub(pp["p"], q)) > 16 for pp in PROPS) and all(length(sub(t["p"], q)) > 10 for t in TREES) and all(
                    not inside(o["fp"], q) and edge_dist(o["fp"], q) > 8 for o in PLACED):
                PROPS.append({"kind": "umbrella", "p": q, "face": (1.0, 0.0)})
                got += 1
        if got >= 16:
            break

# kerb palms on the sidewalks: on each piece's road-side half (6.5 in from the deck's edge on a 12 / 14 sidewalk), about
# every 105, none within 40 of a junction's middle, none on a bridge's walkway; the builder tests each one's reach over its
# street's lanes as 57_fill.lua does and drops it if it does
KERB = []
JP = [tuple(j["p"]) for j in Z["junctions"]] + [(6478.0, z) for z in (5120.0, 5585.0, 6050.0, 6515.0, 6980.0)] + [
    (5506.0, 5120.0), (5506.0, 6980.0), (5020.0, 5585.0), (5020.0, 6050.0), (5020.0, 6515.0)]
for wq in WALKQ:
    if wq["bridge"]:
        continue
    q = wq["q"]
    k0, k1, l1, l0 = q
    L = length(sub(k1, k0))
    w = (length(sub(l0, k0)) + length(sub(l1, k1))) / 2
    if L < 30 or w < 11:
        continue
    t = unit(sub(k1, k0))
    nrm = unit(sub(l0, k0))
    nst = max(1, int(L // 105))
    for i in range(nst):
        s = L * (i + 0.5) / nst
        p = add(add(k0, mul(t, s)), mul(nrm, 6.5))
        if min(length(sub(p, j)) for j in JP) < 40:
            continue
        if obst_near(p, 4) or wet(p, 6) or in_cut_band(p, 4.0):
            continue
        if any(length(sub(p, o["p"])) < 30 for o in KERB):
            continue
        # (its ground: the sidewalk's top there, so the builder needs no ray at a sidewalk it has just laid)
        u = max(0.0, min(1.0, dot(sub(p, k0), t) / L))
        KERB.append({"p": p, "toward": mul(nrm, -1), "block": wq["block"], "y": round(wq["h"][0] + (wq["h"][1] - wq["h"][0]) * u, 3)})

# ------------------------------------------------------------------------------------------------- the bridges: walkway parapets, piers
BRIDGES = []
for ch in Z["chains"]:
    if not ch.get("bridge"):
        continue
    pts = ch["pts"]
    # the stretch over the lagoon: the chain's points whose neighbours lie in the lagoon's band
    wetpts = [i for i, p in enumerate(pts) if lagoon_dist(p) <= LAG["half"] + 0.5]
    a = pts[min(wetpts)] if wetpts else None
    b2 = pts[max(wetpts)] if wetpts else None
    if a is None:
        continue
    BRIDGES.append({"chain": ch["name"], "a": a, "b": b2, "width": ch["width"], "walk": 12})

# ------------------------------------------------------------------------------------------------- HEIGHTS of what stands
# (contract G1, rule 4: everything follows the ground; doors at their street's level)
BID = {b["id"]: b for b in BLOCKS}
# 1. every building's PAD: its base at its front's street level (the node height at the door's foot, 0.2 under, as the flat
# district's -0.2), level; its front's ends against the sidewalk along it (on a climbing street) kept as "drop"
for bd in PLACED:
    f = bd["f"]
    ux = (-f[1], f[0])
    door = add(bd["c"], mul(f, bd["d"] / 2))
    ys_ = street_y(bd["street"], door)
    bd["door"] = list(door)
    bd["y"] = round(ys_ - 0.2, 3)
    e1, e2 = add(door, mul(ux, bd["w"] / 2)), add(door, mul(ux, -bd["w"] / 2))
    bd["drop"] = round(max(abs(street_y(bd["street"], e1) - ys_), abs(street_y(bd["street"], e2) - ys_)), 3)


# 2. the pavings follow the ground (tools/z3b_ground.py: a surface of triangles over the relaxed ground, its edge 0.25
# under the sidewalks over it, the pads of the buildings on it in it); their edge's streets for that:
for pv in PAVING:
    b = BID[pv["block"]]
    pv["edge"] = []
    poly = pv["poly"]
    for i in range(len(poly)):
        a_, c_ = poly[i], poly[(i + 1) % len(poly)]
        n_ = max(1, int(math.ceil(length(sub(c_, a_)) / 12.0)))
        for k in range(n_):
            p = lerp(a_, c_, k / n_)
            pv["edge"].append([p[0], p[1], round(street_y(nearest_street(b, p), p), 3)])
    pv["on"] = [PLACED.index(x) for x in PLACED if x["block"] == b["id"] and inside(poly, x["c"])]

# 3. the hotels' pool decks at their hotel's pad
for pl in POOLS:
    pl["y"] = PLACED[pl["hotel"]]["y"]

# 5. THE RAISED SQUARE: the plaza, the fountain and the bandshell at the crest of the crescent (Sea Fan Crescent at Lagoon
# Way: 12); its paths ramp from the plaza's rim to the sidewalks of the crescent (2.6 .. 3.4 %) and of avenue 3 (the east
# path: the car's way up)
SQ_Y = next(j["y"] for j in Z["junctions"] if set(j["on"]) == {"Spine", "Axis"})
SQUARE["y"] = SQ_Y
# (the props on the plaza: its top, so the builder needs no ray at a plaza it has just laid)
for pp in PROPS:
    if length(sub(pp["p"], SQC)) < SQUARE["plaza"] - 1:
        pp["y"] = SQ_Y + 0.8
for pth in SQUARE["paths"]:
    east = pth["b"][0] > SQC[0] + SQUARE["plaza"]
    pth["street"] = "Av3" if east else "Spine"
    pth["ya"] = SQ_Y
    pth["yb"] = round(street_y(pth["street"], pth["b"]) - 0.2, 3)
    pth["grade"] = round(abs(pth["ya"] - pth["yb"]) / length(sub(pth["b"], pth["a"])), 4)
SQUARE["bandshell"]["y"] = SQ_Y


# 6. the chains' heights along their middle lines (the bridges' piers, the jump's run-out marks)
def chain_at(ch, s):
    """point, direction and node height at plan length s along a chain"""
    pts, ys = ch["pts"], ch["ys"]
    run = 0.0
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        if run + L >= s or i == len(pts) - 2:
            u = max(0.0, min(1.0, (s - run) / L if L > 0 else 0.0))
            return lerp(pts[i], pts[i + 1], u), unit(sub(pts[i + 1], pts[i])), ys[i] + (ys[i + 1] - ys[i]) * u
        run += L
    return pts[-1], unit(sub(pts[-1], pts[-2])), ys[-1]


def chain_s(ch, p):
    """plan length along a chain of its point nearest p"""
    pts = ch["pts"]
    best, bs, run = 1e18, 0.0, 0.0
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        d, u = seg_dist(p, pts[i], pts[i + 1])
        if d < best:
            best, bs = d, run + u * L
        run += L
    return bs


CHB = {ch["name"]: ch for ch in Z["chains"]}
for br in BRIDGES:
    ch = CHB[br["chain"]]
    br["piers"] = []
    for s in (0.2, 0.8):
        p = lerp(br["a"], br["b"], s)
        _, _, y = chain_at(ch, chain_s(ch, p))
        br["piers"].append({"p": p, "s": s, "y": round(y, 3)})
# THE JUMP: Marlin Way's crest (a sharp one, meant to lift a fast car): its run-out on each side marked by three white bars
# across the deck (25, 40, 55 past the crest, where a car leaving the crest at speed comes down)
MARKS = []
for ch in Z["chains"]:
    for ki in ch.get("kinks", []) or []:
        pts = ch["pts"]
        S = [0.0]
        for i in range(1, len(pts)):
            S.append(S[-1] + length(sub(pts[i], pts[i - 1])))
        sk = S[ki]
        for side in (-1, 1):
            for dist in (25.0, 40.0, 55.0):
                s = sk + side * dist
                if not (0 < s < S[-1]):
                    continue
                p, d, y = chain_at(ch, s)
                nrm = (-d[1], d[0])
                half = ch["width"] / 2 - 4
                a_, b_ = add(p, mul(nrm, half)), add(p, mul(nrm, -half))
                MARKS.append({"chain": ch["name"], "a": [a_[0], y + 0.4, a_[1]], "b": [b_[0], y + 0.4, b_[1]], "s": round(s - sk, 1)})
        br_crest = chain_at(ch, sk)
        print("the jump: %s crest at (%.0f, %.0f) y %.2f, %d run-out bars" % (ch["name"], br_crest[0][0], br_crest[0][1], br_crest[2],
                                                                            sum(1 for m in MARKS if m["chain"] == ch["name"])))

kinds = {}
for b in BLOCKS:
    kinds[b["kind"]] = kinds.get(b["kind"], 0) + 1
res = {"blocks": [{k: v for k, v in b.items() if k not in ("face",)} for b in BLOCKS], "buildings": PLACED, "trees": TREES, "kerb": KERB,
       "props": PROPS, "square": SQUARE, "kinds": kinds, "sign": sign_inner, "walks": WALKQ, "pavings": PAVING, "grass": GRASS, "sand": SAND,
       "bays": BAYS, "pools": POOLS, "bridges": BRIDGES, "same": SAME, "same_shape": SAME_SHAPE, "groups": GROUPS, "pulled": PULLED, "left": LEFT,
       "obstacles": len(OBST), "marks": MARKS, "cut": CUT}
with open(os.path.join(OUT, "z3b_blocks.json"), "w") as f:
    json.dump(res, f)
print("blocks", len(BLOCKS), kinds)
for b in BLOCKS:
    print(" ", b["id"], b["slot"], b["kind"], "kerb", round(abs(poly_area(b["kerb"]))), "perim", round(perim(b["kerb"])), "lot",
          round(abs(poly_area(b["lot"])) if b["lot"] else 0), "bld", b.get("buildings"), b["streets"], "nbrs", b["neighbours"])
print("neighbours of one kind:", SAME)
print("neighbours of one shape:", SAME_SHAPE)
print("groups (L / U / pair):", GROUPS)
print("buildings", len(PLACED), "parts", sum(x["parts"] for x in PLACED), "models", sorted(used.items()))
print("sidewalk pieces", len(WALKQ), "(bridge walkways %d)" % sum(1 for w in WALKQ if w["bridge"]), "parts", sum(len(w["parts"]) for w in WALKQ),
      "pulled", PULLED)
print("pavings", len(PAVING), "triangles", sum(len(p["tris"]) for p in PAVING), "grass", len(GRASS), "sand", len(SAND), "bays", len(BAYS))
print("trees", len(TREES), "kerb palms", len(KERB), "props", {k: sum(1 for p in PROPS if p["kind"] == k) for k in set(p["kind"] for p in PROPS)})
print("bridges", [(b["chain"], round(length(sub(b["b"], b["a"])))) for b in BRIDGES], "obstacles", len(OBST))
drops = sorted(x["drop"] for x in PLACED)
print("pads: %d buildings, y %.1f .. %.1f; the front's ends against the sidewalk: median %.2f, 90 %% %.2f, the most %.2f (%d over 1.5)" % (
    len(PLACED), min(x["y"] for x in PLACED), max(x["y"] for x in PLACED), drops[len(drops) // 2], drops[int(len(drops) * 0.9)], drops[-1],
    sum(1 for d in drops if d > 1.5)))
for x in sorted(PLACED, key=lambda x: -x["drop"])[:14]:
    print("  drop %.2f  %s %s x%.2f w %.0f on %s (block %s) pad %.1f" % (x["drop"], x["kind"], x["model"], x["scale"], x["w"], x["street"], x["block"], x["y"]))
print("the square at %.1f; paths %s" % (SQUARE["y"], [(p["street"], p["ya"], p["yb"], "%.1f %%" % (100 * p["grade"])) for p in SQUARE["paths"]]))
print("piers", [(b["chain"], [p["y"] for p in b["piers"]]) for b in BRIDGES])
