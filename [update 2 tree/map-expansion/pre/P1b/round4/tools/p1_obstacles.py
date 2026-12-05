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
    __slots__ = ("path", "name", "cls", "shape", "c", "s", "R", "lo", "hi", "top", "kind")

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


def load_trunks():
    out = {}
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_trunks") and fn != "P1_trunks_done.lua":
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


def true_trunk(o, boxes):
    # o: the Trunk's Obst from its box; boxes: its measured (x0, z0, x1, z1) per height
    x0 = min(b[0] for b in boxes) - TRUNK_PAD
    z0 = min(b[1] for b in boxes) - TRUNK_PAD
    x1 = max(b[2] for b in boxes) + TRUNK_PAD
    z1 = max(b[3] for b in boxes) + TRUNK_PAD
    yl, yh = o.lo[1], o.hi[1]
    c = [o.path, o.name, o.cls, "TrueTrunk", (x0 + x1) / 2, (yl + yh) / 2, (z0 + z1) / 2, x1 - x0, yh - yl, z1 - z0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
    t = Obst(c)
    t.shape = "TrueTrunk"
    return t


STATS = {}


def load(true_trunks=None):
    if true_trunks is None:
        true_trunks = TRUE_TRUNKS
    trunks = load_trunks() if true_trunks else {}
    out = []
    matched, unmatched = 0, 0
    for fn in sorted(os.listdir(RB)):
        if fn.startswith("P1_obstacles") and fn != "P1_obstacles_done.lua":
            with open(os.path.join(RB, fn), encoding="utf-8") as f:
                for ln in f:
                    c = ln.rstrip("\n").rstrip("\r").split("\t")
                    if len(c) < 19 or c[0] == "path":
                        continue
                    o = Obst(c)
                    if true_trunks and o.name == "Trunk":
                        t = trunks.get((round(o.c[0], 1), round(o.c[2], 1)))
                        if t and t[0]:
                            o = true_trunk(o, t[0])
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


def survey_blockers():
    # the survey's bad samples whose part is NOT in the obstacle table (pavings, kit building walls / trims) or whose
    # floor was a paving: kept as points (the place the survey found it), a ped's line must keep BLOCK_R from them
    # ROUND 4 (P1b): stage_readback/P1_survey.lua is now the planning session's SECOND survey (on round 3's plan, true
    # shapes: 51 rows: a bridge Parapet, kit building fronts, signal poles). Round 3's 5,071-row survey it held before is
    # gone; its blockers live on only as round 3's closed legs / corners / crossings (kept: tools/p1_round4.py). A part
    # the survey found on consecutive samples of one step (5 studs apart) is filled in every stud between them, so a line
    # moved along or across it still meets it.
    names = {"Trunk", "Pole", "RetainingWall", "Post", "Mast"}
    pts = []
    runs = {}
    with open(os.path.join(RB, "P1_survey.lua"), encoding="utf-8") as f:
        for ln in f:
            c = ln.rstrip("\n").rstrip("\r").split("\t")
            if len(c) < 19 or c[0] == "group":
                continue
            body = c[17]
            floor = c[15]
            leaf = body.split(".")[-1] if body != "-" else "-"
            why = c[14]
            if (body != "-" and leaf not in names) or ("floor" in why and floor not in names and floor not in ("Sidewalk", "Deck", "Trunk")):
                nm = body if body != "-" else ("floor " + floor)
                p = (float(c[11]), float(c[12]), float(c[13]), nm)
                pts.append(p)
                runs.setdefault((c[0], c[1], c[2]), []).append((float(c[10]), p))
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
    from collections import Counter
    print(len(obs), Counter(o.name for o in obs))
    sb = survey_blockers()
    print("survey point blockers", len(sb), Counter(p[3].split(".")[-1] for p in sb).most_common(12))
