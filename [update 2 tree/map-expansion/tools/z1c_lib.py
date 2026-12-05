r"""tools/z1c_lib.py (contract Z1c, 2026-11-23): shared helpers of the Z1c design tools (Bowline revised with its relief).
Flat geometry is tools/z1b_geom.py's (read only, imported); here: a street's height PROFILE (level stretches joined by
ramps whose grade changes at most VCK a stud: vertical curves), 3-D helpers, polygon tools.
Points are (x, z) tuples in world studs (+x east, +z south); heights y are the node line's (a deck's top is y + 0.4,
a sidewalk's y + 0.8).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, rect, deck, box_chords, in_quad  # noqa: E402,F401

TOP = 0.4      # a deck's top over its node line
WALKUP = 0.8   # a sidewalk's top over its street's node line
VCK = 0.0025   # a vertical curve: the grade changes 0.25 % a stud (3 % in 12)
VC_CHORD = 11.0  # the longest chord on a vertical curve (2.75 % between two chords: the rule's 3 % with room)
GRADE_MAX = {52: 0.06, 36: 0.08, 24: 0.10}  # boulevard 6 %, streets 8 %, lanes 10 % (the relief rule)
WALK = {52: 14, 36: 12, 24: 8}


def ramp_g(D, H):
    """the held grade of a ramp D long rising H with zero grade at both ends (a vertical curve of VCK at each end)"""
    if abs(H) < 1e-9:
        return 0.0
    disc = D * D - 4 * abs(H) / VCK
    if disc < 0:
        return None
    return VCK * (D - math.sqrt(disc)) / 2


def h_max(D, g):
    """the most a ramp D long can climb at the held grade g (vertical curves at both ends)"""
    T = g / VCK
    if D >= 2 * T:
        return g * D - g * g / VCK
    return VCK * D * D / 4


class Profile:
    """a street's height along its plan length: level stretches joined by zero-end ramps (Sea Fan's, tools/z3b_gen.py)"""

    def __init__(self, name, L, gmax):
        self.name, self.L, self.gmax = name, L, gmax
        self.flat = []

    def level(self, a, b, y, why=""):
        self.flat.append([max(0.0, a), min(self.L, b), y, why])

    def build(self):
        fl = sorted(self.flat, key=lambda f: f[0])
        merged = []
        for f in fl:
            if merged and f[0] <= merged[-1][1] + 1e-6:
                assert abs(f[2] - merged[-1][2]) < 1e-6, "%s: two level stretches of other heights meet at %.1f (%s %.2f / %s %.2f)" % (
                    self.name, f[0], merged[-1][3], merged[-1][2], f[3], f[2])
                merged[-1][1] = max(merged[-1][1], f[1])
            else:
                merged.append(list(f))
        assert merged and merged[0][0] <= 1e-6 and merged[-1][1] >= self.L - 1e-6, "%s: its ends are not level stretches" % self.name
        self.levels = merged
        self.pieces = []
        for i, f in enumerate(merged):
            self.pieces.append((f[0], f[1], "flat", {"y": f[2]}))
            if i + 1 < len(merged):
                e, y0 = f[1], f[2]
                s1, y1 = merged[i + 1][0], merged[i + 1][2]
                g = ramp_g(s1 - e, y1 - y0)
                assert g is not None, "%s: a ramp too short: %.1f studs for %.2f (%s -> %s)" % (self.name, s1 - e, y1 - y0, f[3], merged[i + 1][3])
                assert g <= self.gmax + 1e-9, "%s: a grade of %.2f %% (its limit %.0f %%) between %s and %s" % (
                    self.name, 100 * g, 100 * self.gmax, f[3], merged[i + 1][3])
                self.pieces.append((e, s1, "ramp", {"y0": y0, "y1": y1, "g": g, "T": g / VCK if g else 0.0}))
        return self

    def y(self, s):
        s = min(max(s, 0.0), self.L)
        for s0, s1, kind, d in self.pieces:
            if s0 - 1e-9 <= s <= s1 + 1e-9:
                u, D = s - s0, s1 - s0
                if kind == "flat":
                    return d["y"]
                g, T, y0, y1 = d["g"], d["T"], d["y0"], d["y1"]
                if g == 0:
                    return y0
                sg = 1.0 if y1 >= y0 else -1.0
                if u <= T:
                    return y0 + sg * VCK * u * u / 2
                if u >= D - T:
                    return y1 - sg * VCK * (D - u) ** 2 / 2
                return y0 + sg * (g * T / 2 + g * (u - T))
        raise AssertionError("%s: no piece at %.2f" % (self.name, s))

    def grade(self, s):
        e = 0.05
        return (self.y(min(self.L, s + e)) - self.y(max(0.0, s - e))) / (min(self.L, s + e) - max(0.0, s - e))

    def breaks(self):
        out = []
        for s0, s1, kind, d in self.pieces:
            out += [s0, s1]
            if kind == "ramp" and d["g"]:
                out += [s0 + d["T"], s1 - d["T"]]
        return out

    def curved(self, s):
        for s0, s1, kind, d in self.pieces:
            if s0 <= s <= s1:
                if kind == "ramp" and d["g"]:
                    return s - s0 < d["T"] or s1 - s < d["T"]
                return False
        return False

    def graded(self, s0, s1):
        """the length of [s0, s1] on a grade or a vertical curve"""
        tot = 0.0
        for a, b, kind, d in self.pieces:
            if kind == "ramp" and d["g"]:
                tot += max(0.0, min(b, s1) - max(a, s0))
        return tot


def arcs(pts):
    a = [0.0]
    for i in range(1, len(pts)):
        a.append(a[-1] + length(sub(pts[i], pts[i - 1])))
    return a


def point_at(pts, S, s):
    """the plan point at arc length s along pts (S = arcs(pts))"""
    if s <= 0:
        return pts[0]
    for i in range(len(pts) - 1):
        if S[i + 1] >= s:
            t = (s - S[i]) / (S[i + 1] - S[i]) if S[i + 1] > S[i] else 0.0
            return lerp(pts[i], pts[i + 1], t)
    return pts[-1]


def project(pts, S, p):
    """the arc length along pts nearest to p, and the distance"""
    best = (1e18, 0.0)
    for i in range(len(pts) - 1):
        d, u = seg_dist(p, pts[i], pts[i + 1])
        if d < best[0]:
            best = (d, S[i] + u * (S[i + 1] - S[i]))
    return best[1], best[0]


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


def clip_halfplane(poly, a, n, keep_ge=True):
    """the part of polygon poly where dot(p - a, n) >= 0 (or <= 0): Sutherland-Hodgman for one plane"""
    out = []
    m = len(poly)
    for i in range(m):
        p, q = poly[i], poly[(i + 1) % m]
        dp_ = dot(sub(p, a), n)
        dq = dot(sub(q, a), n)
        if not keep_ge:
            dp_, dq = -dp_, -dq
        if dp_ >= 0:
            out.append(p)
        if (dp_ >= 0) != (dq >= 0):
            t = dp_ / (dp_ - dq)
            out.append(lerp(p, q, t))
    return out


def ear_clip(poly):
    pts = list(poly)
    if poly_area(pts) < 0:
        pts.reverse()
    tris = []
    guard = 0
    while len(pts) > 3 and guard < 20000:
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


def dp3(pts, ys, tol_xz, tol_y):
    """Douglas-Peucker on an open polyline in plan and height: the indices kept"""
    def rec(i0, i1):
        if i1 - i0 < 2:
            return [i0, i1]
        a, b = pts[i0], pts[i1]
        L = length(sub(b, a))
        worst, wi = -1.0, None
        for i in range(i0 + 1, i1):
            d, u = seg_dist(pts[i], a, b)
            yl = ys[i0] + (ys[i1] - ys[i0]) * (length(sub(pts[i], a)) / L if L > 1e-9 else 0)
            dy = abs(ys[i] - yl)
            m = max(d / tol_xz, dy / tol_y)
            if m > worst:
                worst, wi = m, i
        if worst <= 1.0:
            return [i0, i1]
        return rec(i0, wi)[:-1] + rec(wi, i1)
    return rec(0, len(pts) - 1)


def r2(v):
    return round(v, 2)
