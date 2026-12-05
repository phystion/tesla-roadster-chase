# Contract G2: a place's frame on its road (offline). The origin is on the road deck's EDGE on the place's side, at the
# deck's top level there; a = along the road (u), b = away from it into the lot (n), h = up. Everything of a place is
# laid in this frame, so a place moves with one line (its road and the point it is near).
import math
from g2_geom import add, mul, sub, unit, norm, dot, cross, Y

TOP = 0.4  # a side road's deck top over its node line (layouts/rural.lua W.TOP)
HALF = 14  # a side road's half width (W.HALF)


class Frame:
    def __init__(self, world, road, near, side, label=""):
        self.world = world
        rd = [r for r in world.rural["roads"] if r["name"] == road]
        assert rd, "no side road " + road
        rd = rd[0]
        self.road = road
        self.region = rd["region"]
        pts = rd["pts"]
        best = None
        acc = 0.0
        arcs = [0.0]
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            L = math.hypot(b[0] - a[0], b[2] - a[2])
            arcs.append(arcs[-1] + L)
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            dx, dz = b[0] - a[0], b[2] - a[2]
            L2 = dx * dx + dz * dz
            if L2 < 1e-9:
                continue
            t = max(0.0, min(1.0, ((near[0] - a[0]) * dx + (near[1] - a[2]) * dz) / L2))
            x, z = a[0] + dx * t, a[2] + dz * t
            d = math.hypot(near[0] - x, near[1] - z)
            if best is None or d < best[0]:
                best = (d, i, t, x, z, a[1] + (b[1] - a[1]) * t)
        _, i, t, x, z, y = best
        a, b = pts[i], pts[i + 1]
        L = math.hypot(b[0] - a[0], b[2] - a[2])
        self.u = unit((b[0] - a[0], 0.0, b[2] - a[2]))
        self.n = mul((-self.u[2], 0.0, self.u[0]), float(side))
        self.side = side
        self.arc = arcs[i] + t * L
        self.centre = (x, y, z)  # on the node line
        self.y0 = y + TOP  # the deck's top here
        self.O = (x + self.n[0] * HALF, self.y0, z + self.n[2] * HALF)
        self.pts = pts
        self.arcs = arcs
        self.label = label

    def at(self, a, b, h=0.0):
        return add(add(add(self.O, mul(self.u, a)), mul(self.n, b)), (0.0, h, 0.0))

    def dirw(self, da, db, dh=0.0):
        return unit(add(add(mul(self.u, da), mul(self.n, db)), (0.0, dh, 0.0)))

    def xz(self, a, b):
        p = self.at(a, b)
        return (p[0], p[2])

    # the road's node line at arc length s (x, y, z) and its direction
    def road_at(self, s):
        pts, arcs = self.pts, self.arcs
        s = max(0.0, min(arcs[-1], s))
        for i in range(len(pts) - 1):
            if arcs[i + 1] >= s:
                L = arcs[i + 1] - arcs[i]
                t = 0.0 if L < 1e-9 else (s - arcs[i]) / L
                a, b = pts[i], pts[i + 1]
                p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
                return p, unit((b[0] - a[0], 0.0, b[2] - a[2]))
        return pts[-1], self.u

    # the deck's top on the place's edge at `a` along the road (follows the road's own curve and grade)
    def edge_at(self, a):
        p, d = self.road_at(self.arc + a)
        n = mul((-d[2], 0.0, d[0]), float(self.side))
        return (p[0] + n[0] * HALF, p[1] + TOP, p[2] + n[2] * HALF)

    # how far the road's edge strays from the frame's straight edge line within +-span (studs), and its grade
    def straightness(self, span):
        worst, grade = 0.0, 0.0
        for k in range(-10, 11):
            a = span * k / 10
            e = self.edge_at(a)
            rel = sub(e, self.O)
            off = dot(rel, self.n)
            worst = max(worst, abs(off))
            if k != 0:
                grade = max(grade, abs(e[1] - self.y0) / abs(a))
        return worst, grade

    def ground(self, a, b):
        x, z = self.xz(a, b)
        return self.world.ground(x, z)
