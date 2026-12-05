# tools/f2_slipcut_sim.py (contract F2, a look): build/map/sliproads.lua's corridors (its piecesOf boxes on the road
# data's curves, widened by CORRIDOR_PAD + half a barrier's thickness, 8 high) against every barrier piece of the dump:
# which pieces lie inside a slip join (between its exit and merge curves), which piece ends border a corridor (an
# opening), how long those pieces are. Read only.
import sys, os, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
from f2_gore_proto import reduce, flat2, N, net, rows

SAG, MAX_PIECE, PAD, CLEAR_H = 0.25, 40, 1, 8
B = G.boxes(rows)
bars = [b for b in B if b.k in ("barrier",) or (b.k == "bay" and b.n == "Barrier")]


def pieces_of(c):
    pts = [np.array(p) for p in c["pts"]]
    idx = reduce(pts)
    width = c["width"]
    out = []
    dirs = []
    for k in range(len(idx) - 1):
        d = G.flat(pts[idx[k + 1]] - pts[idx[k]])
        dirs.append(d / np.linalg.norm(d))
    for k in range(len(idx) - 1):
        a, b = pts[idx[k]], pts[idx[k + 1]]
        d = dirs[k]

        def ext(o):
            if o is None:
                return 0
            cosT = max(-1, min(1, float(d @ o)))
            half = math.acos(cosT) / 2
            return width / 2 * math.tan(min(half, 0.6))
        e0 = ext(dirs[k - 1] if k > 0 else None)
        e1 = ext(dirs[k + 1] if k + 1 < len(dirs) else None)
        out.append(dict(a=a, b=b, d=d, e0=e0, e1=e1, w=width))
    return out


corr = []  # (piece, side key)
for c in net["curves"]:
    for pc in pieces_of(c):
        corr.append((pc, (c["node"], c["street"]), c["kind"]))


def in_corridor(q, pad):
    """sliproads.lua inCorridor on the flat: |lateral| <= w/2 + pad and along within the extended piece + pad"""
    out = []
    for pc, key, kind in corr:
        a, b, d = pc["a"], pc["b"], pc["d"]
        L = float(np.linalg.norm(G.flat(b - a)))
        rel = G.flat(np.asarray(q) - a)
        u = float(rel @ d)
        lat = abs(float(rel @ np.array([-d[2], 0, d[0]])))
        if lat <= pc["w"] / 2 + pad and -pc["e0"] - pad <= u <= L + pc["e1"] + pad and abs(q[1] - (a[1] + b[1]) / 2) < 10:
            out.append((key, kind))
    return out


# the interior of each side: the polygon of its exit curve, across the road, its merge curve, back along the highway
inner = {}
byside = collections.defaultdict(dict)
for c in net["curves"]:
    byside[(c["node"], c["street"])][c["kind"]] = c
for key, cc in byside.items():
    ex = [flat2(p) for p in cc["exit"]["pts"]]
    me = [flat2(p) for p in cc["merge"]["pts"]]
    poly = ex + me  # exit start -> exit end (road) -> merge start (road) -> merge end (highway) -> back to exit start
    inner[key] = poly
cnt = collections.Counter()
interior, openings = [], []
for b in bars:
    a0, a1 = b.ends()
    L = 2 * b.long_axis()[1]
    d = (a1 - a0) / L
    # interior: the piece's middle inside any side's polygon
    mid = flat2(b.p)
    ins = [k for k, poly in inner.items() if G.point_in_poly(mid[0], mid[1], [tuple(p) for p in poly])]
    if ins:
        interior.append((b, ins[0], L))
        cnt["interior"] += 1
        continue
    for end, sgn in ((a0, -1), (a1, 1)):
        probe = end + d * sgn * 1.0
        hit = in_corridor(probe, PAD + b.s[0] / 2)
        if hit:
            openings.append((b, end, sgn, L, hit[0]))
            cnt["opening end"] += 1
print(dict(cnt))
lens = collections.Counter()
for b, end, sgn, L, hit in openings:
    lens["<18" if L < 18 else "<34" if L < 34 else ">=34"] += 1
print("opening-end pieces by length:", dict(lens))
short = [(round(L, 1), b.f, hit) for b, end, sgn, L, hit in openings if L < 34]
for s in sorted(short):
    print("  short", s)
print("interior pieces by folder:", collections.Counter(b.f for b, k, L in interior).most_common())
both = collections.Counter(id(b) for b, *_ in openings)
print("pieces with both ends at openings:", sum(1 for v in both.values() if v == 2))
