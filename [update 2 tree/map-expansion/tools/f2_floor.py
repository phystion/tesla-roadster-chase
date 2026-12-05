# tools/f2_floor.py (contract F2): the offline floor model. Every chain of the road data laid as the road layers lay it
# (build/map/lib.lua L.sections: a section's right vector the mean of its two segments', mitred by 1 / max(0.5, r.rin);
# a closed chain's first / last section the joint; the deck between two sections two flat triangles, top = node Y +
# ROAD_TOP), plus the dump's own surfaces (slip pieces, the decks it holds, the bays' and stops' aprons). A vertical
# probe returns the highest surface top within a window of a reference height. Trims at a chain's ends and per-point
# widths are not in the road data: near a chain's end the model can show road where the place has none (said where it
# matters). Read only.
import math, collections
import numpy as np
import f2_geom as G

TOP = 0.4
CELL = 32.0


class Floor:
    def __init__(self, net, rows, extra_boxes=None):
        self.tris = []  # (ax, az, ay, bx, bz, by, cx, cz, cy, tag)
        self.boxes = []
        self.grid = collections.defaultdict(list)
        self.bgrid = collections.defaultdict(list)
        N = {k: np.array(v, dtype=float) for k, v in net["nodes"].items()}
        ew = {}
        for e in net["edges"]:
            ew[(e["a"], e["b"])] = e["width"]
            ew[(e["b"], e["a"])] = e["width"]
        for ch in net["chains"]:
            names = ch["nodes"]
            pts = [N[n] for n in names]
            closed = len(names) > 2 and names[0] == names[-1]
            if closed:
                pts = pts[:-1]
            n = len(pts)
            if n < 2:
                continue
            secs = []
            for i in range(n):
                prev = pts[i - 1] if (i > 0 or closed) else None
                nxt = pts[(i + 1) % n] if (i < n - 1 or closed) else None
                tin = G.unit(G.flat(pts[i] - prev)) if prev is not None else None
                tout = G.unit(G.flat(nxt - pts[i])) if nxt is not None else None
                t = (tin + tout) if (tin is not None and tout is not None) else (tin if tin is not None else tout)
                if np.linalg.norm(t) < 1e-4:
                    t = tout if tout is not None else tin
                t = G.unit(t)
                r = np.cross(t, [0, 1, 0])
                r = G.unit(r)
                m = 1.0
                if tin is not None and tout is not None:
                    rin = G.unit(np.cross(tin, [0, 1, 0]))
                    m = 1 / max(0.5, float(r @ rin))
                secs.append((pts[i], r, m))
            segs = n if closed else n - 1
            for i in range(segs):
                j = (i + 1) % n
                w = ew.get((names[i], names[i + 1]), ch["width"])
                c1, r1, m1 = secs[i]
                c2, r2, m2 = secs[j]
                h = w / 2
                a = c1 + r1 * (-h * m1)
                b = c1 + r1 * (h * m1)
                c = c2 + r2 * (-h * m2)
                d = c2 + r2 * (h * m2)
                for tri in ((a, b, d), (a, d, c)):
                    self._add_tri(tri, ch["name"])
        for r in rows:
            if r["k"] in ("slip", "deck") or (r["k"] == "bay" and r["n"] == "Apron"):
                self._add_box(G.Box(r))
        for b in extra_boxes or []:
            self._add_box(b)

    def _add_tri(self, tri, tag):
        (a, b, c) = tri
        rec = (a[0], a[2], a[1] + TOP, b[0], b[2], b[1] + TOP, c[0], c[2], c[1] + TOP, tag)
        k = len(self.tris)
        self.tris.append(rec)
        xs = (a[0], b[0], c[0])
        zs = (a[2], b[2], c[2])
        for cx in range(int(math.floor(min(xs) / CELL)), int(math.floor(max(xs) / CELL)) + 1):
            for cz in range(int(math.floor(min(zs) / CELL)), int(math.floor(max(zs) / CELL)) + 1):
                self.grid[(cx, cz)].append(k)

    def _add_box(self, b):
        k = len(self.boxes)
        self.boxes.append(b)
        fp = b.footprint()
        xs = [p[0] for p in fp]
        zs = [p[1] for p in fp]
        for cx in range(int(math.floor(min(xs) / CELL)), int(math.floor(max(xs) / CELL)) + 1):
            for cz in range(int(math.floor(min(zs) / CELL)), int(math.floor(max(zs) / CELL)) + 1):
                self.bgrid[(cx, cz)].append(k)

    def probe(self, x, z, yref, win=1.6, ribbons=True, boxes=True):
        """the highest surface top at (x, z) within yref - win .. yref + win (None: no floor there): (top, what)"""
        best = None
        key = (int(math.floor(x / CELL)), int(math.floor(z / CELL)))
        if ribbons:
            for k in self.grid.get(key, ()):
                ax, az, ay, bx, bz, by, cx, cz, cy, tag = self.tris[k]
                den = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
                if abs(den) < 1e-12:
                    continue
                l1 = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / den
                l2 = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / den
                l3 = 1 - l1 - l2
                if l1 < -1e-6 or l2 < -1e-6 or l3 < -1e-6:
                    continue
                y = l1 * ay + l2 * by + l3 * cy
                if abs(y - yref) <= win and (best is None or y > best[0]):
                    best = (y, "ribbon:" + tag)
        if boxes:
            for k in self.bgrid.get(key, ()):
                b = self.boxes[k]
                y = b.surface_y_at(x, z)
                if y is not None and abs(y - yref) <= win and (best is None or y > best[0]):
                    best = (y, "%s:%s/%s" % (b.k, b.f, b.n))
        return best
