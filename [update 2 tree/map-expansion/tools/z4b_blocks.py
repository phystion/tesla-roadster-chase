"""tools/z4b_blocks.py (contract Z4b, 2026-11-23): EVERYTHING OF HIGHSTEP THAT IS NOT A ROAD, from the layout with its
roads (tools/z4b_layout_dump.luau of layouts/east_z4b.lua): the sidewalks, the terrace walls, the blocks and their uses,
the buildings (chalets made of parts, the lower town's catalogue buildings), Bell Square and its furniture, the pavings,
the trees and every crashable prop. Writes <out>/z4b_blocks.json: plain data for the checks and the pictures, and "lua":
the lines tools/z4b_layout.py puts into the block CONTRACT Z4b for 72_district_E.lua.

    python -I tools/z4b_blocks.py <east_z4b.json> <z4b_roads.json> <catalogue.json> <out dir>"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import z4b_design as D  # noqa: E402
from z4b_geom import (add, sub, mul, unit, dot, cross, length, lerp, smooth, cumlen, point_at, sections, sec_point, deck_quads,  # noqa: E402
                      quad_poly, rect_corners, sat_overlap, poly_min_dist, in_poly, seg_dist, poly_dist)
from z4b_walks import Band, clip, area, start_after, mouth, tangent  # noqa: E402

P = D.PREFIX
RNG = random.Random(72074)


# ---------------------------------------------------------------------------------------------------------------------
# THE LAYOUT AS DUMPED: chains (with the district's), the ground (sampled), the district's own data
# ---------------------------------------------------------------------------------------------------------------------
class Layout:
    def __init__(self, path):
        d = json.load(open(path))
        self.d = d
        self.chains = {c["name"]: c for c in d["chains"]}
        f = d["field"]
        self.box = f["box"]
        self.rows = f["rows"]
        self.mats = f["mats"]
        self.Z = d["z4b"]

    def height(self, x, z):
        """the layout's W.height (bilinear on the dump's 8-stud grid)"""
        b = self.box
        fx, fz = (x - b["x0"]) / b["step"], (z - b["z0"]) / b["step"]
        i0, k0 = int(math.floor(fx)), int(math.floor(fz))
        u, v = fx - i0, fz - k0
        nz, nx = len(self.rows), len(self.rows[0])
        i0, k0 = max(0, min(nx - 2, i0)), max(0, min(nz - 2, k0))
        h = lambda i, k: self.rows[k][i][0]
        return (h(i0, k0) * (1 - u) + h(i0 + 1, k0) * u) * (1 - v) + (h(i0, k0 + 1) * (1 - u) + h(i0 + 1, k0 + 1) * u) * v

    def gap(self, x, z):
        b = self.box
        i = int(round((x - b["x0"]) / b["step"]))
        k = int(round((z - b["z0"]) / b["step"]))
        if 0 <= k < len(self.rows) and 0 <= i < len(self.rows[0]):
            return self.rows[k][i][2]
        return 9999

    def pts2(self, name):
        return [(p[0], p[2]) for p in self.chains[name]["pts"]]

    def node_pt(self, name):
        for c in self.chains.values():
            if name in c["nodes"]:
                i = c["nodes"].index(name)
                return (c["pts"][i][0], c["pts"][i][2]), c["pts"][i][1]
        raise KeyError(name)


def chain_dir_at(pts, i):
    return tangent(pts, i)


# ---------------------------------------------------------------------------------------------------------------------
# 1. THE SIDEWALKS
# ---------------------------------------------------------------------------------------------------------------------
def sidewalks(LY):
    bands = []
    C = LY.chains
    jn = {j[0]: j for j in LY.Z["junctions"]}

    def jpt(name):
        return LY.node_pt(name)[0]

    def first_dir(chain, from_start=True):
        p = LY.pts2(chain)
        return unit(sub(p[1], p[0])) if from_start else unit(sub(p[-2], p[-1]))

    # -- the foot: west side (+1: right of travel southward), east side (-1)
    fpts = LY.pts2("Z4Foot")
    for side, z0, z1 in ((1, -1362.0, 1762.0), (-1, -1410.0, 1810.0)):
        b = Band("Z4Foot" + ("W" if side > 0 else "E"), fpts, 18, 12, side, 0.0)
        start_after(b, (16000, z0), (1, 0), (16000, z0 + 10))
        start_after(b, (16000, z1), (1, 0), (16000, z1 - 10))
        if side > 0:
            for zz, half in ((-985, 18), (200, 26), (1385, 18)):
                mouth(b, (16200, zz), (-1, 0), half)
            for nm, leg in (("JF1", "Z4LegMill"), ("JF2", "Z4LegDairy"), ("JF3", "Z4LegTannery"), ("JF4", "Z4LegBrewery")):
                mouth(b, jpt(P + nm), first_dir(leg), 18)
        else:
            for zz, half in ((-985, 18), (200, 26), (1385, 18)):
                mouth(b, (16200, zz), (1, 0), half)
            for nm, lk in (("JF1", "Z4LinkNa"), ("JF3", "Z4LinkSa")):
                mouth(b, jpt(P + nm), first_dir(lk), 14)
        bands.append(b)

    # -- the terraces between the streets over the ridge (both sides); their ends at the over streets' deck edges
    for k in (1, 2):
        for span, (za, zb) in (("a", (-985, 200)), ("b", (200, 1385))):
            nm = f"Z4T{k}{span}"
            pts = LY.pts2(nm)
            ha, hb = (26 if za == 200 else 18), (26 if zb == 200 else 18)
            for side in (1, -1):
                b = Band(nm + ("W" if side > 0 else "E"), pts, 18, 12, side, float(D.LEVELS[k]))
                start_after(b, (16000, za + ha), (1, 0), (16000, za + ha + 10))
                start_after(b, (16000, zb - hb), (1, 0), (16000, zb - hb - 10))
                if side < 0:
                    for s in (1, 2):
                        lane = f"Z4Lane{k}{span}{'n' if s == 1 else 's'}"
                        mouth(b, jpt(f"{P}JL{k}{span}{s}"), first_dir(lane), 12)
                elif k == 1:
                    lk = "Z4LinkNb" if span == "a" else "Z4LinkSb"
                    mouth(b, jpt(f"{P}JT{span}"), first_dir(lk), 14)
                bands.append(b)

    # -- the bends' straight terrace parts (both sides), from the outer over street's deck edge to the half circle
    for nm, zo, zend, south in (("Z4BendN", -985, D.END_Z["N"], False), ("Z4BendS", 1385, D.END_Z["S"], True)):
        pts = LY.pts2(nm)
        # the two straight parts: the points before the half circle and after it
        n1 = next(i for i, p in enumerate(pts) if abs(p[1] - zend) < 1e-6)
        n2 = max(i for i, p in enumerate(pts) if abs(p[1] - zend) < 1e-6)
        for part, sub_pts in (("1", pts[:n1 + 1]), ("2", pts[n2:])):
            for side in (1, -1):
                b = Band(f"{nm}{part}" + ("W" if side > 0 else "E"), sub_pts, 18, 12, side, float(D.LEVELS[1 if part == "1" else 2]))
                zedge = zo + (18 if south else -18)
                start_after(b, (16000, zedge), (1, 0), (16000, zedge + (10 if south else -10)))
                start_after(b, (16000, zend), (1, 0), (16000, zend + (-10 if south else 10)))
                bands.append(b)

    # -- the lanes (both sides, 8 wide), from their terrace's sidewalk's outer edge at both ends
    for k in (1, 2):
        for span in ("a", "b"):
            a = LY.pts2(f"Z4Lane{k}{span}n")
            bb = LY.pts2(f"Z4Lane{k}{span}s")
            pts = a + list(reversed(bb))[1:]
            tn = f"Z4T{k}{span}"
            tp = LY.pts2(tn)
            for side in (1, -1):
                b = Band(f"Z4Lane{k}{span}" + ("R" if side > 0 else "L"), pts, 12, 8, side, float(D.LEVELS[k]))
                for s, J in ((1, pts[0]), (2, pts[-1])):
                    i = min(range(len(tp)), key=lambda q: length(sub(tp[q], J)))
                    t = tangent(tp, i)
                    n = (t[1], -t[0])
                    if dot(n, sub(pts[1] if s == 1 else pts[-2], J)) < 0:
                        n = (-n[0], -n[1])
                    line_p = add(J, mul(n, 30.3))
                    start_after(b, line_p, t, add(line_p, mul(n, 5)))
                bands.append(b)

    # -- the lower town's streets (both sides): from the foot's west sidewalk's outer edge to avenue 2's (x 15,790)
    for leg in ("Z4LegMill", "Z4LegDairy", "Z4LegTannery", "Z4LegBrewery"):
        pts = LY.pts2(leg)
        J = pts[0]
        fp = LY.pts2("Z4Foot")
        i = min(range(len(fp)), key=lambda q: length(sub(fp[q], J)))
        t = tangent(fp, i)
        n = (t[1], -t[0])
        if dot(n, sub(pts[1], J)) < 0:
            n = (-n[0], -n[1])
        for side in (1, -1):
            b = Band(leg + ("R" if side > 0 else "L"), pts, 18, 12, side, 0.0)
            lp = add(J, mul(n, 30.3))
            start_after(b, lp, t, add(lp, mul(n, 5)))
            start_after(b, (15790, 0), (0, 1), (15800, 0))
            bands.append(b)

    # -- the crest road's west side (the crest shelf's chalets face it): ECrestN / ECrestS, x 17,270 .. 17,282
    for nm, z0, z1 in (("ECrestN", -967.0, 174.0), ("ECrestS", 226.0, 1367.0)):
        pts = LY.pts2(nm)
        b = Band(nm + "W", pts, 18, 12, 1, 90.0)
        start_after(b, (17000, z0), (1, 0), (17000, z0 + 10))
        start_after(b, (17000, z1), (1, 0), (17000, z1 - 10))
        bands.append(b)

    pieces = []
    for b in bands:
        for poly in b.pieces():
            pieces.append({"band": b.name, "poly": poly, "top": b.y + D.TOP + 0.4})
    return bands, pieces




# ---------------------------------------------------------------------------------------------------------------------
# 2. THE TERRACE WALLS: along each riser's polyline where its step is sharp (no gap near, between the bends), one stone
# box per stretch (16 thick, centred on the line: the ground's 8-wide step stands inside it), a pier at every joint and
# end (it covers the joint's mitre); top 0.8 over the upper shelf, foot 2.2 into the lower one
# ---------------------------------------------------------------------------------------------------------------------
WALL_T, PIER_T = 16.0, 19.0


def walls(LY, G):
    out, piers = [], []
    for r in (1, 2, 3):
        vv = G["verts"][str(r)] if isinstance(next(iter(G["verts"])), str) else G["verts"][r]
        gaps = G["gaps"][str(r)] if str(r) in G["gaps"] else G["gaps"][r]
        lo, hi = D.LEVELS[r - 1], D.LEVELS[r]
        # the walled stretches of z: outside every gap + its ease
        bad = sorted((g["z0"] - D.GAP_EASE, g["z1"] + D.GAP_EASE) for g in gaps)
        ok = []
        z = vv[0][1]
        zmax = vv[-1][1]
        for a, b in bad:
            if a > z:
                ok.append((z, min(a, zmax)))
            z = max(z, b)
        if z < zmax:
            ok.append((z, zmax))
        for za, zb in ok:
            if zb - za < 30:
                continue
            pts = []
            for k in range(len(vv) - 1):
                (xa, z0), (xb, z1) = vv[k], vv[k + 1]
                if z1 <= za or z0 >= zb:
                    continue
                a0, a1 = max(za, z0), min(zb, z1)
                pa = (xa + (xb - xa) * (a0 - z0) / (z1 - z0), a0)
                pb = (xa + (xb - xa) * (a1 - z0) / (z1 - z0), a1)
                if not pts:
                    pts.append(pa)
                pts.append(pb)
            for i in range(len(pts) - 1):
                out.append({"r": r, "a": pts[i], "b": pts[i + 1], "top": hi + D.SURF + 1.0, "bottom": lo + D.SURF - 2.2, "t": WALL_T})
            for i, p in enumerate(pts):
                t = unit(sub(pts[min(i + 1, len(pts) - 1)], pts[max(i - 1, 0)]))
                piers.append({"r": r, "p": p, "t": t, "top": hi + D.SURF + 1.8, "bottom": lo + D.SURF - 2.2, "s": PIER_T, "end": i in (0, len(pts) - 1)})
    return out, piers


def wall_poly(w):
    a, b = w["a"], w["b"]
    t = unit(sub(b, a))
    n = (-t[1], t[0])
    h = w["t"] / 2
    return [add(a, mul(n, h)), add(b, mul(n, h)), sub(b, mul(n, h)), sub(a, mul(n, h))]


def pier_poly(p):
    t = p["t"]
    n = (-t[1], t[0])
    h = p["s"] / 2
    c = p["p"]
    return [add(add(c, mul(t, h)), mul(n, h)), add(sub(c, mul(t, h)), mul(n, h)), sub(sub(c, mul(t, h)), mul(n, h)), sub(add(c, mul(t, h)), mul(n, h))]


# ---------------------------------------------------------------------------------------------------------------------
# AN INDEX OF POLYGONS (what a building, a paving or a prop must keep clear of)
# ---------------------------------------------------------------------------------------------------------------------
class Index:
    CELL = 48.0

    def __init__(self):
        self.cells = {}
        self.items = []

    def add(self, poly, kind, grow=0.0):
        xs, zs = [p[0] for p in poly], [p[1] for p in poly]
        it = (poly, kind, grow, (min(xs) - grow, max(xs) + grow, min(zs) - grow, max(zs) + grow))
        self.items.append(it)
        b = it[3]
        for gx in range(int(math.floor(b[0] / self.CELL)), int(math.floor(b[1] / self.CELL)) + 1):
            for gz in range(int(math.floor(b[2] / self.CELL)), int(math.floor(b[3] / self.CELL)) + 1):
                self.cells.setdefault((gx, gz), []).append(it)

    def hits(self, poly, margin=0.0, skip=(), bmargin=None):
        xs, zs = [p[0] for p in poly], [p[1] for p in poly]
        bx = (min(xs) - margin, max(xs) + margin, min(zs) - margin, max(zs) + margin)
        seen = set()
        for gx in range(int(math.floor(bx[0] / self.CELL)), int(math.floor(bx[1] / self.CELL)) + 1):
            for gz in range(int(math.floor(bx[2] / self.CELL)), int(math.floor(bx[3] / self.CELL)) + 1):
                for it in self.cells.get((gx, gz), ()):
                    if id(it) in seen:
                        continue
                    seen.add(id(it))
                    if it[1] in skip:
                        continue
                    b = it[3]
                    if b[1] < bx[0] or b[0] > bx[1] or b[3] < bx[2] or b[2] > bx[3]:
                        continue
                    m = (bmargin if (bmargin is not None and it[1] == "building") else margin) + it[2]
                    if sat_overlap(poly, it[0], m):
                        return it[1]
        return None


# ---------------------------------------------------------------------------------------------------------------------
# THE CHALET: what the builder makes of parts (72_district_E.lua "chalet"): a stone ground storey, one or two timber
# storeys over it, a gable roof of two wedges with its ridge running front to back (the gable faces the street, the
# alpine way) and 2.5 of eaves, a balcony across the gable front, a chimney; 10 .. 13 parts
# ---------------------------------------------------------------------------------------------------------------------
CHALET_SIZES = [  # w (along the street), d (deep), storeys of timber, weight
    (26, 30, 1, 3), (28, 34, 1, 3), (30, 32, 2, 2), (32, 36, 1, 2), (34, 38, 2, 2), (24, 28, 1, 2), (36, 40, 2, 1), (40, 36, 2, 1),
]


def pick_chalet(rng, maxw, maxd):
    opts = [c for c in CHALET_SIZES if c[0] <= maxw and c[1] <= maxd]
    if not opts:
        return None
    tot = sum(c[3] for c in opts)
    r = rng.uniform(0, tot)
    for c in opts:
        r -= c[3]
        if r <= 0:
            return c
    return opts[-1]


def chalet_height(c):
    w, d, st = c[0], c[1], c[2]
    return 11 + 10 * st + (w / 2 + 2.5) * 0.62


# ---------------------------------------------------------------------------------------------------------------------
# 3. FRONTAGES and the buildings along them
# ---------------------------------------------------------------------------------------------------------------------
def offset_poly(pts, d):
    return [sec_point(s, d) for s in sections(pts)]


class Placer:
    def __init__(self, LY, index, rng):
        self.LY, self.I, self.rng = LY, index, rng
        self.buildings = []
        self.n = 0

    def level_ok(self, poly, y, tol=0.7):
        """the ground under a footprint (and 3 round it) is the shelf's level (W.height within tol of y + SURF)"""
        c = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
        pts = list(poly) + [c] + [lerp(c, p, 1.15) for p in poly] + [lerp(poly[i], poly[(i + 1) % len(poly)], 0.5) for i in range(len(poly))]
        for p in pts:
            if abs(self.LY.height(p[0], p[1]) - (y + D.SURF)) > tol:
                return False
        return True

    def try_place(self, kind, cx, cz, fx, fz, w, d, y, block, gap=8.0, extra=None, check_level=True):
        u = (-fz, fx)  # along the street (its width)
        poly = rect_corners(cx, cz, u[0], u[1], w / 2, d / 2)
        hit = self.I.hits(poly, 0.0, bmargin=gap / 2)
        if hit:
            return None, hit
        if check_level and not self.level_ok(poly, y):
            return None, "slope"
        self.n += 1
        b = {"id": f"H{self.n:03d}", "kind": kind, "cx": round(cx, 2), "cz": round(cz, 2), "fx": round(fx, 5), "fz": round(fz, 5), "w": w, "d": d,
             "y": y, "block": block}
        if extra:
            b.update(extra)
        self.buildings.append(b)
        self.I.add(poly, "building", gap / 2)
        return b, None


def frontage_walk(pts, off, s0, s1, step=1.0):
    """points along the offset line `off` (signed: + right of travel) of a polyline, from arc s0 to s1 of the centre line,
    each with its inward normal (away from the street) and its tangent"""
    S = cumlen(pts)
    s = s0
    while s <= s1:
        p = point_at(pts, S, s)
        t = tangent_at_arc(pts, S, s)
        r = (-t[1], t[0])  # right of travel
        side = 1 if off > 0 else -1
        n_in = mul(r, side)
        q = add(p, mul(n_in, abs(off)))
        yield s, q, n_in, t
        s += step


def tangent_at_arc(pts, S, s):
    for i in range(1, len(pts)):
        if S[i] >= s:
            return unit(sub(pts[i], pts[i - 1]))
    return unit(sub(pts[-1], pts[-2]))


def row_along(PL, pts, off, s0, s1, y, block, kind="chalet", depth=(30, 44), gaps=(10, 26), cat=None, rng=None, maxd_fn=None):
    """buildings side by side along one street side: each front on the frontage line (off from the centre line), facing
    the street, its width along the street"""
    rng = rng or PL.rng
    S = cumlen(pts)
    s = s0 + 4
    placed = 0
    while s < s1 - 20:
        if kind == "chalet":
            maxd = depth[1] if not maxd_fn else maxd_fn(s)
            c = pick_chalet(rng, s1 - s, maxd)
            if not c:
                break
            w, d = c[0], c[1]
        else:
            c = cat(rng, s1 - s, depth[1] if not maxd_fn else maxd_fn(s))
            if not c:
                # (no design of the catalogue fits what is left: a part-built town house, two storeys, if one fits)
                c = pick_chalet(rng, s1 - s, depth[1] if not maxd_fn else maxd_fn(s))
                if not c:
                    break
                c = (c[0], c[1], 2, c[3])
                w, d = c[0], c[1]
                sm = s + w / 2
                p = point_at(pts, S, sm)
                t = tangent_at_arc(pts, S, sm)
                r = (-t[1], t[0])
                side = 1 if off > 0 else -1
                n_in = mul(r, side)
                front = mul(n_in, -1.0)
                centre = add(p, mul(n_in, abs(off) + d / 2))
                b, why = PL.try_place("chalet", centre[0], centre[1], front[0], front[1], w, d, y, block, extra={"storeys": 2, "h": round(chalet_height(c), 1), "town": True})
                if b:
                    placed += 1
                    s += w + rng.uniform(*gaps)
                else:
                    s += 6
                continue
            w, d = c["w"], c["d"]
        sm = s + w / 2
        p = point_at(pts, S, sm)
        t = tangent_at_arc(pts, S, sm)
        r = (-t[1], t[0])
        side = 1 if off > 0 else -1
        n_in = mul(r, side)
        front = mul(n_in, -1.0)  # the building looks at the street
        centre = add(p, mul(n_in, abs(off) + d / 2))
        extra = {"storeys": c[2], "h": round(chalet_height(c), 1)} if kind == "chalet" else {"model": c["model"], "scale": c["scale"], "h": c["h"]}
        b, why = PL.try_place(kind, centre[0], centre[1], front[0], front[1], w, d, y, block, extra=extra)
        if b:
            placed += 1
            s += w + rng.uniform(*gaps)
        else:
            s += 6
    return placed


# the lower town's catalogue (57_fill.lua's pack, the "summit" style's dress), at the lower town's scales
PACK = {
    "building_01": (143.874, 143.874, 117.0, 40), "building_02": (139.584, 139.584, 79.0, 11), "building_03": (183.912, 109.0, 79.03, 22),
    "building_04": (212.268, 133.914, 135.5, 35), "building_07": (119.0, 162.0, 179.03, 28), "building_09": (262.0, 142.0, 104.5, 33),
    "building_12": (242.018, 131.081, 104.5, 38),
}


PACK_MIN, PACK_MAX = 0.62, 0.70   # (the coordinator's rule of 2026-11-23: no Pack design under x0.62, doors 6.2+)


def pick_pack(rng, maxw, maxd):
    opts = []
    for name, (w, d, h, parts) in PACK.items():
        s = rng.uniform(PACK_MIN, PACK_MAX)
        if w * s <= maxw and d * s <= maxd and h * s <= 125:
            opts.append({"model": name, "scale": round(s, 3), "w": round(w * s, 2), "d": round(d * s, 2), "h": round(h * s, 1), "parts": parts})
    if not opts:
        return None
    return rng.choice(opts)


# ---------------------------------------------------------------------------------------------------------------------
# helpers on a street's line
# ---------------------------------------------------------------------------------------------------------------------
def s_at_z(pts, z):
    """the arc length along a polyline where it first reaches z (its points' z run one way)"""
    S = cumlen(pts)
    for i in range(1, len(pts)):
        a, b = pts[i - 1][1], pts[i][1]
        if (a - z) * (b - z) <= 0 and a != b:
            return S[i - 1] + (S[i] - S[i - 1]) * (z - a) / (b - a)
    return S[0] if abs(pts[0][1] - z) < abs(pts[-1][1] - z) else S[-1]


def s_at_x(pts, x):
    S = cumlen(pts)
    for i in range(1, len(pts)):
        a, b = pts[i - 1][0], pts[i][0]
        if (a - x) * (b - x) <= 0 and a != b:
            return S[i - 1] + (S[i] - S[i - 1]) * (x - a) / (b - a)
    return S[0] if abs(pts[0][0] - x) < abs(pts[-1][0] - x) else S[-1]


def frame_at(pts, s, off):
    """the point `off` off the line at arc s (+ right of travel), the inward normal (away from the line) and the tangent"""
    S = cumlen(pts)
    p = point_at(pts, S, s)
    t = tangent_at_arc(pts, S, s)
    r = (-t[1], t[0])
    side = 1 if off >= 0 else -1
    n = mul(r, side)
    return add(p, mul(n, abs(off))), n, t


def fan(poly):
    c = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
    return [(c, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly))]


# the seam's sidewalk strips that stay as they stand (avenue 2's east strip, the streets 1, 2, 5, 8, 9 that stay)
KEEP_WALKS = [(15778, 15790, -1362, 1762), (15790, 16170, -1362, -1350), (15790, 16170, -1015, -955), (15790, 16170, 160, 240),
              (15790, 16170, 1355, 1415), (15790, 16170, 1750, 1762)]


# ---------------------------------------------------------------------------------------------------------------------
# THE BLOCKS: id, kind, the frontages (street, side +1 right of travel / -1 left, from / to (z, or x for the lower town's
# east-west streets), what stands on it), neighbours (for the "no two alike" rule)
# ---------------------------------------------------------------------------------------------------------------------
def plan(LY, roads):
    rng = random.Random(72074)
    I = Index()
    PL = Placer(LY, I, rng)
    # what everything keeps clear of: every deck of the region near the district (8 for a building), every sidewalk,
    # the walls (3), the kept sidewalks of the seam (as they stand), Bram's spot (10)
    for name, c in LY.chains.items():
        pts = [(p[0], p[2]) for p in c["pts"]]
        xs = [p[0] for p in pts]
        if max(xs) < 15600 or min(xs) > 17500:
            continue
        quads, _ = deck_quads(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("widths"))
        for q in quads:
            I.add(quad_poly(q), "deck:" + name, 8.0)
    bands, walks = sidewalks(LY)
    walks = [w for w in walks if not w["band"].startswith("Z4Lane")]   # (lanes have none: chalets front them directly)
    for w in walks:
        I.add(w["poly"], "walk", 1.0)
    # the seam's sidewalks that stay (avenue 2's east strip, the streets 1, 2, 5, 8, 9 that stay): as they stand
    for (x0, x1, z0, z1) in KEEP_WALKS:
        I.add([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], "seamwalk", 1.0)
    G = LY.Z["ground"]
    WALLS, PIERS = walls(LY, roads["ground"])
    for wl in WALLS:
        I.add(wall_poly(wl), "wall", 3.0)
    for pr in PIERS:
        I.add(pier_poly(pr), "wall", 3.0)
    I.add(rect_corners(15784, 400, 0, 1, 7, 7), "bram", 3.0)
    I.add(rect_corners(18424, -400, 0, 1, 7, 7), "elke", 3.0)

    P2 = LY.pts2
    blocks, pavings, bays, trees, props, structs = [], [], [], [], [], []

    def B(bid, kind, note, nb=()):
        blocks.append({"id": bid, "kind": kind, "note": note, "nb": list(nb)})

    # ---- BELL SQUARE (on the lower terrace's uphill side, between its bow and Lantern Lane's straight run) ------------
    t1b = P2("Z4T1b")
    lane1b = P2("Z4Lane1bn") + list(reversed(P2("Z4Lane1bs")))[1:]
    lane_x = max(p[0] for p in lane1b)                 # the lane's straight run
    sq_z0, sq_z1 = 690.0, 900.0
    west = []
    for z in [sq_z0 + (sq_z1 - sq_z0) * k / 12 for k in range(13)]:
        s = s_at_z(t1b, z)
        q, n, t = frame_at(t1b, s, -30.0)              # (the terrace runs south: its east side is its left)
        west.append(q)
    east_x = lane_x - 12 - 5
    square = [(east_x, sq_z0)] + [(east_x, sq_z1)] + list(reversed(west))
    # (the polygon: the straight east edge, then the curved west edge back north)
    square = [(east_x, sq_z0), (east_x, sq_z1)] + [west[i] for i in range(len(west) - 1, -1, -1)]
    sq_poly = [(west[0][0], sq_z0)] + [(east_x, sq_z0), (east_x, sq_z1)] + [west[i] for i in range(len(west) - 1, -1, -1)]
    sq_poly = [p for p in square]
    pavings.append({"kind": "square", "top": 30 + D.TOP + 0.4, "tris": fan(sq_poly), "id": "BellSquare"})
    I.add(sq_poly, "square", 0.5)
    # the square's middle: its area centroid (the mean of its corners leans on the curved west edge's 13 points: the
    # fountain, its benches and the stalls stood on the terrace's sidewalk and deck: tools/z4b_builder_test.luau)
    _a2, _cx, _cz = 0.0, 0.0, 0.0
    for _i in range(len(sq_poly)):
        (_x0, _z0), (_x1, _z1) = sq_poly[_i], sq_poly[(_i + 1) % len(sq_poly)]
        _cr = _x0 * _z1 - _x1 * _z0
        _a2 += _cr
        _cx += (_x0 + _x1) * _cr
        _cz += (_z0 + _z1) * _cr
    cxs = _cx / (3 * _a2)
    czs = _cz / (3 * _a2)
    sq_top = 30 + D.TOP + 0.4
    SQ = {"poly": sq_poly, "c": (cxs, czs), "top": sq_top}
    # the fountain (a stone basin with an ice face, its column and the ibex on top: the column + ibex one crashable unit)
    structs.append({"kind": "fountain", "x": cxs - 8, "z": czs, "y": sq_top, "r": 12})
    # the bell tower at the square's back (east) edge, south part
    structs.append({"kind": "belltower", "x": east_x - 14, "z": sq_z1 - 40, "y": sq_top, "s": 15, "h": 74, "fx": -1, "fz": 0})
    trees.append({"kind": "Pine2", "x": east_x - 22, "z": sq_z0 + 32, "s": 0.62, "y": sq_top, "on": "paving", "note": "the square's big pine"})
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        bx, bz = cxs - 8 + 26 * math.cos(a), czs + 26 * math.sin(a)
        props.append({"kind": "bench", "x": bx, "z": bz, "fx": -math.cos(a), "fz": -math.sin(a), "y": sq_top})
    for (lx, lz) in ((west[0][0] + 14, sq_z0 + 12), (east_x - 8, sq_z0 + 10), (west[-1][0] + 14, sq_z1 - 12), (east_x - 8, sq_z1 - 10)):
        props.append({"kind": "lamp", "x": lx, "z": lz, "fx": cxs - lx, "fz": czs - lz, "y": sq_top})
    for k in range(4):
        props.append({"kind": "stall", "x": cxs - 40 + 22 * k, "z": sq_z0 + 26, "fx": 0, "fz": 1, "y": sq_top})
    for k in range(5):
        props.append({"kind": "planter", "x": east_x - 6, "z": sq_z0 + 70 + 18 * k, "s": 3.2, "y": sq_top})
    # the square's two flanking buildings: the town hall north of it, the inn south (a pair across the square)
    for (bid, kind, z, fz) in (("TownHall", "hall", sq_z0 - 30, 1), ("Inn", "inn", sq_z1 + 30, -1)):
        xs_ = min(p[0] for p in t1b if abs(p[1] - z) < 40)
        xt = None
        for i in range(1, len(t1b)):
            a, b2 = t1b[i - 1], t1b[i]
            if (a[1] - z) * (b2[1] - z) <= 0 and a[1] != b2[1]:
                xt = a[0] + (b2[0] - a[0]) * (z - a[1]) / (b2[1] - a[1])
        b, why = PL.try_place(kind, xt + 34 + 6 + 28, z, 0.0, float(fz), 56 if kind == "hall" else 50, 40, 30.0, "I1b",
                              extra={"storeys": 2, "h": 46 if kind == "hall" else 40, "court": "Bell Square"})
        if not b:
            print("  NOTE the square's", bid, "not placed:", why)
    B("I1b", "square", "Bell Square on the lower terrace: the fountain and its ibex, the bell tower, the big pine, benches, lamps, stalls; the town hall and the inn face each other across it", ["U1b", "D1b1", "D1b2", "I1a"])

    # ---- COURT GROUPS (U / L / pair round a paved court) -------------------------------------------------------------
    courts = []

    def court(bid, pts, off, s_mid, y, shape, cw=56.0, cd=52.0, cat=False):
        """a paved court on the frontage, opening to the street, buildings round it (U: back + two sides; L: back + one;
        pair: two sides)"""
        p0, n, t = frame_at(pts, s_mid, off)
        c = add(p0, mul(n, cd / 2))
        poly = rect_corners(c[0], c[1], t[0], t[1], cw / 2, cd / 2)
        if I.hits(poly, 0.0) or not PL.level_ok(poly, y):
            return False
        placed = []
        # the back one: behind the court, facing the street
        bw, bd = (52, 34) if not cat else (60, 44)
        cb = add(p0, mul(n, cd + bd / 2 + 3))
        parts = []
        if shape in ("U", "L"):
            parts.append(("back", cb, mul(n, -1.0), bw, bd))
        sw, sd = 34, 30
        for side in ((-1, 1) if shape in ("U", "pair") else (-1,)):
            cs = add(add(p0, mul(n, cd / 2)), mul(t, side * (cw / 2 + sd / 2 + 3)))
            parts.append(("side", cs, mul(t, -side), sw, sd))
        ok = []
        for role, cc, f, w, d in parts:
            if cat:
                c2 = pick_pack(rng, w + 36, d + 36)
                if not c2:
                    continue
                b, why = PL.try_place("pack", cc[0], cc[1], f[0], f[1], c2["w"], c2["d"], y, bid, extra={"model": c2["model"], "scale": c2["scale"], "h": c2["h"], "court": bid + " court"})
            else:
                b, why = PL.try_place("chalet", cc[0], cc[1], f[0], f[1], w, d, y, bid, extra={"storeys": 2 if role == "back" else 1, "h": round(chalet_height((w, d, 2 if role == "back" else 1)), 1), "court": bid + " court"})
            if b:
                ok.append(b)
        need = {"U": 3, "L": 2, "pair": 2}[shape]
        if len(ok) < need:
            for b in ok:
                PL.buildings.remove(b)
            return False
        I.add(poly, "court", 0.5)
        pavings.append({"kind": "court", "top": y + D.TOP + 0.2, "box": {"c": c, "u": t, "hw": cw / 2, "hd": cd / 2}, "id": bid + " court"})
        courts.append({"block": bid, "shape": shape, "c": c, "buildings": [b["id"] for b in ok]})
        # a pine or two and crates in the court's corners
        trees.append({"kind": "Pine1", "x": c[0] + t[0] * (cw / 2 - 7) + n[0] * (cd / 2 - 7), "z": c[1] + t[1] * (cw / 2 - 7) + n[1] * (cd / 2 - 7), "s": 0.32, "y": y + D.TOP + 0.2, "on": "paving"})
        props.append({"kind": "crate", "x": c[0] - t[0] * (cw / 2 - 5) + n[0] * (cd / 2 - 5), "z": c[1] - t[1] * (cw / 2 - 5) + n[1] * (cd / 2 - 5), "s": 4, "y": y + D.TOP + 0.2})
        return True

    def try_court(bid, pts, off, s_lo, s_hi, y, shape, **kw):
        mid = (s_lo + s_hi) / 2
        for d in (0, 20, -20, 40, -40, 60, -60, 90, -90, 120, -120):
            if s_lo + 40 < mid + d < s_hi - 40 and court(bid, pts, off, mid + d, y, shape, **kw):
                return True
        print(f"  NOTE no room for the {shape} court of {bid}")
        return False

    # ---- CAR PARKS, GARDENS, YARDS, LOOKOUTS, GROVES ------------------------------------------------------------------
    def carpark(bid, pts, off, s_mid, y, cw=96.0, cd=46.0):
        p0, n, t = frame_at(pts, s_mid, off)
        c = add(p0, mul(n, cd / 2))
        poly = rect_corners(c[0], c[1], t[0], t[1], cw / 2, cd / 2)
        if I.hits(poly, 0.0) or not PL.level_ok(poly, y):
            return False
        I.add(poly, "carpark", 0.5)
        pavings.append({"kind": "carpark", "top": y + D.TOP + 0.2, "box": {"c": c, "u": t, "hw": cw / 2, "hd": cd / 2}, "id": bid + " car park"})
        k = int((cw - 4) // 11)
        for i in range(k + 1):
            a = -cw / 2 + 2 + i * 11
            p1 = add(add(c, mul(t, a)), mul(n, -cd / 2 + 4))
            p2 = add(p1, mul(n, 19))
            bays.append((p1, p2, y + D.TOP + 0.2))
        return True

    def try_feature(fn, bid, pts, off, s_lo, s_hi, y, **kw):
        mid = (s_lo + s_hi) / 2
        for d in (0, 25, -25, 50, -50, 80, -80, 120, -120):
            if s_lo + 30 < mid + d < s_hi - 30 and fn(bid, pts, off, mid + d, y, **kw):
                return True
        print(f"  NOTE no room for the {fn.__name__} of {bid}")
        return False

    def garden(bid, pts, off, s_mid, y, cw=70.0, cd=50.0):
        p0, n, t = frame_at(pts, s_mid, off + (6 if off > 0 else -6))
        c = add(p0, mul(n, cd / 2))
        poly = rect_corners(c[0], c[1], t[0], t[1], cw / 2, cd / 2)
        if I.hits(poly, 0.0) or not PL.level_ok(poly, y):
            return False
        I.add(poly, "garden", 0.5)
        corners = rect_corners(c[0], c[1], t[0], t[1], cw / 2, cd / 2)
        # a fence round it (each panel crashable), a gate on the street side
        for i in range(4):
            a, b = corners[i], corners[(i + 1) % 4]
            props.append({"kind": "fence", "a": a, "b": b, "h": 3.2, "y": y, "gate": i == 2})
        for k in range(rng.randint(3, 5)):
            ua, va = rng.uniform(-cw / 2 + 8, cw / 2 - 8), rng.uniform(-cd / 2 + 8, cd / 2 - 8)
            trees.append({"kind": rng.choice(["Pine1", "Pine2"]), "x": c[0] + t[0] * ua + n[0] * va, "z": c[1] + t[1] * ua + n[1] * va, "s": rng.uniform(0.3, 0.42), "y": y,
                          "on": "ground"})
        props.append({"kind": "bench", "x": c[0] + n[0] * (cd / 2 - 6), "z": c[1] + n[1] * (cd / 2 - 6), "fx": -n[0], "fz": -n[1], "y": y, "on": "ground"})
        return True

    def yard(bid, pts, off, s_mid, y, cw=80.0, cd=60.0):
        p0, n, t = frame_at(pts, s_mid, off)
        c = add(p0, mul(n, cd / 2))
        poly = rect_corners(c[0], c[1], t[0], t[1], cw / 2, cd / 2)
        if I.hits(poly, 0.0) or not PL.level_ok(poly, y):
            return False
        I.add(poly, "yard", 0.5)
        pavings.append({"kind": "yard", "top": y + D.TOP + 0.2, "box": {"c": c, "u": t, "hw": cw / 2, "hd": cd / 2}, "id": bid + " yard"})
        # a barn at the yard's back, woodpiles and crates in front of it
        cb = add(c, mul(n, cd / 2 + 22))
        b, why = PL.try_place("barn", cb[0], cb[1], -n[0], -n[1], 46, 36, y, bid, extra={"h": 34})
        for k in range(6):
            q = add(add(c, mul(t, -cw / 2 + 10 + k * (cw - 20) / 5)), mul(n, rng.uniform(-8, 12)))   # (all six on the yard's paving)
            props.append({"kind": "woodpile" if k % 2 == 0 else "crate", "x": q[0], "z": q[1], "s": rng.uniform(3.4, 5.2), "y": y + D.TOP + 0.2, "turn": rng.uniform(0, 1.5)})
        return True

    def lookout(bid, pts, off, s_lo, s_hi, y):
        """the downhill strip's edge (the wall's top): a fence along it, benches looking out, pines"""
        S = cumlen(pts)
        s = s_lo + 20
        n_b = 0
        while s < s_hi - 20:
            q, n, t = frame_at(pts, s, off)
            far = add(q, mul(n, 44))
            if not I.hits(rect_corners(far[0], far[1], t[0], t[1], 6, 4), 0.5) and PL.level_ok(rect_corners(far[0], far[1], t[0], t[1], 6, 4), y):
                props.append({"kind": "bench", "x": far[0], "z": far[1], "fx": n[0], "fz": n[1], "y": y, "on": "ground"})
                I.add(rect_corners(far[0], far[1], t[0], t[1], 6, 4), "prop", 1.0)
                n_b += 1
                if n_b % 2 == 0:
                    tq = add(far, mul(t, 14))
                    trees.append({"kind": "Pine1", "x": tq[0], "z": tq[1], "s": 0.34, "y": y, "on": "ground"})
            s += 46
        return n_b

    def grove(bid, pts, off, s_lo, s_hi, y, depth=40.0, every=26.0):
        s = s_lo + 10
        n_t = 0
        while s < s_hi - 10:
            q, n, t = frame_at(pts, s + rng.uniform(-6, 6), off + rng.uniform(6, depth))
            if not I.hits(rect_corners(q[0], q[1], 1, 0, 4, 4), 1.0) and abs(LY.height(q[0], q[1]) - (y + D.SURF)) < 0.8:
                trees.append({"kind": rng.choice(["Pine1", "Pine2"]), "x": q[0], "z": q[1], "s": rng.uniform(0.3, 0.45), "y": y, "on": "ground"})
                I.add(rect_corners(q[0], q[1], 1, 0, 3, 3), "tree", 2)
                n_t += 1
            s += every
        return n_t

    # ---- THE STREETS' LINES ----------------------------------------------------------------------------------------------
    foot = P2("Z4Foot")
    T = {k: P2(k) for k in ("Z4T1a", "Z4T1b", "Z4T2a", "Z4T2b")}
    bendN, bendS = P2("Z4BendN"), P2("Z4BendS")
    zN, zS = D.END_Z["N"], D.END_Z["S"]
    iN1 = next(i for i, p in enumerate(bendN) if abs(p[1] - zN) < 1e-6)
    iN2 = max(i for i, p in enumerate(bendN) if abs(p[1] - zN) < 1e-6)
    iS1 = next(i for i, p in enumerate(bendS) if abs(p[1] - zS) < 1e-6)
    iS2 = max(i for i, p in enumerate(bendS) if abs(p[1] - zS) < 1e-6)
    N1, N2 = bendN[:iN1 + 1], bendN[iN2:]          # T1's part north of O1 (runs north), T2's part (runs south)
    S1, S2 = bendS[:iS1 + 1], bendS[iS2:]          # T1's part south of O3 (runs south), T2's (runs north)
    lanes = {}
    for k in (1, 2):
        for span in ("a", "b"):
            lanes[(k, span)] = P2(f"Z4Lane{k}{span}n") + list(reversed(P2(f"Z4Lane{k}{span}s")))[1:]
    crestN, crestS = P2("ECrestN"), P2("ECrestS")

    def zrange(pts, z0, z1):
        a, b = s_at_z(pts, z0), s_at_z(pts, z1)
        return min(a, b), max(a, b)

    # the order: the special things first (the square stands), then courts, car parks, yards, gardens, then the rows

    # SHELF 0 (Foot Road's east side; the terrace walls behind)
    fl = cumlen(foot)[-1]
    E0 = -34.0   # (the foot runs south: its east side is its left)
    try_court("S0a", foot, E0, *zrange(foot, -940, -470), 0.0, "U")
    try_feature(garden, "S0b", foot, E0, *zrange(foot, -300, 120), 0.0, cw=90, cd=60)
    try_feature(yard, "S0d", foot, E0, *zrange(foot, 900, 1300), 0.0)
    try_feature(carpark, "S0s", foot, E0, *zrange(foot, 1440, 1760), 0.0)
    B("S0n", "row", "chalets along Foot Road north of the North Stair", ["C1", "D1n", "S0a"])
    B("S0a", "court", "a U of chalets round a court on Foot Road", ["C2", "D1a1", "S0n", "S0b"])
    B("S0b", "garden", "a fenced garden of pines between chalets", ["C3", "C4", "D1a2", "S0a", "S0c"])
    B("S0c", "row", "chalets along Foot Road south of the Grand Stair", ["C5", "D1b1", "S0b", "S0d"])
    B("S0d", "yard", "a woodyard with its barn", ["C6", "C7", "D1b2", "S0c", "S0s"])
    B("S0s", "carpark", "the foot's car park by the South Stair", ["C8", "D1s", "S0d"])

    # SHELF 1 downhill (the lower terrace's west side, its back on the wall over the foot)
    W1 = 34.0
    lookout("D1a2", T["Z4T1a"], W1, *zrange(T["Z4T1a"], -330, 150), 30.0)
    try_feature(carpark, "D1b2", T["Z4T1b"], W1, *zrange(T["Z4T1b"], 860, 1330), 30.0, cw=110, cd=34)
    B("D1n", "row", "chalets on the lower terrace north of the North Stair, their backs on the wall", ["S0n", "N1e", "D1a1"])
    B("D1a1", "row", "chalets on the lower terrace's downhill side", ["S0a", "I1a", "D1n", "D1a2"])
    B("D1a2", "lookout", "the lower terrace's lookout: benches over the wall, looking west over the town", ["S0b", "I1a", "D1a1", "D1b1"])
    B("D1b1", "row", "chalets on the lower terrace's downhill side", ["S0c", "I1b", "D1a2", "D1b2"])
    B("D1b2", "carpark", "parking along the lower terrace above the woodyard", ["S0d", "I1b", "D1b1", "D1s"])
    B("D1s", "row", "chalets on the lower terrace south of the South Stair", ["S0s", "S1e", "D1b2"])

    # SHELF 1 inner (between the lower terrace and its lane) and outer (between the lane and the upper wall)
    L1a, L1b = lanes[(1, "a")], lanes[(1, "b")]
    try_court("U1a", L1a, -21.0, *(lambda a, b: (min(a, b), max(a, b)))(s_at_z(L1a, -700), s_at_z(L1a, -250)), 30.0, "U")
    try_feature(garden, "U1b", L1b, -21.0, *(lambda a, b: (min(a, b), max(a, b)))(s_at_z(L1b, 380), s_at_z(L1b, 1200)), 30.0, cw=84, cd=38)
    B("I1a", "row", "chalets facing the lower terrace, Sledge Lane behind", ["D1a1", "D1a2", "U1a", "I2a"])
    B("U1a", "court", "a U of chalets round a court on Sledge Lane", ["I1a", "D2a", "N1e"])
    B("U1b", "garden", "chalets on Lantern Lane with a big fenced garden", ["I1b", "D2b", "S1e"])
    B("N1e", "row", "chalets on the lower terrace's uphill side north of the North Stair", ["D1n", "U1a", "D2n"])
    B("S1e", "carpark", "a car park on the lower terrace's uphill side south of the South Stair", ["D1s", "U1b", "D2s"])

    # SHELF 2
    W2 = 34.0
    L2a, L2b = lanes[(2, "a")], lanes[(2, "b")]
    lookout("D2b", T["Z4T2b"], W2, *zrange(T["Z4T2b"], 300, 1300), 60.0)
    try_court("U2b", L2b, -21.0, *(lambda a, b: (min(a, b), max(a, b)))(s_at_z(L2b, 450), s_at_z(L2b, 1150)), 60.0, "U")
    try_feature(garden, "U2a", L2a, -21.0, *(lambda a, b: (min(a, b), max(a, b)))(s_at_z(L2a, -800), s_at_z(L2a, 0)), 60.0, cw=90, cd=56)
    B("D2n", "row", "chalets on the upper terrace's downhill side north of the North Stair", ["N1e", "D2a", "N2e"])
    B("D2a", "row", "chalets on the upper terrace's downhill side", ["U1a", "I2a", "D2n", "D2b"])
    B("D2b", "lookout", "the upper terrace's lookout over the lower terraces", ["U1b", "I2b", "D2a", "D2s"])
    B("D2s", "grove", "a stand of pines on the upper terrace south of the South Stair", ["S1e", "S2e", "D2b"])
    B("I2a", "row", "chalets facing the upper terrace, Larch Lane behind", ["D2a", "U2a", "I1a"])
    B("I2b", "row", "chalets facing the upper terrace, Woodpile Lane behind", ["D2b", "U2b"])
    B("U2a", "garden", "chalets on Larch Lane with a fenced garden", ["I2a", "R3a"])
    B("U2b", "court", "a U of chalets round a court on Woodpile Lane", ["I2b", "R3b"])
    B("N2e", "yard", "a woodyard on the upper terrace north of the North Stair", ["D2n", "R3n"])
    B("S2e", "row", "chalets on the upper terrace south of the South Stair", ["D2s", "R3s"])
    try_feature(yard, "N2e", N2, -34.0, *(lambda a, b: (min(a, b), max(a, b)))(s_at_z(N2, -1290), s_at_z(N2, -1020)), 60.0, cw=70, cd=50)

    # SHELF 3 (the crest road's west side)
    try_court("R3b", crestS, 34.0, *zrange(crestS, 300, 1300), 90.0, "L")
    B("R3n", "grove", "pines on the crest north of the crest road", ["N2e", "R3a"])
    B("R3a", "row", "chalets on the crest road, the upper terrace's wall below", ["U2a", "R3n", "R3b"])
    B("R3b", "court", "an L of chalets round a court on the crest road", ["U2b", "R3a", "R3s"])
    B("R3s", "grove", "pines on the crest south of the crest road", ["S2e", "R3b"])

    # THE LOWER TOWN (the grid's east column: catalogue buildings)
    av2 = [(15760.0, -1380.0), (15760.0, 1780.0)]
    st = {z: [(15760.0, float(z)), (16200.0, float(z))] for z in (-1380, -985, 200, 1385, 1780)}
    legs = {k: P2(k) for k in ("Z4LegMill", "Z4LegDairy", "Z4LegTannery", "Z4LegBrewery")}
    try_court("C1", av2, -34.0, 40.0, 330.0, 0.0, "U", cw=70, cd=60)
    try_court("C6", legs["Z4LegTannery"], -34.0, 60.0, cumlen(legs["Z4LegTannery"])[-1] - 60.0, 0.0, "pair", cw=60, cd=56)
    try_feature(carpark, "C2", foot, 34.0, *zrange(foot, -940, -470), 0.0, cw=100, cd=50)
    try_feature(carpark, "C7", foot, 34.0, *zrange(foot, 1100, 1340), 0.0, cw=90, cd=46)
    try_feature(garden, "C3", legs["Z4LegMill"], -34.0, 80.0, cumlen(legs["Z4LegMill"])[-1] - 80.0, 0.0, cw=80, cd=46)
    try_feature(yard, "C8", st[1780], -34.0 if False else -34.0, 60.0, 380.0, 0.0, cw=90, cd=56)
    # the market: stalls on the boulevard's south side in front of a hall
    for k in range(4):
        props.append({"kind": "stall", "x": 15880 + 26 * k, "z": 258, "fx": 0, "fz": -1, "y": 0.8, "on": "ground"})
        I.add(rect_corners(15880 + 26 * k, 256.8, 1, 0, 6.5, 5.5), "prop", 1.0)
    B("C1", "court", "a U of the lower town's town houses round a court", ["C2", "S0n"])
    B("C2", "carpark", "the lower town's car park on Foot Road", ["C1", "C3", "S0a"])
    B("C3", "garden", "a small park in the lens between Mill Row and Dairy Row", ["C2", "C4", "S0b"])
    B("C4", "carpark", "the lower town's buildings between Dairy Row and the boulevard round a car park behind them", ["C3", "C5", "S0b", "S0c"])
    B("C5", "market", "the market on the boulevard: stalls before the lower town's buildings", ["C4", "C6", "S0c"])
    B("C6", "court", "a pair of town houses round a court on Tannery Row", ["C5", "C7", "S0d"])
    B("C7", "carpark", "a car park on Foot Road", ["C6", "C8", "S0d"])
    B("C8", "yard", "a lumber yard and its barn by street 9", ["C7", "S0s"])

    # ---- THE ROWS (everything left along every frontage) -----------------------------------------------------------------
    rows = []
    def row(pts, off, s0, s1, y, bid, **kw):
        n = row_along(PL, pts, off, s0, s1, y, bid, **kw)
        rows.append((bid, n))
    fl = cumlen(foot)[-1]
    row(foot, E0, 0, fl, 0.0, "S0", depth=(30, 44))
    for nm in ("Z4T1a", "Z4T1b"):
        L = cumlen(T[nm])[-1]
        row(T[nm], W1, 0, L, 30.0, "D1", depth=(30, 42))
        row(T[nm], -34.0, 0, L, 30.0, "I1", depth=(30, 40))
    for nm in ("Z4T2a", "Z4T2b"):
        L = cumlen(T[nm])[-1]
        row(T[nm], W2, 0, L, 60.0, "D2", depth=(30, 42))
        row(T[nm], -34.0, 0, L, 60.0, "I2", depth=(30, 40))
    # the bends' terrace parts (both sides)
    for pts, y, tag in ((N1, 30.0, "N1"), (N2, 60.0, "N2"), (S1, 30.0, "S1"), (S2, 60.0, "S2")):
        L = cumlen(pts)[-1]
        row(pts, 34.0, 0, L - 20, y, tag + "w", depth=(30, 42))
        row(pts, -34.0, 0, L - 20, y, tag + "e", depth=(30, 42))
    # the lanes' uphill sides (front yards of 7: no sidewalk)
    for (k, span), pts in lanes.items():
        L = cumlen(pts)[-1]
        row(pts, -21.0, 40, L - 40, float(D.LEVELS[k]), f"U{k}{span}", depth=(30, 40))
    # the crest road's west side
    for pts in (crestN, crestS):
        row(pts, 34.0, 0, cumlen(pts)[-1], 90.0, "R3", depth=(30, 44))
    # the lower town
    for pts, off, bid in ((av2, -34.0, "C"), (foot, 34.0, "C")):
        row(pts, off, 0, cumlen(pts)[-1], 0.0, bid, kind="pack", cat=pick_pack, depth=(60, 110), gaps=(14, 30))
    for z, pts in st.items():
        L = cumlen(pts)[-1]
        if z != -1380:
            row(pts, -34.0, 0, L, 0.0, "C", kind="pack", cat=pick_pack, depth=(60, 110), gaps=(14, 30))
        if z != 1780:
            row(pts, 34.0, 0, L, 0.0, "C", kind="pack", cat=pick_pack, depth=(60, 110), gaps=(14, 30))
    for nm, pts in legs.items():
        L = cumlen(pts)[-1]
        row(pts, 34.0, 0, L, 0.0, "C", kind="pack", cat=pick_pack, depth=(60, 100), gaps=(14, 30))
        row(pts, -34.0, 0, L, 0.0, "C", kind="pack", cat=pick_pack, depth=(60, 100), gaps=(14, 30))

    # ---- THE LOWER TOWN'S BIG BLOCK between Dairy Row and the boulevard: a car park in its middle, behind its buildings
    # (placed after the rows: the largest box that fits, square to the grid, as near the block's middle as it can)
    def interior_carpark(bid, c0, sizes, y=0.0):
        for (cw, cd) in sizes:
            for (ux, uz) in ((1.0, 0.0), (0.0, 1.0)):
                for dx in (0, 16, -16, 32, -32, 48, -48, 64, -64):
                    for dz in (0, 16, -16, 32, -32, 48, -48):
                        c = (c0[0] + dx, c0[1] + dz)
                        poly = rect_corners(c[0], c[1], ux, uz, cw / 2, cd / 2)
                        if I.hits(poly, 2.0, bmargin=3.0) or not PL.level_ok(poly, y):
                            continue
                        t, n = (ux, uz), (-uz, ux)
                        I.add(poly, "carpark", 0.5)
                        pavings.append({"kind": "carpark", "top": y + D.TOP + 0.2, "box": {"c": c, "u": t, "hw": cw / 2, "hd": cd / 2}, "id": bid + " car park"})
                        for i in range(int((cw - 4) // 11) + 1):
                            a = -cw / 2 + 2 + i * 11
                            p1 = add(add(c, mul(t, a)), mul(n, -cd / 2 + 4))
                            bays.append((p1, add(p1, mul(n, 19)), y + D.TOP + 0.2))
                        return (cw, cd, c)
        print(f"  NOTE no room for the car park inside {bid}")
        return None
    got = interior_carpark("C4", (15966.0, 13.0), [(130, 60), (110, 56), (96, 50), (80, 46), (66, 44)])
    if got:
        print(f"  C4's car park: {got[0]} x {got[1]} at ({got[2][0]:.0f}, {got[2][1]:.0f})")

    # ---- BACK GARDENS: the three deep shelves with no court, car park, yard or garden behind their chalet rows (Foot
    # Road's east shelf between the Grand Stair and the Bell Steps, the lower terrace's shelf inside each bend: blocks K11,
    # K16, K19 of tools/z4b_check.py I) get a fenced garden of pines with a bench in their back land, as near the block's
    # middle as one fits on level ground
    def back_garden(tag, c0, sizes=((96, 60), (84, 54), (72, 48), (60, 44), (50, 40)), reach=144):
        lv = min(D.LEVELS, key=lambda v: abs(LY.height(c0[0], c0[1]) - D.SURF - v))
        cands = sorted(((dx, dz) for dx in range(-reach, reach + 1, 12) for dz in range(-reach, reach + 1, 12)), key=lambda d: d[0] ** 2 + d[1] ** 2)
        for (cw, cd) in sizes:
            for (dx, dz) in cands:
                for (ux, uz) in ((0.0, 1.0), (1.0, 0.0)):
                    c = (c0[0] + dx, c0[1] + dz)
                    y = min(D.LEVELS, key=lambda v: abs(LY.height(c[0], c[1]) - D.SURF - v))
                    poly = rect_corners(c[0], c[1], ux, uz, cw / 2, cd / 2)
                    if I.hits(poly, 2.0, bmargin=4.0) or not PL.level_ok(poly, float(y)):
                        continue
                    I.add(poly, "garden", 0.5)
                    tt, n = (ux, uz), (-uz, ux)
                    corners = rect_corners(c[0], c[1], ux, uz, cw / 2, cd / 2)
                    for i in range(4):
                        a, b = corners[i], corners[(i + 1) % 4]
                        props.append({"kind": "fence", "a": a, "b": b, "h": 3.2, "y": float(y), "gate": i == 0})
                    for k in range(rng.randint(4, 6)):
                        ua, va = rng.uniform(-cw / 2 + 9, cw / 2 - 9), rng.uniform(-cd / 2 + 9, cd / 2 - 9)
                        trees.append({"kind": rng.choice(["Pine1", "Pine2"]), "x": c[0] + tt[0] * ua + n[0] * va, "z": c[1] + tt[1] * ua + n[1] * va,
                                      "s": rng.uniform(0.3, 0.42), "y": float(y), "on": "ground"})
                    props.append({"kind": "bench", "x": c[0] + n[0] * (cd / 2 - 6), "z": c[1] + n[1] * (cd / 2 - 6), "fx": -n[0], "fz": -n[1], "y": float(y), "on": "ground"})
                    print(f"  {tag}'s back garden: {cw} x {cd} at ({c[0]:.0f}, {c[1]:.0f}), level {y}")
                    return True
        print(f"  NOTE no room for {tag}'s back garden")
        return False
    back_garden("the foot's shelf by the Bell Steps", (16343.0, 463.0))
    back_garden("the North Bend's lower shelf", (16721.0, -1213.0))
    back_garden("the South Bend's lower shelf", (16721.0, 1567.0))

    # ---- GROVES and the corridors' banks (pines where nothing stands) ---------------------------------------------------
    grove("R3n", N2, 34.0 + 60, 0, cumlen(N2)[-1], 90.0, depth=60)
    grove("D2s", S2, 34.0, 0, cumlen(S2)[-1], 60.0, depth=40)

    # ---- PINES over the rest: the back gardens against the walls, the corridors' banks where the streets over the ridge
    # and the switchbacks climb, the bends' insides; never on a deck (8), a sidewalk, a paving, a building or a wall (3);
    # on slopes of 70 % at most (they stand on the ground the build writes: W.height)
    poly = [(roads["ground"]["poly"][i], roads["ground"]["poly"][i + 1]) for i in range(0, len(roads["ground"]["poly"]), 2)] if isinstance(roads["ground"]["poly"][0], (int, float)) else [tuple(p) for p in roads["ground"]["poly"]]
    prng = random.Random(7212)
    scattered = 0
    for gx in range(15770, 17300, 34):
        for gz in range(-1600, 1920, 34):
            x, z = gx + prng.uniform(-12, 12), gz + prng.uniform(-12, 12)
            if not in_poly(poly, (x, z)):
                continue
            if x < 16200 and prng.random() > 0.25:      # (the lower town: few)
                continue
            if prng.random() > 0.16:
                continue
            h = LY.height(x, z)
            sl = max(abs(LY.height(x + 4, z) - LY.height(x - 4, z)), abs(LY.height(x, z + 4) - LY.height(x, z - 4))) / 8
            if sl > 0.7:
                continue
            fp = rect_corners(x, z, 1, 0, 2.5, 2.5)
            if I.hits(fp, 3.0, bmargin=4.0):
                continue
            trees.append({"kind": prng.choice(["Pine1", "Pine2"]), "x": round(x, 2), "z": round(z, 2), "s": round(prng.uniform(0.3, 0.46), 3), "y": round(h - D.SURF, 2), "on": "ground"})
            I.add(rect_corners(x, z, 1, 0, 3, 3), "tree", 3)
            scattered += 1
    # ---- A PICKET FENCE before every third chalet on a terrace or Foot Road (each panel crashable)
    fences = 0
    for k, b in enumerate(PL.buildings):
        if b["kind"] != "chalet" or k % 3 != 0 or str(b["block"]).startswith("U"):
            continue
        f = (b["fx"], b["fz"])
        u = (-f[1], f[0])
        c = (b["cx"] + f[0] * (b["d"] / 2 + 2.2), b["cz"] + f[1] * (b["d"] / 2 + 2.2))
        a, e = add(c, mul(u, b["w"] / 2 - 1)), sub(c, mul(u, b["w"] / 2 - 1))
        seg = rect_corners(c[0], c[1], u[0], u[1], b["w"] / 2, 0.4)
        if I.hits(seg, 0.2, skip=("building",)):
            continue
        props.append({"kind": "fence", "a": a, "b": e, "h": 2.6, "y": b["y"], "gate": False, "picket": True})
        fences += 1
    print(f"  pines scattered {scattered}, picket fences {fences}")

    return {"walks": walks, "walls": WALLS, "piers": PIERS, "buildings": PL.buildings, "pavings": pavings, "bays": bays, "trees": trees,
            "props": props, "structs": structs, "blocks": blocks, "courts": courts, "square": SQ, "rows": rows}


def main():
    LY = Layout(sys.argv[1])
    roads = json.load(open(sys.argv[2]))
    out_dir = sys.argv[4]
    R = plan(LY, roads)
    nb = len(R["buildings"])
    kinds = {}
    for b in R["buildings"]:
        kinds[b["kind"]] = kinds.get(b["kind"], 0) + 1
    print(f"walks {len(R['walks'])}, walls {len(R['walls'])} + piers {len(R['piers'])}, buildings {nb} {kinds}, pavings {len(R['pavings'])}, bays {len(R['bays'])}, "
          f"trees {len(R['trees'])}, props {len(R['props'])}, courts {len(R['courts'])}: {[c['block'] + ' ' + c['shape'] for c in R['courts']]}")
    print("rows:", R["rows"])
    R["lua"] = lua_lines(R)
    json.dump(R, open(os.path.join(out_dir, "z4b_blocks.json"), "w"))


def fmt(v, nd=2):
    s = f"{v:.{nd}f}"
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def lua_lines(R):
    """the block data as Luau lines for the CONTRACT Z4b block (tools/z4b_layout.py puts them in): flat number lists, one
    row per thing (72_district_E.lua reads them)"""
    L = []
    w = L.append
    w("\t-- 6. EVERYTHING ELSE (72_district_E.lua builds it; tools/z4b_blocks.py made it): sidewalks (top, then the piece's")
    w("\t-- corners x, z ...: convex, 0.8 over their street), the terrace walls (riser, ax, az, bx, bz, top, bottom, thick),")
    w("\t-- their piers (x, z, tx, tz, top, bottom, size), pavings (kind, top, box cx, cz, ux, uz, hw, hd | tris x, z x 3 ...),")
    w("\t-- car park bays (x1, z1, x2, z2, y), buildings (id, kind, cx, cz, fx, fz, w, d, shelf y, height, storeys | model,")
    w("\t-- scale; block), trees (kind, x, z, scale, y), props (kind, ...), the square's structures, the blocks' uses")
    w("\t-- the seam's sidewalk strips that stay as they stand (x0, x1, z0, z1): a SidewalksEW piece or a PalmsEW pine whose")
    w("\t-- middle is in one stays (\"clear\" moves the others inside the outline)")
    w("\tZE.keep = { " + ", ".join("{ " + ", ".join(str(v) for v in k) + " }" for k in KEEP_WALKS) + " }")
    w("\tZE.walks = {")
    for p in R["walks"]:
        w("\t\t{ " + fmt(p["top"]) + ", " + ", ".join(f"{fmt(q[0], 3)}, {fmt(q[1], 3)}" for q in p["poly"]) + " },")
    w("\t}")
    w("\tZE.walls = {")
    for x in R["walls"]:
        w(f"\t\t{{ {x['r']}, {fmt(x['a'][0], 3)}, {fmt(x['a'][1], 3)}, {fmt(x['b'][0], 3)}, {fmt(x['b'][1], 3)}, {fmt(x['top'])}, {fmt(x['bottom'])}, {fmt(x['t'])} }},")
    w("\t}")
    w("\tZE.piers = {")
    for x in R["piers"]:
        w(f"\t\t{{ {fmt(x['p'][0], 3)}, {fmt(x['p'][1], 3)}, {fmt(x['t'][0], 5)}, {fmt(x['t'][1], 5)}, {fmt(x['top'])}, {fmt(x['bottom'])}, {fmt(x['s'])} }},")
    w("\t}")
    w("\tZE.pavings = {")
    for p in R["pavings"]:
        if "tris" in p:
            flat = []
            for tri in p["tris"]:
                for q in tri:
                    flat += [fmt(q[0], 3), fmt(q[1], 3)]
            w(f"\t\t{{ kind = \"{p['kind']}\", top = {fmt(p['top'])}, tris = {{ " + ", ".join(flat) + " } },")
        else:
            b = p["box"]
            w(f"\t\t{{ kind = \"{p['kind']}\", top = {fmt(p['top'])}, box = {{ {fmt(b['c'][0], 3)}, {fmt(b['c'][1], 3)}, {fmt(b['u'][0], 5)}, {fmt(b['u'][1], 5)}, {fmt(b['hw'])}, {fmt(b['hd'])} }} }},")
    w("\t}")
    w("\tZE.bays = {")
    for (a, b, y) in R["bays"]:
        w(f"\t\t{{ {fmt(a[0], 2)}, {fmt(a[1], 2)}, {fmt(b[0], 2)}, {fmt(b[1], 2)}, {fmt(y)} }},")
    w("\t}")
    w("\tZE.buildings = {")
    for b in R["buildings"]:
        extra = f", st = {b['storeys']}" if b.get("storeys") else ""
        if b["kind"] == "pack":
            extra = f", model = \"{b['model']}\", scale = {fmt(b['scale'], 3)}"
        court = f", court = \"{b['court']}\"" if b.get("court") else ""
        w(f"\t\t{{ id = \"{b['id']}\", kind = \"{b['kind']}\", cx = {fmt(b['cx'])}, cz = {fmt(b['cz'])}, fx = {fmt(b['fx'], 5)}, fz = {fmt(b['fz'], 5)}, w = {fmt(b['w'])}, d = {fmt(b['d'])}, "
          f"y = {fmt(b['y'])}, h = {fmt(b['h'])}{extra}, block = \"{b['block']}\"{court} }},")
    w("\t}")
    w("\tZE.trees = {")
    for t in R["trees"]:
        w(f"\t\t{{ \"{t['kind']}\", {fmt(t['x'])}, {fmt(t['z'])}, {fmt(t['s'], 3)}, {fmt(t['y'])}, \"{t.get('on', 'ground')}\" }},")
    w("\t}")
    w("\tZE.props = {")
    for p in R["props"]:
        k = p["kind"]
        if k == "fence":
            w(f"\t\t{{ kind = \"fence\", ax = {fmt(p['a'][0])}, az = {fmt(p['a'][1])}, bx = {fmt(p['b'][0])}, bz = {fmt(p['b'][1])}, h = {fmt(p['h'])}, y = {fmt(p['y'])}"
              + (", gate = true" if p.get("gate") else "") + (", picket = true" if p.get("picket") else "") + " },")
        elif k in ("bench", "lamp", "stall"):
            w(f"\t\t{{ kind = \"{k}\", x = {fmt(p['x'])}, z = {fmt(p['z'])}, fx = {fmt(p['fx'], 4)}, fz = {fmt(p['fz'], 4)}, y = {fmt(p['y'])}, on = \"{p.get('on', 'paving')}\" }},")
        else:
            w(f"\t\t{{ kind = \"{k}\", x = {fmt(p['x'])}, z = {fmt(p['z'])}, s = {fmt(p['s'])}, y = {fmt(p['y'])}, turn = {fmt(p.get('turn', 0), 3)} }},")
    w("\t}")
    w("\tZE.structs = {")
    for st in R["structs"]:
        if st["kind"] == "fountain":
            w(f"\t\t{{ kind = \"fountain\", x = {fmt(st['x'])}, z = {fmt(st['z'])}, y = {fmt(st['y'])}, r = {fmt(st['r'])} }},")
        else:
            w(f"\t\t{{ kind = \"belltower\", x = {fmt(st['x'])}, z = {fmt(st['z'])}, y = {fmt(st['y'])}, s = {fmt(st['s'])}, h = {fmt(st['h'])}, fx = {fmt(st['fx'])}, fz = {fmt(st['fz'])} }},")
    w("\t}")
    w("\tZE.blocks = {")
    for b in R["blocks"]:
        w(f"\t\t{{ \"{b['id']}\", \"{b['kind']}\" }},")
    w("\t}")
    sq = R["square"]
    w("\tZE.square = { c = { " + fmt(sq["c"][0]) + ", " + fmt(sq["c"][1]) + " }, top = " + fmt(sq["top"]) + ", poly = { " + ", ".join(f"{fmt(p[0], 3)}, {fmt(p[1], 3)}" for p in sq["poly"]) + " } }")
    return L


if __name__ == "__main__":
    main()
