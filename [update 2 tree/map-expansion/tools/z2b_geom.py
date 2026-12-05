r"""tools/z2b_geom.py (contract Z2b, 2026-11-23): flat geometry for the Z2b tools (z2b_gen.py, z2b_check.py, z2b_plan.py).
Points are (x, z) tuples in world studs (+x east, +z south). The deck model mirrors city2/40_roads.lua as layout W.Z2.quadsOf
does (trims that swallow a short first piece, mitred sections, lib's L.sections; `widths` per point as 40_roads reads them),
the joint rule is the pilot's (tools/z1b_geom.py: a road that gives way starts under the other's deck, tucked 1 stud less
than the last place its whole width is still under it).
"""
import math

TOP = 0.4  # a level deck's top over its node line (W.TOP)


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


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def unit(a):
    l = length(a)
    return (a[0] / l, a[1] / l) if l > 1e-12 else (0.0, 0.0)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def right(d):
    """right of travel (40_roads' section `r`: t x up = (-t.z, t.x))"""
    return (-d[1], d[0])


def rot(d, ang):
    c, s = math.cos(ang), math.sin(ang)
    return (d[0] * c - d[1] * s, d[0] * s + d[1] * c)


# ----------------------------------------------------------------------------------------------------- decks (40_roads)
def trimmed(pts, trim0=None, trim1=None):
    """the chain's points as 40_roads lays its deck: a trim longer than the first (last) piece swallows that piece's far
    point (W.Z2.quadsOf), then the end moved by the trim (negative: on past the node). Also the index map (new -> old)"""
    p = [tuple(q) for q in pts]
    idx = list(range(len(p)))
    while trim0 is not None and len(p) > 2 and dist(p[1], p[0]) < trim0 + 0.5:
        p.pop(1)
        idx.pop(1)
    while trim1 is not None and len(p) > 2 and dist(p[-2], p[-1]) < trim1 + 0.5:
        p.pop(-2)
        idx.pop(-2)
    if trim0 is not None:
        p[0] = add(p[0], mul(unit(sub(p[1], p[0])), trim0))
    if trim1 is not None:
        p[-1] = add(p[-1], mul(unit(sub(p[-2], p[-1])), trim1))
    return p, idx


def sections(p, closed=False):
    """lib's L.sections: per point (c, r, m): r = right of the mean direction, m = the mitre factor"""
    n = len(p)

    def sec(prev, c, nxt):
        tin = unit(sub(c, prev)) if prev is not None else None
        tout = unit(sub(nxt, c)) if nxt is not None else None
        t = (tin[0] + tout[0], tin[1] + tout[1]) if (tin and tout) else (tin or tout)
        if math.hypot(*t) < 1e-4:
            t = tout or tin
        t = unit(t)
        r = right(t)
        m = 1.0
        if tin and tout:
            m = 1 / max(0.5, dot(r, right(tin)))
        return (c, r, m)

    secs = [sec(p[i - 1] if i > 0 else None, p[i], p[i + 1] if i < n - 1 else None) for i in range(n)]
    if closed:
        j = sec(p[n - 2], p[0], p[1])
        secs[0] = j
        secs[n - 1] = (p[n - 1], j[1], j[2])
    return secs


def halves(ch, idx):
    w = ch.get("widths")
    if w:
        return [w[i] / 2 for i in idx]
    return [ch["width"] / 2] * len(idx)


def deck_quads(ch):
    """the chain's deck: one flat quad a piece [(a-left), (a-right), (b-right), (b-left)] (left = -r)"""
    pts = [(q[0], q[2]) if len(q) == 3 else (q[0], q[1]) for q in ch["pts"]]
    p, idx = trimmed(pts, ch.get("trim0"), ch.get("trim1"))
    secs = sections(p, ch.get("closed", False))
    hs = halves(ch, idx)
    out = []
    for i in range(len(p) - 1):
        if dist(p[i + 1], p[i]) < 0.05:
            continue
        a, b = secs[i], secs[i + 1]
        ha, hb = hs[i], hs[i + 1]
        out.append([add(a[0], mul(a[1], -ha * a[2])), add(a[0], mul(a[1], ha * a[2])), add(b[0], mul(b[1], hb * b[2])), add(b[0], mul(b[1], -hb * b[2]))])
    return out


def deck_edge(ch, side):
    """the deck's edge as a polyline from its first section to its last: side +1 = right of travel, -1 = left"""
    pts = [(q[0], q[2]) if len(q) == 3 else (q[0], q[1]) for q in ch["pts"]]
    p, idx = trimmed(pts, ch.get("trim0"), ch.get("trim1"))
    secs = sections(p, ch.get("closed", False))
    hs = halves(ch, idx)
    return [add(s[0], mul(s[1], side * h * s[2])) for s, h in zip(secs, hs)]


def box_chords(ch):
    """which pieces 40_roads lays as one box Part (lib's L.isBox: right vectors equal, the chord square to them, both mitre
    factors under 1.0001); the others are four wedges"""
    pts = [(q[0], q[2]) for q in ch["pts"]]
    p, _ = trimmed(pts, ch.get("trim0"), ch.get("trim1"))
    secs = sections(p, ch.get("closed", False))
    out = []
    for i in range(len(p) - 1):
        (c1, r1, m1), (c2, r2, m2) = secs[i], secs[i + 1]
        d = unit(sub(p[i + 1], p[i]))
        if dot(r1, r2) > 0.99999 and abs(dot(d, r1)) < 1e-3 and m1 < 1.0001 and m2 < 1.0001:
            out.append(i)
    return out


# ----------------------------------------------------------------------------------------------------- polygons
def poly_area(poly):
    a = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        a += p[0] * q[1] - q[0] * p[1]
    return a / 2


def in_poly(poly, p):
    ins = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def seg_dist(p, a, b):
    d = sub(b, a)
    l2 = dot(d, d)
    u = max(0.0, min(1.0, dot(sub(p, a), d) / l2)) if l2 > 0 else 0.0
    q = add(a, mul(d, u))
    return length(sub(p, q)), u


def edge_dist(poly, p):
    best = math.inf
    n = len(poly)
    for i in range(n):
        best = min(best, seg_dist(p, poly[i], poly[(i + 1) % n])[0])
    return best


def in_quad(q, p, margin):
    """p inside the convex polygon q by margin or more"""
    o = 1 if poly_area(q) >= 0 else -1
    n = len(q)
    for k in range(n):
        a, b = q[k], q[(k + 1) % n]
        e = sub(b, a)
        l = length(e)
        if l > 1e-6 and o * (e[0] * (p[1] - a[1]) - e[1] * (p[0] - a[0])) / l < margin:
            return False
    return True


NUDGE = ((0, 0), (0.25, 0), (-0.25, 0), (0, 0.25), (0, -0.25))


def under_all(quads, p):
    for nx, nz in NUDGE:
        q = (p[0] + nx, p[1] + nz)
        if not any(in_quad(qd, q, -0.001) for qd in quads):
            return False
    return True


def joint(node, d, h, quads):
    """a road of half width h leaving `node` along unit d from under `quads`: its tuck (the pilot's joint rule) and where
    its whole width is clear of them"""
    perp = right(d)

    def count(t):
        c = add(node, mul(d, t))
        k = 0
        for j in range(-4, 5):
            if under_all(quads, add(c, mul(perp, h * j / 4))):
                k += 1
        return k

    if count(0) != 9:
        return None
    t = 0.0
    while count(t + 0.25) == 9:
        t += 0.25
        if t >= 200:
            return None
    tuck = max(0.0, t - 1)
    clear = t
    while count(clear) > 0:
        clear += 0.25
        if clear >= 300:
            return None
    return tuck, clear


def sat(p1, p2, gap=0.0):
    """two convex polygons overlap (closer than gap on every axis)"""
    for poly in (p1, p2):
        n = len(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            nx, nz = -(b[1] - a[1]), b[0] - a[0]
            l = math.hypot(nx, nz)
            if l < 1e-9:
                continue
            nx, nz = nx / l, nz / l
            amin = min(v[0] * nx + v[1] * nz for v in p1)
            amax = max(v[0] * nx + v[1] * nz for v in p1)
            bmin = min(v[0] * nx + v[1] * nz for v in p2)
            bmax = max(v[0] * nx + v[1] * nz for v in p2)
            if amax + gap <= bmin or bmax + gap <= amin:
                return False
    return True


def rect(cx, cz, ux, uz, hw, hd):
    """a rectangle: centre, u = its width axis (unit), hw along u, hd along the front axis (-uz, ux)... (the pilot's)"""
    return [(cx + ux * hw * a - uz * hd * b, cz + uz * hw * a + ux * hd * b) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def seg_hit(a, b, c, d, ext_ab=(0.0, 0.0), ext_cd=(0.0, 0.0)):
    """intersection of segments ab and cd (each may reach on past its ends by ext studs): (t along ab, u along cd, point)"""
    r, s = sub(b, a), sub(d, c)
    den = cross(r, s)
    if abs(den) < 1e-12:
        return None
    t = cross(sub(c, a), s) / den
    u = cross(sub(c, a), r) / den
    la, lc = length(r), length(s)
    if -ext_ab[0] / la - 1e-9 <= t <= 1 + ext_ab[1] / la + 1e-9 and -ext_cd[0] / lc - 1e-9 <= u <= 1 + ext_cd[1] / lc + 1e-9:
        return t, u, add(a, mul(r, t))
    return None


def line_hit(a, d1, b, d2):
    """two infinite lines a + s d1, b + t d2: the point"""
    den = cross(d1, d2)
    if abs(den) < 1e-12:
        return None
    s = cross(sub(b, a), d2) / den
    return add(a, mul(d1, s))


def polyline_cut(pl, a_pt, b_pt):
    """the part of polyline pl between the points a_pt and b_pt (both on it): projected to their nearest places"""
    def place(p):
        best, at = math.inf, (0, 0.0)
        for i in range(len(pl) - 1):
            d, u = seg_dist(p, pl[i], pl[i + 1])
            if d < best:
                best, at = d, (i, u)
        return at

    ia, ua = place(a_pt)
    ib, ub = place(b_pt)
    assert (ia, ua) <= (ib, ub), "polyline_cut: the end comes before the start"
    out = [a_pt]
    for i in range(ia + 1, ib + 1):
        out.append(pl[i])
    out.append(b_pt)
    # (drop repeats)
    clean = [out[0]]
    for q in out[1:]:
        if dist(q, clean[-1]) > 1e-6:
            clean.append(q)
    return clean


def portion(pl, ja, pa, jb, pb):
    """polyline pl from point pa (on its piece ja) to point pb (on its piece jb), ja <= jb"""
    assert (ja, dist(pl[ja], pa)) <= (jb, dist(pl[jb], pb)) or ja < jb, "portion: the end comes before the start"
    out = [pa] + [pl[k] for k in range(ja + 1, jb + 1)] + [pb]
    clean = [out[0]]
    for q in out[1:]:
        if dist(q, clean[-1]) > 1e-6:
            clean.append(q)
    return clean


def first_hit(pl1, pl2, hint, ext1=(0.0, 0.0), ext2=(0.0, 0.0), reach=60.0):
    """where polyline pl1 meets polyline pl2 (their first / last pieces may reach on by ext): the hit nearest `hint`,
    within reach of it. (point, index of pl1's piece, index of pl2's piece)"""
    best = None
    n1, n2 = len(pl1) - 1, len(pl2) - 1
    for i in range(n1):
        e1 = (ext1[0] if i == 0 else 0.0, ext1[1] if i == n1 - 1 else 0.0)
        for j in range(n2):
            e2 = (ext2[0] if j == 0 else 0.0, ext2[1] if j == n2 - 1 else 0.0)
            h = seg_hit(pl1[i], pl1[i + 1], pl2[j], pl2[j + 1], e1, e2)
            if h:
                d = dist(h[2], hint)
                if d <= reach and (best is None or d < best[0]):
                    best = (d, h[2], i, j)
    if best is None:
        return None
    return best[1], best[2], best[3]


def inside_normal_sign(poly):
    """+1 when the left normal (-dz, dx) of each edge points inside"""
    n = len(poly)
    a, b = poly[0], poly[1 % n]
    d = unit(sub(b, a))
    mid = lerp(a, b, 0.5)
    test = add(mid, mul((-d[1], d[0]), 0.01))
    return 1 if in_poly(poly, test) else -1


def inset_by(poly, widths):
    """inset with the inside found by test (no orientation assumed)"""
    n = len(poly)
    sgn = inside_normal_sign(poly)
    lines = []
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        d = unit(sub(b, a))
        nrm = mul((-d[1], d[0]), sgn)
        lines.append((add(a, mul(nrm, widths[i])), d))
    out = []
    for i in range(n):
        p_line, q_line = lines[i - 1], lines[i]
        h = line_hit(p_line[0], p_line[1], q_line[0], q_line[1])
        if h is None or dist(h, poly[i]) > 4 * max(widths[i - 1], widths[i]) + 1:
            # (nearly collinear edges: the vertex moved straight in along the bisector)
            d0 = unit(sub(poly[i], poly[i - 1]))
            d1 = unit(sub(poly[(i + 1) % n], poly[i]))
            nb = unit(add(mul((-d0[1], d0[0]), sgn), mul((-d1[1], d1[0]), sgn)))
            h = add(poly[i], mul(nb, (widths[i - 1] + widths[i]) / 2))
        out.append(h)
    return out


def inset_collapse(poly, widths):
    """inset_by, with every kerb edge too short for its corner's offset taken out of the inner polygon (the two offset
    lines either side of it meet instead): (inner point of each kerb vertex, which kerb edges collapsed). A collapsed
    edge's two kerb vertices share one inner point: its sidewalk piece is a triangle."""
    n = len(poly)
    sgn = inside_normal_sign(poly)
    lines = []
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        d = unit(sub(b, a))
        lines.append((add(a, mul((-d[1] * sgn, d[0] * sgn), widths[i])), d))
    alive = [True] * n

    def meet(i, j):
        h = line_hit(lines[i][0], lines[i][1], lines[j][0], lines[j][1])
        if h is None:  # (parallel: the vertex moved straight in)
            return add(poly[j], sub(lines[j][0], poly[j]))
        return h

    def prev_alive(i):
        k = (i - 1) % n
        while not alive[k]:
            k = (k - 1) % n
        return k

    def next_alive(i):
        k = (i + 1) % n
        while not alive[k]:
            k = (k + 1) % n
        return k

    for _ in range(n):
        changed = False
        for i in range(n):
            if not alive[i]:
                continue
            p, q = prev_alive(i), next_alive(i)
            if p == i or q == i:
                continue
            v0, v1 = meet(p, i), meet(i, q)
            if dot(sub(v1, v0), lines[i][1]) <= 1e-6:
                alive[i] = False
                changed = True
                break
        if not changed:
            break
    inner = []
    for i in range(n):  # kerb vertex i: between edge i-1 and edge i
        e_in = (i - 1) % n
        p = e_in if alive[e_in] else prev_alive(e_in)
        q = i if alive[i] else next_alive(i)
        inner.append(meet(p, q))
    return inner, [not a for a in alive]


def simple(poly):
    """no two non-adjacent edges cross"""
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            c, d = poly[j], poly[(j + 1) % n]
            if seg_hit(a, b, c, d) is not None:
                return False
    return True


def dedupe(poly, eps=0.05):
    out = []
    for p in poly:
        if not out or dist(p, out[-1]) > eps:
            out.append(p)
    while len(out) > 2 and dist(out[0], out[-1]) <= eps:
        out.pop()
    # drop collinear middles
    changed = True
    while changed and len(out) > 3:
        changed = False
        for i in range(len(out)):
            a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
            if abs(cross(sub(b, a), sub(c, b))) < 1e-7 * max(1.0, length(sub(b, a)) * length(sub(c, b))) and dot(sub(b, a), sub(c, b)) > 0:
                out.pop(i)
                changed = True
                break
    return out


def ear_clip(poly):
    """triangles of a simple polygon (any orientation)"""
    pts = list(poly)
    if poly_area(pts) < 0:
        pts.reverse()
    tris = []
    guard = 0
    while len(pts) > 3 and guard < 100000:
        guard += 1
        n = len(pts)
        cut = False
        for i in range(n):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
            if cross(sub(b, a), sub(c, b)) <= 1e-9:
                continue
            ok = True
            for q in pts:
                if q in (a, b, c):
                    continue
                if (cross(sub(b, a), sub(q, a)) >= -1e-9 and cross(sub(c, b), sub(q, b)) >= -1e-9 and cross(sub(a, c), sub(q, c)) >= -1e-9):
                    ok = False
                    break
            if ok:
                tris.append((a, b, c))
                pts.pop(i)
                cut = True
                break
        if not cut:
            # (a degenerate leftover: drop the flattest vertex)
            best, bi = math.inf, 0
            for i in range(n):
                a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
                v = abs(cross(sub(b, a), sub(c, b)))
                if v < best:
                    best, bi = v, i
            pts.pop(bi)
    if len(pts) == 3:
        tris.append(tuple(pts))
    return tris


def arc_pts(centre, radius, a0, a1, max_chord):
    """points on a circle from azimuth a0 to a1 (degrees, clockwise from north = -z), chords at most max_chord"""
    span = a1 - a0
    n = max(1, math.ceil(abs(math.radians(span)) * radius / (2 * math.asin(min(1.0, max_chord / (2 * radius)))) / radius - 1e-9))
    out = []
    for k in range(n + 1):
        a = math.radians(a0 + span * k / n)
        out.append((centre[0] + radius * math.sin(a), centre[1] - radius * math.cos(a)))
    return out
