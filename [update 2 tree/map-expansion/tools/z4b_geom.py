"""tools/z4b_geom.py (contract Z4b, 2026-11-23): flat geometry for the terraced district of Summit City (x east, z south,
every number world studs). Polylines are lists of (x, z); a road's centre line carries heights separately. The deck and
sidewalk rules mirror the road layer (build/map/lib.lua's sections: a joint's section is mitred, its right vector the
mean tangent's, scaled by 1 / cos of half the turn)."""
import math


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def mul(a, k):
    return (a[0] * k, a[1] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def length(a):
    return math.hypot(a[0], a[1])


def unit(a):
    n = length(a)
    return (a[0] / n, a[1] / n) if n > 1e-12 else (0.0, 0.0)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def right_of(t):
    """the road layer's right vector for a flat tangent t (t x up): (-t.z, t.x)... in (x, z): right of heading (x, z)"""
    # lib: r = t:Cross(Vector3.yAxis) = (t.y*0 - t.z*1, t.z*0 - t.x*0, t.x*1 - t.y*0) = (-t.z, 0, t.x)
    return (-t[1], t[0])


def smooth(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)


def poly_length(p):
    return sum(length(sub(p[i + 1], p[i])) for i in range(len(p) - 1))


def cumlen(p):
    s = [0.0]
    for i in range(1, len(p)):
        s.append(s[-1] + length(sub(p[i], p[i - 1])))
    return s


def point_at(p, S, s):
    if s <= 0:
        return p[0]
    for i in range(1, len(p)):
        if S[i] >= s:
            seg = S[i] - S[i - 1]
            return lerp(p[i - 1], p[i], (s - S[i - 1]) / seg if seg > 0 else 0)
    return p[-1]


def tangent_at(p, S, s):
    for i in range(1, len(p)):
        if S[i] >= s:
            return unit(sub(p[i], p[i - 1]))
    return unit(sub(p[-1], p[-2]))


def resample(p, step, keep=None):
    """the polyline cut into equal chords of at most `step` between kept vertices (keep: indexes kept; default ends)"""
    keep = sorted(set([0, len(p) - 1] + list(keep or [])))
    out = [p[0]]
    S = cumlen(p)
    for a, b in zip(keep, keep[1:]):
        L = S[b] - S[a]
        n = max(1, math.ceil(L / step - 1e-9))
        sub_p = p[a:b + 1]
        sub_S = [x - S[a] for x in S[a:b + 1]]
        for k in range(1, n + 1):
            out.append(point_at(sub_p, sub_S, L * k / n) if k < n else p[b])
    return out


def seg_dist(a, b, q):
    d = sub(b, a)
    l2 = dot(d, d)
    u = 0.0 if l2 <= 0 else max(0.0, min(1.0, dot(sub(q, a), d) / l2))
    c = add(a, mul(d, u))
    return length(sub(q, c)), u


def poly_dist(p, q):
    best = (1e18, 0, 0.0)
    for i in range(len(p) - 1):
        d, u = seg_dist(p[i], p[i + 1], q)
        if d < best[0]:
            best = (d, i, u)
    return best


def in_poly(poly, q):
    x, z = q
    ins = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > z) != (b[1] > z) and x < a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]):
            ins = not ins
    return ins


def poly_area(poly):
    a = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        a += p[0] * q[1] - q[0] * p[1]
    return a / 2


def seg_intersect(p0, p1, q0, q1):
    """(t, u) where p0 + t (p1 - p0) = q0 + u (q1 - q0), or None (parallel)"""
    r, s = sub(p1, p0), sub(q1, q0)
    den = cross(r, s)
    if abs(den) < 1e-12:
        return None
    w = sub(q0, p0)
    return cross(w, s) / den, cross(w, r) / den


def sections(pts):
    """the road layer's sections of a flat polyline: per point (centre, right, mitre)"""
    n = len(pts)
    out = []
    for i in range(n):
        tin = unit(sub(pts[i], pts[i - 1])) if i > 0 else None
        tout = unit(sub(pts[i + 1], pts[i])) if i < n - 1 else None
        if tin and tout:
            t = add(tin, tout)
            if length(t) < 1e-4:
                t = tout
        else:
            t = tin or tout
        t = unit(t)
        r = right_of(t)
        m = 1.0
        if tin and tout:
            rin = right_of(tin)
            m = 1 / max(0.5, dot(r, rin))
        out.append((pts[i], r, m))
    return out


def sec_point(sec, s):
    c, r, m = sec
    return (c[0] + r[0] * s * m, c[1] + r[1] * s * m)


def offset_line(pts, d):
    """the polyline offset d to the right (mitred, the road layer's way)"""
    return [sec_point(s, d) for s in sections(pts)]


def deck_quads(pts, width, trim0=None, trim1=None, widths=None):
    """the deck's quads (a, b, c, d: left/right at the first section, left/right at the second) of a chain, trims applied
    (a negative trim reaches on past the end), as the road layer lays them"""
    p = list(pts)
    w = list(widths) if widths else None
    n = len(p)
    while trim0 is not None and n > 2 and length(sub(p[1], p[0])) < trim0 + 0.5:
        del p[1]
        if w:
            del w[1]
        n -= 1
    while trim1 is not None and n > 2 and length(sub(p[n - 2], p[n - 1])) < trim1 + 0.5:
        del p[n - 2]
        if w:
            del w[n - 2]
        n -= 1
    if trim0 is not None:
        p[0] = add(p[0], mul(unit(sub(p[1], p[0])), trim0))
    if trim1 is not None:
        p[-1] = add(p[-1], mul(unit(sub(p[-2], p[-1])), trim1))
    secs = sections(p)
    out = []
    for i in range(len(p) - 1):
        w1 = w[i] if w else width
        w2 = w[i + 1] if w else width
        out.append((sec_point(secs[i], -w1 / 2), sec_point(secs[i], w1 / 2), sec_point(secs[i + 1], -w2 / 2), sec_point(secs[i + 1], w2 / 2)))
    return out, p


def quad_poly(q):
    a, b, c, d = q
    return [a, b, d, c]


def rect_corners(cx, cz, ux, uz, hw, hd):
    """a rectangle: centre, the unit its width runs along, half width, half depth (the kit's rect)"""
    vx, vz = -uz, ux
    return [(cx + ux * hw + vx * hd, cz + uz * hw + vz * hd), (cx - ux * hw + vx * hd, cz - uz * hw + vz * hd),
            (cx - ux * hw - vx * hd, cz - uz * hw - vz * hd), (cx + ux * hw - vx * hd, cz + uz * hw - vz * hd)]


def sat_overlap(P, Q, margin=0.0):
    """two convex polygons overlap (separating axis), grown by margin"""
    for poly in (P, Q):
        n = len(poly)
        for i in range(n):
            e = sub(poly[(i + 1) % n], poly[i])
            ax = unit((-e[1], e[0]))
            pa = [dot(ax, v) for v in P]
            qa = [dot(ax, v) for v in Q]
            if max(pa) + margin < min(qa) or max(qa) + margin < min(pa):
                return False
    return True


def poly_min_dist(P, Q):
    """least distance between two polygons' boundaries (0 when they overlap)"""
    if sat_overlap(P, Q):
        return 0.0
    best = 1e18
    for A, B in ((P, Q), (Q, P)):
        for v in A:
            for i in range(len(B)):
                d, _ = seg_dist(B[i], B[(i + 1) % len(B)], v)
                best = min(best, d)
    return best
