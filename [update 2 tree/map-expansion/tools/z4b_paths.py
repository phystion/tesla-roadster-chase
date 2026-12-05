"""tools/z4b_paths.py (contract Z4b, 2026-11-23): how Highstep's road lines are drawn: a turtle (straights and bends of a
radius, east.lua's newPath / straight / bend), a fillet of a polyline's corners, an offset of a contour line, and a
height profile along a line (knots with every change of grade eased: east.lua's profileAt)."""
import math

from z4b_geom import add, sub, mul, unit, length, cumlen, point_at


class Turtle:
    """a road's line from a start point along a heading (radians; 0 = +x east, pi/2 = +z south: a turn to the right
    adds to it), every point kept as (x, z)"""

    def __init__(self, x, z, heading):
        self.x, self.z, self.h = x, z, heading
        self.pts = [(x, z)]

    def straight(self, ln, step=40.0, mark=None):
        n = max(1, math.ceil(ln / step - 1e-9))
        dx, dz = math.cos(self.h), math.sin(self.h)
        x0, z0 = self.x, self.z
        for m in range(1, n + 1):
            self.pts.append((x0 + dx * ln * m / n, z0 + dz * ln * m / n))
        self.x, self.z = x0 + dx * ln, z0 + dz * ln
        if mark is not None:
            mark.append(len(self.pts) - 1)
        return self

    def bend(self, radius, turn, chord=16.0):
        side = 1 if turn > 0 else -1
        h = self.h
        cx, cz = self.x - side * radius * math.sin(h), self.z + side * radius * math.cos(h)
        n = max(2, math.ceil(radius * abs(turn) / chord - 1e-9))
        for k in range(1, n + 1):
            a = h + turn * k / n
            x, z = cx + side * radius * math.sin(a), cz - side * radius * math.cos(a)
            self.pts.append((x, z))
        self.x, self.z = self.pts[-1]
        self.h = h + turn
        return self


def fillet(verts, radius, max_line=40.0, max_chord=16.0, min_turn=0.02):
    """east.lua's fillet: a polyline through `verts`, each inner corner rounded with `radius` (at most what 0.45 of the
    shorter leg allows), straights cut at most max_line apart, arcs at most max_chord"""
    out = [verts[0]]

    def line(b):
        a = out[-1]
        ln = length(sub(b, a))
        if ln < 0.5:
            return
        n = math.ceil(ln / max_line)
        for k in range(1, n + 1):
            out.append(b if k == n else (a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))

    for i in range(1, len(verts)):
        v = verts[i]
        if i == len(verts) - 1:
            line(v)
            continue
        au, wu = unit(sub(v, verts[i - 1])), unit(sub(verts[i + 1], v))
        th = math.acos(max(-1.0, min(1.0, au[0] * wu[0] + au[1] * wu[1])))
        if th < min_turn:
            line(v)
            continue
        R = min(radius, 0.45 * min(length(sub(v, verts[i - 1])), length(sub(verts[i + 1], v))) / math.tan(th / 2))
        s = sub(v, mul(au, R * math.tan(th / 2)))
        line(s)
        sign = 1 if au[0] * wu[1] - au[1] * wu[0] >= 0 else -1
        r = mul((-au[1], au[0]), -R * sign)  # from the arc's centre to its start
        n = max(2, math.ceil(R * th / max_chord))
        cx, cz = s[0] - r[0], s[1] - r[1]
        for k in range(1, n + 1):
            ang = sign * th * k / n
            out.append((cx + r[0] * math.cos(ang) - r[1] * math.sin(ang), cz + r[0] * math.sin(ang) + r[1] * math.cos(ang)))
    return out


def line_at(knots, t):
    if t <= knots[0][0]:
        return knots[0][1]
    for j in range(1, len(knots)):
        if t <= knots[j][0]:
            a, b = knots[j - 1], knots[j]
            return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0])
    return knots[-1][1]


def profile_at(knots, s, ease):
    if ease <= 0:
        return line_at(knots, s)
    cuts = [s - ease / 2]
    for k in knots:
        if s - ease / 2 < k[0] < s + ease / 2:
            cuts.append(k[0])
    cuts.append(s + ease / 2)
    tot = 0.0
    for j in range(1, len(cuts)):
        tot += (line_at(knots, cuts[j - 1]) + line_at(knots, cuts[j])) / 2 * (cuts[j] - cuts[j - 1])
    return tot / ease


def heights(pts, knots, ease):
    """each point's height by the profile along the line's flat length"""
    S = cumlen(pts)
    return [profile_at(knots, s, ease) for s in S], S


def split_mid_straight(pts, i0, i1):
    """the index of a node in the middle of the longest straight run between i0 and i1 (three collinear points round
    it); a node is added in the middle of that run's longest chord if needed. Returns (pts, index)."""
    best = None
    for i in range(max(i0, 1), min(i1, len(pts) - 1)):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        u, w = unit(sub(b, a)), unit(sub(c, b))
        if abs(u[0] * w[1] - u[1] * w[0]) < 1e-9 and u[0] * w[0] + u[1] * w[1] > 0:
            ln = length(sub(c, a))
            if best is None or ln > best[0]:
                best = (ln, i)
    if best:
        return pts, best[1]
    # no three collinear points: split the longest chord twice (thirds), the middle node is collinear with both
    best = None
    for i in range(max(i0, 0), min(i1, len(pts) - 1)):
        ln = length(sub(pts[i + 1], pts[i]))
        if best is None or ln > best[0]:
            best = (ln, i)
    i = best[1]
    a, b = pts[i], pts[i + 1]
    q1 = (a[0] + (b[0] - a[0]) / 3, a[1] + (b[1] - a[1]) / 3)
    q2 = (a[0] + (b[0] - a[0]) * 2 / 3, a[1] + (b[1] - a[1]) * 2 / 3)
    pts = pts[:i + 1] + [q1, q2] + pts[i + 1:]
    return pts, i + 1
