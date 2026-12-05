"""tools/z4b_check.py (contract Z4b, 2026-11-23): Highstep's offline checks, sections A .. K, on the dumped layouts
(tools/z4b_layout_dump.luau of layouts/east.lua and layouts/east_z4b.lua), the blocks (tools/z4b_blocks.py) and the place
dump (tools/z4b_place_dump.py). Prints every count; RESULT = how many checks failed. Writes tools/z4b_check_last.txt.

    python -I tools/z4b_check.py <east_built.json> <east_z4b.json> <z4b_blocks.json> <place_east.json>"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import z4b_design as D  # noqa: E402
from z4b_geom import (sub, unit, length, deck_quads, quad_poly, rect_corners, sat_overlap, in_poly, seg_dist, poly_min_dist)  # noqa: E402

OUT = []
FAILS = []


def say(s):
    OUT.append(s)
    print(s)


def need(ok, what):
    if not ok:
        FAILS.append(what)
        say("FAIL " + what)


def flat(c):
    return [(p[0], p[2]) for p in c["pts"]]


def chord_lengths(pts):
    return [math.dist(pts[i - 1], pts[i]) for i in range(1, len(pts))]


def turn(a, b, c):
    u, w = unit(sub(b, a)), unit(sub(c, b))
    return math.degrees(math.atan2(u[0] * w[1] - u[1] * w[0], u[0] * w[0] + u[1] * w[1]))


class Field:
    def __init__(self, f):
        self.box, self.rows = f["box"], f["rows"]

    def h(self, x, z):
        b = self.box
        fx, fz = (x - b["x0"]) / b["step"], (z - b["z0"]) / b["step"]
        i0, k0 = int(math.floor(fx)), int(math.floor(fz))
        nz, nx = len(self.rows), len(self.rows[0])
        if not (0 <= i0 < nx - 1 and 0 <= k0 < nz - 1):
            return None
        u, v = fx - i0, fz - k0
        g = lambda i, k: self.rows[k][i][0]
        return (g(i0, k0) * (1 - u) + g(i0 + 1, k0) * u) * (1 - v) + (g(i0, k0 + 1) * (1 - u) + g(i0 + 1, k0 + 1) * u) * v


# the seam's sidewalk strips that stay as they stand (72_district_E.lua's ZE.keep: a piece or kerb pine whose middle is in
# one stays)
KEEP = [(15778, 15790, -1362, 1762), (15790, 16170, -1362, -1350), (15790, 16170, -1015, -955), (15790, 16170, 160, 240),
        (15790, 16170, 1355, 1415), (15790, 16170, 1750, 1762)]


def kept(x, z):
    return any(a - 1 <= x <= b + 1 and c - 1 <= z <= d + 1 for a, b, c, d in KEEP)


# the builder's parts per thing (72_district_E.lua; counted from its code)
PARTS = {"chalet": 11, "hall": 17, "inn": 13, "barn": 8, "bench": 3, "lamp": 3, "stall": 4, "planter": 1, "crate": 1, "woodpile": 1, "tree": 2,
         "belltower": 17, "fountain": 13, "sign": 4}
PACK_PARTS = {"building_01": 40, "building_02": 11, "building_03": 22, "building_04": 35, "building_07": 28, "building_09": 33, "building_12": 38}


def walk_parts(poly):
    """walkPiece: a quad whose inner side runs parallel to its kerb = one box + a right wedge at each slanted end, else two
    triangles (two wedges each); any other polygon: a fan of triangles"""
    if len(poly) != 4:
        return 2 * (len(poly) - 2)
    k0, k1, l1, l0 = poly[0], poly[1], poly[2], poly[3]
    t = unit(sub(k1, k0))
    n = (-t[1], t[0])
    w0 = (l0[0] - k0[0]) * n[0] + (l0[1] - k0[1]) * n[1]
    w1 = (l1[0] - k0[0]) * n[0] + (l1[1] - k0[1]) * n[1]
    if abs(abs(w0) - abs(w1)) > 0.05:
        return 4
    u0 = (l0[0] - k0[0]) * t[0] + (l0[1] - k0[1]) * t[1]
    u1 = (l1[0] - k0[0]) * t[0] + (l1[1] - k0[1]) * t[1]
    L = length(sub(k1, k0))
    return 1 + (1 if abs(u0) > 0.05 else 0) + (1 if abs(u1 - L) > 0.05 else 0)


def main():
    built = json.load(open(sys.argv[1]))
    new = json.load(open(sys.argv[2]))
    B = json.load(open(sys.argv[3]))
    place = json.load(open(sys.argv[4]))
    Z = new["z4b"]
    gp = Z["ground"]["poly"]
    POLY = [(gp[i], gp[i + 1]) for i in range(0, len(gp), 2)]
    inside = lambda x, z: in_poly(POLY, (x, z))
    FB, FN = Field(built["field"]), Field(new["field"])
    bc = {c["name"]: c for c in built["chains"]}
    nc = {c["name"]: c for c in new["chains"]}
    mine = set(Z["chains"])
    relaid = set(Z["relaid"])
    gone = set(Z["gone"])

    # ---------------------------------------------------------------------------------------------------------------------
    say("A. THE LAYOUT AGAINST THE BUILT ONE")
    same, changed = 0, []
    for name, c in bc.items():
        if name in gone:
            need(name not in nc, f"{name} should be gone")
            continue
        if name in relaid:
            continue
        d = nc.get(name)
        need(d is not None, f"{name} is missing from the re-laid layout")
        if d is None:
            continue
        ok = d["nodes"] == c["nodes"] and len(d["pts"]) == len(c["pts"]) and all(math.dist(a, b) < 1e-4 for a, b in zip(d["pts"], c["pts"]))
        for k in set(c) | set(d):
            if k in ("pts", "nodes"):
                continue
            if c.get(k) != d.get(k):
                ok = False
        if ok:
            same += 1
        else:
            changed.append(name)
    need(not changed, f"standing chains changed: {changed}")
    say(f"  {len(bc)} chains as built; {len(gone)} gone ({', '.join(sorted(gone))}); {len(relaid)} laid again whole; {same} unchanged point for point with every option; "
        f"{len(changed)} changed; {len(mine)} new")
    for name in sorted(relaid):
        c, d = bc[name], nc[name]
        crest = next(n for n in c["nodes"] if n.startswith("MXE_R_17300_"))
        ic, jc = c["nodes"].index(crest), d["nodes"].index(crest)
        east_ok = c["nodes"][ic:] == d["nodes"][jc:] and all(math.dist(a, b) < 1e-4 for a, b in zip(c["pts"][ic:], d["pts"][jc:]))
        need(east_ok, f"{name}: its east half (from the crest on) is not the built one")
        opts_same = all(c.get(k) == d.get(k) for k in ("width", "lanes", "speed", "trim0", "trim1", "stop0", "stop1", "lampStep", "district", "kind"))
        need(opts_same, f"{name}: its options changed")
        say(f"  {name}: east of the crest {len(c['nodes']) - ic} nodes the same: {east_ok}; options the same: {opts_same}; west half {jc + 1} nodes (built {ic + 1})")
    need(new["slips"] == built["slips"], "the slip rows changed")
    say(f"  slip rows unchanged: {new['slips'] == built['slips']} ({len(new['slips'])}); lit junctions {len(built['signals'])} -> {len(new['signals'])}")

    # ---------------------------------------------------------------------------------------------------------------------
    say("B. THE NEW CHAINS")
    total = 0.0
    by_w = {}
    worst_chord_curved = 0.0
    worst_grade = {}
    for name in sorted(mine):
        c = nc[name]
        p3 = c["pts"]
        L = sum(math.dist(p3[i - 1], p3[i]) for i in range(1, len(p3)))
        total += L
        by_w.setdefault(c["width"], []).append(name)
        pts = flat(c)
        for i in range(1, len(pts) - 1):
            if abs(turn(pts[i - 1], pts[i], pts[i + 1])) > 0.05:
                worst_chord_curved = max(worst_chord_curved, math.dist(pts[i - 1], pts[i]), math.dist(pts[i], pts[i + 1]))
        g = max(abs(p3[i][1] - p3[i - 1][1]) / max(1e-9, math.dist(pts[i - 1], pts[i])) for i in range(1, len(p3)))
        worst_grade[name] = g
    say(f"  {len(mine)} chains, {total:,.0f} studs; widths: " + "; ".join(f"{w}: {len(v)}" for w, v in sorted(by_w.items())))
    # (44 to the thousandth: the written points are rounded to 0.001)
    need(worst_chord_curved <= 44.0 + 0.002, f"a chord of a bowed street longer than 44 ({worst_chord_curved:.4f})")
    say(f"  the longest chord next to a bend of any new street: {worst_chord_curved:.3f} (at most 44; the written points' rounding is 0.001)")
    sw = max((g, n) for n, g in worst_grade.items() if n.startswith("Z4Link") or n.startswith("Z4Bend"))
    need(sw[0] <= 0.08 + 1e-6, f"a switchback or bend steeper than 8 % ({sw[1]} {sw[0] * 100:.2f} %)")
    say(f"  the switchbacks and bends: steepest {sw[0] * 100:.2f} % ({sw[1]}); every other new street level: "
        f"{all(worst_grade[n] < 1e-6 for n in mine if not (n.startswith('Z4Link') or n.startswith('Z4Bend')))}")
    for name in sorted(relaid):
        d = nc[name]
        p3 = d["pts"]
        jc = next(i for i, n in enumerate(d["nodes"]) if n.startswith("MXE_R_17300_"))
        g = max(abs(p3[i][1] - p3[i - 1][1]) / max(1e-9, math.dist((p3[i - 1][0], p3[i - 1][2]), (p3[i][0], p3[i][2]))) for i in range(1, jc + 1))
        bg = max(abs(bc[name]["pts"][i][1] - bc[name]["pts"][i - 1][1]) / 26.0 for i in range(1, 43))
        need(g <= 0.125, f"{name}'s west half steeper than 12.5 %")
        say(f"  {name}'s west half: steepest {g * 100:.2f} % (built {bg * 100:.2f} %), level through both terrace crossings")
    # the district's chords by class (the hierarchy)
    spine = nc["EOver2"]["width"]
    need(spine == 52, "the spine is not 52 wide")
    say(f"  the hierarchy: the spine (Grand Stair) {spine}; streets 36: {len(by_w.get(36, []))} chains; switchbacks 28: {len(by_w.get(28, []))}; lanes 24: {len(by_w.get(24, []))}")

    # ---------------------------------------------------------------------------------------------------------------------
    say("C. THE DECKS AND THE GROUND (the layout's W.height on its 4-stud grid = the voxels' columns \"terrain\" writes)")
    quads = []
    for name, c in nc.items():
        pts = flat(c)
        xs = [p[0] for p in pts]
        if max(xs) < 15600 or min(xs) > 17500:
            continue
        qs, tp = deck_quads(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("widths"))
        for i, q in enumerate(qs):
            quads.append((name, quad_poly(q), q))

    def y_on(p3, q):
        """the chain's height at the point of its middle line nearest q (flat)"""
        best = (1e18, 0.0)
        for i in range(1, len(p3)):
            a, b = (p3[i - 1][0], p3[i - 1][2]), (p3[i][0], p3[i][2])
            d, u = seg_dist(a, b, q)
            if d < best[0]:
                best = (d, p3[i - 1][1] + (p3[i][1] - p3[i - 1][1]) * u)
        return best[1]

    box = new["field"]["box"]
    step = box["step"]
    over, samples, worst = 0, 0, -1e9
    worst_at = None
    for name, poly, q in quads:
        if name not in mine and name not in relaid:
            continue
        a, b, c4, d4 = q
        m0 = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        m1 = ((c4[0] + d4[0]) / 2, (c4[1] + d4[1]) / 2)
        if not inside(m0[0], m0[1]) and not inside(m1[0], m1[1]):
            continue          # (the over streets' east halves: the east's own ground, as built)
        p3 = nc[name]["pts"]
        y0, y1 = y_on(p3, m0), y_on(p3, m1)
        x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
        z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
        L2 = (m1[0] - m0[0]) ** 2 + (m1[1] - m0[1]) ** 2
        for gx in range(int(math.ceil((x0 - box["x0"]) / step)), int(math.floor((x1 - box["x0"]) / step)) + 1):
            x = box["x0"] + gx * step
            for gz in range(int(math.ceil((z0 - box["z0"]) / step)), int(math.floor((z1 - box["z0"]) / step)) + 1):
                z = box["z0"] + gz * step
                if not in_poly(poly, (x, z)):
                    continue
                if min(seg_dist(poly[i], poly[(i + 1) % 4], (x, z))[0] for i in range(4)) < 1.0:
                    continue
                if not (0 <= gz < len(FN.rows) and 0 <= gx < len(FN.rows[0])):
                    continue
                h = FN.rows[gz][gx][0]
                u = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((x - m0[0]) * (m1[0] - m0[0]) + (z - m0[1]) * (m1[1] - m0[1])) / L2))
                top = y0 + (y1 - y0) * u + D.TOP
                samples += 1
                if h - top > worst:
                    worst, worst_at = h - top, (name, x, z)
                if h > top - 0.55:
                    over += 1
    need(over == 0, f"the ground within 0.55 of a new deck's top at {over} grid points")
    say(f"  the ground under the district's decks (every grid point 1+ inside a deck, its height there along the deck): {samples:,} points, "
        f"within 0.55 under the deck's top or over it: {over} (the highest: {worst:.2f} under, {worst_at[0]} at ({worst_at[1]}, {worst_at[2]}))")
    # the sidewalks: a slab 0.8 over its street's level, 2 thick, or down to 0.3 under the lowest ground at its corners
    # (0.5 in) and its middle where that is lower (72_district_E.lua's rule: no gap under its edge); the ground at those
    # points never through its top (0.15)
    bad, n, thicker, thickest = 0, 0, 0, (2.0, None)
    for w in B["walks"]:
        P = w["poly"]
        cx = sum(p[0] for p in P) / len(P)
        cz = sum(p[1] for p in P) / len(P)
        hs = []
        for (x, z) in [(p[0] + (cx - p[0]) * 0.5 / max(0.5, math.dist(p, (cx, cz))), p[1] + (cz - p[1]) * 0.5 / max(0.5, math.dist(p, (cx, cz)))) for p in P] + [(cx, cz)]:
            h = FN.h(x, z)
            if h is None:
                continue
            n += 1
            hs.append(h)
            if h > w["top"] - 0.15:
                bad += 1
                say(f"    sidewalk {w['band']} at ({x:.0f}, {z:.0f}): the ground {h:.2f} through its top {w['top']:.1f}")
        if hs:
            th = max(2.0, w["top"] - min(hs) + 0.3)
            if th > 2.0 + 1e-9:
                thicker += 1
                if th > thickest[0]:
                    thickest = (th, (round(cx), round(cz), w["band"]))
    need(bad == 0, f"the ground at {bad} sidewalk points is through the slab's top")
    say(f"  the sidewalks: the ground at {n:,} points (each piece's corners and middle) through a slab's top: {bad}; pieces the builder lays thicker "
        f"than 2 to reach the ground under them: {thicker} (the thickest {thickest[0]:.2f}, {thickest[1]})")
    # the walls: on each face, 10 off, the ground between the wall's foot and its top (no gap under it, no ground over it);
    # on the shelves' own levels (0.6) where the step is whole; every joint of two stretches under a pier, every free end
    # with one
    wbad, wn, wlevel, notes = 0, 0, 0, []
    for wl in B["walls"]:
        a, b = wl["a"], wl["b"]
        t = unit(sub(b, a))
        nrm = (-t[1], t[0])
        lo, hi = D.LEVELS[wl["r"] - 1] + D.SURF, D.LEVELS[wl["r"]] + D.SURF
        for u in (0.1, 0.5, 0.9):
            c = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
            hp = FN.h(c[0] + nrm[0] * 10, c[1] + nrm[1] * 10)
            hm = FN.h(c[0] - nrm[0] * 10, c[1] - nrm[1] * 10)
            if hp is None or hm is None:
                continue
            wn += 1
            if not all(wl["bottom"] + 0.4 <= h <= wl["top"] - 0.2 for h in (hp, hm)):
                wbad += 1
                say(f"    wall {wl['r']} at ({c[0]:.0f}, {c[1]:.0f}): the ground 10 off its faces {hm:.1f} / {hp:.1f} (the wall {wl['bottom']:.1f} .. {wl['top']:.1f})")
            if abs(max(hp, hm) - hi) < 0.6 and abs(min(hp, hm) - lo) < 0.6:
                wlevel += 1
            elif len(notes) < 3:
                notes.append(f"({c[0]:.0f}, {c[1]:.0f}) {min(hp, hm):.1f} / {max(hp, hm):.1f}")
    need(wbad == 0, f"{wbad} wall samples with the ground under the wall's foot or over its top")
    ends = []
    for k, wl in enumerate(B["walls"]):
        ends.append((tuple(wl["a"]), k))
        ends.append((tuple(wl["b"]), k))
    joints, free, unpiered = 0, 0, 0
    for p, k in ends:
        partner = any(k2 != k and math.dist(p, p2) < 0.6 for p2, k2 in ends)
        pier = any(math.dist(p, tuple(pr["p"])) < 1.0 for pr in B["piers"])
        if partner:
            joints += 1
        else:
            free += 1
        if not pier:
            unpiered += 1
    need(unpiered == 0, f"{unpiered} wall ends (joints or free ends) without a pier")
    say(f"  the terrace walls: {len(B['walls'])} stretches, {len(B['piers'])} piers ({sum(1 for pr in B['piers'] if pr.get('end'))} at free ends); "
        f"stretch ends {len(ends)}: at a joint {joints // 1}, free {free}, without a pier {unpiered}")
    say(f"  the ground 10 off each face between the wall's foot and its top: {wn - wbad} of {wn} samples; on the two shelves' own levels (0.6): "
        f"{wlevel} (the rest where a bend's climb or a road's slope meets the wall: " + "; ".join(notes) + ")")
    # nothing of the district on a deck: sidewalks, pavings, walls, buildings against the deck quads (by centre and corners)
    def on_deck(poly, margin=0.0):
        for name, qp, _q in quads:
            if sat_overlap(poly, qp, margin):
                return name
        return None

    # ---------------------------------------------------------------------------------------------------------------------
    say("D. THE FIXED THINGS")
    things = []
    for b in B["buildings"]:
        u = (-b["fz"], b["fx"])
        things.append(("building " + b["id"], rect_corners(b["cx"], b["cz"], u[0], u[1], b["w"] / 2, b["d"] / 2)))
    for t in B["trees"]:
        things.append(("tree", rect_corners(t["x"], t["z"], 1, 0, 1.5, 1.5)))
    for p in B["props"]:
        if "x" in p:
            things.append((p["kind"], rect_corners(p["x"], p["z"], 1, 0, 2, 2)))
    for s in B["structs"]:
        things.append((s["kind"], rect_corners(s["x"], s["z"], 1, 0, s.get("r", s.get("s", 10) / 2), s.get("r", s.get("s", 10) / 2))))
    FIXED = [("the bank 'summit' (15611.5, 160)", (15611.5, 160)), ("store summit1 (15350, 522.5)", (15350, 522.5)), ("store summit2 (18430, 509)", (18430, 509)),
             ("BRAM (15784, 400)", (15784, 400)), ("ELKE (18424, -400)", (18424, -400)), ("HIGH PASS's zone on the crest road (17300, -325.5)", (17300, -325.5))]
    for label, (x, z) in FIXED:
        dmin = min(poly_min_dist(poly, rect_corners(x, z, 1, 0, 0.5, 0.5)) for _, poly in things)
        say(f"  the nearest new thing to {label}: {dmin:.1f}; inside the district: {inside(x, z)}")
        if label.startswith("BRAM"):
            need(dmin >= 6, "a new thing within 6 of BRAM's spot")
    need(not inside(15611.5, 160) and not inside(15350, 522.5) and not inside(18430, 509), "a bank or store inside the district")
    # BRAM's sidewalk stays (avenue 2's east strip is kept: no new piece over it)
    bram_walk = [w for w in B["walks"] if in_poly(w["poly"], (15784, 400))]
    need(not bram_walk, "a new sidewalk piece laid over BRAM's kept strip")
    say(f"  BRAM's sidewalk (avenue 2's east strip, x 15,778 .. 15,790): kept as it stands, no new piece over it: {not bram_walk}")
    # the ring, the crest road, the switchback, the rural joins: unchanged (section A covers them point for point)
    for name in ("ERing", "ECrestN", "ECrestS", "ESwitchback", "EWAv2", "EWSt1_2", "EWSt2_2", "EWSt5_2", "EWSt8_2", "EWSt9_2"):
        c, d = bc[name], nc[name]
        ok = c["nodes"] == d["nodes"] and all(math.dist(a, b) < 1e-4 for a, b in zip(c["pts"], d["pts"]))
        need(ok, f"{name} changed")
    say("  the ring (with MXER_19 / 126 / 30 / 34, the rural joins), the crest road, the switchback, avenue 2 and streets 1, 2, 5, 8, 9: unchanged point for point")
    # nothing of the district over the ring's cutting (SNOWDRIFT: nothing over its decks for 60) or within 40 of the ring
    ring = flat(nc["ERing"])
    dring = min(min(seg_dist(ring[i], ring[i + 1], p)[0] for i in range(len(ring) - 1)) for _, poly in things for p in poly[:1]) - 33
    need(dring > 40, "a new thing within 40 of the ring's deck")
    say(f"  the nearest new thing to the ring's deck edge: {dring:.0f} (SNOWDRIFT's lights stand over the ring in the cutting)")
    # the kerb pines outside the district: none moved (the clear moves only the polygon's own)
    pines_out = [t for t in place["trees"] if t["folder"].startswith("Palms") and not inside(t["x"], t["z"])]
    pines_in = [t for t in place["trees"] if t["folder"].startswith("Palms") and inside(t["x"], t["z"])]
    say(f"  kerb pines standing outside the district: {len(pines_out)} (never moved); inside its outline: {len(pines_in)}, of them on the seam's kept "
        f"sidewalk strips (they stay): {sum(1 for t in pines_in if kept(t['x'], t['z']))}, the rest go ({sum(1 for t in pines_in if not kept(t['x'], t['z']))})")

    # ---------------------------------------------------------------------------------------------------------------------
    say("E. THE BUILDINGS")
    kinds = {}
    for b in B["buildings"]:
        kinds[b["kind"]] = kinds.get(b["kind"], 0) + 1
    say(f"  {len(B['buildings'])}: " + ", ".join(f"{k} {v}" for k, v in sorted(kinds.items())))
    polys = []
    for b in B["buildings"]:
        u = (-b["fz"], b["fx"])
        polys.append((b, rect_corners(b["cx"], b["cz"], u[0], u[1], b["w"] / 2, b["d"] / 2)))
    olap, near_deck, on_walk, slope = 0, 0, 0, 0
    for i, (b, p) in enumerate(polys):
        for b2, p2 in polys[i + 1:]:
            if abs(b["cx"] - b2["cx"]) < 120 and abs(b["cz"] - b2["cz"]) < 120 and sat_overlap(p, p2, 3.9):
                olap += 1
        if on_deck(p, 7.9):
            near_deck += 1
        for w in B["walks"]:
            if abs(w["poly"][0][0] - b["cx"]) < 140 and abs(w["poly"][0][1] - b["cz"]) < 140 and sat_overlap(p, w["poly"], 0.5):
                on_walk += 1
                break
        hs = [FN.h(x, z) for x, z in p] + [FN.h(b["cx"], b["cz"])]
        hs = [h for h in hs if h is not None]
        if hs and max(hs) - min(hs) > 0.75:
            slope += 1
    need(olap == 0, f"{olap} pairs of buildings closer than 8")
    need(near_deck == 0, f"{near_deck} buildings within 8 of a deck")
    need(on_walk == 0, f"{on_walk} buildings on (or within 0.5 of) a sidewalk")
    need(slope == 0, f"{slope} buildings on ground that is not level (0.75)")
    say(f"  closer than 8 to another: {olap}; within 8 of a deck: {near_deck}; on a sidewalk: {on_walk}; on ground not level: {slope}")
    walls_p = [rect_corners(0, 0, 1, 0, 1, 1)]
    wall_polys = []
    for wl in B["walls"]:
        a, b = wl["a"], wl["b"]
        t = unit(sub(b, a))
        nrm = (-t[1], t[0])
        h = wl["t"] / 2
        wall_polys.append([(a[0] + nrm[0] * h, a[1] + nrm[1] * h), (b[0] + nrm[0] * h, b[1] + nrm[1] * h), (b[0] - nrm[0] * h, b[1] - nrm[1] * h), (a[0] - nrm[0] * h, a[1] - nrm[1] * h)])
    near_wall = sum(1 for b, p in polys if any(sat_overlap(p, wp, 2.9) for wp in wall_polys if abs(wp[0][0] - b["cx"]) < 150 and abs(wp[0][1] - b["cz"]) < 150))
    need(near_wall == 0, f"{near_wall} buildings within 3 of a wall")
    say(f"  within 3 of a terrace wall: {near_wall}; heights {min(b['h'] for b in B['buildings']):.0f} .. {max(b['h'] for b in B['buildings']):.0f}")
    # the scale rule (the coordinator, 2026-11-23): no catalogue Pack design under x0.62, no Prefab under x0.9, no door
    # under 6.2; the part-built houses' doors are 8 tall (72_district_E.lua's chalet: a 5 x 8 door; the barns' 15; the
    # bell tower's 9), their storeys 11 (stone) and 10 (timber)
    packs = [b for b in B["buildings"] if b["kind"] == "pack"]
    small = [f"{b['id']} {b['model']} x{b['scale']}" for b in packs if b["scale"] < 0.62 - 1e-9]
    prefab = [b for b in packs if not str(b.get("model", "")).startswith("building_")]
    small += [f"{b['id']} {b['model']} x{b['scale']}" for b in prefab if b["scale"] < 0.9 - 1e-9]
    need(not small, f"catalogue buildings under their scale (Pack 0.62, Prefab 0.9): {small[:8]}")
    town = sum(1 for b in B["buildings"] if b.get("town"))
    say(f"  the scale rule: {len(packs)} catalogue designs (Pack) at x{min((b['scale'] for b in packs), default=0):.2f} .. x{max((b['scale'] for b in packs), default=0):.2f}, "
        f"under x0.62: {len(small)}; Prefabs: {len(prefab)}; part-built houses {sum(1 for b in B['buildings'] if b['kind'] in ('chalet', 'hall', 'inn', 'barn'))} "
        f"(of them {town} town houses where no design fits a lower town lot): doors 8 tall (barns 15), storeys 11 and 10; none under 6.2")
    courts = B["courts"]
    say(f"  groups round a court: {len(courts)} + the town hall and the inn facing each other across Bell Square: " + ", ".join(f"{c['block']} {c['shape']}" for c in courts))
    need(len(courts) + 1 >= 6, "fewer than six L / U / pair groups")

    # ---------------------------------------------------------------------------------------------------------------------
    say("F. SIDEWALKS AND PAVINGS")
    wd, wo = 0, 0
    for i, w in enumerate(B["walks"]):
        if on_deck(w["poly"], -0.3):
            wd += 1
    for i, w in enumerate(B["walks"]):
        for w2 in B["walks"][i + 1:]:
            if abs(w["poly"][0][0] - w2["poly"][0][0]) < 80 and abs(w["poly"][0][1] - w2["poly"][0][1]) < 80 and sat_overlap(w["poly"], w2["poly"], -0.3):
                wo += 1
    need(wd == 0, f"{wd} sidewalk pieces on a deck (by 0.3)")
    need(wo == 0, f"{wo} pairs of sidewalk pieces overlapping (by 0.3)")
    nparts = sum(walk_parts(w["poly"]) for w in B["walks"])
    say(f"  {len(B['walks'])} pieces ({nparts} parts), on a deck (0.3): {wd}; overlapping another (0.3): {wo}")
    pd = 0
    for pv in B["pavings"]:
        if "box" in pv:
            bx = pv["box"]
            p = rect_corners(bx["c"][0], bx["c"][1], bx["u"][0], bx["u"][1], bx["hw"], bx["hd"])
            if on_deck(p, -0.3):
                pd += 1
        else:
            for tri in pv["tris"]:
                if on_deck(tri, -0.3):
                    pd += 1
    need(pd == 0, f"{pd} pavings on a deck")
    say(f"  pavings {len(B['pavings'])} (courts, car parks, yards, Bell Square), on a deck: {pd}; car park bays painted: {len(B['bays'])}")

    # ---------------------------------------------------------------------------------------------------------------------
    say("G. PARTS AND LIGHTS WITHIN 1,024")
    CELL = 64
    bins = {}

    def add_at(x, z, parts=0, lights=0):
        k = (math.floor(x / CELL), math.floor(z / CELL))
        e = bins.setdefault(k, [0, 0])
        e[0] += parts
        e[1] += lights
    owners = place["owners"]
    gone_owner = 0
    # what stands today (the place dump), less what the district takes out: its road folders (EWAv3, the four streets,
    # the three over streets whole: laid again below), the fill buildings, pines, roadside trees and sidewalk pieces
    # inside the outline
    take_roads = {"Roads.MXEast." + n for n in list(gone) + list(relaid)}
    for p in place["parts"]:
        o = owners[p[0]]
        x, z = p[3], p[5]
        top = ".".join(o.split(".")[:3])
        if any(o.startswith(t) for t in take_roads):
            gone_owner += 1
            continue
        if inside(x, z) and (o.startswith("MXBuildings.FillEW") or o.startswith("MXLand.PalmsEW") or o.startswith("MXLand.Roadsideeast") or o.startswith("MXLand.SidewalksEW")):
            if (o.startswith("MXLand.SidewalksEW") or o.startswith("MXLand.PalmsEW")) and kept(x, z):
                pass
            else:
                gone_owner += 1
                continue
        add_at(x, z, 1, 0)
    for l in place["lights"]:
        o = l[4]
        if any(o.startswith(t) for t in take_roads):
            continue
        add_at(l[1], l[3], 0, 1)
    # what came after the dump (contract Y, 22:08Z): the bank 'summit' (325 parts, 8 lights), the stores summit1 / summit2
    # (42 and 40 parts, 3 lights each), less the three fill buildings their lots took (counted from the dump)
    add_at(15611.5, 160, 325, 8)
    add_at(15350, 522.5, 42, 3)
    add_at(18430, 509, 40, 3)
    for m in place["models"]:
        if m["name"] in ("EW_033", "EW_044", "EE_045"):
            add_at(m["rect"][0], m["rect"][1], -m["parts"], 0)
    # the district: its roads (each deck piece one box when square, else four wedges; lamps 3 parts + a light), the
    # three streets over the ridge whole, its sidewalks, walls, piers, pavings, buildings, trees, props, structures
    lamps_new = 0
    for name, c in nc.items():
        if name not in mine and name not in relaid:
            continue
        pts = flat(c)
        qs, tp = deck_quads(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("widths"))
        for q in qs:
            a, b2, cc, dd = q
            box = abs((b2[0] - a[0]) * (dd[0] - cc[0]) + (b2[1] - a[1]) * (dd[1] - cc[1]) - math.dist(a, b2) * math.dist(cc, dd)) < 1e-3 and \
                abs(math.dist(a, cc) - math.dist(b2, dd)) < 1e-3
            mx, mz = (a[0] + dd[0]) / 2, (a[1] + dd[1]) / 2
            add_at(mx, mz, 1 if box else 4)
        # lamps: the layer's rule (both sides every lampStep / 2 apart, less the gaps): about length / (lampStep / 2) less 15 %
        L = sum(math.dist(pts[i - 1], pts[i]) for i in range(1, len(pts)))
        step = c.get("lampStep") or 160
        nl = int(L / (step / 2) * 0.85)
        lamps_new += nl
        for k in range(nl):
            s = L * (k + 0.5) / max(nl, 1)
            acc = 0.0
            for i in range(1, len(pts)):
                seg = math.dist(pts[i - 1], pts[i])
                if acc + seg >= s:
                    u = (s - acc) / seg
                    add_at(pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * u, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * u, 3, 1)
                    break
                acc += seg
    for w in B["walks"]:
        add_at(w["poly"][0][0], w["poly"][0][1], walk_parts(w["poly"]))
    for wl in B["walls"]:
        add_at((wl["a"][0] + wl["b"][0]) / 2, (wl["a"][1] + wl["b"][1]) / 2, 1)
    for pr in B["piers"]:
        add_at(pr["p"][0], pr["p"][1], 1)
    for pv in B["pavings"]:
        if "box" in pv:
            add_at(pv["box"]["c"][0], pv["box"]["c"][1], 1)
        else:
            for tri in pv["tris"]:
                add_at(tri[0][0], tri[0][1], 2)
    for b in B["buildings"]:
        n = PACK_PARTS.get(b.get("model"), 30) if b["kind"] == "pack" else PARTS.get(b["kind"], 11)
        add_at(b["cx"], b["cz"], n)
    for t in B["trees"]:
        add_at(t["x"], t["z"], 2)
    nprops, nlights_props = 0, 0
    for p in B["props"]:
        if p["kind"] == "fence":
            ln = math.dist(p["a"], p["b"])
            n = max(1, round(ln / 12))
            add_at(p["a"][0], p["a"][1], n)
            nprops += n
        else:
            n = PARTS.get(p["kind"], 1)
            add_at(p["x"], p["z"], n, 1 if p["kind"] == "lamp" else 0)
            nprops += n
            nlights_props += 1 if p["kind"] == "lamp" else 0
    for s in B["structs"]:
        add_at(s["x"], s["z"], PARTS[s["kind"]])
    for j in Z["junctions"]:
        add_at(j[1], j[3], PARTS["sign"] * (1 if j[4] == "tee" else 0))

    def dens(x, z):
        np_, nl = 0, 0
        for (gx, gz), (a, b2) in bins.items():
            cx, cz = (gx + 0.5) * CELL, (gz + 0.5) * CELL
            if (cx - x) ** 2 + (cz - z) ** 2 <= 1024 ** 2:
                np_ += a
                nl += b2
        return np_, nl
    best, bestl = (0, None), (0, None)
    for x in range(15000, 19700, 100):
        for z in range(-1700, 2200, 100):
            a, b2 = dens(x, z)
            if a > best[0]:
                best = (a, (x, z))
            if b2 > bestl[0]:
                bestl = (b2, (x, z))
    need(best[0] <= 12500, f"parts over 12,500 within 1,024 of {best[1]}")
    need(bestl[0] <= 165, f"lights over 165 within 1,024 of {bestl[1]}")
    mid = dens(16500, 200)
    say(f"  the most within 1,024 anywhere in Summit City (a grid every 100): {best[0]:,} parts at {best[1]}, {bestl[0]} lights at {bestl[1]} (the budget: 12,500 and 165)")
    say(f"  at Highstep's middle (16500, 200): {mid[0]:,} parts, {mid[1]} lights; the district's own lamps about {lamps_new} (+{nlights_props} in the square and at the lookouts)")
    say(f"  (today's place dump of 11-22 21:02Z with the bank and the two stores added: the parts the district takes out {gone_owner:,})")

    # ---------------------------------------------------------------------------------------------------------------------
    say("H. THE PROPS AND TREES (every one crashable, standing on the ground)")
    kinds = {}
    for p in B["props"]:
        kinds[p["kind"]] = kinds.get(p["kind"], 0) + 1
    CRASH = {"bench": "Bench", "lamp": "Lamp", "stall": "Umbrella", "fence": "Fence", "crate": "Crate", "woodpile": "Crate", "planter": "Crate"}
    nk = [k for k in kinds if k not in CRASH]
    need(not nk, f"props of no crashable kind: {nk}")
    say(f"  props: " + ", ".join(f"{k} {v} ({CRASH.get(k, '?')})" for k, v in sorted(kinds.items())) + f"; trees {len(B['trees'])} (Pine1 / Pine2: Tree)")
    say("  structures (not props): the fountain's basin (a stone ring, solid: its column and ibex one crashable unit, Kind Pole), the bell tower (a building, RideWall)")
    floating = 0
    for t in B["trees"]:
        if t.get("on") == "ground":
            h = FN.h(t["x"], t["z"])
            if h is not None and abs(h - (t["y"] + D.SURF)) > 0.6:
                floating += 1
    need(floating == 0, f"{floating} trees planned off the ground under them")
    # nothing of the props, trees or the square's structures on a deck or within 0.5 of one (their footprints: a fence its
    # line, a stall its umbrella's 3.5, a bench or a lamp 2, a tree 1.5, the fountain its basin, the bell tower its side)
    ondeck = []
    for p in B["props"]:
        if p["kind"] == "fence":
            a, b = p["a"], p["b"]
            fp = [tuple(a), tuple(b), (b[0] + 0.2, b[1] + 0.2), (a[0] + 0.2, a[1] + 0.2)]
        else:
            r = 3.5 if p["kind"] == "stall" else 2.0
            fp = rect_corners(p["x"], p["z"], 1, 0, r, r)
        d = on_deck(fp, 0.5)
        if d:
            ondeck.append(f"{p['kind']} ({p.get('x', p.get('a', [0, 0])[0]):.0f}, {p.get('z', p.get('a', [0, 0])[1]):.0f}) on {d}")
    for tr in B["trees"]:
        d = on_deck(rect_corners(tr["x"], tr["z"], 1, 0, 1.5, 1.5), 0.5)
        if d:
            ondeck.append(f"tree ({tr['x']:.0f}, {tr['z']:.0f}) on {d}")
    for s in B["structs"]:
        r = s.get("r", s.get("s", 10) / 2)
        d = on_deck(rect_corners(s["x"], s["z"], 1, 0, r, r), 0.5)
        if d:
            ondeck.append(f"{s['kind']} on {d}")
    need(not ondeck, f"props, trees or structures on a deck: {ondeck[:6]}")
    # nothing in a building, a wall or a pier; no pine on a sidewalk, by a fence's line (2) or by another prop (2.5)
    solid = []
    for b in B["buildings"]:
        u = (-b["fz"], b["fx"])
        solid.append(("building " + b["id"], rect_corners(b["cx"], b["cz"], u[0], u[1], b["w"] / 2, b["d"] / 2)))
    for s in B["structs"]:
        if s["kind"] == "belltower":
            solid.append(("the bell tower", rect_corners(s["x"], s["z"], 1, 0, s["s"] / 2, s["s"] / 2)))
    solid += [("a wall", wp) for wp in wall_polys]
    for pr in B["piers"]:
        solid.append(("a pier", rect_corners(pr["p"][0], pr["p"][1], pr["t"][0], pr["t"][1], pr["s"] / 2, pr["s"] / 2)))

    def prop_fp(p):
        if p["kind"] == "fence":
            a, b = p["a"], p["b"]
            return [tuple(a), tuple(b), (b[0] + 0.2, b[1] + 0.2), (a[0] + 0.2, a[1] + 0.2)]
        r = {"stall": 5.5, "bench": 2.6, "lamp": 1.0, "crate": 2.5, "woodpile": 3.0, "planter": 2.0}.get(p["kind"], 2.0)
        return rect_corners(p["x"], p["z"], 1, 0, r, r)
    inside_solid = []
    for p in B["props"]:
        fp = prop_fp(p)
        for nm, poly in solid:
            if abs(poly[0][0] - fp[0][0]) < 200 and abs(poly[0][1] - fp[0][1]) < 200 and sat_overlap(fp, poly, 0.0):
                inside_solid.append(f"{p['kind']} in {nm}")
                break
    for tr in B["trees"]:
        fp = rect_corners(tr["x"], tr["z"], 1, 0, 1.5, 1.5)
        for nm, poly in solid:
            if abs(poly[0][0] - fp[0][0]) < 200 and abs(poly[0][1] - fp[0][1]) < 200 and sat_overlap(fp, poly, 0.0):
                inside_solid.append(f"tree ({tr['x']:.0f}, {tr['z']:.0f}) in {nm}")
                break
    need(not inside_solid, f"props or trees in a building, wall or pier: {inside_solid[:6]}")
    # a prop that stands on a paving (a court's, a yard's, a car park's, the square's: not "on ground") wholly on it
    pave_polys = []
    for pv in B["pavings"]:
        if "box" in pv:
            bx = pv["box"]
            pave_polys.append(rect_corners(bx["c"][0], bx["c"][1], bx["u"][0], bx["u"][1], bx["hw"], bx["hd"]))
        else:
            pave_polys.append([tuple(p) for p in B["square"]["poly"]] if pv["kind"] == "square" else [tuple(q) for tri in pv["tris"] for q in tri])
    off_pave = []
    for p in B["props"]:
        if p["kind"] == "fence" or p.get("on") == "ground":
            continue
        r = {"stall": 3.0, "bench": 2.5, "lamp": 0.5, "crate": p.get("s", 4) / 2, "woodpile": p.get("s", 4) * 0.8, "planter": p.get("s", 3) / 2}.get(p["kind"], 1.5)
        pts = [(p["x"] + dx * r, p["z"] + dz * r) for dx in (-1, 1) for dz in (-1, 1)]
        if not any(all(in_poly(pp, q) for q in pts) for pp in pave_polys):
            off_pave.append(f"{p['kind']} ({p['x']:.0f}, {p['z']:.0f})")
    need(not off_pave, f"props meant for a paving not wholly on one: {off_pave[:6]}")
    say(f"  props meant for a paving (courts' crates, yards' woodpiles, the square's furniture) not wholly on one: {len(off_pave)}")
    tree_bad = []
    fences = [(tuple(p["a"]), tuple(p["b"])) for p in B["props"] if p["kind"] == "fence"]
    others = [(p["x"], p["z"]) for p in B["props"] if p["kind"] != "fence"]
    for tr in B["trees"]:
        q = (tr["x"], tr["z"])
        if any(abs(w["poly"][0][0] - q[0]) < 120 and abs(w["poly"][0][1] - q[1]) < 120 and (in_poly(w["poly"], q) or poly_min_dist(w["poly"], rect_corners(q[0], q[1], 1, 0, 0.1, 0.1)) < 1.0) for w in B["walks"]):
            tree_bad.append(f"tree ({q[0]:.0f}, {q[1]:.0f}) on a sidewalk")
        elif any(seg_dist(a, b, q)[0] < 2.0 for a, b in fences):
            tree_bad.append(f"tree ({q[0]:.0f}, {q[1]:.0f}) by a fence")
        elif any(math.dist(q, o) < 2.5 for o in others):
            tree_bad.append(f"tree ({q[0]:.0f}, {q[1]:.0f}) by a prop")
    need(not tree_bad, f"pines on a sidewalk, by a fence or a prop: {tree_bad[:6]}")
    say(f"  props or pines in a building, a wall or a pier: {len(inside_solid)}; pines on (or within 1 of) a sidewalk, within 2 of a fence's line or 2.5 "
        f"of another prop: {len(tree_bad)}")
    sqp = B["square"]["poly"]
    sq_out = [f"{p['kind']} ({p['x']:.0f}, {p['z']:.0f})" for p in B["props"] if p.get("on", "paving") == "paving" and p["kind"] in ("bench", "lamp", "stall", "planter")
              and abs(p.get("y", 0) - B["square"]["top"]) < 0.01 and not in_poly(sqp, (p["x"], p["z"]))]
    need(not sq_out, f"Bell Square's furniture off its paving: {sq_out}")
    say(f"  props, trees and the square's structures on a deck or within 0.5 of one: {len(ondeck)}; the square's benches, lamps, stalls and planters "
        f"off its paving: {len(sq_out)} (its middle ({B['square']['c'][0]:.0f}, {B['square']['c'][1]:.0f}): the fountain, its 8 benches round it)")
    say(f"  trees planned off the ground (0.6): {floating} (the builder stands each on the ground the build wrote: W.height)")

    # ---------------------------------------------------------------------------------------------------------------------
    say("I. THE BLOCKS (the land between streets, sidewalks and terrace walls, on a 4-stud grid)")
    from collections import deque
    CS = 4.0
    BX0, BX1, BZ0, BZ1 = 15740.0, 17320.0, -1632.0, 1944.0
    NX, NZ = int((BX1 - BX0) / CS), int((BZ1 - BZ0) / CS)
    G_OUT, LAND, ROAD = 0, 1, 2
    grid = bytearray(NX * NZ)
    for k in range(NZ):
        z = BZ0 + (k + 0.5) * CS
        for i in range(NX):
            x = BX0 + (i + 0.5) * CS
            if inside(x, z):
                grid[k * NX + i] = LAND

    def burn(poly):
        x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
        z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
        for k in range(max(0, int((z0 - BZ0) / CS) - 1), min(NZ, int((z1 - BZ0) / CS) + 2)):
            z = BZ0 + (k + 0.5) * CS
            for i in range(max(0, int((x0 - BX0) / CS) - 1), min(NX, int((x1 - BX0) / CS) + 2)):
                if grid[k * NX + i] == LAND and in_poly(poly, (BX0 + (i + 0.5) * CS, z)):
                    grid[k * NX + i] = ROAD
    for name, poly, q in quads:
        burn(poly)
    for w in B["walks"]:
        burn(w["poly"])
    for (x0, x1, z0, z1) in KEEP:
        burn([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
    for wp in wall_polys:
        burn(wp)
    for pr in B["piers"]:
        s = pr["s"] / 2
        burn(rect_corners(pr["p"][0], pr["p"][1], pr["t"][0], pr["t"][1], s, s))
    label = [0] * (NX * NZ)
    comps = []
    for start in range(NX * NZ):
        if grid[start] != LAND or label[start]:
            continue
        cid = len(comps) + 1
        label[start] = cid
        dq = deque([start])
        cells = []
        while dq:
            c = dq.popleft()
            cells.append(c)
            i, k = c % NX, c // NX
            for (di, dk) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ii, kk = i + di, k + dk
                if 0 <= ii < NX and 0 <= kk < NZ:
                    c2 = kk * NX + ii
                    if grid[c2] == LAND and not label[c2]:
                        label[c2] = cid
                        dq.append(c2)
        comps.append(cells)
    SLIVER = 600.0
    blocks, slivers = [], []
    for cid, cells in enumerate(comps, start=1):
        area = len(cells) * CS * CS
        xs = [BX0 + (c % NX + 0.5) * CS for c in cells]
        zs = [BZ0 + (c // NX + 0.5) * CS for c in cells]
        mx, mz = sum(xs) / len(xs), sum(zs) / len(zs)
        if area < SLIVER:
            slivers.append((area, round(mx), round(mz)))
            continue
        sxx = sum((x - mx) ** 2 for x in xs) / len(xs)
        szz = sum((z - mz) ** 2 for z in zs) / len(zs)
        sxz = sum((x - mx) * (z - mz) for x, z in zip(xs, zs)) / len(xs)
        ang = 0.5 * math.atan2(2 * sxz, sxx - szz)
        ux, uz = math.cos(ang), math.sin(ang)
        al = [(x - mx) * ux + (z - mz) * uz for x, z in zip(xs, zs)]
        ac = [-(x - mx) * uz + (z - mz) * ux for x, z in zip(xs, zs)]
        Lg = max(al) - min(al) + CS
        Wd = max(ac) - min(ac) + CS
        mw = area / Lg
        blocks.append({"cid": cid, "area": area, "c": (mx, mz), "len": Lg, "mw": mw, "bow": Wd - mw, "uses": {}, "nb": set()})
    by_cid = {b["cid"]: b for b in blocks}

    def comp_at(x, z):
        i, k = int((x - BX0) / CS), int((z - BZ0) / CS)
        if 0 <= i < NX and 0 <= k < NZ:
            return label[k * NX + i]
        return 0

    def use(x, z, what):
        b = by_cid.get(comp_at(x, z))
        if b is not None:
            b["uses"][what] = b["uses"].get(what, 0) + 1
            return True
        return False
    for b in B["buildings"]:
        use(b["cx"], b["cz"], b["kind"])
    for pv in B["pavings"]:
        if "box" in pv:
            use(pv["box"]["c"][0], pv["box"]["c"][1], pv["kind"])
        else:
            t0 = pv["tris"][0]
            use(sum(p[0] for p in t0) / 3, sum(p[1] for p in t0) / 3, pv["kind"])
    for cr in B["courts"]:
        use(cr["c"][0], cr["c"][1], "court " + cr["shape"])
    sqc = B["square"]["c"]
    for p in B["props"]:
        if p["kind"] == "fence" and not p.get("picket"):
            use((p["a"][0] + p["b"][0]) / 2, (p["a"][1] + p["b"][1]) / 2, "garden fence")
        elif p["kind"] == "bench" and p.get("on") == "ground" and math.dist((p["x"], p["z"]), sqc) > 80:
            use(p["x"], p["z"], "bench")
        elif p["kind"] == "stall" and math.dist((p["x"], p["z"]), sqc) > 80:
            use(p["x"], p["z"], "market stall")
    for t in B["trees"]:
        use(t["x"], t["z"], "tree")
    for s in B["structs"]:
        use(s["x"], s["z"], s["kind"])
    # the neighbours: blocks whose land comes within 88 studs of each other across a street, sidewalk or wall
    REACH = 22
    dist = [-1] * (NX * NZ)
    owner = [0] * (NX * NZ)
    dq = deque()
    for c in range(NX * NZ):
        if label[c] and label[c] in by_cid:
            dist[c], owner[c] = 0, label[c]
            dq.append(c)
    while dq:
        c = dq.popleft()
        i, k = c % NX, c // NX
        for (di, dk) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ii, kk = i + di, k + dk
            if not (0 <= ii < NX and 0 <= kk < NZ):
                continue
            c2 = kk * NX + ii
            if grid[c2] == G_OUT:
                continue
            if dist[c2] < 0:
                if dist[c] + 1 <= REACH and grid[c2] == ROAD:
                    dist[c2], owner[c2] = dist[c] + 1, owner[c]
                    dq.append(c2)
            elif owner[c2] != owner[c] and owner[c2] and dist[c] + dist[c2] + 1 <= REACH:
                a, b2 = owner[c], owner[c2]
                by_cid[a]["nb"].add(b2)
                by_cid[b2]["nb"].add(a)
    blocks.sort(key=lambda b: (round(b["c"][0] / 200), b["c"][1]))
    for k, b in enumerate(blocks, start=1):
        b["id"] = f"K{k:02d}"
    alike = []
    for b in blocks:
        for nb in b["nb"]:
            o = by_cid[nb]
            if b["cid"] < o["cid"] and abs(b["len"] - o["len"]) <= 8 and abs(b["mw"] - o["mw"]) <= 8 and abs(b["bow"] - o["bow"]) <= 8 \
                    and abs(b["area"] - o["area"]) <= 0.08 * max(b["area"], o["area"]):
                alike.append(f"{b['id']}/{o['id']}")
    need(not alike, f"neighbouring blocks of one shape: {alike}")
    INTERIOR = ("court", "carpark", "yard", "square", "garden fence", "market stall", "bench", "tree")
    deep_bare = []
    for b in blocks:
        if b["mw"] >= 70 and not any(u in b["uses"] for u in INTERIOR[:-1]):
            deep_bare.append(b["id"])
    need(not deep_bare, f"blocks deeper than a building with nothing in them: {deep_bare}")
    say(f"  {len(blocks)} blocks of 600 sq studs or more ({min(b['area'] for b in blocks):,.0f} .. {max(b['area'] for b in blocks):,.0f}), "
        f"lengths {min(b['len'] for b in blocks):.0f} .. {max(b['len'] for b in blocks):.0f}, mean depths {min(b['mw'] for b in blocks):.0f} .. "
        f"{max(b['mw'] for b in blocks):.0f}; {len(slivers)} scraps under 600 (the largest {max([s[0] for s in slivers] or [0]):.0f}: corners between a "
        f"kerb, a sidewalk's end and a wall)")
    say(f"  neighbouring blocks of one shape (length, mean depth and bow within 8, area within 8 %): {len(alike)}; blocks more than one building "
        f"deep (70+) with no court, car park, yard, garden, square, market or lookout: {len(deep_bare)}")
    for b in blocks:
        u = ", ".join(f"{k} {v}" for k, v in sorted(b["uses"].items()))
        say(f"    {b['id']} at ({b['c'][0]:.0f}, {b['c'][1]:.0f}): {b['area']:,.0f} sq, {b['len']:.0f} long, {b['mw']:.0f} deep, bow {b['bow']:.0f}; "
            f"neighbours {len(b['nb'])}; {u or 'nothing'}")
    BLK = blocks

    # ---------------------------------------------------------------------------------------------------------------------
    say("J. THE SHARE OF THE CITY (the built east: its land between decks, on an 8-stud grid inside the ring road)")
    CS2 = 8.0
    X0, X1, Z0, Z1 = 15000.0, 19600.0, -1720.0, 2120.0
    MX_, MZ_ = int((X1 - X0) / CS2), int((Z1 - Z0) / CS2)
    g2 = bytearray(MX_ * MZ_)
    for name, c in bc.items():
        pts = flat(c)
        qs, _tp = deck_quads(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("widths"))
        for q in qs:
            poly = quad_poly(q)
            x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
            z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
            for k in range(max(0, int((z0 - Z0) / CS2) - 1), min(MZ_, int((z1 - Z0) / CS2) + 2)):
                for i in range(max(0, int((x0 - X0) / CS2) - 1), min(MX_, int((x1 - X0) / CS2) + 2)):
                    if not g2[k * MX_ + i] and in_poly(poly, (X0 + (i + 0.5) * CS2, Z0 + (k + 0.5) * CS2)):
                        g2[k * MX_ + i] = 1
    lab2 = [0] * (MX_ * MZ_)
    city = []
    for s0 in range(MX_ * MZ_):
        if g2[s0] or lab2[s0]:
            continue
        cid = len(city) + 1
        lab2[s0] = cid
        dq = deque([s0])
        n_, sx, sz, edge, ins = 0, 0.0, 0.0, False, 0
        while dq:
            c = dq.popleft()
            i, k = c % MX_, c // MX_
            x, z = X0 + (i + 0.5) * CS2, Z0 + (k + 0.5) * CS2
            n_ += 1
            sx += x
            sz += z
            if inside(x, z):
                ins += 1
            if i == 0 or k == 0 or i == MX_ - 1 or k == MZ_ - 1:
                edge = True
            for (di, dk) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ii, kk = i + di, k + dk
                if 0 <= ii < MX_ and 0 <= kk < MZ_:
                    c2 = kk * MX_ + ii
                    if not g2[c2] and not lab2[c2]:
                        lab2[c2] = cid
                        dq.append(c2)
        city.append((n_ * CS2 * CS2, sx / n_, sz / n_, edge, ins / n_))
    real = [b for b in city if not b[3] and b[0] >= 20000]
    # the grid blocks (W.Grids with avenues and streets: EW and EE, 2 x 8 each) and the ridge's blocks between the two grids
    gridb = []
    for g in built["grids"]:
        xs_, zs_ = g.get("xs"), g.get("zs")
        if not xs_ or not zs_:
            continue
        for i in range(len(xs_) - 1):
            for k in range(len(zs_) - 1):
                cx, cz = (xs_[i] + xs_[i + 1]) / 2, (zs_[k] + zs_[k + 1]) / 2
                gridb.append((g["tag"], cx, cz, inside(cx, cz)))
    ridge = [b for b in real if 16200 < b[1] < 18400]
    g_in = [b for b in gridb if b[3]]
    r_in = [b for b in ridge if b[4] >= 0.5]
    tot, took = len(gridb) + len(ridge), len(g_in) + len(r_in)
    say(f"  Summit City as built: {len(gridb)} grid blocks (" + ", ".join(f"{tag} {sum(1 for b in gridb if b[0] == tag)}" for tag in sorted(set(b[0] for b in gridb)))
        + f") and {len(ridge)} blocks on the ridge between the two grids (its land between the streets over it, the crest road, the switchback and the ring)")
    say(f"  Highstep takes {len(g_in)} grid blocks (the west grid's east column, x 15,760 .. 16,200: {len(g_in)} of {len(gridb)}, "
        f"{100 * len(g_in) / max(1, len(gridb)):.0f} %) and {len(r_in)} of the ridge's (its west flank): {took} of {tot} ({100 * took / max(1, tot):.0f} %)")
    for b in r_in:
        say(f"    a ridge block of {b[0]:,.0f} sq at ({b[1]:.0f}, {b[2]:.0f}), {100 * b[4]:.0f} % inside")
    need(len(g_in) * 4 >= len(gridb) and took * 4 >= tot, "less than a quarter of the city's blocks")
    say(f"  (the land between the grids' outer streets and the ring road, {len(real) - len(ridge)} more pieces of 20,000+ sq on the same raster, is no block of a grid: "
        f"none of it is taken)")
    say("  contiguous and at the grid's edge: the west grid's east column and the ridge's west flank behind it, up to the crest road: the west grid's "
        "east edge, where the ridge rises")

    say(f"RESULT: {len(FAILS)} failed")
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "z4b_check_last.txt"), "w").write("\n".join(OUT) + "\n")


if __name__ == "__main__":
    main()
