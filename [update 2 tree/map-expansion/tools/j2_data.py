# j2_data.py (J2, 2026-11-24): loads the J2 dump of Halo City's two leftover jump pieces (GardenDeck, LabsLaunch):
# stage_readback\J2_<piece>_head.lua (own parts, pivot), _parts_<i>.lua (every other part whose box reaches within 420),
# _grid_<i>.lua (rows: x, z, terrain y, highest thing y, its name, terrain material; 10-stud grid). Read only.
import os, json, math, glob, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RB = os.path.join(MX, "stage_readback")


def load(piece):
    head = json.load(open(os.path.join(RB, f"J2_{piece}_head.lua"), encoding="utf-8"))
    parts = []
    for fn in sorted(glob.glob(os.path.join(RB, f"J2_{piece}_parts_*.lua"))):
        parts += json.load(open(fn, encoding="utf-8"))
    grid = []
    for fn in sorted(glob.glob(os.path.join(RB, f"J2_{piece}_grid_*.lua"))):
        grid += json.load(open(fn, encoding="utf-8"))
    assert len(parts) == head["parts"], (piece, len(parts), head["parts"])
    assert len(grid) == head["grid"], (piece, len(grid), head["grid"])
    return head, parts, grid


class Grid:
    """the 10-stud grid: terrain y and the highest thing's y / name at (x, z), bilinear on terrain, nearest on things"""

    def __init__(self, rows):
        xs = sorted({r[0] for r in rows})
        zs = sorted({r[1] for r in rows})
        self.x0, self.z0 = xs[0], zs[0]
        self.G = xs[1] - xs[0]
        self.nx, self.nz = len(xs), len(zs)
        self.T = {}
        self.H = {}
        for r in rows:
            i = int(round((r[0] - self.x0) / self.G))
            j = int(round((r[1] - self.z0) / self.G))
            self.T[(i, j)] = r[2]
            self.H[(i, j)] = (r[3], r[4], r[5])

    def ij(self, x, z):
        return (x - self.x0) / self.G, (z - self.z0) / self.G

    def terrain(self, x, z):
        fi, fj = self.ij(x, z)
        i, j = int(math.floor(fi)), int(math.floor(fj))
        a, b = fi - i, fj - j
        v = 0.0
        for (di, dj, w) in ((0, 0, (1 - a) * (1 - b)), (1, 0, a * (1 - b)), (0, 1, (1 - a) * b), (1, 1, a * b)):
            t = self.T.get((i + di, j + dj))
            if t is None or t < -900:
                return None
            v += w * t
        return v

    def top(self, x, z):
        fi, fj = self.ij(x, z)
        return self.H.get((int(round(fi)), int(round(fj))))


def solids(parts, only_collide=True):
    out = []
    for p in parts:
        if only_collide and not p.get("cc"):
            continue
        if p["k"] not in ("Block", "WedgePart", "Cylinder"):
            continue
        out.append(g.Solid(p))
    return out


def box_corners_xz(p):
    """the 4 plan corners of a part's box (x, z)"""
    cf, s = p["cf"], p["s"]
    X = (cf[3], cf[6], cf[9])
    Z = (cf[5], cf[8], cf[11])
    Yv = (cf[4], cf[7], cf[10])
    # the box's extents projected on the plan: use all 8 corners
    pts = []
    for a in (-1, 1):
        for b in (-1, 1):
            for c in (-1, 1):
                pts.append((cf[0] + a * X[0] * s[0] / 2 + b * Yv[0] * s[1] / 2 + c * Z[0] * s[2] / 2,
                            cf[1] + a * X[1] * s[0] / 2 + b * Yv[1] * s[1] / 2 + c * Z[1] * s[2] / 2,
                            cf[2] + a * X[2] * s[0] / 2 + b * Yv[2] * s[1] / 2 + c * Z[2] * s[2] / 2))
    return pts


def hull2(pts):
    pts = sorted(set((round(x, 3), round(z, 3)) for (x, z) in pts))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def footprint(p):
    c = box_corners_xz(p)
    return hull2([(q[0], q[2]) for q in c]), min(q[1] for q in c), max(q[1] for q in c)


def flight_solids(parts):
    """every solid (CanCollide) part as an f5_geom Solid: a mesh by its box (a building's box is larger than its walls:
    conservative), a tree trunk as a 2 x TRUNK_R square post (its box is 20 .. 30 across)"""
    out = []
    for p in parts:
        if not p.get("cc"):
            continue
        q = dict(p)
        if is_tree_trunk(p):
            cf = p["cf"]
            fp, ylo, yhi = footprint(p)
            q = {"n": p["n"], "k": "Block", "cf": [cf[0], (ylo + yhi) / 2, cf[2], 1, 0, 0, 0, 1, 0, 0, 0, 1],
                 "s": [2 * TRUNK_R, yhi - ylo, 2 * TRUNK_R], "cc": True}
        elif q["k"] not in ("Block", "WedgePart", "Cylinder"):
            q["k"] = "Block"
        out.append(g.Solid(q))
    return out


def is_tree_trunk(p):
    return p["n"] == "Trunk" and (".Tree1." in p["path"] or ".Tree3." in p["path"] or ".Palm." in p["path"] or ".Pine" in p["path"])


TRUNK_R = 3.0  # a tree's solid near the ground (reports/P1.md: Tree1 / Tree3 / Palm about 1 half across; 3 = margin)


class Masks:
    """plan masks on a 0.5-stud raster over the dump's square: tall = anything a car hits (a part rising more than 1.0 over
    the ground there; a tree = a disc of TRUNK_R at its trunk), flat = roads, sidewalks, pavings (top within 1.0 of the
    ground). Leaves and non-solid high things (awnings) are left out. own parts of the piece are not in `parts`."""

    def __init__(self, head, parts, grid, res=0.5):
        import numpy as np
        from PIL import Image, ImageDraw
        self.G = Grid(grid)
        cx, cz = head["pivot"][0], head["pivot"][2]
        R = head["R"]
        self.x0, self.z0, self.res = cx - R - 10, cz - R - 10, res
        n = int((2 * R + 20) / res)
        self.n = n
        tall = Image.new("L", (n, n), 0)
        flat = Image.new("L", (n, n), 0)
        dt, df = ImageDraw.Draw(tall), ImageDraw.Draw(flat)
        self.what = []
        for p in parts:
            if p["tr"] >= 0.99 and not p["cc"]:
                continue
            if "Foliage" in p["n"]:
                continue
            fp, ylo, yhi = footprint(p)
            if not p["cc"] and ylo > 6:
                continue  # awnings, balconies over a walk: not solid, above a car
            if is_tree_trunk(p):
                x, z = p["cf"][0], p["cf"][2]
                a, b = self.px(x - TRUNK_R, z - TRUNK_R)
                c, d = self.px(x + TRUNK_R, z + TRUNK_R)
                dt.ellipse([a, b, c, d], fill=255)
                continue
            if len(fp) < 3:
                continue
            gx = sum(q[0] for q in fp) / len(fp)
            gz = sum(q[1] for q in fp) / len(fp)
            ground = self.G.terrain(gx, gz)
            ground = -0.2 if ground is None else ground
            poly = [self.px(*q) for q in fp]
            if yhi > ground + 1.0 and not (p["n"] in ("Deck", "Sidewalk", "Paving", "Kerb", "Curb") and yhi < ground + 3.0):
                dt.polygon(poly, fill=255)
            else:
                df.polygon(poly, fill=255)
        self.tall = np.array(tall) > 0
        self.flat = np.array(flat) > 0

    def px(self, x, z):
        return ((x - self.x0) / self.res, (z - self.z0) / self.res)

    def at(self, x, z):
        i = int((z - self.z0) / self.res)
        j = int((x - self.x0) / self.res)
        if not (0 <= i < self.n and 0 <= j < self.n):
            return None
        return bool(self.tall[i, j]), bool(self.flat[i, j])

    def strip_first(self, ox, oz, dx, dz, s0, s1, half, which="tall", step=1.0):
        """the first s in [s0, s1] (walking up) where the strip of half width `half` meets the mask; s1 + 1 if none;
        None if the strip leaves the dump first (returns the dump's edge s as a negative marker)"""
        rx, rz = -dz, dx
        s = s0
        while s <= s1:
            t = -half
            while t <= half + 1e-9:
                x, z = ox + dx * s + rx * t, oz + dz * s + rz * t
                v = self.at(x, z)
                if v is None:
                    return ("edge", s)
                if (which in ("tall", "both") and v[0]) or (which in ("flat", "both") and v[1]):
                    return ("hit", s)
                t += 1.0
            s += step
        return ("free", s1)
