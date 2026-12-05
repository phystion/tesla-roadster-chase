# P1 ROUND 3 (2026-11-24, PEDS EVERYWHERE 2026-11-24): every trunk / pole / wall / post / mast of the new land
# (stage_readback/P1_obstacles.lua + _2 + _3: path, name, class, shape, centre, size, the rotation's nine numbers) and the
# survey's own body test on them (tools/p1_route_survey.lua, ported exactly):
#   the body point P = the ped's place + (0, 3.8, 0); a part meets the body when its world box meets the query box
#   P +- (0.8, 1.9, 0.8) (GetPartBoundsInBox) AND P in the part's own frame lies within its half size + (0.8, 1.9, 0.8)
#   (the survey's "okIn"; its Size.Magnitude > 0.6; every listed part is visible).
# Also the survey's FLOOR test as far as the tables know the floor: a ray down from 6 over the ped's level meets the
# highest top below that point among the sidewalk parts and these obstacles (a wall's top, a post's top); |top - level|
# over 1.6 is bad. (Road decks, pavings and terrain are not in the tables: where nothing is known the floor is taken as
# fine; the survey's own bad rows on pavings and buildings are kept as point blockers, `survey_blockers`.)
import math
import os
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
RB = os.path.join(MX, "stage_readback")
GROW = (0.8, 1.9, 0.8)
LIFT = 3.8
EXACT = True  # ROUND 5: the body test as box against box (Obst.sat); False = rounds 3 / 4's box grown in its own axes
_PRISM = {}
WEDGE_FLIP = False  # (a test switch: the other half of the box; tools/p1_round5.py wedges checks which half is solid)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
CELL = 32.0


class Obst:
    __slots__ = ("path", "name", "cls", "shape", "c", "s", "R", "lo", "hi", "top", "kind", "fs")

    def __init__(self, c):
        self.path, self.name, self.cls, self.shape = c[0], c[1], c[2], c[3]
        self.c = (float(c[4]), float(c[5]), float(c[6]))
        self.s = (float(c[7]), float(c[8]), float(c[9]))
        r = [float(v) for v in c[10:19]]
        self.R = ((r[0], r[1], r[2]), (r[3], r[4], r[5]), (r[6], r[7], r[8]))  # rows; columns = local axes in world
        # world bounding box
        ext = [0.0, 0.0, 0.0]
        for i in range(3):
            ext[i] = sum(abs(self.R[i][j]) * self.s[j] / 2 for j in range(3))
        self.lo = tuple(self.c[i] - ext[i] for i in range(3))
        self.hi = tuple(self.c[i] + ext[i] for i in range(3))
        self.top = self.hi[1]
        self.kind = None
        self.fs = None

    def local(self, p):
        d = (p[0] - self.c[0], p[1] - self.c[1], p[2] - self.c[2])
        # R^T d: local coordinate along column j = sum_i R[i][j] d[i]
        return tuple(sum(self.R[i][j] * d[i] for i in range(3)) for j in range(3))

    def body_hit(self, x, y, z):
        px, py, pz = x, y + LIFT, z
        if px + GROW[0] < self.lo[0] or px - GROW[0] > self.hi[0] or py + GROW[1] < self.lo[1] or py - GROW[1] > self.hi[1] or pz + GROW[2] < self.lo[2] or pz - GROW[2] > self.hi[2]:
            return False
        if math.sqrt(sum(v * v for v in self.s)) <= 0.6:
            return False
        if EXACT:
            return self.sat((px, py, pz), GROW)
        lp = self.local((px, py, pz))
        return all(abs(lp[j]) <= self.s[j] / 2 + GROW[j] for j in range(3))

    # ROUND 5: every part as a convex PRISM: a polygon in its local (y, z) plane pushed along its local x. A Part / MeshPart
    # / Cylinder / trunk: the rectangle of its box (a mesh or cylinder: its box, conservative). A WedgePart: Roblox's wedge,
    # solid where (y + sy/2) / sy <= (z + sz/2) / sz (the tall face at +Z, the slope down to -Z): the rectangle cut by its
    # diagonal, which is HALF the box. P1_near is 61 % wedges (road decks and pavings laid as triangles); boxes would
    # block twice their area.
    def poly(self, floor=False):
        s = self.fs if (floor and self.fs is not None) else self.s
        hy, hz = s[1] / 2, s[2] / 2
        pts = [(-hy, -hz), (hy, -hz), (hy, hz), (-hy, hz)]
        if self.cls == "WedgePart":
            s0 = self.fs if self.fs is not None else self.s
            ny, nz = 1.0 / max(s0[1], 1e-6), -1.0 / max(s0[2], 1e-6)
            if WEDGE_FLIP:
                ny, nz = -ny, -nz
            m = math.hypot(ny, nz)
            ny, nz = ny / m, nz / m
            off = 0.0 if (floor or self.fs is None) else NEAR_PAD
            out = []
            for i in range(4):
                p, q = pts[i], pts[(i + 1) % 4]
                fp, fq = ny * p[0] + nz * p[1] - off, ny * q[0] + nz * q[1] - off
                if fp <= 0:
                    out.append(p)
                if (fp < 0) != (fq < 0) and fp != fq:
                    t = fp / (fp - fq)
                    out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
            pts = out
        return pts, s[0] / 2

    def world(self, l):
        R = self.R
        return (self.c[0] + R[0][0] * l[0] + R[0][1] * l[1] + R[0][2] * l[2],
                self.c[1] + R[1][0] * l[0] + R[1][1] * l[1] + R[1][2] * l[2],
                self.c[2] + R[2][0] * l[0] + R[2][1] * l[1] + R[2][2] * l[2])

    def prism(self):
        # world vertices, edges (index pairs), the separating axes against an axis-aligned block
        cached = _PRISM.get(id(self))
        if cached is not None and cached[0] is self:
            return cached[1]
        pts, hx = self.poly()
        n = len(pts)
        V = [self.world((sx, p[0], p[1])) for sx in (-hx, hx) for p in pts]
        E = [(i, (i + 1) % n) for i in range(n)] + [(n + i, n + (i + 1) % n) for i in range(n)] + [(i, n + i) for i in range(n)]
        R = self.R
        ex = (R[0][0], R[1][0], R[2][0])
        dirs = [ex]
        for i in range(n):
            p, q = pts[i], pts[(i + 1) % n]
            dirs.append((R[0][1] * (q[0] - p[0]) + R[0][2] * (q[1] - p[1]), R[1][1] * (q[0] - p[0]) + R[1][2] * (q[1] - p[1]), R[2][1] * (q[0] - p[0]) + R[2][2] * (q[1] - p[1])))
        axes = [(1, 0, 0), (0, 1, 0), (0, 0, 1)]
        for a in [ex] + [cross(ex, d) for d in dirs[1:]]:
            axes.append(a)
        for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)):
            for d in dirs:
                axes.append(cross(a, d))
        axes = [a for a in axes if a[0] * a[0] + a[1] * a[1] + a[2] * a[2] > 1e-12]
        proj = [(a, min(v[0] * a[0] + v[1] * a[1] + v[2] * a[2] for v in V), max(v[0] * a[0] + v[1] * a[1] + v[2] * a[2] for v in V)) for a in axes]
        res = (V, E, proj)
        _PRISM[id(self)] = (self, res)
        return res

    def sat(self, P, g):
        # ROUND 5: the survey's probe (an axis-aligned block, half g, at P) against this part's prism: do they overlap?
        # (separating axes: the world axes, the prism's face normals, the world axes crossed with its edges). Round 3 / 4
        # grew the box in its OWN axes instead, which for a part turned about Y (or a paving laid on its side) is not the
        # probe's shape: short by up to 0.33 at a turned corner, wrong in height for a paving whose thin axis is not Y.
        _, _, proj = self.prism()
        for a, lo, hi in proj:
            c = P[0] * a[0] + P[1] * a[1] + P[2] * a[2]
            r = g[0] * abs(a[0]) + g[1] * abs(a[1]) + g[2] * abs(a[2])
            if c + r < lo - 1e-9 or c - r > hi + 1e-9:
                return False
        return True

    def top_under(self, x, z, below):
        # the top of this part a ray straight down at (x, z) meets first, if it is under `below`: its box's top where the
        # footprint covers the point (a wall / post is an upright box: the box's top is its top)
        if x < self.lo[0] or x > self.hi[0] or z < self.lo[2] or z > self.hi[2]:
            return None
        lp = self.local((x, self.c[1], z))
        for j in range(3):
            # (every local axis lying mostly flat bounds the footprint; the upright one is the height)
            if abs(self.R[1][j]) < 0.5 and abs(lp[j]) > self.s[j] / 2 + 1e-6:
                return None
        if self.fs is not None:
            return self.ray_top(x, z, below)
        t = self.top
        return t if t <= below else None

    def ray_top(self, x, z, below):
        # ROUND 5: a P1_near part (a paving, a deck, possibly tilted, a wedge) as the survey's floor ray meets it: the
        # vertical line at (x, z) against its UNPADDED prism; the entry from above, if under `below`; none when the ray
        # would start inside it (a Roblox ray does not meet the part it starts in)
        a = self.local((x, self.c[1], z))
        r = self.R[1]
        ylo, yhi = -math.inf, math.inf
        pts, hx = self.poly(floor=True)
        # half-planes: |lx| <= hx, and each polygon edge (y, z) with the inside on its left (CCW)
        hps = [((1.0, 0.0, 0.0), hx), ((-1.0, 0.0, 0.0), hx)]
        n = len(pts)
        area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
        sgn = 1.0 if area > 0 else -1.0
        for i in range(n):
            p, q = pts[i], pts[(i + 1) % n]
            ny, nz = (q[1] - p[1]) * sgn, -(q[0] - p[0]) * sgn  # outward normal
            hps.append(((0.0, ny, nz), ny * p[0] + nz * p[1]))
        for nv, cst in hps:
            # nv . (a + t * r) <= cst, t = world y - c.y
            k = nv[0] * r[0] + nv[1] * r[1] + nv[2] * r[2]
            v0 = nv[0] * a[0] + nv[1] * a[1] + nv[2] * a[2]
            if abs(k) < 1e-12:
                if v0 > cst + 1e-9:
                    return None
                continue
            t = (cst - v0) / k
            if k > 0:
                yhi = min(yhi, t)
            else:
                ylo = max(ylo, t)
        if ylo > yhi:
            return None
        ylo, yhi = ylo + self.c[1], yhi + self.c[1]
        if yhi <= below:
            return yhi
        return None


# ROUND 4 (P1b, 2026-11-24, PEDS EVERYWHERE 2026-11-24): a tree's "Trunk" is its TRUE solid, not its mesh box (a kerb
# pine's box is 12 .. 17 across, its trunk at body height about 1). stage_readback/P1_trunks*.lua (tools/p1_trunk_scan.lua,
# the planning session's): per Trunk part, at 2.5 and 5 studs over its base, the solid's centre and half extents along
# world X and Z from parallel rays every 0.5. The trunk becomes an UPRIGHT, AXIS-ALIGNED BOX (a box, not a circle: the
# survey's probe is an axis-aligned block and the scan measured world-X / world-Z extents): the union of the two heights'
# boxes (each centre +- its half extents), grown TRUNK_PAD a side, so that with the body's own 0.8 (GROW) the ped's line
# keeps TRUNK_CLEAR = 1.0 from the solid; its height range stays the part's own box's. A height with no hit (n = 0) is left
# out; a Trunk with no scan row keeps its box. TRUE_TRUNKS = False gives round 3's boxes back.
TRUE_TRUNKS = True
TRUNK_CLEAR = 1.0
TRUNK_PAD = TRUNK_CLEAR - GROW[0]


# ROUND 5 (P1b, 2026-11-24): round 4's table measured each tree over its PART's base; trees are sunk into the ground by
# different amounts, so the Studio survey found Summit City's Pine1 trunks still in bodies. stage_readback/P1_trunks2.lua
# (+ _2; tools/p1_blockers_dump.lua, the planning session's) measures every tree from the GROUND BESIDE IT: the union of its
# solid at ground + 2, 2.5 .. 5.5 as one box (cx +- hx, cz +- hz). TRUNK_SOURCE picks it; "P1_trunks" = round 4's.
TRUNK_SOURCE = "P1_trunks2"
# The pines' needles reach past what rays 0.5 apart see: 4 of round 4's 63 Studio survey rows on a pine (true shape) lie
# 0.03 .. 0.63 outside its measured box + 1.0. A pine's box is therefore grown PINE_PAD a side (not TRUNK_PAD): every
# survey row on a trunk is then inside its box with 0.2 or more to spare (tools/p1_round5.py rows checks it).
PINE_KINDS = ("Pine1", "Pine2")
PINE_PAD = 1.05
# the other trees (Tree1 / Tree3 / Palm): 1.0 clear + half the scan's ray spacing (0.25): North Town's two Tree1 rows sat
# only 0.09 inside the box at 1.0
TREE_PAD = TRUNK_PAD + 0.25


def load_trunks():
    out = {}
    if TRUNK_SOURCE == "P1_trunks2":
        for fn in sorted(os.listdir(RB)):
            if fn.startswith("P1_trunks2") and "done" not in fn and "before" not in fn:  # (ROUND 6: not the *_before_halo copies)
                with open(os.path.join(RB, fn), encoding="utf-8") as f:
                    for ln in f:
                        c = ln.rstrip("\n").rstrip("\r").split("\t")
                        if len(c) < 13 or c[0] == "path":
                            continue
                        if int(c[8]) <= 0:
                            continue
                        cx, cz, hx, hz = float(c[9]), float(c[10]), float(c[11]), float(c[12])
                        out[(round(float(c[2]), 1), round(float(c[3]), 1))] = ([(cx - hx, cz - hz, cx + hx, cz + hz)], c[1], float(c[7]))
        return out
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_trunks") and not fn.startswith("P1_trunks2") and fn != "P1_trunks_done.lua":
            with open(os.path.join(RB, fn), encoding="utf-8") as f:
                for ln in f:
                    c = ln.rstrip("\n").rstrip("\r").split("\t")
                    if len(c) < 20 or c[0] == "path":
                        continue
                    boxes = []
                    for k in (9, 15):
                        n = int(c[k])
                        if n > 0:
                            cx, cz, hx, hz = float(c[k + 1]), float(c[k + 2]), float(c[k + 3]), float(c[k + 4])
                            boxes.append((cx - hx, cz - hz, cx + hx, cz + hz))
                    out[(round(float(c[2]), 1), round(float(c[4]), 1))] = (boxes, c[1])
    return out


def true_trunk(o, boxes, ground=None, kind=None):
    # o: the Trunk's Obst from its box; boxes: its measured (x0, z0, x1, z1) per height; ground: the ground beside it
    # (ROUND 5: the box then reaches from the ground to ground + 6 at least, the body's whole height)
    pad = TRUNK_PAD if ground is None else (PINE_PAD if kind in PINE_KINDS else TREE_PAD)
    x0 = min(b[0] for b in boxes) - pad
    z0 = min(b[1] for b in boxes) - pad
    x1 = max(b[2] for b in boxes) + pad
    z1 = max(b[3] for b in boxes) + pad
    yl, yh = o.lo[1], o.hi[1]
    if ground is not None:
        yl, yh = min(yl, ground), max(yh, ground + 6.0)
    c = [o.path, o.name, o.cls, "TrueTrunk", (x0 + x1) / 2, (yl + yh) / 2, (z0 + z1) / 2, x1 - x0, yh - yl, z1 - z0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
    t = Obst(c)
    t.shape = "TrueTrunk"
    return t


STATS = {}


# ROUND 5: stage_readback/P1_near.lua (+ _2): every other visible part beside a city sidewalk (decks, pavings, building
# fronts and kit pieces, fences, parapets, cutting walls ...), each as ITS OWN ORIENTED BOX grown NEAR_PAD on its flat
# local axes (with the body's 0.8: 1.0 clear sideways). A box is conservative for a mesh, a wedge or a cylinder (the
# survey tests their true shape); a deck at the walk's own level never meets the body (1.9 .. 5.7 over the level).
NEAR = True
NEAR_PAD = TRUNK_CLEAR - GROW[0]


def load_near():
    out = []
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_near") and "done" not in fn and "before" not in fn:
            with open(os.path.join(RB, fn), encoding="utf-8") as f:
                for ln in f:
                    c = ln.rstrip("\n").rstrip("\r").split("\t")
                    if len(c) < 19 or c[0] == "path":
                        continue
                    o = Obst(c[:19])
                    s = list(o.s)
                    for j in range(3):
                        if abs(o.R[1][j]) < 0.5:
                            s[j] += 2 * NEAR_PAD
                    c2 = list(c[:19])
                    c2[7], c2[8], c2[9] = s[0], s[1], s[2]
                    fs = o.s
                    o = Obst(c2)
                    o.kind = "near"
                    o.fs = fs
                    out.append(o)
    return out


def load(true_trunks=None, near=None):
    if true_trunks is None:
        true_trunks = TRUE_TRUNKS
    if near is None:
        near = NEAR
    trunks = load_trunks() if true_trunks else {}
    out = load_near() if near else []
    STATS["near"] = len(out)
    matched, unmatched = 0, 0
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_obstacles") and fn != "P1_obstacles_done.lua" and "before" not in fn:
            with open(os.path.join(RB, fn), encoding="utf-8") as f:
                for ln in f:
                    c = ln.rstrip("\n").rstrip("\r").split("\t")
                    if len(c) < 19 or c[0] == "path":
                        continue
                    o = Obst(c)
                    if true_trunks and o.name == "Trunk":
                        t = trunks.get((round(o.c[0], 1), round(o.c[2], 1)))
                        if t and t[0]:
                            o = true_trunk(o, t[0], t[2] if len(t) > 2 else None, t[1])
                            o.kind = t[1]
                            matched += 1
                        else:
                            unmatched += 1
                    out.append(o)
    STATS["trunks_true"], STATS["trunks_box"] = matched, unmatched
    return out


class Grid:
    def __init__(self, items, lo=lambda o: o.lo, hi=lambda o: o.hi):
        self.g = {}
        for k, o in enumerate(items):
            a, b = lo(o), hi(o)
            for gx in range(int(math.floor((a[0] - 1) / CELL)), int(math.floor((b[0] + 1) / CELL)) + 1):
                for gz in range(int(math.floor((a[2] - 1) / CELL)), int(math.floor((b[2] + 1) / CELL)) + 1):
                    self.g.setdefault((gx, gz), []).append(o)

    def at(self, x, z):
        return self.g.get((int(math.floor(x / CELL)), int(math.floor(z / CELL))), ())

    def near(self, x, z, r):
        seen = set()
        out = []
        for gx in range(int(math.floor((x - r) / CELL)), int(math.floor((x + r) / CELL)) + 1):
            for gz in range(int(math.floor((z - r) / CELL)), int(math.floor((z + r) / CELL)) + 1):
                for o in self.g.get((gx, gz), ()):
                    if id(o) not in seen:
                        seen.add(id(o))
                        out.append(o)
        return out


SURVEY_FILES = ["P1_survey_round3.lua", "P1_survey_round4.lua"]
# the parts whose table row is exactly their shape, so a survey row on one is left to the geometry (every other row stays
# a point blocker too, even where its part's table box already holds it: a tree's or a mesh's box is a measure, not its
# shape; North Town's Tree1 rows lay 0.34 inside the box and a line ran 0.4 from one of them)
TABLE_EXACT = ("Pole",)


def survey_blockers(obs=None):
    # the survey's bad samples whose part is NOT in the obstacle table (pavings, kit building walls / trims) or whose
    # floor was a paving: kept as points (the place the survey found it), a ped's line must keep BLOCK_R from them
    # ROUND 4 (P1b): stage_readback/P1_survey.lua is now the planning session's SECOND survey (on round 3's plan, true
    # shapes: 51 rows: a bridge Parapet, kit building fronts, signal poles). Round 3's 5,071-row survey it held before is
    # gone; its blockers live on only as round 3's closed legs / corners / crossings (kept: tools/p1_round4.py). A part
    # the survey found on consecutive samples of one step (5 studs apart) is filled in every stud between them, so a line
    # moved along or across it still meets it.
    # ROUND 5 (P1b): BOTH surveys' rows (stage_readback/P1_survey_round3.lua: 51 on round 3's plan; P1_survey_round4.lua:
    # 137 on round 4's) are point blockers, except a row on a part in TABLE_EXACT that its table row puts in the body
    # there (STATS["rows_covered"] / ["rows_uncovered"]). A floor row is always a point.
    grid = None
    if obs is not None:
        grid = obs if isinstance(obs, Grid) else Grid(obs)
    pts = []
    runs = {}
    cov, unc = Counter(), Counter()
    for fname in SURVEY_FILES:
        p_ = os.path.join(RB, fname)
        if not os.path.exists(p_):
            continue
        with open(p_, encoding="utf-8") as f:
            for ln in f:
                c = ln.rstrip("\n").rstrip("\r").split("\t")
                if len(c) < 19 or c[0] == "group":
                    continue
                body = c[17]
                floor = c[15]
                why = c[14]
                x, y, z = float(c[11]), float(c[12]), float(c[13])
                isBody = body != "-"
                isFloor = "floor" in why and floor not in ("Sidewalk", "Deck")
                if not (isBody or isFloor):
                    continue
                leaf = body.split(".")[-1] if isBody else ("floor " + floor)
                if isBody and not isFloor and grid is not None and leaf in TABLE_EXACT:
                    # (a signal pole: its table row IS its shape; its crossing line moves clear of it by xShift)
                    if any(o.body_hit(x, y, z) for o in grid.at(x, z)):
                        cov[c[0] + " " + leaf] += 1
                        continue
                unc[c[0] + " " + leaf] += 1
                nm = body if isBody else ("floor " + floor)
                p = (x, y, z, nm)
                pts.append(p)
                runs.setdefault((fname, c[0], c[1], c[2]), []).append((float(c[10]), p))
    STATS["rows_covered"], STATS["rows_uncovered"] = dict(cov), dict(unc)
    for _, rs in runs.items():
        rs.sort(key=lambda r: r[0])
        for (s0, a), (s1, b) in zip(rs, rs[1:]):
            if 0 < s1 - s0 <= 10.5:
                n = int(math.ceil(s1 - s0))
                for k in range(1, n):
                    f = k / n
                    pts.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3]))
    return pts


if __name__ == "__main__":
    obs = load()
    print(len(obs), Counter(o.name for o in obs).most_common(12), STATS)
    sb = survey_blockers(obs)
    print("survey point blockers", len(sb), Counter(p[3].split(".")[-1] for p in sb).most_common(12))
    print("rows the tables cover:", STATS["rows_covered"])
    print("rows the tables miss (point blockers):", STATS["rows_uncovered"])
