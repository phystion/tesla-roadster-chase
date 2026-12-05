r"""tools/z1b_blocks.py (contract Z1b, 2026-11-23): the district's BLOCKS from its streets (tools/z1b_gen.py's
z1b_district.json): every face of the street plan inside the seams; its kerb (the decks' edges), its sidewalk ring (12 wide;
14 along Broadway and avenue 3), its lot (inside the ring); the block's kind (a court with buildings round it, a car park,
a garden, the triangular square, a pocket park) and its buildings (57_fill's catalogue, each turned to the street it
fronts: corners first, then the frontages; Bowline's low-rise heights). Writes z1b_blocks.json next to the district file.

    python -I tools/z1b_blocks.py <out_dir> <catalogue.json>
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, rect  # noqa: E402

OUT = sys.argv[1]
CATF = sys.argv[2]
Z = json.load(open(os.path.join(OUT, "z1b_district.json")))
CAT = json.load(open(CATF))

XS = [-14980, -14443, -13906, -13369, -12831, -12294, -11757, -11220]
ZS = [-3280, -2984, -2688, -2392, -2096, -1800, -1504, -1208, -912, -616, -320]


def name_of(p):
    def n(v):
        return ("m%d" % -v) if v < 0 else ("%d" % v)
    return "MXW_" + n(int(round(p[0]))) + "_" + n(int(round(p[1])))


WALK = {52: 14, 36: 12, 24: 8}  # a street's sidewalk by its width
SEAM_WALK = [12, 14, 12, 12, 12, 12, 12, 12]

# ------------------------------------------------------------------------------------------------- the street plan
NODES = {}  # name -> (x, z)
EDGES = []  # {u, v, pts, half: [per point], walk, street}
# the street plan from the CHAINS as laid (a give-way start re-chorded at its tuck, Broadway's halved boxes): each chain
# cut at every junction it runs through; an end-to-end join (MXWT_M.., MXWT_BM..) is a node of two edges
JN = {j["name"] for j in Z["junctions"]}
for ch in Z["chains"]:
    pts = [tuple(p) for p in ch["pts"]]
    names = ch["nodes"]
    hw = ch["width"] / 2
    halfs = [w / 2 for w in ch["widths"]] if ch.get("widths") else [hw] * len(pts)
    cuts = [0] + [i for i in range(1, len(pts) - 1) if names[i] in JN] + [len(pts) - 1]
    for a, b in zip(cuts[:-1], cuts[1:]):
        NODES[names[a]], NODES[names[b]] = pts[a], pts[b]
        EDGES.append({"u": names[a], "v": names[b], "pts": pts[a:b + 1], "half": halfs[a:b + 1], "walk": WALK[ch["width"]], "street": ch["street"]})

# the seam's sides, cut at every standing node a new street meets
seam = [tuple(p) for p in Z["seam"]]
on_seam = {}
for nm, p in NODES.items():
    if nm.startswith("MXW"):
        for k in range(len(seam)):
            a, b = seam[k], seam[(k + 1) % len(seam)]
            d, u = seg_dist(p, a, b)
            if d < 0.5:
                on_seam.setdefault(k, []).append((u, nm))
for k in range(len(seam)):
    a, b = seam[k], seam[(k + 1) % len(seam)]
    na, nb = name_of(a), name_of(b)
    NODES[na], NODES[nb] = a, b
    stops = sorted(set([(0.0, na), (1.0, nb)] + on_seam.get(k, [])))
    for (u0, n0), (u1, n1) in zip(stops[:-1], stops[1:]):
        if n0 == n1:
            continue
        EDGES.append({"u": n0, "v": n1, "pts": [NODES[n0], NODES[n1]], "half": [Z["seam_half"][k]] * 2, "walk": SEAM_WALK[k], "street": "seam%d" % k})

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
        face = []
        h = (ei, sgn)
        guard = 0
        while h not in used:
            used.add(h)
            face.append(h)
            e = EDGES[h[0]]
            v = e["v"] if h[1] == 1 else e["u"]
            # the twin of h at v, then the next half-edge round v (the face on h's left)
            lst = out_edges[v]
            twin = (h[0], -h[1])
            k = lst.index(twin)
            h = lst[(k - 1) % len(lst)]
            guard += 1
            assert guard < 500
        FACES.append(face)


def face_poly(face):
    pts, half, walk = [], [], []
    for ei, sgn in face:
        p, h = half_edge_pts(ei, sgn)
        for k in range(len(p) - 1):
            pts.append(p[k])
            half.append((h[k], h[k + 1]))
            walk.append(EDGES[ei]["walk"])
    return pts, half, walk


faces = []
for f in FACES:
    pts, half, walk = face_poly(f)
    faces.append((poly_area(pts), f, pts, half, walk))
faces.sort(key=lambda t: t[0])
# (the outer face is the one with the other sign of area; inner faces have the interior on their left)
sign_inner = 1 if sum(1 for t in faces if t[0] > 0) > sum(1 for t in faces if t[0] < 0) else -1
inner = [t for t in faces if t[0] * sign_inner > 0]


def inset(pts, half, extra, sign):
    """the polygon of each segment's offset line (half widths + extra), toward the inside; corners by the lines' meeting
    (a sharp corner bevelled where the meeting runs far)"""
    n = len(pts)
    lines = []
    for k in range(n):
        a, b = pts[k], pts[(k + 1) % n]
        d = unit(sub(b, a))
        nrm = (-d[1] * sign, d[0] * sign)
        ha, hb = half[k][0] + extra[k], half[k][1] + extra[k]
        lines.append((add(a, mul(nrm, ha)), add(b, mul(nrm, hb)), d))

    def meet(L1, L2):
        p1, p2, _ = L1
        q1, q2, _ = L2
        r, s = sub(p2, p1), sub(q2, q1)
        den = cross(r, s)
        if abs(den) < 1e-9 * max(1.0, length(r) * length(s)):
            return lerp(p2, q1, 0.5)
        t = cross(sub(q1, p1), s) / den
        return add(p1, mul(r, t))

    # an offset side that comes out turned round has gone (shorter than the corners eat): drop it, meet its neighbours
    for _ in range(4 * n):
        m = len(lines)
        if m < 3:
            return []
        verts = [meet(lines[k - 1], lines[k]) for k in range(m)]
        gone = None
        for k in range(m):
            if dot(sub(verts[(k + 1) % m], verts[k]), lines[k][2]) <= 0:
                gone = k
                break
        if gone is None:
            return verts
        lines.pop(gone)
    return []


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


def dedupe(poly, eps=0.3):
    out = []
    for p in poly:
        if not out or length(sub(p, out[-1])) > eps:
            out.append(p)
    if len(out) > 2 and length(sub(out[0], out[-1])) <= eps:
        out.pop()
    # drop points on a straight line
    k = 0
    while len(out) > 3 and k < len(out):
        a, b, c = out[k - 1], out[k], out[(k + 1) % len(out)]
        if abs(cross(sub(b, a), sub(c, b))) < 1e-6 * length(sub(b, a)) * length(sub(c, b)) + 1e-9 and dot(sub(b, a), sub(c, b)) > 0:
            out.pop(k)
        else:
            k += 1
    return out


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


def span(poly):
    best = None
    for i in range(len(poly)):
        d = unit(sub(poly[(i + 1) % len(poly)], poly[i]))
        nrm = (-d[1], d[0])
        a = [dot(p, d) for p in poly]
        b = [dot(p, nrm) for p in poly]
        w, h = max(a) - min(a), max(b) - min(b)
        if best is None or w * h < best[0]:
            best = (w * h, max(w, h), min(w, h))
    return best[1], best[2]


BLOCKS = []
for area, f, pts, half, walk in inner:
    kerb = dedupe(inset(pts, half, [0] * len(pts), sign_inner))
    lot = dedupe(inset(pts, half, walk, sign_inner))
    ok = len(lot) >= 3 and simple(lot) and poly_area(lot) * sign_inner > 0
    streets_on = sorted(set(EDGES[ei]["street"] for ei, _ in f))
    BLOCKS.append({"kerb": kerb, "lot": lot if ok else None, "centre": pts, "streets": streets_on,
                   "area": abs(poly_area(kerb)), "lot_area": abs(poly_area(lot)) if ok else 0, "walk": walk, "half": half, "face": f})

# ------------------------------------------------------------------------------------------------- kinds
# THE KINDS: the triangle between Grove Avenue, Mill Street and avenue 3 (across from the bank, at the five-way) is the
# triangular square; a block too small to build on a pocket park; the big ones (450+ long, 230+ across) courts with their
# buildings round a paved court; the rest a car park, a garden or a yard (a small court), never the same as a neighbour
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
for i, b in enumerate(BLOCKS):
    b["id"] = "B%02d" % (i + 1)
    b["kind"] = None
    if b["lot"]:
        big, small = span(b["lot"])
        b["span"] = (round(big), round(small))
        b["c"] = (sum(p[0] for p in b["lot"]) / len(b["lot"]), sum(p[1] for p in b["lot"]) / len(b["lot"]))
    if set(b["streets"]) == {"TC2N", "TL6", "seam1"}:
        b["kind"] = "square"
    elif b["lot"] is None or b["lot_area"] < 12000 or b["span"][1] < 60:
        b["kind"] = "pocket"
    elif b["span"][0] >= 450 and b["span"][1] >= 230:
        b["kind"] = "court"
order = sorted(range(len(BLOCKS)), key=lambda i: -BLOCKS[i]["lot_area"])
for i in order:
    b = BLOCKS[i]
    if b["kind"]:
        continue
    taken = {BLOCKS[j]["kind"] for j in nbrs[i]}
    for k in ("carpark", "garden", "yard"):
        if k not in taken:
            b["kind"] = k
            break
    else:
        b["kind"] = "carpark"
for i, b in enumerate(BLOCKS):
    b["neighbours"] = sorted(BLOCKS[j]["id"] for j in nbrs[i])

# ------------------------------------------------------------------------------------------------- buildings
PROTOS = [p for p in CAT["protos"]]
PACK = [p for p in PROTOS if p["pack"] and p["name"] != "building_05"]
KIT = []  # (the kit's prefabs, 108 .. 456 parts each: none here, the parts budget of the west-central blocks)
SCALE = {"pack": (0.3, 0.8), "kit": (0.8, 1.15)}
LOW, CORNER = 72, 112  # Bowline's heights: the frontages low, the corners on Broadway and the five-way up to 112
rng = random.Random(1123)
used = {}
PLACED = []


def foot(c, f, w, d):
    """the footprint rect: centre c, front f (unit, toward the street), width w across f, depth d along it"""
    ux, uz = -f[1], f[0]
    return rect(c[0], c[1], ux, uz, w / 2, d / 2)


def fits(poly, fp, margin=0.5):
    if not all(inside(poly, q) and edge_dist(poly, q) >= margin for q in fp):
        return False
    # every lot edge's points outside the footprint (a concave lot)
    for q in poly:
        if inside(fp, q):
            return False
    for o in PLACED:
        if sat(o["fp"], fp, 2.5):
            return False
    return True


def pick(maxw, maxd, maxh, minw, tag, corner=False):
    """(proto, scale) candidates filling maxw x maxd at most, height under maxh, the less used first"""
    cands = []
    pool = PACK + (KIT if corner else [])
    for p in pool:
        lo, hi = SCALE["pack" if p["pack"] else "kit"]
        w0, d0, h0 = p["attrs"]["Width"], p["attrs"]["Depth"], p["attrs"]["Height"]
        s = min(hi, maxw / w0, maxd / d0, maxh / h0)
        if s < lo or w0 * s < minw:
            continue
        score = (w0 * s) / maxw + 0.6 * (d0 * s) / maxd + rng.uniform(0, 0.35) - 0.25 * used.get(p["name"], 0)
        cands.append((score, p, s))
    cands.sort(key=lambda t: -t[0])
    return cands


def ray_depth(poly, a, n):
    """how far from point a along n until the polygon's edge (the block's depth there)"""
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
    return best


BROAD_NODES = set()
for ch in Z["chains"]:
    if ch["street"] == "Broadway":
        BROAD_NODES.update(ch["nodes"])


def place_block(b):
    lot = b["lot"]
    n = len(lot)
    sgn = sign_inner
    court = b["kind"] in ("court", "yard")
    placed = []
    # corners first: a building set to each corner of 65 .. 120 degrees (taller where the block meets Broadway: there
    # the kit's prefabs may stand, nowhere else)
    tall_block = any(s == "Broadway" for s in b["streets"])
    for k in range(n):
        a, v, c = lot[k - 1], lot[k], lot[(k + 1) % n]
        e1, e2 = unit(sub(v, a)), unit(sub(c, v))
        ang = math.degrees(math.acos(max(-1, min(1, dot(mul(e1, -1), e2)))))
        if not (65 <= ang <= 120):
            continue
        L1, L2 = length(sub(v, a)), length(sub(c, v))
        if min(L1, L2) < 40:
            continue
        # aligned to the longer side: front toward that street
        if L2 >= L1:
            t, along = e2, 1
            nrm = (-t[1] * sgn, t[0] * sgn)
        else:
            t, along = mul(e1, -1), -1
            nrm = (t[1] * sgn, -t[0] * sgn)
        f = mul(nrm, -1)
        depth_room = ray_depth(lot, add(v, mul(t, 20)), nrm)
        maxd = min(110, depth_room * (0.45 if court else 0.9))
        maxw = min(110, max(L1, L2) * 0.5)
        if maxd < 30 or maxw < 30:
            continue
        for score, p, s in pick(maxw, maxd, CORNER if tall_block else 90, 30, "corner", corner=tall_block):
            w, d = p["attrs"]["Width"] * s, p["attrs"]["Depth"] * s
            off = 1.0
            if ang < 88:
                off += d / math.tan(math.radians(ang))
            ctr = add(add(v, mul(t, off + w / 2)), mul(nrm, d / 2 + 1))
            fp = foot(ctr, f, w, d)
            if fits(lot, fp):
                bd = {"model": p["name"], "scale": round(s, 3), "c": ctr, "f": f, "w": w, "d": d, "h": p["attrs"]["Height"] * s,
                      "parts": p["parts"], "fp": fp, "block": b["id"], "corner": True}
                PLACED.append(bd)
                placed.append(bd)
                used[p["name"]] = used.get(p["name"], 0) + 1
                break
    # the frontages: along each side, from end to end, a building wherever one fits (fronts on the sidewalk)
    for k in range(n):
        v, c = lot[k], lot[(k + 1) % n]
        Lk = length(sub(c, v))
        if Lk < 36:
            continue
        t = unit(sub(c, v))
        nrm = (-t[1] * sgn, t[0] * sgn)
        f = mul(nrm, -1)
        pos = 2.0
        while pos < Lk - 30:
            depth_room = ray_depth(lot, add(add(v, mul(t, pos + 15)), mul(nrm, 0.5)), nrm)
            maxd = min(90, depth_room * (0.42 if court else 0.85))
            if maxd < 28:
                pos += 12
                continue
            done = False
            for score, p, s in pick(min(150, Lk - pos - 2), maxd, LOW, 30, "front"):
                w, d = p["attrs"]["Width"] * s, p["attrs"]["Depth"] * s
                ctr = add(add(v, mul(t, pos + w / 2)), mul(nrm, d / 2 + 1))
                fp = foot(ctr, f, w, d)
                if fits(lot, fp):
                    bd = {"model": p["name"], "scale": round(s, 3), "c": ctr, "f": f, "w": w, "d": d, "h": p["attrs"]["Height"] * s,
                          "parts": p["parts"], "fp": fp, "block": b["id"], "corner": False}
                    PLACED.append(bd)
                    placed.append(bd)
                    used[p["name"]] = used.get(p["name"], 0) + 1
                    pos += w + rng.uniform(3, 14)
                    done = True
                    break
            if not done:
                pos += 10
    return placed


for b in BLOCKS:
    if b["kind"] in ("court", "carpark", "yard", "garden") and b["lot"]:
        bl = place_block(b)
        if b["kind"] == "garden" and len(bl) > 2:
            # a garden keeps its middle: at most its two biggest
            bl.sort(key=lambda x: -x["w"] * x["d"])
            for x in bl[2:]:
                PLACED.remove(x)
            bl = bl[:2]
        b["buildings"] = len(bl)
    else:
        b["buildings"] = 0

# ------------------------------------------------------------------------------------------------- props: trees
TREES = []


def scatter(poly, step, keep, kind):
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    x = min(xs) + step / 2
    while x < max(xs):
        z = min(zs) + step / 2
        while z < max(zs):
            q = (x + rng.uniform(-step * 0.3, step * 0.3), z + rng.uniform(-step * 0.3, step * 0.3))
            if inside(poly, q) and edge_dist(poly, q) >= keep and not any(inside(o["fp"], q) or edge_dist(o["fp"], q) < 8 for o in PLACED):
                TREES.append({"p": q, "kind": kind})
            z += step
        x += step


for b in BLOCKS:
    if not b["lot"]:
        continue
    if b["kind"] in ("square", "pocket", "garden"):
        scatter(b["lot"], 48 if b["kind"] != "square" else 52, 9, "Tree1" if b["kind"] != "square" else "Tree3")
    elif b["kind"] in ("court", "yard"):
        scatter(b["lot"], 84, 12, "Tree3")

# ------------------------------------------------------------------------------------------------- sidewalks, pavings, grass
def dp(pts, tol):
    """Douglas-Peucker on an open polyline"""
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


def face_simple(face, tol):
    """the face's boundary with each street piece simplified (its chords merged within tol of the middle line)"""
    pts, half, walk = [], [], []
    for ei, sgn in face:
        p, h = half_edge_pts(ei, sgn)
        keep = dp(p, tol)
        idx = [p.index(q) for q in keep]
        for k in range(len(idx) - 1):
            pts.append(p[idx[k]])
            half.append((h[idx[k]], h[idx[k + 1]]))
            walk.append(EDGES[ei]["walk"])
    return pts, half, walk


def corners(pts, half, extra, sign, cap):
    """each vertex's offset corner (the meeting of the two offset lines; held within cap of the vertex along the meeting)"""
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
    """triangles of a simple polygon"""
    pts = list(poly)
    if poly_area(pts) < 0:
        pts.reverse()
    tris = []
    guard = 0
    while len(pts) > 3 and guard < 5000:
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
    """a sidewalk piece (kerb k0 k1, inner l1 l0) as one box and at most two right-angled wedges, when its inner side runs
    parallel to the kerb (else two plain triangles): [("box", [4 corners]) | ("rtri", [right-angle corner, a, b]) | ("tri", [3])]"""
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
    # the start: the lot side begins later (a wedge on the kerb side) or earlier (on the lot side)
    if u0 > 0.05:
        p = add(k0, mul(t, u0))
        out.append(("rtri", [p, k0, l0]))
    elif u0 < -0.05:
        r = add(k0, mul(nrm, w))
        out.append(("rtri", [r, k0, l0]))
    if u1 < L - 0.05:
        p = add(k0, mul(t, u1))
        out.append(("rtri", [p, k1, l1]))
    elif u1 > L + 0.05:
        r = add(k1, mul(nrm, w))
        out.append(("rtri", [r, k1, l1]))
    return out


from z1b_geom import deck as _deck  # noqa: E402
DECKQ = []
for ch in Z["chains"]:
    p3 = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    DECKQ += _deck(p3, ch["width"], ch.get("trim0"), ch.get("trim1"), False)[2]


def into_deck(q):
    """how far the piece's corners reach into any new deck (0: none)"""
    best = 0.0
    for d in DECKQ:
        if not sat(q, d, 0):
            continue
        for p in q:
            if inside(d, p):
                best = max(best, edge_dist(d, p))
    return best


WALKQ, PAVING, GRASS = [], [], []
PULLED = [0, 0]
for b in BLOCKS:
    pts, half, walk = face_simple(b["face"], 0.6)
    n = len(pts)
    kc = corners(pts, half, [0] * n, sign_inner, 400)
    lc = corners(pts, half, walk, sign_inner, 400)
    for k in range(n):
        q = [kc[k], kc[(k + 1) % n], lc[(k + 1) % n], lc[k]]
        if abs(poly_area(q)) > 2 and simple(q):
            # (at a shallow T the road that gives way runs its first chord under the other's deck: a piece there is
            # pulled back off the deck, its kerb side moved in; a sliver is left out)
            d = into_deck(q)
            if d > 0.3:
                for _ in range(6):
                    w0 = length(sub(q[3], q[0]))
                    w1 = length(sub(q[2], q[1]))
                    if min(w0, w1) < d + 1.5:
                        q = None
                        break
                    q = [add(q[0], mul(unit(sub(q[3], q[0])), d + 0.25)), add(q[1], mul(unit(sub(q[2], q[1])), d + 0.25)), q[2], q[3]]
                    d = into_deck(q)
                    if d <= 0.3:
                        break
                if q is None or d > 0.3:
                    PULLED[1] += 1
                    continue
                PULLED[0] += 1
            WALKQ.append({"q": q, "block": b["id"], "parts": split_walk(q)})
    if b["kind"] in ("court", "yard", "carpark", "square") and b["lot"]:
        under = corners(pts, half, [w - 4 for w in walk], sign_inner, 400)
        poly = dedupe(under, 0.5)
        if simple(poly) and poly_area(poly) * sign_inner > 0:
            # simplified (the paving's edge runs under the sidewalk: 4 in from its inner edge, 2.5 of play)
            ring = poly + [poly[0]]
            red = dp(ring, 2.0)[:-1]
            if len(red) >= 3 and simple(red):
                poly = red
            tris = ear_clip(poly)
            PAVING.append({"block": b["id"], "kind": b["kind"], "tris": tris, "poly": poly})
    elif b["kind"] in ("garden", "pocket") and b["lot"]:
        GRASS.append({"block": b["id"], "poly": dp(b["lot"] + [b["lot"][0]], 1.0)[:-1]})

# the car parks' bays: rows across the paving's longest straight side, 10 wide, 22 deep, 7 between rows
BAYS = []
for pv in PAVING:
    if pv["kind"] != "carpark":
        continue
    poly = pv["poly"]
    k = max(range(len(poly)), key=lambda i: length(sub(poly[(i + 1) % len(poly)], poly[i])))
    a, b2 = poly[k], poly[(k + 1) % len(poly)]
    t = unit(sub(b2, a))
    nrm = (-t[1] * sign_inner, t[0] * sign_inner)
    for row in range(6):
        off = 18 + row * 51  # (a row of bays 22 deep, the aisle 29: a pair of rows 22 + 7 + 22)
        for col in range(60):
            p0 = add(add(a, mul(t, 14 + col * 10)), mul(nrm, off))
            p1 = add(p0, mul(nrm, 22))
            if not (inside(poly, p0) and inside(poly, p1) and edge_dist(poly, p0) > 5 and edge_dist(poly, p1) > 5):
                continue
            if any(inside(o["fp"], p0) or inside(o["fp"], p1) or edge_dist(o["fp"], p0) < 3 or edge_dist(o["fp"], p1) < 3 for o in PLACED):
                continue
            BAYS.append({"block": pv["block"], "a": p0, "b": p1})

# ------------------------------------------------------------------------------------------------- the summary
kinds = {}
for b in BLOCKS:
    kinds[b["kind"]] = kinds.get(b["kind"], 0) + 1
res = {"blocks": [{k: v for k, v in b.items() if k not in ("face",)} for b in BLOCKS],
       "buildings": [{k: v for k, v in x.items()} for x in PLACED], "trees": TREES, "kinds": kinds, "sign": sign_inner,
       "walks": WALKQ, "pavings": PAVING, "grass": GRASS, "bays": BAYS}
res["pulled"] = PULLED
print("sidewalk pieces pulled off a deck", PULLED[0], "left out", PULLED[1])
print("sidewalk pieces", len(WALKQ), "pavings", len(PAVING), "triangles", sum(len(p["tris"]) for p in PAVING), "grass", len(GRASS), "bays", len(BAYS))
with open(os.path.join(OUT, "z1b_blocks.json"), "w") as f:
    json.dump(res, f)
print("blocks", len(BLOCKS), kinds)
print("buildings", len(PLACED), "parts", sum(x["parts"] for x in PLACED), "corner", sum(1 for x in PLACED if x["corner"]),
      "models", sorted(used.items()))
print("trees", len(TREES))
for b in BLOCKS:
    print(" ", b["id"], b["kind"], b.get("span"), "lot", round(b["lot_area"]), "bld", b["buildings"], b["streets"])
