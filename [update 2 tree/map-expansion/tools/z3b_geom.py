r"""tools/z3b_geom.py (contract Zb / Z3b, 2026-11-23): flat geometry shared by the Z3b design tools (z3b_gen.py,
z3b_blocks.py, z3b_check.py, z3b_plan.py). A copy of contract Z1b's tools/z1b_geom.py (its deck model mirrors
build/map/lib.lua's L.sections and city2/40_roads.lua: trims, lowStart, mitred sections; its joint rule is the layout's),
with the fan's polar helpers added at the end. Points are (x, z) tuples in world studs (+x east, +z south).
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


def fillet(verts, radius, max_line, max_chord, radii=None):
    """the layout's fillet: a polyline through verts, each inner corner rounded (radius, at most what 0.45 of the shorter
    leg allows), straights cut at most max_line apart, arcs at most max_chord. radii: per inner vertex (index 1..n-2)"""
    out = [verts[0]]

    def line(b):
        a = out[-1]
        l = length(sub(b, a))
        if l < 0.5:
            return
        n = max(1, math.ceil(l / max_line - 1e-9))
        for k in range(1, n + 1):
            out.append(b if k == n else lerp(a, b, k / n))

    for i in range(1, len(verts)):
        v = verts[i]
        if i == len(verts) - 1:
            line(v)
            continue
        au, wu = unit(sub(v, verts[i - 1])), unit(sub(verts[i + 1], v))
        th = math.acos(max(-1.0, min(1.0, dot(au, wu))))
        if th < 0.02:
            line(v)
            continue
        r0 = radii[i] if radii and radii.get(i) is not None else radius
        R = min(r0, 0.45 * min(length(sub(v, verts[i - 1])), length(sub(verts[i + 1], v))) / math.tan(th / 2))
        s = sub(v, mul(au, R * math.tan(th / 2)))
        line(s)
        sign = 1 if cross(au, wu) >= 0 else -1
        r = mul(right(au), -R * sign)  # from the arc's centre to its start: (-au.Z, au.X) * (-R sign) as the layout's
        centre = sub(s, r)
        n = max(2, math.ceil(R * th / max_chord))
        for k in range(1, n + 1):
            ang = sign * th * k / n
            out.append(add(centre, rot(r, ang)))
    return out


def polylen(p):
    return sum(length(sub(p[i + 1], p[i])) for i in range(len(p) - 1))


def seg_hit(a, b, c, d):
    """intersection of segments ab and cd: (t along ab, u along cd, point) or None"""
    r, s = sub(b, a), sub(d, c)
    den = cross(r, s)
    if abs(den) < 1e-12:
        return None
    t = cross(sub(c, a), s) / den
    u = cross(sub(c, a), r) / den
    if -1e-9 <= t <= 1 + 1e-9 and -1e-9 <= u <= 1 + 1e-9:
        return t, u, add(a, mul(r, t))
    return None


def seg_dist(p, a, b):
    d = sub(b, a)
    l2 = dot(d, d)
    u = max(0.0, min(1.0, dot(sub(p, a), d) / l2)) if l2 > 0 else 0.0
    q = add(a, mul(d, u))
    return length(sub(p, q)), u


def poly_area(poly):
    a = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        a += p[0] * q[1] - q[0] * p[1]
    return a / 2


def poly_dist(p, poly):
    """0 inside a convex or concave polygon (even-odd), else the distance to its outline"""
    inside = False
    best = math.inf
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                inside = not inside
        best = min(best, seg_dist(p, a, b)[0])
    return 0.0 if inside else best


def sat(p1, p2, gap=0.0):
    """two convex polygons overlap (separated by less than gap on every axis)"""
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
    return [(cx + ux * hw * a - uz * hd * b, cz + uz * hw * a + ux * hd * b) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def deck(pts3, width, trim0=None, trim1=None, low_start=False, closed=False):
    """a chain's deck as 40_roads lays it: (points with tops, sections [(c, r, m, y)], quads [4 flat corners]).
    pts3: [(x, y, z)] node line (y = the node's height; the top is y + TOP)"""
    pts = [[p[0], p[1] + TOP - (0.05 if low_start and i == 0 else 0.0), p[2]] for i, p in enumerate(pts3)]
    n = len(pts)
    if trim0 is not None and n >= 2:
        d = [pts[1][k] - pts[0][k] for k in range(3)]
        l = math.sqrt(sum(v * v for v in d))
        pts[0] = [pts[0][k] + d[k] / l * trim0 for k in range(3)]
    if trim1 is not None and n >= 2:
        d = [pts[n - 2][k] - pts[n - 1][k] for k in range(3)]
        l = math.sqrt(sum(v * v for v in d))
        pts[n - 1] = [pts[n - 1][k] + d[k] / l * trim1 for k in range(3)]

    def sec(prev, p, nxt):
        tin = unit((p[0] - prev[0], p[2] - prev[2])) if prev else None
        tout = unit((nxt[0] - p[0], nxt[2] - p[2])) if nxt else None
        t = (tin[0] + tout[0], tin[1] + tout[1]) if (tin and tout) else (tin or tout)
        if math.hypot(*t) < 1e-4:
            t = tout or tin
        t = unit(t)
        r = right(t)
        m = 1.0
        if tin and tout:
            m = 1 / max(0.5, dot(r, right(tin)))
        return ((p[0], p[2]), r, m, p[1])

    secs = [sec(pts[i - 1] if i > 0 else None, pts[i], pts[i + 1] if i < n - 1 else None) for i in range(n)]
    if closed:
        j = sec(pts[n - 2], pts[0], pts[1])
        secs[0] = j
        secs[n - 1] = j
    hw = width / 2
    quads = []
    for i in range(n - 1):
        a, b = secs[i], secs[i + 1]

        def sp(s, off):
            return (s[0][0] + s[1][0] * off * s[2], s[0][1] + s[1][1] * off * s[2])

        quads.append([sp(a, -hw), sp(a, hw), sp(b, hw), sp(b, -hw)])
    return pts, secs, quads


def box_chords(pts):
    """which chords 40_roads lays as one box Part (lib's L.isBox on L.sections: the two sections' right vectors within
    0.00001 of each other, the chord square to them, both mitre factors under 1.0001); a list of chord indices"""
    n = len(pts)
    secs = []
    for i in range(n):
        tin = unit(sub(pts[i], pts[i - 1])) if i > 0 else None
        tout = unit(sub(pts[i + 1], pts[i])) if i < n - 1 else None
        t = (tin[0] + tout[0], tin[1] + tout[1]) if (tin and tout) else (tin or tout)
        if math.hypot(*t) < 1e-4:
            t = tout or tin
        t = unit(t)
        r = (-t[1], t[0])
        m = 1.0
        if tin and tout:
            m = 1 / max(0.5, dot(r, (-tin[1], tin[0])))
        secs.append((r, m))
    out = []
    for i in range(n - 1):
        (r1, m1), (r2, m2) = secs[i], secs[i + 1]
        d = unit(sub(pts[i + 1], pts[i]))
        if dot(r1, r2) > 0.99999 and abs(dot(d, r1)) < 1e-3 and m1 < 1.0001 and m2 < 1.0001:
            out.append(i)
    return out


def in_quad(q, p, margin):
    """p inside the convex quad q by margin or more"""
    area = 0.0
    for k in range(4):
        a, b = q[k], q[(k + 1) % 4]
        area += a[0] * b[1] - b[0] * a[1]
    o = 1 if area >= 0 else -1
    for k in range(4):
        a, b = q[k], q[(k + 1) % 4]
        e = sub(b, a)
        l = length(e)
        if l > 1e-6 and o * (e[0] * (p[1] - a[1]) - e[1] * (p[0] - a[0])) / l < margin:
            return False
    return True


NUDGE = ((0, 0), (0.25, 0), (-0.25, 0), (0, 0.25), (0, -0.25))


def under_all(quads, p):
    """p (and the four points 0.25 from it) each inside one of the quads (the layout's underAll)"""
    for nx, nz in NUDGE:
        q = (p[0] + nx, p[1] + nz)
        if not any(in_quad(qd, q, -0.001) for qd in quads):
            return False
    return True


def joint(node, d, h, quads):
    """the layout's joint(): a minor road of half width h leaving `node` along unit d from under `quads`: (tuck, box)"""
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
    return tuck, clear - tuck - 1.5


# ------------------------------------------------------------------------------------------------- the fan (contract Z3b)
def polar(F, r, deg):
    """the point r from the fan's centre F at `deg` degrees, 0 = due west, + = north (toward -z)"""
    a = math.radians(deg)
    return (F[0] - r * math.cos(a), F[1] - r * math.sin(a))


def angle_of(F, p):
    """the fan angle (degrees, 0 = due west, + = north) and radius of point p about F"""
    dx, dz = F[0] - p[0], F[1] - p[1]
    return math.degrees(math.atan2(dz, dx)), math.hypot(dx, dz)


def arc_pts(F, r, d0, d1, max_chord, stops=()):
    """points on the circle (F, r) from angle d0 to d1 (both kept), every `stops` angle between them kept as a vertex,
    each sub-arc cut into equal chords of at most max_chord"""
    marks = [d0] + sorted((s for s in stops if min(d0, d1) < s < max(d0, d1)), reverse=d1 < d0) + [d1]
    out = [polar(F, r, d0)]
    for a, b in zip(marks[:-1], marks[1:]):
        span = abs(math.radians(b - a)) * r
        n = max(1, math.ceil(span / max_chord - 1e-9))
        for k in range(1, n + 1):
            out.append(polar(F, r, a + (b - a) * k / n))
    return out


def line_pts(a, b, max_line, stops=()):
    """a straight from a to b (both kept), each point at a fraction in `stops` kept as a vertex, the pieces cut into equal
    chords of at most max_line"""
    marks = [0.0] + sorted(s for s in stops if 0 < s < 1) + [1.0]
    out = [a]
    for u0, u1 in zip(marks[:-1], marks[1:]):
        L = length(sub(b, a)) * (u1 - u0)
        n = max(1, math.ceil(L / max_line - 1e-9))
        for k in range(1, n + 1):
            out.append(lerp(a, b, u0 + (u1 - u0) * k / n))
    return out
