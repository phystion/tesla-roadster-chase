# Contract G2: what a new place must keep clear of (offline, read only), shared by the lot finder and the design tool.
#   from g2_conflicts import Conflicts; K = Conflicts(); why = K.point(x, z, deck_margin=14, own_roads=())
# Every deck (the standing layouts' chains + contract X's dump of the road data: the old map, Halo City), the side-road
# places (+ 24), the obstacles Studio measured (bays and stops + 40, windmills + 30, road stunts + 60: their keep-clear
# boxes), banks and stores (+ 40), quest people (+ 60), every city's box, the re-laid districts (Bowline, Highstep,
# Jackpot City's south half, Coral Key: + 150 / 200), the shore (60 inland). Trees and rocks of the side roads' groves
# are counted (a place moves those out of its way and keeps them for undo).
import os, sys, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from g2_world import World, seg_dist

HERE = os.path.dirname(os.path.abspath(__file__))


class Conflicts:
    def __init__(self, w=None):
        self.w = w or World()
        w = self.w
        segs = []
        for r, ch in w.chains():
            p = ch["pts"]
            half = ch["width"] / 2
            for i in range(len(p) - 1):
                segs.append((p[i][0], p[i][2], p[i + 1][0], p[i + 1][2], half, r, ch["name"], p[i][1], p[i + 1][1]))
        xw = json.load(open(os.path.join(HERE, "x_dump", "world.json")))
        nodes = xw["roads"]["nodes"]
        for e in xw["roads"]["edges"]:
            a, b = nodes.get(e[0]), nodes.get(e[1])
            if a and b:
                segs.append((a[0], a[2], b[0], b[2], (e[3] or 30) / 2, "rn", e[5] or "", a[1], b[1]))
        self.segs = segs
        self.CELL = 400
        grid = {}
        for s in segs:
            x0, z0, x1, z1 = min(s[0], s[2]), min(s[1], s[3]), max(s[0], s[2]), max(s[1], s[3])
            for gx in range(int(math.floor((x0 - 260) / self.CELL)), int(math.floor((x1 + 260) / self.CELL)) + 1):
                for gz in range(int(math.floor((z0 - 260) / self.CELL)), int(math.floor((z1 + 260) / self.CELL)) + 1):
                    grid.setdefault((gx, gz), []).append(s)
        self.grid = grid
        boxes = []
        for p in w.rural["places"]:
            f, n = p["front"], p["n"]
            cx, cz = f[0] + n[0] * p["d"] / 2, f[2] + n[2] * p["d"] / 2
            yaw = math.atan2(n[0], n[2])
            boxes.append((cx, cz, p["w"] / 2 + 24, p["d"] / 2 + 24, yaw, "place " + p["id"]))
            if p.get("pier"):
                # the harbour's pier straight out of the place's far side (contract X: 125 .. 135 long)
                px, pz = cx + n[0] * (p["d"] / 2 + p["pier"] / 2), cz + n[2] * (p["d"] / 2 + p["pier"] / 2)
                boxes.append((px, pz, 40, p["pier"] / 2 + 30, yaw, "pier " + p["id"]))
        for o in w.obstacles:
            k = o["kind"]
            m = 40 if k in ("Bank", "Store", "StuntBaysmain", "Stopsmain") else (30 if k == "Windmills" else 60)
            boxes.append((o["centre_x"], o["centre_z"], o["box_size_x"] / 2 + m, o["box_size_z"] / 2 + m, math.radians(o["yaw_deg"]), k + " " + o["name"]))
        for (x0, z0, x1, z1, why) in ((-15300, -3600, -10900, 0, "Neon Harbor"), (15000, -1700, 19600, 2100, "Summit City"),
                                      (8200, -6700, 12800, -2600, "Halo City"), (-2300, -1550, 5000, 2300, "the old map")):
            boxes.append(((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2 + 60, (z1 - z0) / 2 + 60, 0.0, why))
        for R in w.w["regions"].values():
            for g in R["grids"]:
                b = g.get("box")
                if b is None:
                    continue
                x0, z0, x1, z1 = b[0], b[1], b[2], b[3]
                boxes.append(((x0 + x1) / 2, (z0 + z1) / 2, abs(x1 - x0) / 2 + 150, abs(z1 - z0) / 2 + 150, 0.0, "grid " + str(g["tag"])))
        boxes.append(((-14980 - 12831) / 2, (-2392 - 320) / 2, (14980 - 12831) / 2 + 150, (2392 - 320) / 2 + 150, 0.0, "Bowline"))
        boxes.append(((15760 + 17300) / 2, (-1612 + 1924) / 2, (17300 - 15760) / 2 + 150, (1924 + 1612) / 2 + 150, 0.0, "Highstep"))
        boxes.append(((-300 + 1300) / 2, (-5480 - 4200) / 2, 800 + 150, 640 + 150, 0.0, "Jackpot south"))
        cr = [ch for r, ch in w.chains(["south"]) if ch["name"] == "CRing"]
        if cr:
            xs = [q[0] for q in cr[0]["pts"]]
            zs = [q[2] for q in cr[0]["pts"]]
            boxes.append(((min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2, (max(xs) - min(xs)) / 2 + 200, (max(zs) - min(zs)) / 2 + 200, 0.0, "Coral Key"))
        # Cloud Nine's skydive: the jump zone and the course's air (SkydiveConfig): nothing of ours under it
        boxes.append((2000, 5790, 220, 480, 0.0, "skydive jump zone"))
        self.boxes = boxes
        self.spots = w.spot_points()
        t, r = w.rural["trees"], w.rural["rocks"]
        self.trees = [(t[i], t[i + 1], i // 4) for i in range(0, len(t), 4)]
        self.rocks = [(r[i], r[i + 1], i // 4) for i in range(0, len(r), 4)]
        self.boosts = [(b["x"], b["z"], b["road"]) for b in w.rural["boosts"]]

    def near_deck(self, x, z, margin, skip=()):
        for s in self.grid.get((int(math.floor(x / self.CELL)), int(math.floor(z / self.CELL))), []):
            if s[6] in skip:
                continue
            d, _ = seg_dist(x, z, s[0], s[1], s[2], s[3])
            if d < s[4] + margin:
                return s
        return None

    @staticmethod
    def in_box(x, z, b):
        cx, cz, hx, hz, yaw = b[0], b[1], b[2], b[3], b[4]
        c, s = math.cos(yaw), math.sin(yaw)
        dx, dz = x - cx, z - cz
        lx, lz = dx * c - dz * s, dx * s + dz * c
        return abs(lx) <= hx and abs(lz) <= hz

    # why a point can't hold a place (None = clear). own_roads: decks the place joins (its own road), checked with
    # own_margin instead (its apron meets that deck's edge)
    def point(self, x, z, deck_margin=14, own_roads=(), own_margin=None, shore=60, ignore=()):
        if self.w.shore(x, z) > -shore:
            return "shore"
        s = self.near_deck(x, z, deck_margin, skip=own_roads)
        if s:
            return "deck " + s[6]
        if own_roads and own_margin is not None:
            for s in self.grid.get((int(math.floor(x / self.CELL)), int(math.floor(z / self.CELL))), []):
                if s[6] in own_roads:
                    d, _ = seg_dist(x, z, s[0], s[1], s[2], s[3])
                    if d < s[4] + own_margin:
                        return "own deck " + s[6]
        for b in self.boxes:
            if b[5] in ignore:
                continue
            if self.in_box(x, z, b):
                return b[5]
        for name, sx, sz in self.spots:
            if math.hypot(x - sx, z - sz) < 60:
                return "quest person " + name
        return None

    def trees_in(self, poly_test):
        return [t for t in self.trees if poly_test(t[0], t[1])], [r for r in self.rocks if poly_test(r[0], r[1])]
