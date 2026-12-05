"""tools/z4b_walks.py (contract Z4b, 2026-11-23): Highstep's sidewalks, as bands along a street's side cut exactly where
other streets meet it (50_sidewalks.lua's rule: the street that runs through a junction owns its corners; one that ends
there starts its sidewalks at the through street's sidewalk's outer edge; no sidewalks along the streets over the ridge,
the switchbacks and the bends' half circles, as the ridge's roads had none). Every piece is a convex polygon of the
band (a quad, or what a cut leaves of one), its top at its street's level + 0.8."""
import math

from z4b_geom import add, sub, mul, unit, dot, cross, length, sections, sec_point


def clip(poly, P, D, keep_left=True):
    """Sutherland-Hodgman: the part of a convex polygon on the left of the line P + t D (keep_left) or its right"""
    def side(q):
        c = cross(D, sub(q, P))
        return c if keep_left else -c
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        sa, sb = side(a), side(b)
        if sa >= 0:
            out.append(a)
        if (sa >= 0) != (sb >= 0):
            t = sa / (sa - sb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    # drop near-duplicate points
    res = []
    for q in out:
        if not res or length(sub(q, res[-1])) > 1e-6:
            res.append(q)
    if len(res) > 1 and length(sub(res[0], res[-1])) < 1e-6:
        res.pop()
    return res if len(res) >= 3 else []


def area(poly):
    a = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        a += p[0] * q[1] - q[0] * p[1]
    return abs(a) / 2


class Band:
    """one side of a street: the strip from `h` to `h + w` off its centre line (side +1 = right of travel, -1 = left)"""

    def __init__(self, name, pts, h, w, side, y):
        self.name, self.pts, self.h, self.w, self.side, self.y = name, pts, h, w, side, y
        self.secs = sections(pts)
        self.cuts = []      # half-planes every piece keeps (P, D, keep_left)
        self.mouths = []    # slabs removed (P1, D1, P2, D2): between two lines

    def kerb(self, i):
        return sec_point(self.secs[i], self.side * self.h)

    def outer(self, i):
        return sec_point(self.secs[i], self.side * (self.h + self.w))

    def normal_at_point(self, i):
        """the unit vector from the centre line toward this side at point i"""
        c, r, m = self.secs[i]
        return (r[0] * self.side, r[1] * self.side)

    def pieces(self):
        out = []
        for i in range(len(self.pts) - 1):
            q = [self.kerb(i), self.kerb(i + 1), self.outer(i + 1), self.outer(i)]
            if cross(sub(q[1], q[0]), sub(q[3], q[0])) < 0:
                q = list(reversed(q))
            parts = [q]
            for (P, D, left) in self.cuts:
                parts = [c for c in (clip(p, P, D, left) for p in parts) if c]
            for (P1, D1, P2, D2) in self.mouths:
                nxt = []
                for p in parts:
                    # keep what lies outside the slab between the two lines (each line's D points the same way; the
                    # slab is right of line 1 and left of line 2)
                    a = clip(p, P1, D1, True)
                    b = clip(p, P2, D2, False)
                    nxt += [c for c in (a, b) if c]
                parts = nxt
            for p in parts:
                if area(p) > 0.5:
                    out.append(p)
        return out


def line_through(p, d):
    return (p, unit(d))


def tangent(pts, i):
    if i == 0:
        return unit(sub(pts[1], pts[0]))
    if i == len(pts) - 1:
        return unit(sub(pts[-1], pts[-2]))
    return unit(add(unit(sub(pts[i], pts[i - 1])), unit(sub(pts[i + 1], pts[i]))))


def start_after(band, P, D, toward):
    """keep the band's part on the side of the line (P, D) where `toward` lies"""
    left = cross(D, sub(toward, P)) > 0
    band.cuts.append((P, D, left))


def mouth(band, J, u, half, pad=0.0):
    """remove from the band the slab of a road leaving from J along u with half width `half` (its deck's two edges)"""
    n = (-u[1], u[0])
    P1 = add(J, mul(n, half + pad))
    P2 = sub(J, mul(n, half + pad))
    # slab between P1 + t u and P2 + t u: right of the line through P1 (direction u) means toward P2
    if cross(u, sub(P2, P1)) < 0:
        band.mouths.append((P1, u, P2, u))
    else:
        band.mouths.append((P2, u, P1, u))
