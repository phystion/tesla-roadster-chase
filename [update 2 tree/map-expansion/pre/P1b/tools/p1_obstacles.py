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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
RB = os.path.join(MX, "stage_readback")
GROW = (0.8, 1.9, 0.8)
LIFT = 3.8
CELL = 32.0


class Obst:
    __slots__ = ("path", "name", "cls", "shape", "c", "s", "R", "lo", "hi", "top")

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
        lp = self.local((px, py, pz))
        return all(abs(lp[j]) <= self.s[j] / 2 + GROW[j] for j in range(3))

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
        t = self.top
        return t if t <= below else None


def load():
    out = []
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_obstacles") and fn != "P1_obstacles_done.lua":
            with open(os.path.join(RB, fn), encoding="utf-8") as f:
                for ln in f:
                    c = ln.rstrip("\n").rstrip("\r").split("\t")
                    if len(c) < 19 or c[0] == "path":
                        continue
                    out.append(Obst(c))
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


def survey_blockers():
    # the survey's bad samples whose part is NOT in the obstacle table (pavings, kit building walls / trims) or whose
    # floor was a paving: kept as points (the place the survey found it), a ped's line must keep BLOCK_R from them
    names = {"Trunk", "Pole", "RetainingWall", "Post", "Mast"}
    pts = []
    with open(os.path.join(RB, "P1_survey.lua"), encoding="utf-8") as f:
        for ln in f:
            c = ln.rstrip("\n").split("\t")
            if len(c) < 19 or c[0] == "group":
                continue
            body = c[17]
            floor = c[15]
            leaf = body.split(".")[-1] if body != "-" else "-"
            why = c[14]
            if (body != "-" and leaf not in names) or ("floor" in why and floor not in names and floor not in ("Sidewalk", "Deck", "Trunk")):
                pts.append((float(c[11]), float(c[12]), float(c[13]), body if body != "-" else ("floor " + floor)))
    return pts


if __name__ == "__main__":
    obs = load()
    from collections import Counter
    print(len(obs), Counter(o.name for o in obs))
    sb = survey_blockers()
    print("survey point blockers", len(sb), Counter(p[3].split(".")[-1] for p in sb).most_common(12))
