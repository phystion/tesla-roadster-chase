r"""tools/z1c_blocks.py (contract Z1c, 2026-11-23): BOWLINE's BLOCKS on their ground: the faces of the street plan (the flat
Bowline's, unchanged in plan), each block's sidewalk ring climbing with its streets, its lot LEVELLED (one level, or two to
four terraces cut square to the block's long axis), a RETAINING WALL wherever a lot stands more than 1 off the street
beside it (and between two terraces more than 1 apart), THE CHANDLER BRIDGE's pieces (Broadway's walks run on under it,
Chandler's over it with parapets, an abutment each side), THE QUARTERDECK (the triangular square at the five-way raised
to +6), THE MARKET (a sunken court with its ramp), and the ground the layout writes (the rules W.Z1c.groundAt follows,
mirrored here for the checks).
Reads tools/z1c_data/z1c_roads.json (tools/z1c_roads.py), tools/z1b_data/z1b_district.json and z1b_blocks.json (the flat
design: block ids and kinds). Writes tools/z1c_data/z1c_blocks.json.
    python -I tools/z1c_blocks.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import (add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, deck, inside, edge_dist, simple,  # noqa: E402
                     dp3, ear_clip, r2, TOP, WALKUP)

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
R = json.load(open(os.path.join(DATA, "z1c_roads.json")))
Z = json.load(open(os.path.join(HERE, "z1b_data", "z1b_district.json")))
OLD = json.load(open(os.path.join(HERE, "z1b_data", "z1b_blocks.json")))

WALK = {52: 14, 36: 12, 24: 8}
SEAM_WALK = [12, 14, 12, 12, 12, 12, 12, 12]
JN = {j["name"] for j in Z["junctions"]}
BR = R["bridge"]
JX = tuple(BR["p"])
STEP_OK = 1.0          # a lot within 1 of the street beside it needs no wall (its ground 0 .. 2 under the sidewalk's top)
WALL_T = 6.0           # a retaining wall's thickness, on the lot's side of its edge (a 4-stud voxel's step stays inside it)
GROUND_SWITCH = 3.0    # the ground changes from the street's to the lot's 3 inside a walled edge: the wall's middle
PARAPET = 1.0          # a wall's top over the higher of its two sides
BURY = 1.2             # a wall's foot under the lower side's ground
ABUT_T = 6.0           # the bridge's abutments: 6 thick behind Broadway's walks


def name_of(p):
    def n(v):
        return ("m%d" % -v) if v < 0 else ("%d" % v)
    return "MXW_" + n(int(round(p[0]))) + "_" + n(int(round(p[1])))


# ------------------------------------------------------------------------------------------------- the street plan
NODES, EDGES = {}, []
for ch in R["chains"]:
    pts = [(p[0], p[2]) for p in ch["pts"]]
    ys = [p[1] for p in ch["pts"]]
    names = list(ch["nodes"])
    halfs = [w / 2 for w in ch["widths"]] if ch.get("widths") else [ch["width"] / 2] * len(pts)
    if ch["name"] == "TC1e":
        # (the crossing: Chandler's line runs through Broadway's node MXWT_J01 without a node of its own there; for the
        # faces of the plan it is a vertex of both, at each one's own height)
        k = next(i for i in range(len(pts) - 1) if seg_dist(JX, pts[i], pts[i + 1])[0] < 0.02)
        pts.insert(k + 1, JX)
        ys.insert(k + 1, BR["y"])
        names.insert(k + 1, BR["node"])
        halfs.insert(k + 1, halfs[k])
    cuts = [0] + [i for i in range(1, len(pts) - 1) if names[i] in JN] + [len(pts) - 1]
    for a, b in zip(cuts[:-1], cuts[1:]):
        NODES[names[a]], NODES[names[b]] = pts[a], pts[b]
        EDGES.append({"u": names[a], "v": names[b], "pts": pts[a:b + 1], "ys": ys[a:b + 1], "half": halfs[a:b + 1], "walk": WALK[ch["width"]],
                      "street": ch["street"], "chain": ch["name"]})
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
        EDGES.append({"u": n0, "v": n1, "pts": [NODES[n0], NODES[n1]], "ys": [0.0, 0.0], "half": [Z["seam_half"][k]] * 2, "walk": SEAM_WALK[k],
                      "street": "seam%d" % k, "chain": "seam%d" % k})

# ------------------------------------------------------------------------------------------------- faces (tools/z1b_blocks.py's walk)
out_edges = {}
for ei, e in enumerate(EDGES):
    out_edges.setdefault(e["u"], []).append((ei, 1))
    out_edges.setdefault(e["v"], []).append((ei, -1))


def half_edge(ei, sgn):
    e = EDGES[ei]
    if sgn == 1:
        return e["pts"], e["ys"], e["half"]
    return e["pts"][::-1], e["ys"][::-1], e["half"][::-1]


def leave_angle(ei, sgn):
    pts = half_edge(ei, sgn)[0]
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
            assert guard < 600
        FACES.append(face)


def face_pts(face):
    pts = []
    for ei, sgn in face:
        p = half_edge(ei, sgn)[0]
        pts += p[:-1]
    return pts


areas = [poly_area(face_pts(f)) for f in FACES]
sign_inner = 1 if sum(1 for a in areas if a > 0) > sum(1 for a in areas if a < 0) else -1
INNER = [f for f, a in zip(FACES, areas) if a * sign_inner > 0]


def face_simple(face):
    """the face's outline, each street piece simplified in plan (0.6) and in height (0.12): (points, heights, halfs, walks,
    the edge each segment runs along)"""
    pts, ys, half, walk, src = [], [], [], [], []
    for ei, sgn in face:
        p, y, h = half_edge(ei, sgn)
        keep = dp3(p, y, 0.6, 0.12)
        for k in range(len(keep) - 1):
            a, b = keep[k], keep[k + 1]
            pts.append(p[a])
            ys.append((y[a], y[b]))
            half.append((h[a], h[b]))
            walk.append(EDGES[ei]["walk"])
            src.append(ei)
    return pts, ys, half, walk, src


def corners(pts, half, extra, sign, cap):
    """the outline moved in by each segment's own offset, its corners where neighbouring offset lines meet. An offset
    edge that comes out REVERSED (a short segment beside a wider street: the offset passes its own length) is dropped and
    its two neighbours meet directly; its two corners are then that one point (index-aligned with pts: the sidewalk piece
    of a dropped lot edge is a triangle, never a bow-tie or a spike)"""
    n = len(pts)
    lines = []
    for k in range(n):
        a, b = pts[k], pts[(k + 1) % n]
        d = unit(sub(b, a))
        nrm = (-d[1] * sign, d[0] * sign)
        lines.append((add(a, mul(nrm, half[k][0] + extra[k])), add(b, mul(nrm, half[k][1] + extra[k]))))

    def meet(kp, kc_):
        p1, p2 = lines[kp]
        q1, q2 = lines[kc_]
        r, s = sub(p2, p1), sub(q2, q1)
        den = cross(r, s)
        if abs(den) < 1e-9 * max(1.0, length(r) * length(s)):
            x = lerp(p2, q1, 0.5)
        else:
            x = add(p1, mul(r, cross(sub(q1, p1), s) / den))
        v = pts[kc_]
        if length(sub(x, v)) > cap:
            x = add(v, mul(unit(sub(x, v)), cap))
        return x

    alive = [True] * n
    for _ in range(n):
        idx = [k for k in range(n) if alive[k]]
        m = len(idx)
        if m < 3:
            break
        X = {idx[t]: meet(idx[t - 1], idx[t]) for t in range(m)}
        worst, wk = 0.0, None
        for t in range(m):
            k, kn = idx[t], idx[(t + 1) % m]
            e = sub(X[kn], X[k])
            d = sub(lines[k][1], lines[k][0])
            ld = length(d)
            if ld < 1e-9:
                continue
            back = -dot(e, d) / ld
            if back > 1e-6 and (wk is None or back > worst):
                worst, wk = back, k
        if wk is None:
            break
        alive[wk] = False
    idx = [k for k in range(n) if alive[k]]
    m = len(idx)
    X = {idx[t]: meet(idx[t - 1], idx[t]) for t in range(m)}
    out = []
    for k in range(n):
        j = k
        while not alive[j]:
            j = (j + 1) % n
        out.append(X[j])
    return out


def dedupe(poly, tol=0.05):
    out = []
    for p in poly:
        if not out or length(sub(p, out[-1])) > tol:
            out.append(p)
    while len(out) > 1 and length(sub(out[0], out[-1])) <= tol:
        out.pop()
    return out


# the new decks (plan quads with their heights), for the sidewalks' pull off a deck and for the ground
DECKS = []


def chain_quads(ch):
    """a chain's deck quads as 40_roads lays them (its sections, each chord at the wider of its two widths)"""
    p3 = [(p[0], p[1], p[2]) for p in ch["pts"]]
    _, secs, _ = deck(p3, 1.0, ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))
    ws = ch.get("widths") or [ch["width"]] * len(p3)
    out = []
    for i in range(len(secs) - 1):
        hw = max(ws[i], ws[i + 1]) / 2
        a, b = secs[i], secs[i + 1]

        def sp(s, off):
            return (s[0][0] + s[1][0] * off * s[2], s[0][1] + s[1][1] * off * s[2])
        out.append([sp(a, -hw), sp(a, hw), sp(b, hw), sp(b, -hw)])
    return out


for ch in R["chains"]:
    for i, q in enumerate(chain_quads(ch)):
        DECKS.append({"q": q, "y0": ch["pts"][i][1], "y1": ch["pts"][i + 1][1], "chain": ch["name"]})


def into_deck(q, ys):
    """how far the piece's corners reach into a new deck at the piece's own height (0: none)"""
    best = 0.0
    for d in DECKS:
        if abs((d["y0"] + d["y1"]) / 2 - (ys[0] + ys[1]) / 2 + WALKUP - WALKUP) > 6:
            continue
        if not sat(q, d["q"], 0):
            continue
        for p in q:
            if inside(d["q"], p):
                best = max(best, edge_dist(d["q"], p))
    return best


OLD_BY = [(b["id"], b["kind"], tuple(b.get("c") or (0, 0))) for b in OLD["blocks"]]
BLOCKS, WALKS = [], []
PULLED = [0, 0]
for fi, face in enumerate(INNER):
    pts, ys, half, walk, src = face_simple(face)
    n = len(pts)
    kc = corners(pts, half, [0] * n, sign_inner, 400)
    lc = corners(pts, half, walk, sign_inner, 400)
    lot = [p for p in lc]
    c = (sum(p[0] for p in lot) / n, sum(p[1] for p in lot) / n)
    bid, kind = min(OLD_BY, key=lambda t: length(sub(t[2], c)))[:2]
    blk = {"id": bid, "kind": kind, "kerb": kc, "lot": lot, "c": c, "verts": pts, "pieces": []}
    for k in range(n):
        q = [kc[k], kc[(k + 1) % n], lc[(k + 1) % n], lc[k]]
        h0, h1 = ys[k][0] + WALKUP, ys[k][1] + WALKUP
        if abs(poly_area(q)) <= 2 or not simple(q):
            continue
        d = into_deck(q, ys[k])
        if d > 0.3:
            ok = True
            for _ in range(6):
                w0, w1 = length(sub(q[3], q[0])), length(sub(q[2], q[1]))
                if min(w0, w1) < d + 1.5:
                    ok = False
                    break
                q = [add(q[0], mul(unit(sub(q[3], q[0])), d + 0.25)), add(q[1], mul(unit(sub(q[2], q[1])), d + 0.25)), q[2], q[3]]
                d = into_deck(q, ys[k])
                if d <= 0.3:
                    break
            if not ok or d > 0.3:
                PULLED[1] += 1
                continue
            PULLED[0] += 1
        e = EDGES[src[k]]
        wk = {"q": q, "h0": h0, "h1": h1, "thick": 2.0, "block": bid, "street": e["street"], "chain": e["chain"], "k": k}
        blk["pieces"].append(len(WALKS))
        WALKS.append(wk)
    BLOCKS.append(blk)
BY_ID = {b["id"]: b for b in BLOCKS}
assert len(BY_ID) == len(BLOCKS) == 29, "blocks: %d (%d ids)" % (len(BLOCKS), len(BY_ID))

# ------------------------------------------------------------------------------------------------- THE CHANDLER BRIDGE
# the four blocks at the crossing: their kerb / lot corners at MXWT_J01 (u along Broadway, v across it)
bw = next(c for c in R["chains"] if c["name"] == "WDiagT3")
bp = [(p[0], p[2]) for p in bw["pts"]]
ix = bw["nodes"].index(BR["node"])
U = unit(sub(bp[ix + 1], bp[ix - 1]))
V = (-U[1], U[0])
CORNER = {}
for b in BLOCKS:
    for k, p in enumerate(b["verts"]):
        if length(sub(p, JX)) < 0.05:
            cu, cv = dot(sub(b["c"], JX), U), dot(sub(b["c"], JX), V)
            CORNER[(1 if cu > 0 else -1, 1 if cv > 0 else -1)] = (b["id"], b["kerb"][k], b["lot"][k])
assert len(CORNER) == 4, "the crossing's four blocks: %d" % len(CORNER)
# (the outlines without the points a dropped edge left twice: from here on lots and kerbs are plain polygons)
for b in BLOCKS:
    b["lot"] = dedupe(b["lot"])
    b["kerb"] = dedupe(b["kerb"])
    assert simple(b["lot"]), "%s: its lot outline crosses itself" % b["id"]
BRIDGE_TOP = BR["y"] + WALKUP
BROAD_TOP = 0.0 + WALKUP
UNDER, BRIDGEW = [], []
for sv in (1, -1):
    a, b = CORNER[(-1, sv)], CORNER[(1, sv)]
    q = [a[1], b[1], b[2], a[2]]
    UNDER.append(len(WALKS))
    WALKS.append({"q": q, "h0": BROAD_TOP, "h1": BROAD_TOP, "thick": 2.0, "block": "bridge", "street": "Broadway", "chain": "WDiagT3", "under": True})
for su in (-1, 1):
    a, b = CORNER[(su, 1)], CORNER[(su, -1)]
    q = [a[1], b[1], b[2], a[2]]
    BRIDGEW.append(len(WALKS))
    WALKS.append({"q": q, "h0": BRIDGE_TOP, "h1": BRIDGE_TOP, "thick": 2.4, "block": "bridge", "street": "TC1", "chain": "TC1e", "bridge": True})
# Chandler's walk pieces on the bridge's level stretch: 2.4 thick, their foot flush with the deck's underside (over the
# abutments)
for wk in WALKS:
    if wk["street"] == "TC1" and abs(wk["h0"] - BRIDGE_TOP) < 1e-6 and abs(wk["h1"] - BRIDGE_TOP) < 1e-6:
        wk["thick"] = 2.4
# the abutments: behind each of Broadway's walks under the bridge, from its foot to the deck's underside
ABUTS = []
for sv in (1, -1):
    a, b = CORNER[(-1, sv)], CORNER[(1, sv)]
    la, lb = a[2], b[2]
    nrm = mul(V, sv)  # (away from Broadway)
    ABUTS.append({"a": la, "b": lb, "n": nrm, "thick": ABUT_T, "bottom": -0.2 - BURY, "top": BR["y"] + TOP - 2.0})
# the bridge's parapets on its walks' outer edges
PARAPETS = []
for i in BRIDGEW:
    q = WALKS[i]["q"]
    PARAPETS.append({"a": q[3], "b": q[2], "top": BRIDGE_TOP + 3.2, "h": 3.5, "w": 1.2, "out": mul(unit((-(q[2][1] - q[3][1]), q[2][0] - q[3][0])), 1)})

# ------------------------------------------------------------------------------------------------- the ring: the street beside each lot
def lot_samples(b, step=3.0):
    """points along the lot's edge with the street's height beside them (the sidewalk piece's top - 0.8): (p, y, ds, piece)"""
    out = []
    for wi in b["pieces"]:
        wk = WALKS[wi]
        q = wk["q"]
        l0, l1, k0, k1 = q[3], q[2], q[0], q[1]
        L = length(sub(l1, l0))
        if L < 0.5:
            continue
        n = max(1, int(math.ceil(L / step)))
        t = unit(sub(k1, k0)) if length(sub(k1, k0)) > 0.1 else unit(sub(l1, l0))
        Lk = length(sub(k1, k0))
        for i in range(n):
            u = (i + 0.5) / n
            p = lerp(l0, l1, u)
            # (the piece's top is level across: its height by the station along the kerb)
            s = dot(sub(p, k0), t) / Lk if Lk > 0.1 else u
            s = min(1.0, max(0.0, s))
            y = wk["h0"] + (wk["h1"] - wk["h0"]) * s - WALKUP
            out.append((p, y, L / n, wi))
    return out


def long_axis(poly):
    best = None
    for i in range(len(poly)):
        d = unit(sub(poly[(i + 1) % len(poly)], poly[i]))
        if length(d) < 0.5:
            continue
        nrm = (-d[1], d[0])
        a = [dot(p, d) for p in poly]
        bb = [dot(p, nrm) for p in poly]
        w, h = max(a) - min(a), max(bb) - min(bb)
        if best is None or w * h < best[0]:
            best = (w * h, d if w >= h else nrm, max(w, h), min(w, h))
    return best[1], best[2], best[3]


for b in BLOCKS:
    b["samples"] = lot_samples(b)
    ys = [s[1] for s in b["samples"]]
    b["ymin"], b["ymax"] = (min(ys), max(ys)) if ys else (0, 0)
    t, big, small = long_axis(b["lot"])
    b["axis"], b["span"] = t, (big, small)
    b["area"] = abs(poly_area(b["lot"]))

if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "look":
    for b in sorted(BLOCKS, key=lambda b: b["id"]):
        print("%s %-8s area %7.0f span %4.0f x %4.0f  street y %6.2f .. %6.2f  pieces %d" % (b["id"], b["kind"], b["area"], b["span"][0], b["span"][1],
              b["ymin"], b["ymax"], len(b["pieces"])))
    print("pulled", PULLED, "walks", len(WALKS))
    sys.exit(0)

exec(open(os.path.join(HERE, "z1c_levels.py")).read())
