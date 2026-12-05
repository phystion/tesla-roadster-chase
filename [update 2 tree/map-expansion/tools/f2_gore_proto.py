# tools/f2_gore_proto.py (contract F2, a prototype): per slip side, the slip pieces of each curve exactly as
# build/map/sliproads.lua lays them (its reduce / piecesOf on the road data's curve points), the union's convex-side
# edge (the chords offset by half the lane's width, mitred), and the gore between it, the highway's edge and the road's
# edge. Counts the polygon vertices (the paving's wedges) and checks the pieces against the dump. Read only.
import sys, os, math, json, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
net = G.load_net()
N = {k: np.array(v) for k, v in net["nodes"].items()}
SAG, MAX_PIECE = 0.25, 40


def flat2(v):
    return np.array([v[0], v[2]], dtype=float)


def dist_to_seg2(p, a, b):
    ab = b - a
    l2 = ab @ ab
    t = 0 if l2 < 1e-12 else max(0, min(1, ((p - a) @ ab) / l2))
    return np.linalg.norm(p - (a + ab * t))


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


def chords(curve):
    pts = [np.array(p) for p in curve["pts"]]
    idx = reduce(pts)
    return [pts[i] for i in idx]


def cross2(a, b):
    return a[0] * b[1] - a[1] * b[0]


def line_isect(p, d, q, e):
    """p + d s = q + e u -> (s, u) or None"""
    den = cross2(d, e)
    if abs(den) < 1e-12:
        return None
    w = q - p
    return cross2(w, e) / den, cross2(w, d) / den


def offset_polyline(P, off):
    """the 2D polyline P offset by off to its left (positive) / right (negative), mitred at the joints (the union edge
    of chord boxes extended by w/2 tan(theta/2), as sliproads.lua lays them, on the side where they meet)"""
    segs = []
    for i in range(len(P) - 1):
        d = P[i + 1] - P[i]
        L = np.linalg.norm(d)
        d = d / L
        n = np.array([-d[1], d[0]])  # left normal
        segs.append((P[i] + n * off, P[i + 1] + n * off, d))
    out = [segs[0][0]]
    for i in range(len(segs) - 1):
        a0, a1, da = segs[i]
        b0, b1, db = segs[i + 1]
        r = line_isect(a0, da, b0, db)
        out.append(a0 + da * r[0] if r else a1)
    out.append(segs[-1][1])
    return out


def seg_isect(a, b, c, d):
    r = line_isect(a, b - a, c, d - c)
    if r is None:
        return None
    s, u = r
    if -1e-9 <= s <= 1 + 1e-9 and -1e-9 <= u <= 1 + 1e-9:
        return a + (b - a) * s, s
    return None


by_side = collections.defaultdict(list)
for c in net["curves"]:
    by_side[(c["node"], c["street"])].append(c)
stats = []
for s in net["sides"]:
    J = N[s["node"]]
    S = N[s["street"]]
    e = s["inEdge"]
    other = e["b"] if e["a"] == s["node"] else e["a"]
    along = flat2(J - N[other])
    along /= np.linalg.norm(along)
    right = np.array([-along[1], along[0]]) * -1  # look x up in (x, z): right of (ax, az) is (-az, ax)? see below
    # Roblox: right = look x up; look = (ax, 0, az): (ax,0,az) x (0,1,0) = (-az, 0, ax)
    right = np.array([-along[1], along[0]])
    out = flat2(S - J)
    out /= np.linalg.norm(out)
    if right @ out < 0:
        right = -right
    hw = s["inEdge"]["width"] / 2
    rw = s["edge"]["width"] / 2
    J2 = flat2(J)
    res = {"side": s["node"] + "|" + s["street"], "road": s["edge"]["road"], "rw": rw}
    for c in by_side[(s["node"], s["street"])]:
        ch = chords(c)
        P = [flat2(p) for p in ch]
        # the convex side: the side of the chord start->end where the junction's corner lies (toward J)
        a, b = P[0], P[-1]
        side_sign = 1 if cross2(b - a, J2 - a) > 0 else -1  # +1: J on the left of start->end
        edge = offset_polyline(P, side_sign * c["width"] / 2)
        # local (s, t) of the edge's vertices
        st = [((p - J2) @ along, (p - J2) @ right) for p in edge]
        # crossings with the highway edge t = hw and with the road's edge on this curve's side
        # (the road's edge: the line through J along `out`, offset to the side the curve comes from)
        sgn_road = 1 if ((P[0] - J2) @ np.array([-out[1], out[0]])) > 0 else -1
        rn = np.array([-out[1], out[0]]) * sgn_road  # the road's side normal toward this curve
        road_edge_pt = J2 + rn * rw
        k_hw = None
        k_rd = None
        for i in range(len(edge) - 1):
            p0, p1 = edge[i], edge[i + 1]
            t0, t1 = (p0 - J2) @ right, (p1 - J2) @ right
            if k_hw is None and (t0 - hw) * (t1 - hw) <= 0 and t0 != t1:
                k_hw = (i, p0 + (p1 - p0) * ((hw - t0) / (t1 - t0)))
            r0, r1 = (p0 - road_edge_pt) @ rn, (p1 - road_edge_pt) @ rn
            if k_rd is None and r0 * r1 <= 0 and r0 != r1:
                k_rd = (i, p0 + (p1 - p0) * (r0 / (r0 - r1)))
        nverts = None
        if k_hw and k_rd:
            i0, i1 = sorted((k_hw[0], k_rd[0]))
            nverts = (i1 - i0) + 2  # crossing points + polyline vertices between
        res[c["kind"]] = {"chords": len(P) - 1, "gore_curve_vertices": nverts, "k_hw": None if not k_hw else k_hw[1].round(2).tolist(),
                          "k_rd": None if not k_rd else k_rd[1].round(2).tolist()}
    stats.append(res)
tot = 0
missing = 0
for r in stats:
    for k in ("exit", "merge"):
        v = r.get(k, {}).get("gore_curve_vertices")
        if v is None:
            missing += 1
        else:
            tot += 2 * (v - 1)  # wedges: fan from the corner over (v - 1) segments, 2 wedges a triangle
print("sides", len(stats), "gores without both crossings:", missing, "wedges (fan) if every gore paved:", tot)
cnt = collections.Counter()
for r in stats:
    for k in ("exit", "merge"):
        cnt[r.get(k, {}).get("gore_curve_vertices")] += 1
print("curve vertices per gore:", sorted(cnt.items(), key=lambda kv: (kv[0] is None, kv[0])))
for r in stats[:6]:
    print(r)
for r in stats:
    for k in ("exit", "merge"):
        if r.get(k, {}).get("gore_curve_vertices") is None:
            print("NO GORE", r["side"], r["road"], k, r.get(k))

# ---- (appended) other decks over the gores, and where each road's deck starts
B = G.boxes(rows)
decks = [b for b in B if b.k == "deck"]
def poly_area(poly):
    a = 0
    for i in range(len(poly)):
        x0, z0 = poly[i]; x1, z1 = poly[(i + 1) % len(poly)]
        a += x0 * z1 - x1 * z0
    return a / 2
over = 0
for s in net["sides"]:
    J2 = flat2(N[s["node"]])
    rd = s["edge"]["road"]
    hwroad = s["inEdge"]["road"]
    for b in decks:
        if b.f in (rd, hwroad, s["outEdge"]["road"]):
            continue
        if np.hypot(b.p[0] - J2[0], b.p[2] - J2[1]) > 150:
            continue
        fp = b.footprint()
        # sample the gore region roughly: points within 40 of J on the road's side, outside the highway, near the mouth
        hit = 0
        for x, z in fp:
            pass
        # a coarse test: does the footprint contain any point of a grid over the mouth region?
        e = s["inEdge"]; other = e["b"] if e["a"] == s["node"] else e["a"]
        al = flat2(N[s["node"]] - N[other]); al /= np.linalg.norm(al)
        rt = np.array([-al[1], al[0]]); out = flat2(N[s["street"]] - N[s["node"]]); out /= np.linalg.norm(out)
        if rt @ out < 0: rt = -rt
        cnt = 0
        for ss in np.arange(-60, 61, 4):
            for tt in np.arange(34, 70, 4):
                q = J2 + al * ss + rt * tt
                if G.point_in_poly(q[0], q[1], fp):
                    cnt += 1
        if cnt:
            over += 1
            print("other deck over a mouth region:", s["node"], s["street"], "deck", b.f, b.g, b.c, "top %.2f" % b.top_y(), "grid pts", cnt)
print("other decks over mouth regions:", over)
# the road's deck start per side (min t of its own deck rows near J)
starts = collections.Counter()
for s in net["sides"]:
    J2 = flat2(N[s["node"]])
    e = s["inEdge"]; other = e["b"] if e["a"] == s["node"] else e["a"]
    al = flat2(N[s["node"]] - N[other]); al /= np.linalg.norm(al)
    rt = np.array([-al[1], al[0]]); out = flat2(N[s["street"]] - N[s["node"]]); out /= np.linalg.norm(out)
    if rt @ out < 0: rt = -rt
    tmin = None
    for b in decks:
        if b.f != s["edge"]["road"]:
            continue
        for x, z in b.footprint():
            q = np.array([x, z]) - J2
            if abs(q @ al) < s["edge"]["width"] / 2 + 1:
                t = q @ rt
                tmin = t if tmin is None else min(tmin, t)
    starts[None if tmin is None else round(tmin, 1)] += 1
print("road deck start t (min over its deck rows near the mouth):", sorted(starts.items(), key=lambda kv: (kv[0] is None, kv[0] or 0)))
