# tools/f2_geom.py (contract F2): shared geometry for the F2 offline checks. Reads fixes/dump_junctions.json (the
# place's parts near the slip joins, the stunt bays and stops, the boost pads) and tools/f2_data/net.json (the road data,
# written by tools/f2_net.luau from src/Shared/RoadNetwork.lua). Read only.
import json, os, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
DATA = os.path.join(HERE, "f2_data")


def load_dump():
    return json.load(open(os.path.join(MX, "fixes", "dump_junctions.json"), encoding="utf-8"))


def load_net():
    return json.load(open(os.path.join(DATA, "net.json"), encoding="utf-8"))


class Box:
    """A part's box: centre p, size s, rotation columns right (X), up (Y), back (Z) from the dump's row-major matrix."""
    __slots__ = ("row", "p", "s", "R", "right", "up", "back", "look", "k", "n", "f", "g", "c", "cc", "id", "key")

    def __init__(self, row, idx=None):
        self.row = row
        self.p = np.array(row["p"], dtype=float)
        self.s = np.array(row["s"], dtype=float)
        r = row["r"]
        self.R = np.array([[r[0], r[1], r[2]], [r[3], r[4], r[5]], [r[6], r[7], r[8]]], dtype=float)
        # orthonormalise (the dump rounds to 3 decimals)
        u, _, vt = np.linalg.svd(self.R)
        self.R = u @ vt
        self.right = self.R[:, 0]
        self.up = self.R[:, 1]
        self.back = self.R[:, 2]
        self.look = -self.back
        self.k, self.n, self.f, self.g, self.c = row["k"], row["n"], row["f"], row["g"], row["c"]
        self.cc = row.get("cc", 1)
        self.id = idx

    def to_local(self, q):
        return self.R.T @ (np.asarray(q, dtype=float) - self.p)

    def to_world(self, lq):
        return self.p + self.R @ np.asarray(lq, dtype=float)

    def corners(self):
        """the solid's vertices: a box's 8; a WedgePart's 6 (Roblox: the slope rises from the bottom front edge, local
        y = -hy at z = -hz, to the top back edge, y = +hy at z = +hz)"""
        hx, hy, hz = self.s / 2
        out = []
        if self.c == "WedgePart":
            for sx in (-1, 1):
                for (sy, sz) in ((-1, -1), (-1, 1), (1, 1)):
                    out.append(self.to_world((sx * hx, sy * hy, sz * hz)))
            return np.array(out)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    out.append(self.to_world((sx * hx, sy * hy, sz * hz)))
        return np.array(out)

    def top_y(self):
        return max(c[1] for c in self.corners())

    def bottom_y(self):
        return min(c[1] for c in self.corners())

    def long_axis(self):
        """(unit 3D direction, half length) of the box's longer local horizontal-ish axis (X or Z): for barriers Z. The
        direction is the box's own axis, so a piece laid along a climbing deck keeps its slope."""
        ax = [(self.right, self.s[0]), (self.back, self.s[2])]
        ax.sort(key=lambda a: -a[1])
        return ax[0][0].copy(), ax[0][1] / 2

    def ends(self):
        """the two end points (centre of each end face, at the box's centre height) along the long axis"""
        d, h = self.long_axis()
        return self.p - d * h, self.p + d * h

    def footprint(self):
        """the box's 2D outline (x, z) seen from above: the convex hull of its corners"""
        pts = [(c[0], c[2]) for c in self.corners()]
        return convex_hull(pts)

    def surface_y_at(self, x, z):
        """the top surface height of the box over (x, z) for flat-ish decks (Part: its top face plane; Wedge: the slope);
        None when (x, z) is not over the top face"""
        if self.c == "WedgePart":
            return wedge_top_at(self, x, z)
        # the face whose normal is most upward
        best = None
        for axis, half in ((self.right, self.s[0] / 2), (self.up, self.s[1] / 2), (self.back, self.s[2] / 2)):
            for sgn in (1, -1):
                nrm = axis * sgn
                if best is None or nrm[1] > best[0][1]:
                    best = (nrm, half)
        nrm, half = best
        if nrm[1] < 0.5:
            return None
        c0 = self.p + nrm * half
        # plane: nrm . (q - c0) = 0 -> y
        y = c0[1] - (nrm[0] * (x - c0[0]) + nrm[2] * (z - c0[2])) / nrm[1]
        lq = self.to_local((x, y, z))
        if abs(lq[0]) <= self.s[0] / 2 + 1e-6 and abs(lq[1]) <= self.s[1] / 2 + 1e-6 and abs(lq[2]) <= self.s[2] / 2 + 1e-6:
            return y
        return None


def wedge_top_at(b, x, z):
    """Roblox WedgePart: the slope runs from the top edge at local -Z... the wedge's solid is y <= (z / sz) * sy (local,
    centred): the full-height face at +Z (back), the edge at -Z bottom; the sloped face from (y = -hy, z = -hz) to
    (y = +hy, z = +hz). A wedge used as a road triangle lies on its side (L.triangle): its 'top' is its local +X or -X
    face. We intersect a vertical line with the wedge solid and return the highest point inside."""
    # sample: solve along the vertical line for the top-most y inside the solid
    hx, hy, hz = b.s / 2
    # vertical line q(y) = (x, y, z); in local: lq = R^T (q - p) = R^T((x,0,z) - p) + R^T (0,1,0) y
    base = b.R.T @ (np.array([x, 0.0, z]) - b.p)
    dirl = b.R.T @ np.array([0.0, 1.0, 0.0])
    # constraints: -hx <= base_x + t dx <= hx, same for y and z, and the slope: ly <= (lz / hz) * hy  (y - (hy/hz) z <= 0)
    lo, hi = -1e9, 1e9
    for i, h in ((0, hx), (1, hy), (2, hz)):
        if abs(dirl[i]) < 1e-12:
            if abs(base[i]) > h + 1e-6:
                return None
        else:
            t1, t2 = (-h - base[i]) / dirl[i], (h - base[i]) / dirl[i]
            lo, hi = max(lo, min(t1, t2)), min(hi, max(t1, t2))
    # slope: g(t) = (base_y + t dy) - (hy / hz) (base_z + t dz) <= 0
    k = hy / hz if hz > 1e-9 else 0
    a = dirl[1] - k * dirl[2]
    c = base[1] - k * base[2]
    if abs(a) < 1e-12:
        if c > 1e-6:
            return None
    elif a > 0:
        hi = min(hi, -c / a)
    else:
        lo = max(lo, -c / a)
    if lo > hi + 1e-6:
        return None
    return hi  # the world y (the line's parameter is the world y since base used y = 0)


def convex_hull(pts):
    pts = sorted(set((round(p[0], 6), round(p[1], 6)) for p in pts))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def point_in_poly(x, z, poly):
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi + 1e-18) + xi:
            inside = not inside
        j = i
    return inside


def flat(v):
    v = np.array(v, dtype=float).copy()
    v[1] = 0
    return v


def unit(v):
    v = np.asarray(v, dtype=float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


def seg_dist2d(p, a, b):
    p, a, b = flat(p), flat(a), flat(b)
    ab = b - a
    l2 = ab @ ab
    t = 0 if l2 < 1e-12 else max(0.0, min(1.0, ((p - a) @ ab) / l2))
    return float(np.linalg.norm(p - (a + ab * t))), t


def poly_area(P):
    a = 0.0
    for i in range(len(P)):
        x0, z0 = P[i]
        x1, z1 = P[(i + 1) % len(P)]
        a += x0 * z1 - x1 * z0
    return abs(a) / 2


def clip(subject, clipper):
    """Sutherland-Hodgman: a simple polygon clipped by a CONVEX polygon (either orientation)"""
    s = 0
    for i in range(len(clipper)):
        x0, z0 = clipper[i]
        x1, z1 = clipper[(i + 1) % len(clipper)]
        s += x0 * z1 - x1 * z0
    sgn = 1 if s > 0 else -1

    def inside(p, a, b):
        return sgn * ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) >= -1e-9

    def isect(p, q, a, b):
        x1, y1, x2, y2 = p[0], p[1], q[0], q[1]
        x3, y3, x4, y4 = a[0], a[1], b[0], b[1]
        den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
        if abs(den) < 1e-12:
            return q
        t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
        return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))
    out = list(subject)
    for i in range(len(clipper)):
        a, b = clipper[i], clipper[(i + 1) % len(clipper)]
        inp = out
        out = []
        if not inp:
            break
        for j in range(len(inp)):
            p, q = inp[j], inp[(j + 1) % len(inp)]
            pin, qin = inside(p, a, b), inside(q, a, b)
            if qin:
                if not pin:
                    out.append(isect(p, q, a, b))
                out.append(q)
            elif pin:
                out.append(isect(p, q, a, b))
    return out


def fan_overlap(poly, convex):
    """the area of a polygon given as a fan from its last vertex (the corners' form) inside a convex polygon"""
    total = 0.0
    apex = poly[-1]
    for k in range(len(poly) - 2):
        c = clip([apex, poly[k], poly[k + 1]], convex)
        if len(c) >= 3:
            total += poly_area(c)
    return total


def boxes(rows, kind=None):
    out = []
    for i, r in enumerate(rows):
        if kind is None or r["k"] == kind:
            out.append(Box(r, i))
    return out
