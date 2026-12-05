# Contract X (side roads), offline: the plan geometry of the side roads (shared by x_design.py and the checks).
# A road is a polyline of control points in the plan (x, z); each inner corner is rounded (south's / the mainland's
# fillet: radius up to R, at most what 0.45 of the shorter leg allows), straights are cut at most MAXLINE apart, arcs
# in chords of at most CHORD; pinned points on a straight (a T junction's node) become nodes.
import math

MAXLINE = 140.0
CHORD = 44.0


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def mul(a, k):
    return (a[0] * k, a[1] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def length(a):
    return math.hypot(a[0], a[1])


def unit(a):
    l = length(a)
    return (a[0] / l, a[1] / l)


def fillet(verts, radius, pins=(), maxline=MAXLINE, chord=CHORD):
    """the rounded line through verts: a list of (x, z, kind) with kind "s" (on a straight) or "a" (on an arc);
    pins: points lying on the straights that must be nodes"""
    out = [(verts[0][0], verts[0][1], "s")]

    def line(b):
        a = (out[-1][0], out[-1][1])
        L = length(sub(b, a))
        if L < 0.5:
            return
        u = unit(sub(b, a))
        stops = [0.0, L]
        for p in pins:
            t = dot(sub(p, a), u)
            if 1 < t < L - 1 and length(sub(sub(p, a), mul(u, t))) < 0.01:
                stops.append(t)
        stops.sort()
        for k in range(1, len(stops)):
            n = max(1, math.ceil((stops[k] - stops[k - 1]) / maxline - 1e-9))
            for m in range(1, n + 1):
                t = stops[k - 1] + (stops[k] - stops[k - 1]) * m / n
                q = b if (k == len(stops) - 1 and m == n) else add(a, mul(u, t))
                out.append((q[0], q[1], "s"))

    arcs = []
    for i in range(1, len(verts)):
        v = verts[i]
        if i == len(verts) - 1:
            line(v)
        else:
            au = unit(sub(v, verts[i - 1]))
            wu = unit(sub(verts[i + 1], v))
            th = math.acos(max(-1.0, min(1.0, dot(au, wu))))
            R = min(radius, 0.45 * min(length(sub(v, verts[i - 1])), length(sub(verts[i + 1], v))) / math.tan(th / 2)) if th >= 0.01 else 0
            if th < 0.01 or R * th < 30:
                # (a slight kink, or no room for an arc: a plain corner, which the road layer mitres)
                line(v)
                if th >= 0.01:
                    out[-1] = (out[-1][0], out[-1][1], "a")
            else:
                s = sub(v, mul(au, R * math.tan(th / 2)))
                line(s)
                sign = 1 if au[0] * wu[1] - au[1] * wu[0] >= 0 else -1
                # from the arc's centre to its start: -(right of au) * R * sign; right of (x, z) heading = (-z, x)
                r = mul((-au[1], au[0]), -R * sign)
                c = sub(s, r)
                n = max(2, math.ceil(R * th / chord))
                first = len(out) - 1
                for k in range(1, n + 1):
                    ang = sign * th * k / n
                    q = (c[0] + r[0] * math.cos(ang) - r[1] * math.sin(ang), c[1] + r[0] * math.sin(ang) + r[1] * math.cos(ang))
                    out.append((q[0], q[1], "a"))
                arcs.append((first, len(out) - 1, R))
    # (a point that starts or ends an arc is marked "a" too: its two pieces are not collinear)
    pts = [[p[0], p[1], p[2]] for p in out]
    for a0, a1, R in arcs:
        pts[a0][2] = "a"
        pts[a1][2] = "a"
    return [(p[0], p[1], p[2]) for p in pts], arcs


def clean(pts, keep=(), least=14.0):
    """the line without points closer than `least` to the one kept before them (never the ends or a point of `keep`:
    a pin); a dropped arc point leaves its neighbours' chord"""
    def kept(p):
        return any(math.hypot(p[0] - q[0], p[1] - q[1]) < 0.01 for q in keep)
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        p = pts[i]
        if math.hypot(p[0] - out[-1][0], p[1] - out[-1][1]) < least and not kept(p) and len(out) > 1:
            continue
        nxt = pts[i + 1]
        if math.hypot(nxt[0] - p[0], nxt[1] - p[1]) < least and not kept(p) and (i + 1 == len(pts) - 1 or kept(nxt)):
            continue
        out.append(p)
    out.append(pts[-1])
    return out


def arclen(pts):
    S = [0.0]
    for i in range(1, len(pts)):
        S.append(S[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    return S


def project(pts, p):
    """the nearest point of polyline pts to p: (distance, segment index i (between i and i+1), u, point)"""
    best = (1e18, 0, 0.0, None)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = (b[0] - a[0], b[1] - a[1])
        l2 = dot(d, d)
        u = 0.0 if l2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / l2))
        q = (a[0] + d[0] * u, a[1] + d[1] * u)
        dd = math.hypot(q[0] - p[0], q[1] - p[1])
        if dd < best[0]:
            best = (dd, i, u, q)
    return best


def seg_dist(ax, az, bx, bz, px, pz):
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    u = 0.0 if l2 == 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / l2))
    return math.hypot(ax + dx * u - px, az + dz * u - pz)


def seg_seg(p0, p1, q0, q1):
    """the least flat distance between two segments (0 when they cross)"""
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    if cross(p0, p1, q0) * cross(p0, p1, q1) < 0 and cross(q0, q1, p0) * cross(q0, q1, p1) < 0:
        return 0.0
    return min(seg_dist(q0[0], q0[1], q1[0], q1[1], p0[0], p0[1]), seg_dist(q0[0], q0[1], q1[0], q1[1], p1[0], p1[1]),
               seg_dist(p0[0], p0[1], p1[0], p1[1], q0[0], q0[1]), seg_dist(p0[0], p0[1], p1[0], p1[1], q1[0], q1[1]))
