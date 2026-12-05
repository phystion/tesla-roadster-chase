# tools/f2_slip.py (contract F2): the slip joins as build/map/sliproads.lua lays them, offline: its reduce / piecesOf on
# the road data's curves (tools/f2_data/net.json), the corridors (each piece's box widened by CORRIDOR_PAD + half a
# barrier's thickness), each side's interior (the polygon of its exit curve, across the road, its merge curve: what lies
# between the two lanes) and its frame. A library: nothing runs at import but loading the two data files.
import math, collections
import numpy as np
import f2_geom as G

SAG, MAX_PIECE, CORRIDOR_PAD = 0.25, 40, 1
DROP = (0.05, 0.1)
net = G.load_net()
rows = G.load_dump()
N = {k: np.array(v, dtype=float) for k, v in net["nodes"].items()}


def flat2(v):
    return np.array([v[0], v[2]], dtype=float)


def dist_to_seg2(p, a, b):
    ab = b - a
    l2 = ab @ ab
    t = 0 if l2 < 1e-12 else max(0, min(1, ((p - a) @ ab) / l2))
    return float(np.linalg.norm(p - (a + ab * t)))


def reduce(pts):
    out = [0]
    i = 0
    n = len(pts)
    while i < n - 1:
        j = i + 1
        while j < n - 1:
            c = j + 1
            a, b = flat2(pts[i]), flat2(pts[c])
            ok = np.linalg.norm(b - a) <= MAX_PIECE
            if ok:
                for k in range(i + 1, c):
                    if dist_to_seg2(flat2(pts[k]), a, b) > SAG:
                        ok = False
                        break
            if not ok:
                break
            j = c
        out.append(j)
        i = j
    return out


def pieces_of(c, drop2=0.0):
    """sliproads.lua piecesOf: per chord a = start point, b = end point (curve points), d (flat unit), e0 / e1 the joint
    extensions, top (the piece's top height), w; the box: from a - d e0 to b + d e1 along, w wide"""
    pts = [np.array(p, dtype=float) for p in c["pts"]]
    idx = reduce(pts)
    width = c["width"]
    dirs = []
    for k in range(len(idx) - 1):
        dirs.append(G.unit(G.flat(pts[idx[k + 1]] - pts[idx[k]])))
    out = []
    for k in range(len(idx) - 1):
        a, b = pts[idx[k]], pts[idx[k + 1]]
        d = dirs[k]

        def ext(o):
            if o is None:
                return 0.0
            cosT = max(-1.0, min(1.0, float(d @ o)))
            return width / 2 * math.tan(min(math.acos(cosT) / 2, 0.6))
        # (Lua's k is 1-based: DROP[(k % 2) + 1] with k = 1 for the first piece -> DROP[2] = 0.1)
        drop = DROP[((k + 1) % 2)] + drop2
        out.append(dict(a=a, b=b, d=d, e0=ext(dirs[k - 1] if k > 0 else None), e1=ext(dirs[k + 1] if k + 1 < len(dirs) else None),
                        w=width, top=(a[1] + b[1]) / 2 - drop))
    return out


CURVES = net["curves"]
BYSIDE = collections.defaultdict(dict)
for c in CURVES:
    BYSIDE[(c["node"], c["street"])][c["kind"]] = c
SIDES = net["sides"]

# corridor pieces in a spatial grid
_CELL = 40.0
CORR = []
_cgrid = collections.defaultdict(list)
for c in CURVES:
    for pc in pieces_of(c):
        k = len(CORR)
        CORR.append((pc, (c["node"], c["street"]), c["kind"]))
        lo = np.minimum(pc["a"], pc["b"]) - 12
        hi = np.maximum(pc["a"], pc["b"]) + 12
        for cx in range(int(math.floor(lo[0] / _CELL)), int(math.floor(hi[0] / _CELL)) + 1):
            for cz in range(int(math.floor(lo[2] / _CELL)), int(math.floor(hi[2] / _CELL)) + 1):
                _cgrid[(cx, cz)].append(k)


def in_corridor(q, pad):
    """sliproads.lua inCorridor (flat, with the piece's extensions): the sides whose corridor holds q"""
    out = []
    for k in _cgrid.get((int(math.floor(q[0] / _CELL)), int(math.floor(q[2] / _CELL))), ()):
        pc, key, kind = CORR[k]
        a, b, d = pc["a"], pc["b"], pc["d"]
        L = float(np.linalg.norm(G.flat(b - a)))
        rel = G.flat(np.asarray(q, dtype=float) - a)
        u = float(rel @ d)
        lat = abs(float(rel @ np.array([-d[2], 0, d[0]])))
        if lat <= pc["w"] / 2 + pad and -pc["e0"] - pad <= u <= L + pc["e1"] + pad and abs(q[1] - pc["top"]) < 9.5:
            out.append((key, kind))
    return out


def chord_boxes(thick=2.0):
    """every slip piece exactly as build/map/sliproads.lua lays it from today's curves (piecesOf: the chord from a to b
    dropped by DROP, extended e0 / e1, its width across), as G.Box objects (thickness `thick`: only the top matters);
    with the curve's key. (Pieces the builder skips as covered by road are included: they lie under a deck.)"""
    out = []
    for c in CURVES:
        for pc in pieces_of(c):
            a, b = pc["a"], pc["b"]
            drop_a = (a[1] + b[1]) / 2 - pc["top"]
            ta = a - np.array([0, drop_a, 0])
            tb = b - np.array([0, drop_a, 0])
            look = G.unit(tb - ta)
            right = G.unit(np.cross(look, [0, 1, 0]))
            up = G.unit(np.cross(right, look))
            L = float(np.linalg.norm(tb - ta)) + pc["e0"] + pc["e1"]
            mid = (ta + tb) / 2 + look * ((pc["e1"] - pc["e0"]) / 2)
            centre = mid - up * (thick / 2)
            R = np.column_stack([right, up, -look])
            row = dict(p=centre.tolist(), s=[pc["w"], thick, L], r=[R[0, 0], R[0, 1], R[0, 2], R[1, 0], R[1, 1], R[1, 2], R[2, 0], R[2, 1], R[2, 2]],
                       k="slip", n="SlipRoad", f="SlipRoads", g="Roads", c="Part", cc=1)
            bx = G.Box(row)
            bx.key = (c["node"], c["street"], c["kind"])
            out.append(bx)
    return out


def interior_poly(key):
    cc = BYSIDE[key]
    return [tuple(flat2(p)) for p in cc["exit"]["pts"]] + [tuple(flat2(p)) for p in cc["merge"]["pts"]]


INTERIOR = {key: interior_poly(key) for key in BYSIDE}
_IBOX = {key: (min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)) for key, poly in INTERIOR.items()}


def interior_of(x, z):
    for key, (x0, x1, z0, z1) in _IBOX.items():
        if x0 - 1 <= x <= x1 + 1 and z0 - 1 <= z <= z1 + 1 and G.point_in_poly(x, z, INTERIOR[key]):
            return key
    return None


def side_frame(s):
    """J, along (unit flat, driving toward J on the in edge), right (toward the road), hw, rw"""
    J = N[s["node"]]
    e = s["inEdge"]
    other = e["b"] if e["a"] == s["node"] else e["a"]
    along = G.unit(G.flat(J - N[other]))
    right = G.unit(np.cross(along, [0, 1, 0]))
    out = G.unit(G.flat(N[s["street"]] - J))
    if right @ out < 0:
        right = -right
    return J, along, right, s["inEdge"]["width"] / 2, s["edge"]["width"] / 2
