r"""tools/z1c_ground.py (contract Z1c, 2026-11-23): BOWLINE's GROUND, the rules the layout's W.Z1c.groundAt follows (this is
their Python mirror, for the checks and the pictures; tools/z1c_check.py compares the two on Lune's dump of the layout).
In order, at a plan point (x, z):
  1. the near half of an ABUTMENT (3 deep from its face): Broadway's sidewalk's ground (the step from Broadway's level to
     Chandler's embankment falls in the abutment's middle, where a 4-stud voxel's edge stays inside it);
  2. on a new DECK its bed (its node line's height - 1.4); on a SIDEWALK piece its top - 1.0 (a bridge's walk is no ground:
     under it the street below); where several, the lowest; a thickened sidewalk's inner 3 studs are its lot's ground;
  3. in a LOT its terrace's level - 0.2, but within 3 of a walled edge the street's side (the wall's middle), within a
     bank's width of a banked edge eased from the street's to the lot's, across a banked terrace step eased, on THE
     MARKET's ramp the ramp's surface - 1.0;
  4. near a new street (within 40 of its middle line) its ground: its bed on the deck, its sidewalk's beyond; else none
     (W.height's own rule: the plain).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import add, sub, mul, dot, cross, length, unit, lerp, seg_dist, inside, in_quad  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
CELL = 64.0


def _tri_h(a, b, c, ha, hb, hc, p):
    """the height at p of the plane through three plan points with their heights (barycentric, extrapolated past an edge)"""
    det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(det) < 1e-9:
        return None
    wa = ((b[1] - c[1]) * (p[0] - c[0]) + (c[0] - b[0]) * (p[1] - c[1])) / det
    wb = ((c[1] - a[1]) * (p[0] - c[0]) + (a[0] - c[0]) * (p[1] - c[1])) / det
    return wa * ha + wb * hb + (1 - wa - wb) * hc, min(wa, wb, 1 - wa - wb)


def walk_top(q, h0, h1, p):
    """a sidewalk piece's top at plan point p, EXACTLY as 72_district_NH.lua's walkPiece3 lays it (kerb k0 k1, inner l1 l0):
    where its inner side runs parallel to the kerb (and, climbing, starts and ends within 0.5 of its kerb's ends), one box
    climbing along the kerb (level across) and a right-angled wedge at each end level at its end's height; else two
    triangles (k0 k1 l1) and (k0 l1 l0) through the corners' heights (h0 at k0 and l0, h1 at k1 and l1)"""
    k0, k1, l1, l0 = q

    def two():
        best = None
        for tri in (((k0, h0), (k1, h1), (l1, h1)), ((k0, h0), (l1, h1), (l0, h0))):
            r = _tri_h(tri[0][0], tri[1][0], tri[2][0], tri[0][1], tri[1][1], tri[2][1], p)
            if r is not None and (best is None or r[1] > best[1]):
                best = r
        return best[0] if best else (h0 + h1) / 2
    Lk = length(sub(k1, k0))
    if Lk < 0.1:
        r = _tri_h(k0, l1, l0, h0, h1, h0, p)
        return r[0] if r else (h0 + h1) / 2
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    if dot(sub(l0, k0), nrm) < 0:
        nrm = (-nrm[0], -nrm[1])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return two()
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    # (a climbing piece whose inner side's ends are 0.5+ along from its kerb's: two triangles)
    if abs(h1 - h0) >= 0.01 and (abs(u0) > 0.5 or abs(u1 - Lk) > 0.5):
        return two()
    a, b = max(0.0, u0), min(Lk, u1)
    if b - a <= 0.05:
        return two()
    u = dot(sub(p, k0), t)
    if u < a:
        return h0
    if u > b:
        return h1
    return h0 + (h1 - h0) * u / Lk


def walk_cap(q, h0, h1, uu):
    """the most a lot's ground may stand within 2.9 of a sidewalk's lot edge: 0.15 under that sidewalk's top at the edge's
    point (uu along l0 -> l1) and 2.5 in from it toward the kerb"""
    pe = lerp(q[3], q[2], uu)
    pk = lerp(q[0], q[1], uu)
    d = sub(pk, pe)
    L_ = length(d)
    pin = add(pe, mul(d, min(1.0, 2.5 / L_))) if L_ > 1e-6 else pe
    return min(walk_top(q, h0, h1, pe), walk_top(q, h0, h1, pin)) - 0.15


class Ground:
    def __init__(self, roads=None, blocks=None):
        R = roads or json.load(open(os.path.join(DATA, "z1c_roads.json")))
        B = blocks or json.load(open(os.path.join(DATA, "z1c_blocks.json")))
        self.R, self.B = R, B
        self.grid = {}
        sys.path.insert(0, HERE)
        from z1c_lib import deck as _deck
        # decks: each chord's quad, its two section centres and heights
        self.decks = []
        for ch in R["chains"]:
            p3 = [(p[0], p[1], p[2]) for p in ch["pts"]]
            _, secs, _ = _deck(p3, 1.0, ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))
            ws = ch.get("widths") or [ch["width"]] * len(p3)
            for i in range(len(secs) - 1):
                hw = max(ws[i], ws[i + 1]) / 2
                a, b = secs[i], secs[i + 1]

                def sp(s, off):
                    return (s[0][0] + s[1][0] * off * s[2], s[0][1] + s[1][1] * off * s[2])
                q = [sp(a, -hw), sp(a, hw), sp(b, hw), sp(b, -hw)]
                self._add({"t": "deck", "q": q, "c0": a[0], "c1": b[0], "y0": ch["pts"][i][1], "y1": ch["pts"][i + 1][1], "chain": ch["name"]}, q)
        # walks (not a bridge's)
        self.walks = []
        for i, w in enumerate(B["walks"]):
            if w.get("bridge"):
                continue
            q = w["q"]
            item = {"t": "walk", "q": q, "h0": w["h0"], "h1": w["h1"], "k0": q[0], "k1": q[1], "deep": w.get("deep"), "block": w["block"], "i": i}
            self._add(item, q)
        # lots
        self.blocks = {b["id"]: b for b in B["blocks"]}
        for b in B["blocks"]:
            self._add({"t": "lot", "b": b}, b["lot"])
        self.edges = B["edges"]
        self.abuts = []
        for a in B["abutments"]:
            p0, p1 = a["a"], a["b"]
            n = a["n"]
            half = a["thick"] / 2
            q = [p0, p1, add(p1, mul(n, half)), add(p0, mul(n, half))]
            self._add({"t": "abut", "q": q, "y": a["bottom"] + 1.2}, q)
        self.ramp = B["ramp"]
        # UNDER THE BRIDGE: between its abutments' faces (the four corner blocks' lot corners) the ground is Broadway's
        # (its deck's bed, its walks' ground): the bridge's own deck is no ground there
        cn = B["corner"]
        self.under = [cn["-1,1"][2], cn["1,1"][2], cn["1,-1"][2], cn["-1,-1"][2]]
        self.over = "TC1e"
        # the district's streets' middle lines, for the fallback
        self.segs = []
        for ch in R["chains"]:
            P = ch["pts"]
            for i in range(len(P) - 1):
                s = {"t": "seg", "a": (P[i][0], P[i][2]), "b": (P[i + 1][0], P[i + 1][2]), "ya": P[i][1], "yb": P[i + 1][1], "half": ch["width"] / 2}
                self._add(s, [s["a"], s["b"]], pad=40)

    def _add(self, item, pts, pad=0.0):
        xs, zs = [p[0] for p in pts], [p[1] for p in pts]
        for gx in range(int(math.floor((min(xs) - pad) / CELL)), int(math.floor((max(xs) + pad) / CELL)) + 1):
            for gz in range(int(math.floor((min(zs) - pad) / CELL)), int(math.floor((max(zs) + pad) / CELL)) + 1):
                self.grid.setdefault((gx, gz), []).append(item)

    def lot_ground(self, b, p):
        t = b["axis"]
        u = dot(p, t)
        k = len(b["terraces"]) - 1
        for i, (a, c, L) in enumerate(b["terraces"]):
            if a <= u < c:
                k = i
                break
        L = b["terraces"][k][2]
        h = L - 0.2
        mat = b["ground"]
        # a banked step between two terraces: eased across it
        for cut in b["cuts"]:
            if cut["kind"] == "bank":
                d = u - cut["u"]
                if abs(d) < cut["w"] / 2:
                    s = (d + cut["w"] / 2) / cut["w"]
                    h = (cut["lo"] + (cut["hi"] - cut["lo"]) * s) - 0.2
        # THE MARKET's ramp
        R = self.ramp
        if b["id"] == R["block"]:
            v = dot(sub(p, R["start"]), R["dir"])
            w = abs(cross(R["dir"], sub(p, R["start"])))
            if -0.5 <= v <= R["len"] and w <= R["w"] / 2 + R["side"]:
                prof = R["profile"]
                for i in range(len(prof) - 1):
                    if prof[i][0] <= v <= prof[i + 1][0] or i == len(prof) - 2:
                        s = (v - prof[i][0]) / (prof[i + 1][0] - prof[i][0]) if prof[i + 1][0] > prof[i][0] else 0
                        s = min(1.0, max(0.0, s))
                        return prof[i][1] + (prof[i + 1][1] - prof[i][1]) * s - 1.0, "Pavement"
        # the lot's edge: within 3 of a wall the street's side, within a bank's width eased
        best = None
        for e in self.edges[b["id"]]:
            if e["kind"] not in ("wall", "bank"):
                continue
            d, s = seg_dist(p, e["a"], e["b"])
            yst = e["y0"] + (e["y1"] - e["y0"]) * s - 0.2
            if e["kind"] == "wall" and d < 3.0:
                if best is None or d < best[0]:
                    best = (d, yst)
            elif e["kind"] == "bank" and d < e["w"]:
                hh = yst + (h - yst) * (d / e["w"])
                if best is None or d < best[0]:
                    best = (d, hh)
        if best is not None:
            return best[1], mat
        return h, mat

    def at(self, x, z):
        p = (x, z)
        items = self.grid.get((int(math.floor(x / CELL)), int(math.floor(z / CELL))), [])
        for it in items:
            if it["t"] == "abut" and in_quad(it["q"], p, 0.0):
                return it["y"], "Pavement"
        low = None
        ub = in_quad(self.under, p, 0.0)
        for it in items:
            if it["t"] == "deck" and ub and it["chain"] == self.over:
                continue
            if it["t"] == "deck" and in_quad(it["q"], p, 0.0):
                a, b = it["c0"], it["c1"]
                d = sub(b, a)
                L2 = d[0] * d[0] + d[1] * d[1]
                s = max(0.0, min(1.0, dot(sub(p, a), d) / L2)) if L2 > 1e-9 else 0.0
                h = it["y0"] + (it["y1"] - it["y0"]) * s - 1.4
                if low is None or h < low[0]:
                    low = (h, "Ground")
            elif it["t"] == "walk" and inside(it["q"], p):
                top = walk_top(it["q"], it["h0"], it["h1"], p)
                h = top - 1.0
                if it["deep"]:
                    q = it["q"]
                    if seg_dist(p, q[3], q[2])[0] < 3.0:
                        b = self.blocks.get(it["block"])
                        if b:
                            h = min(h, self.lot_ground(b, p)[0])
                if low is None or h < low[0]:
                    low = (h, "Pavement")
        if low is not None:
            return low
        if ub:
            return -0.2, "Pavement"
        for it in items:
            if it["t"] == "lot" and inside(it["b"]["lot"], p):
                h, mat = self.lot_ground(it["b"], p)
                # (a voxel is 4 studs: a column within 2.9 of a sidewalk's lot edge reaches under the sidewalk; its ground
                # stays 0.15 under that sidewalk's top there, so a lot level with its sidewalk never meets the sidewalk's face)
                for w in items:
                    if w["t"] == "walk":
                        q = w["q"]
                        dd, uu = seg_dist(p, q[3], q[2])
                        if dd < 2.9:
                            h = min(h, walk_cap(q, w["h0"], w["h1"], uu))
                return h, mat
        best = None
        for it in items:
            if it["t"] == "seg":
                d, s = seg_dist(p, it["a"], it["b"])
                if d <= 40 and (best is None or d < best[0]):
                    best = (d, it["ya"] + (it["yb"] - it["ya"]) * s, it["half"])
        if best:
            return (best[1] - 1.4 if best[0] <= best[2] else best[1] - 0.2), "Pavement"
        return None


if __name__ == "__main__":
    G = Ground()
    import time
    t0 = time.time()
    n = 0
    for x in range(-14980, -12830, 40):
        for z in range(-2392, -320, 40):
            G.at(x, z)
            n += 1
    print("%d points in %.1f s" % (n, time.time() - t0))
