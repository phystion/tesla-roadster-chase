# Z5 phase 2 (Halo City, "DOUBLE HELIX"): plane geometry shared by the z5 tools. Read only on everything.
# Points are (x, z) tuples; 3D points (x, y, z). Every number is world studs, +x east, +z south (Roblox's top view).
import math


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def mul(a, k):
    return (a[0] * k, a[1] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def norm(a):
    return math.hypot(a[0], a[1])


def unit(a):
    n = norm(a)
    return (a[0] / n, a[1] / n)


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def right_of(t):
    """the right of travel in Roblox's top view for a heading t (x, z): lib's t:Cross(yAxis)"""
    return (-t[1], t[0])


def lerp(a, b, f):
    return (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)


def seg_dist(p, a, b):
    """distance from p to segment a-b and the place along it (0 .. 1)"""
    d = sub(b, a)
    L2 = dot(d, d)
    t = 0.0 if L2 <= 0 else max(0.0, min(1.0, dot(sub(p, a), d) / L2))
    q = add(a, mul(d, t))
    return dist(p, q), t


def poly_area(poly):
    s = 0.0
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        s += x1 * z2 - x2 * z1
    return s / 2


def inside(poly, p):
    x, z = p
    c = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < x1 + (x2 - x1) * (z - z1) / (z2 - z1):
            c = not c
    return c


def poly_dist(poly, p):
    """distance from p to a polygon's boundary"""
    best = 1e18
    n = len(poly)
    for i in range(n):
        d, _ = seg_dist(p, poly[i], poly[(i + 1) % n])
        best = min(best, d)
    return best


def ccw(poly):
    return poly if poly_area(poly) > 0 else list(reversed(poly))


def clip_half(poly, a, n, keep_inside=True):
    """Sutherland-Hodgman: keep the part of a convex or simple polygon where dot(p - a, n) >= 0 (keep_inside)"""
    out = []
    m = len(poly)
    if m == 0:
        return out
    sgn = 1.0 if keep_inside else -1.0

    def f(p):
        return sgn * dot(sub(p, a), n)
    for i in range(m):
        p, q = poly[i], poly[(i + 1) % m]
        fp, fq = f(p), f(q)
        if fp >= 0:
            out.append(p)
        if (fp >= 0) != (fq >= 0):
            t = fp / (fp - fq)
            out.append(lerp(p, q, t))
    return out


def convex_minus(A, B):
    """A minus B, both convex polygons (any orientation): a list of convex pieces (A cut along B's edges)"""
    A = ccw(A)
    B = ccw(B)
    pieces = []
    rest = A
    nb = len(B)
    for i in range(nb):
        a, b = B[i], B[(i + 1) % nb]
        e = sub(b, a)
        out_n = (e[1], -e[0])   # outward normal of a ccw polygon's edge (in this x/z frame: area > 0 means ccw)
        outside_piece = clip_half(rest, a, out_n, True)
        if len(outside_piece) >= 3 and abs(poly_area(outside_piece)) > 1e-6:
            pieces.append(outside_piece)
        rest = clip_half(rest, a, out_n, False)
        if len(rest) < 3:
            break
    return pieces


def convex_overlap_area(A, B):
    A = ccw(A)
    B = ccw(B)
    rest = A
    nb = len(B)
    for i in range(nb):
        a, b = B[i], B[(i + 1) % nb]
        e = sub(b, a)
        out_n = (e[1], -e[0])
        rest = clip_half(rest, a, out_n, False)
        if len(rest) < 3:
            return 0.0
    return abs(poly_area(rest))


def sections(pts):
    """build/map/lib.lua's L.sections on flat points: for each point (c, r, m, t)"""
    n = len(pts)
    secs = []
    for i in range(n):
        tin = unit(sub(pts[i], pts[i - 1])) if i > 0 else None
        tout = unit(sub(pts[i + 1], pts[i])) if i < n - 1 else None
        if tin and tout:
            t = add(tin, tout)
            if norm(t) < 1e-4:
                t = tout
        else:
            t = tin or tout
        t = unit(t)
        r = right_of(t)
        m = 1.0
        if tin and tout:
            rin = right_of(tin)
            m = 1.0 / max(0.5, dot(r, rin))
        secs.append({"c": pts[i], "r": r, "m": m, "t": t})
    return secs


def sec_point(sec, s):
    return add(sec["c"], mul(sec["r"], s * sec["m"]))


def is_box(s1, s2):
    d = unit(sub(s2["c"], s1["c"]))
    return dot(s1["r"], s2["r"]) > 0.99999 and abs(dot(d, s1["r"])) < 1e-3 and s1["m"] < 1.0001 and s2["m"] < 1.0001


def arc3(p0, pm, p1, n=64):
    """the round arc from p0 to p1 through pm (dense points), its radius"""
    ax, az = p0
    bx, bz = pm
    cx, cz = p1
    d = 2 * (ax * (bz - cz) + bx * (cz - az) + cx * (az - bz))
    ux = ((ax * ax + az * az) * (bz - cz) + (bx * bx + bz * bz) * (cz - az) + (cx * cx + cz * cz) * (az - bz)) / d
    uz = ((ax * ax + az * az) * (cx - bx) + (bx * bx + bz * bz) * (ax - cx) + (cx * cx + cz * cz) * (bx - ax)) / d
    r = math.hypot(ax - ux, az - uz)
    a0, am, a1 = (math.atan2(p[1] - uz, p[0] - ux) for p in (p0, pm, p1))

    def unwrap(a, ref):
        while a - ref > math.pi:
            a -= 2 * math.pi
        while a - ref < -math.pi:
            a += 2 * math.pi
        return a
    am = unwrap(am, a0)
    a1 = unwrap(a1, am)
    if (am - a0) * (a1 - am) < 0:
        a1 += 2 * math.pi if am > a0 else -2 * math.pi
    return [(ux + r * math.cos(a0 + (a1 - a0) * i / n), uz + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)], r


def polyline_arcs(pts):
    arcs = [0.0]
    for i in range(1, len(pts)):
        arcs.append(arcs[-1] + dist(pts[i - 1], pts[i]))
    return arcs


def at_arc(pts, arcs, a):
    """the point and unit tangent at arc length a along a polyline"""
    if a <= 0:
        return pts[0], unit(sub(pts[1], pts[0]))
    if a >= arcs[-1]:
        return pts[-1], unit(sub(pts[-1], pts[-2]))
    lo, hi = 0, len(arcs) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if arcs[mid] <= a:
            lo = mid
        else:
            hi = mid
    f = (a - arcs[lo]) / max(1e-9, arcs[hi] - arcs[lo])
    return lerp(pts[lo], pts[hi], f), unit(sub(pts[hi], pts[lo]))


def project(pts, arcs, p):
    """the arc length along a polyline of the point nearest p, and that distance"""
    best = (1e18, 0.0)
    for i in range(1, len(pts)):
        d, t = seg_dist(p, pts[i - 1], pts[i])
        if d < best[0]:
            best = (d, arcs[i - 1] + t * (arcs[i] - arcs[i - 1]))
    return best[1], best[0]


def min_radius(pts):
    best = 1e18
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        ab, bc, ca = dist(a, b), dist(b, c), dist(c, a)
        ar = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) / 2
        if ar > 1e-9:
            best = min(best, ab * bc * ca / (4 * ar))
    return best
