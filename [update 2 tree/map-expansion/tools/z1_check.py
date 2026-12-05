r"""tools/z1_check.py (contract Z1, 2026-11-22): the offline checks of Neon Harbor's structure, and its plan picture.

Inputs (all made offline):
  old.json / new.json   tools/z1_layout_dump.luau of pre/Z1/layouts/west.lua and of layouts/west.lua
  place.json            tools/z1_place_dump.py of the main place's download ([ new models\cars2.rbxl, 2026-11-22 21:02Z)
Checks (each prints its real counts; "FAIL" lines are what must not be):
  A  the standing layout comes out unchanged (every chain, slip row, junction with lights, grid, spot, map row)
  B  the new chains: lengths, widths, grades
  C  the decks as 40_roads lays them (trims, lowStart, mitred sections, two planar triangles a segment): where a new deck
     lies under / over another, the tops 0.04+ apart (or a declared overpass 18+); where a car drives from one deck onto
     another, the step at most 0.05
  D  clearances: the quest people (NIKO, OPAL: no deck within 6, none over them), BROADWAY's rings, CARGO SPILL's crates,
     the lots kept for the banks and stores, the road stunt pieces, the ring's exit and merge lanes, the lamps under the
     Harbor Line
  E  what 71_structure_NH.lua "clear" moves or cuts: fill buildings, kerb palms, roadside trees, lamps, sidewalk pieces;
     what it must never touch (signals, stop signs, stunt pieces)
  F  the places (buildings, plinth, parking deck, warehouses, pavings, props, landmarks, bents) against every deck,
     sidewalk, each other, the kept lots and the quest spots
  G  parts and lights within 1,024 studs, before and after, the densest circles
  I  the new sidewalks as 71_structure_NH.lua lays them, against every deck, sidewalk, place and each other
  J  (with catalogue.json, tools/z1_catalogue.py's dump) the catalogue building each lot gets; every lot must get one
  H  the plan picture (today beside after), reports/Z1_plan.png

    python -I tools/z1_check.py old.json new.json place.json reports/Z1_plan.png [catalogue.json]
"""
import json
import math
import sys
from collections import defaultdict

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OLD, NEW, PLACE, OUTPNG = sys.argv[1:5]
old = json.load(open(OLD))
new = json.load(open(NEW))
pl = json.load(open(PLACE))
Z = new["z1"]
MINE = set(Z["chains"])
TOP = 0.4
fails = []
lines = []


def say(s):
    lines.append(s)
    print(s)


def fail(s):
    fails.append(s)
    say("FAIL " + s)


# ---------------------------------------------------------------------------------------------------------------- A
nStand = Z["standing"]
say(f"A. standing chains: {nStand} (old dump {len(old['chains'])}); new chains: {len(new['chains']) - nStand}")
if len(old["chains"]) != nStand:
    fail("the old dump's chain count is not the layout's standing count")
diff = [i for i in range(nStand) if json.dumps(old["chains"][i], sort_keys=True) != json.dumps(new["chains"][i], sort_keys=True)]
if diff:
    fail(f"standing chains changed: {[new['chains'][i]['name'] for i in diff][:10]}")
say(f"   standing chains identical in every field and point: {len(diff) == 0} ({nStand - len(diff)} of {nStand})")
for key in ("signals", "grids", "existing", "profiles", "bounds", "land"):
    same = json.dumps(old[key], sort_keys=True) == json.dumps(new[key], sort_keys=True)
    say(f"   {key}: identical {same}")
    if not same:
        fail(f"{key} changed")
for key, n in (("slips", len(old["slips"])), ("spots", len(old["spots"])), ("mapRoads", len(old["mapRoads"]))):
    same = json.dumps(old[key], sort_keys=True) == json.dumps(new[key][:n], sort_keys=True)
    say(f"   {key}: the first {n} identical {same}; added {len(new[key]) - n}")
    if not same:
        fail(f"{key} changed")

# ---------------------------------------------------------------------------------------------------------------- deck model
def unit(x, z):
    l = math.hypot(x, z)
    return (x / l, z / l) if l > 1e-9 else (0.0, 0.0)


def deck(ch):
    """(pts3 with tops, triangles [(p1, p2, p3) 3D], quads flat [(4 corners)]) as 40_roads.lua lays the chain"""
    pts = [[p[0], p[1] + TOP - (0.05 if ch.get("lowStart") and i == 0 else 0), p[2]] for i, p in enumerate(ch["pts"])]
    n = len(pts)
    if ch.get("trim0") is not None and n >= 2:
        d = [pts[1][k] - pts[0][k] for k in range(3)]
        l = math.sqrt(sum(v * v for v in d))
        pts[0] = [pts[0][k] + d[k] / l * ch["trim0"] for k in range(3)]
    if ch.get("trim1") is not None and n >= 2:
        d = [pts[n - 2][k] - pts[n - 1][k] for k in range(3)]
        l = math.sqrt(sum(v * v for v in d))
        pts[n - 1] = [pts[n - 1][k] + d[k] / l * ch["trim1"] for k in range(3)]

    def sec(prev, p, nxt):
        tin = unit(p[0] - prev[0], p[2] - prev[2]) if prev else None
        tout = unit(nxt[0] - p[0], nxt[2] - p[2]) if nxt else None
        if tin and tout:
            t = (tin[0] + tout[0], tin[1] + tout[1])
        else:
            t = tin or tout
        if math.hypot(*t) < 1e-4:
            t = tout or tin
        t = unit(*t)
        r = (-t[1], t[0])
        m = 1.0
        if tin and tout:
            rin = (-tin[1], tin[0])
            m = 1 / max(0.5, r[0] * rin[0] + r[1] * rin[1])
        return (p[0], p[2], r, m, p[1])

    secs = [sec(pts[i - 1] if i > 0 else None, pts[i], pts[i + 1] if i < n - 1 else None) for i in range(n)]
    if ch.get("closed"):
        j = sec(pts[n - 2], pts[0], pts[1])
        secs[0] = j
        secs[n - 1] = j
    hw = ch["width"] / 2
    tris, quads = [], []
    for i in range(n - 1):
        a, b = secs[i], secs[i + 1]

        def sp(s, off):
            return (s[0] + s[2][0] * off * s[3], s[4], s[1] + s[2][1] * off * s[3])

        A, B, Cc, D = sp(a, -hw), sp(a, hw), sp(b, -hw), sp(b, hw)
        tris.append((A, B, D))
        tris.append((A, D, Cc))
        quads.append([(A[0], A[2]), (B[0], B[2]), (D[0], D[2]), (Cc[0], Cc[2])])
    return pts, tris, quads


chains = new["chains"]
byName = {c["name"]: c for c in chains}
DECK = {}
for c in chains:
    DECK[c["name"]] = deck(c)

CELL = 16
grid = defaultdict(list)  # (cx, cz) -> [(chain, tri)]
for name, (_, tris, _) in DECK.items():
    for t in tris:
        xs_ = [p[0] for p in t]
        zs_ = [p[2] for p in t]
        for gx in range(int(math.floor(min(xs_) / CELL)), int(math.floor(max(xs_) / CELL)) + 1):
            for gz in range(int(math.floor(min(zs_) / CELL)), int(math.floor(max(zs_) / CELL)) + 1):
                grid[(gx, gz)].append((name, t))
# end pads (courts): cylinders 0.03 under the deck's end, flat
PADS = []
for c in chains:
    if c.get("endPad"):
        p = DECK[c["name"]][0][-1]
        PADS.append((c["name"], p[0], p[2], c["endPad"], p[1] - 0.03))


def bary(t, x, z):
    (x1, y1, z1), (x2, y2, z2), (x3, y3, z3) = t
    det = (z2 - z3) * (x1 - x3) + (x3 - x2) * (z1 - z3)
    if abs(det) < 1e-12:
        return None
    l1 = ((z2 - z3) * (x - x3) + (x3 - x2) * (z - z3)) / det
    l2 = ((z3 - z1) * (x - x3) + (x1 - x3) * (z - z3)) / det
    l3 = 1 - l1 - l2
    return l1, l2, l3, l1 * y1 + l2 * y2 + l3 * y3


def covering(x, z, inset=0.0):
    """[(chain, top)] of every deck over (x, z) (inside its triangle by `inset` in barycentric terms ~ studs/size)"""
    out = {}
    for name, t in grid.get((int(math.floor(x / CELL)), int(math.floor(z / CELL))), []):
        b = bary(t, x, z)
        if b and min(b[0], b[1], b[2]) >= -1e-9:
            out[name] = max(out.get(name, -1e9), b[3])
    for name, px, pz, r, y in PADS:
        if (x - px) ** 2 + (z - pz) ** 2 <= r * r:
            out[name] = max(out.get(name, -1e9), y)
    return out


def covering_strict(x, z, e=0.15):
    """the decks covering (x, z) and every point `e` round it (an overlap inside both decks, not a shared edge)"""
    base = covering(x, z)
    if len(base) < 2:
        return base
    for dx, dz in ((e, 0), (-e, 0), (0, e), (0, -e)):
        c = covering(x + dx, z + dz)
        base = {k: v for k, v in base.items() if k in c}
        if len(base) < 2:
            break
    return base


def plane_top(name, x, z):
    """the top of chain `name`'s deck at (x, z), extended from its nearest triangle (for steps across a boundary)"""
    best, bd = None, 1e9
    for nm, t in grid.get((int(math.floor(x / CELL)), int(math.floor(z / CELL))), []):
        if nm != name:
            continue
        b = bary(t, x, z)
        if b is None:
            continue
        d = -min(b[0], b[1], b[2])
        if d < bd:
            bd, best = d, b[3]
    return best


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    u = 0.0 if l2 <= 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / l2))
    return math.hypot(ax + dx * u - px, az + dz * u - pz), u


def poly_dist(px, pz, poly):
    """distance from a point to a convex polygon (0 inside)"""
    inside = True
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
    o = 1 if area >= 0 else -1
    best = 1e18
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        cr = (b[0] - a[0]) * (pz - a[1]) - (b[1] - a[1]) * (px - a[0])
        if o * cr < 0:
            inside = False
        best = min(best, dist_seg(px, pz, a[0], a[1], b[0], b[1])[0])
    return 0.0 if inside else best


def sat(p1, p2, gap=0.0):
    """two convex polygons (flat) overlap (closer than `gap`)?"""
    for poly in (p1, p2):
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]
            nx, nz = -(b[1] - a[1]), b[0] - a[0]
            l = math.hypot(nx, nz)
            if l < 1e-9:
                continue
            nx, nz = nx / l, nz / l
            s1 = [q[0] * nx + q[1] * nz for q in p1]
            s2 = [q[0] * nx + q[1] * nz for q in p2]
            if max(s1) + gap <= min(s2) or max(s2) + gap <= min(s1):
                return False
    return True


def rect_poly(cx, cz, ux, uz, hw, hd):
    # width along (ux, uz), depth along (-uz, ux) (C2Rect's frame)
    return [(cx + ux * hw * a - uz * hd * c, cz + uz * hw * a + ux * hd * c) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def circle_poly(cx, cz, r, n=16):
    return [(cx + r * math.cos(2 * math.pi * k / n), cz + r * math.sin(2 * math.pi * k / n)) for k in range(n)]


MYQUADS = []  # (chain, flat quad) of every new deck, end pads as 16-gons
for name in Z["chains"]:
    for q in DECK[name][2]:
        MYQUADS.append((name, q))
for name, px, pz, r, y in PADS:
    if name in MINE:
        MYQUADS.append((name, circle_poly(px, pz, r)))
STANDQUADS = []
for c in chains[:nStand]:
    for q in DECK[c["name"]][2]:
        STANDQUADS.append((c["name"], q))

# ---------------------------------------------------------------------------------------------------------------- B
say("B. the new chains")
total_len = 0
for name in Z["chains"]:
    c = byName[name]
    pts = c["pts"]
    L = sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2]) for i in range(len(pts) - 1))
    total_len += L
    g = max((abs(pts[i + 1][1] - pts[i][1]) / max(1e-9, math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2])) for i in range(len(pts) - 1)), default=0)
    ymax = max(p[1] for p in pts)
    say(f"   {name:16s} {c['kind']:5s} w {c['width']:3d} lanes {c['lanes']} {len(pts):3d} pts {L:7.0f} studs  steepest {g * 100:4.1f} %  top y {ymax:5.1f}"
        f"{'  raised' if c.get('raised') else ''}{'  piers' if c.get('piers') else ''}{'  barriers' if c.get('barriers') else ''}"
        f"{'  endPad ' + str(c['endPad']) if c.get('endPad') else ''}{'  traffic' if c.get('traffic', True) else ''}")
    if c.get("traffic", True):
        fail(f"{name} carries AI traffic")
    if g > 0.10 + 1e-6:
        fail(f"{name} steeper than 10 %")
say(f"   new road: {total_len:.0f} studs in {len(Z['chains'])} chains; joints at standing nodes: {len(Z['joints'])}")
for j in Z["joints"]:
    say(f"     joint {j['chain']:16s} at {j['node']:18s} tuck {j['tuck']:6.2f}  box {j['box']:6.2f}")

# ---------------------------------------------------------------------------------------------------------------- C
say("C. decks over and beside each other (sampled every 0.5 stud over and round every new deck)")
overs = {(o["over"], o["under"]) for o in Z["overpasses"]}
STEP = 0.5
pts_seen = set()
minGap = {}
zfight = defaultdict(int)
steps = defaultdict(float)
overpass_min = {}
for name, q in MYQUADS:
    xs_ = [p[0] for p in q]
    zs_ = [p[1] for p in q]
    for gx in range(int(math.floor((min(xs_) - 2) / STEP)), int(math.ceil((max(xs_) + 2) / STEP)) + 1):
        for gz in range(int(math.floor((min(zs_) - 2) / STEP)), int(math.ceil((max(zs_) + 2) / STEP)) + 1):
            key = (gx, gz)
            if key in pts_seen:
                continue
            x, z = gx * STEP, gz * STEP
            if poly_dist(x, z, q) > 1.5:
                continue
            pts_seen.add(key)
            cov = covering(x, z)
            inner = covering_strict(x, z) if len(cov) >= 2 else cov
            mine_here = [n for n in inner if n in MINE]
            if mine_here and len(inner) >= 2:
                for a in mine_here:
                    for b in inner:
                        if a == b:
                            continue
                        d = abs(inner[a] - inner[b])
                        pair = tuple(sorted((a, b)))
                        if (a, b) in overs or (b, a) in overs:
                            overpass_min[pair] = min(overpass_min.get(pair, 1e9), d)
                            continue
                        minGap[pair] = min(minGap.get(pair, 1e9), d)
                        if d < 0.04 - 1e-6:
                            zfight[pair] += 1
            # steps: to the next sample east and south, where the top deck changes chain on one level
            if cov:
                ta = max(cov, key=lambda n: cov[n])
                for dx, dz in ((STEP, 0), (0, STEP)):
                    c2 = covering(x + dx, z + dz)
                    if not c2:
                        continue
                    tb = max(c2, key=lambda n: c2[n])
                    if ta == tb or (ta not in MINE and tb not in MINE):
                        continue
                    if abs(cov[ta] - c2[tb]) > 3:
                        continue
                    if ((ta, tb) in overs) or ((tb, ta) in overs):
                        continue
                    mx, mz = x + dx / 2, z + dz / 2
                    ya, yb = plane_top(ta, mx, mz), plane_top(tb, mx, mz)
                    if ya is None or yb is None:
                        continue
                    pair = tuple(sorted((ta, tb)))
                    steps[pair] = max(steps[pair], abs(ya - yb))
say(f"   sample points: {len(pts_seen)}")
for pair, g in sorted(minGap.items(), key=lambda kv: kv[1]):
    flag = "  Z-FIGHT POINTS " + str(zfight[pair]) if zfight[pair] else ""
    say(f"   overlap {pair[0]} / {pair[1]}: least gap between the tops {g:.3f}{flag}")
    if zfight[pair]:
        fail(f"{pair[0]} and {pair[1]} overlap with tops under 0.04 apart at {zfight[pair]} points")
for pair, g in sorted(overpass_min.items()):
    say(f"   overpass {pair[0]} / {pair[1]}: tops {g:.2f} apart at least (deck 2 thick: {g - 2:.2f} clear)")
    if g < 18 - 1e-6:
        fail(f"overpass {pair} under 16 clear")
worst = 0
for pair, s in sorted(steps.items(), key=lambda kv: -kv[1]):
    worst = max(worst, s)
    if s > 0.05 + 1e-6:
        fail(f"step {s:.3f} between {pair[0]} and {pair[1]}")
say(f"   steps where a car drives from one deck onto another: {len(steps)} pairs, the largest {worst:.3f}")
for pair, s in sorted(steps.items(), key=lambda kv: -kv[1])[:12]:
    say(f"     {pair[0]} / {pair[1]}: {s:.3f}")

# ---------------------------------------------------------------------------------------------------------------- D
say("D. clearances")


def near_my_deck(x, z, reach):
    best, who = 1e9, None
    for name, q in MYQUADS:
        d = poly_dist(x, z, q)
        if d < best:
            best, who = d, name
    return best, who


QUEST = [("NIKO", -11196, -1060), ("OPAL", -13345, -1950)]
for nm, x, z in QUEST:
    d, who = near_my_deck(x, z, 50)
    say(f"   {nm} ({x}, {z}): nearest new deck {d:.1f} studs ({who}); a new deck over the spot: {d == 0}")
    if d < 6:
        fail(f"a new road within 6 of {nm}")
RINGS = [(-14843.43, -543.26), (-14579.5, -688.7), (-14306.36, -839.22), (-14046.43, -982.46), (-13765.28, -1137.39), (-13505.36, -1280.62),
         (-12153.57, -2025.54), (-11893.64, -2168.78), (-11620.5, -2319.3), (-11356.57, -2464.74)]
dmin = min(near_my_deck(x, z, 60)[0] for x, z in RINGS)
say(f"   BROADWAY's ten rings (radius 18, centre 7.38 up): the nearest new deck {dmin:.1f} studs from a ring's centre")
if dmin < 30:
    fail("a new deck within 30 of a BROADWAY ring")
TOKENS = [(-10536.6, -1215), (-10347.8, -1201), (-10159, -1215), (-9998.51, -1201), (-9971.83, -833), (-10137.25, -847), (-10331.85, -833), (-10526.45, -847),
          (-10413.25, -2753), (-10578.25, -2767), (-10248.25, -2767), (-10107.99, -2753)]
dmin = min(near_my_deck(x, z, 60)[0] for x, z in TOKENS)
say(f"   CARGO SPILL's twelve crates (3.9 over the dock roads): the nearest new deck {dmin:.1f} studs")
if dmin < 8:
    fail("a new deck within 8 of a CARGO SPILL crate")
TAKEN = [("NH_166 (bank)", -13860, -13741, -1658, -1559), ("NH_208 (store)", -13054, -12972, -2484, -2428), ("NH_256 (store)", -12795, -12706, -1172, -1083)]
for nm, x0, x1, z0, z1 in TAKEN:
    poly = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    d = min(min(poly_dist(px, pz, q) for px, pz in poly) for _, q in MYQUADS)
    hit = any(sat(poly, q, 10) for _, q in MYQUADS)
    say(f"   kept lot {nm}: nearest new deck corner distance {d:.1f}; a new deck within 10: {hit}")
    if hit:
        fail(f"a new deck within 10 of the kept lot {nm}")
def part_poly(p):
    """a dumped part's footprint (its box's four lower corners, flat)"""
    R = p[6:15]
    rx, rz, bx, bz = R[0], R[6], R[2], R[8]
    ux, uz = R[1], R[7]
    sx, sy, sz = p[15], p[16], p[17]
    # (a tilted part: its whole box's shadow, eight corners' hull is enough as their extreme rectangle along x and z)
    cs = []
    for a in (-1, 1):
        for b_ in (-1, 1):
            for c in (-1, 1):
                cs.append((p[3] + rx * sx / 2 * a + ux * sy / 2 * b_ + bx * sz / 2 * c, p[5] + rz * sx / 2 * a + uz * sy / 2 * b_ + bz * sz / 2 * c))
    return cs


def hull(points):
    pts = sorted(set(points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


STUNTPARTS = defaultdict(list)
for p in pl["parts"]:
    o = pl["owners"][p[0]]
    if o.startswith("MXLand.RoadStuntswest."):
        STUNTPARTS[o].append(hull(part_poly(p)))
for o, polys in STUNTPARTS.items():
    near = 1e9
    who = None
    for poly in polys:
        for n, q in MYQUADS:
            if sat(poly, q, 20):
                near, who = 0, n
                break
        if who:
            break
    say(f"   stunt piece {o} ({len(polys)} parts): a new deck within 20 of any of its parts: {who or 'none'}")
    if who:
        fail(f"a new deck by the stunt piece {o}")
# the ring's exit and merge lanes (standing and new): each side's corridor = the hull of the ring lane 110 back / on, the
# junction and the street's lane `reach` out, widened by 7; nothing of the places may stand in one, no new deck over one
# lower than 18 over it
ring = byName["WRing"]
ringNodes = {n: p for n, p in zip(ring["nodes"], ring["pts"])}
nodePos = {}
for c in chains:
    for n, p in zip(c["nodes"], c["pts"]):
        nodePos.setdefault(n, p)
CORRIDORS = []
for s in new["slips"]:
    J = nodePos.get(s["node"])
    if J is None or s["node"] not in ringNodes:
        continue
    other = s.get("street") or None
    if other is None:
        rc = byName[s["road"]]
        other = rc["nodes"][-2] if rc["nodes"][-1] == s["node"] else rc["nodes"][1]
    O = nodePos[other]
    sx, sz = unit(O[0] - J[0], O[2] - J[2])
    tx, tz = -sz, sx  # along the ring
    poly = [(J[0] + tx * 120 + sx * 20, J[2] + tz * 120 + sz * 20), (J[0] + tx * 120 + sx * 40, J[2] + tz * 120 + sz * 40),
            (J[0] + sx * (s["reach"] + 40), J[2] + sz * (s["reach"] + 40)),
            (J[0] - tx * 120 + sx * 40, J[2] - tz * 120 + sz * 40), (J[0] - tx * 120 + sx * 20, J[2] - tz * 120 + sz * 20)]
    CORRIDORS.append((s["node"], other, poly))
say(f"   the ring's exit and merge lanes: {len(CORRIDORS)} sides' corridors in the region")

# ---------------------------------------------------------------------------------------------------------------- E
say("E. what stands in the new roads' and places' way (71_structure_NH.lua 'clear')")
own = pl["owners"]
PLACEPOLYS = []  # (id, kind, poly) of every place footprint
for L_ in Z["lots"]:
    if L_["recipe"] in ("building",):
        PLACEPOLYS.append((L_["id"], "building", rect_poly(L_["cx"], L_["cz"], L_["ux"], L_["uz"], L_["hw"], L_["hd"])))
    elif L_["recipe"] == "reservoir":
        PLACEPOLYS.append((L_["id"], "reservoir", rect_poly(L_["cx"], L_["cz"], 1, 0, L_["hw"], L_["hd"])))
    else:
        PLACEPOLYS.append((L_["id"], L_["recipe"], rect_poly(L_["cx"], L_["cz"], L_["ux"], L_["uz"], L_["hw"], L_["hd"])))
        rp = L_.get("ramp")
        if rp:
            x0, x1 = min(rp["x0"], rp["x1"]), max(rp["x0"], rp["x1"])
            PLACEPOLYS.append((L_["id"] + "Ramp", "ramp", [(x0, rp["z"] - rp["width"] / 2), (x1, rp["z"] - rp["width"] / 2), (x1, rp["z"] + rp["width"] / 2),
                                                          (x0, rp["z"] + rp["width"] / 2)]))
for p in Z["pavings"]:
    PLACEPOLYS.append((p["id"], "paving" + ("-cut" if p["cut"] else ""), rect_poly(p["cx"], p["cz"], p["ux"], p["uz"], p["hw"], p["hd"])))
for lm in Z["landmarks"]:
    k = lm["kind"]
    if k == "arch":
        h = lm["span"] / 2
        for e in (-1, 1):
            if lm.get("axis") == "z":
                PLACEPOLYS.append((lm["id"], "landmark", rect_poly(lm["x"], lm["z"] + e * h, 1, 0, 2, 2)))
            else:
                PLACEPOLYS.append((lm["id"], "landmark", rect_poly(lm["x"] + e * h, lm["z"], 1, 0, 2, 2)))
    elif k == "lighthouse":
        PLACEPOLYS.append((lm["id"], "landmark", circle_poly(lm["x"], lm["z"], 10, 12)))
    else:
        hw, hd = {"clocktower": (13, 13), "mast": (6, 6), "crane": (12, 16)}[k]
        PLACEPOLYS.append((lm["id"], "landmark", rect_poly(lm["x"], lm["z"], 1, 0, hw, hd)))
for b in Z["bents"]:
    PLACEPOLYS.append(("bent", "bent", rect_poly(b["x"], b["z"], 1, 0, 4, 4)))
for pr in Z["props"]:
    if pr["kind"] in ("trees", "benches", "stalls", "crates"):
        r = {"trees": 3, "benches": 3, "stalls": 5, "crates": 4}[pr["kind"]]
        for q in pr["list"]:
            PLACEPOLYS.append((pr["id"], pr["kind"], circle_poly(q["x"], q["z"], r, 8)))

moved_fill = {}
for m in pl["models"]:
    if m["folder"] != "FillNH":
        continue
    poly = rect_poly(*m["rect"])
    why = None
    for name, q in MYQUADS:
        if sat(poly, q, 8):
            why = "road " + name
            break
    if not why:
        for pid, kind, q in PLACEPOLYS:
            if kind in ("bent",):
                continue
            if sat(poly, q, 6 if kind != "landmark" else 4):
                why = kind + " " + pid
                break
    if why:
        moved_fill[m["name"]] = (why, m["parts"], m["lights"])
say(f"   fill buildings to move: {len(moved_fill)}, {sum(v[1] for v in moved_fill.values())} parts, {sum(v[2] for v in moved_fill.values())} lights")
for k in sorted(moved_fill):
    say(f"     {k}: {moved_fill[k][0]} ({moved_fill[k][1]} parts, {moved_fill[k][2]} lights)")
moved_trees = []
for t in pl["trees"]:
    r = 3.0
    hit = None
    for name, q in MYQUADS:
        if poly_dist(t["x"], t["z"], q) < 6:
            hit = "road " + name
            break
    if not hit:
        for pid, kind, q in PLACEPOLYS:
            if poly_dist(t["x"], t["z"], q) < (4 if kind != "trees" else 6):
                hit = kind + " " + pid
                break
    if hit:
        moved_trees.append((t["folder"], t["x"], t["z"], hit))
cnt = defaultdict(int)
for f_, x, z, h in moved_trees:
    cnt[f_] += 1
say(f"   trees to move: {len(moved_trees)} ({dict(cnt)})")
# lamps (their Poles) and signal / sign furniture
lamps = []
for p in pl["parts"]:
    o = own[p[0]]
    if p[2] == "Pole" and (o.endswith("StreetLamp") or o.endswith("HighwayLamp") or o.endswith("DeckLamp")):
        lamps.append((o, p[3], p[5], p[4] + p[15] / 2))
moved_lamps = []
hl = byName["ZHarborLine"]
for o, x, z, top in lamps:
    d, who = near_my_deck(x, z, 30)
    if d < 3:
        if who == "ZHarborLine":
            # under the Harbor Line: kept if the deck's underside clears its head by 1+
            ys = [p[1] for p in DECK["ZHarborLine"][0]]
            best = None
            for (_, tris, _) in (DECK["ZHarborLine"],):
                for t in tris:
                    b = bary(t, x, z)
                    if b and min(b[:3]) >= -0.05:
                        best = b[3] if best is None else max(best, b[3])
            if best is not None and best - 2 >= top + 1:
                continue
        moved_lamps.append((o, x, z, who))
    else:
        for pid, kind, q in PLACEPOLYS:
            if poly_dist(x, z, q) < 2:
                moved_lamps.append((o, x, z, kind + " " + pid))
                break
say(f"   standing lamps to move: {len(moved_lamps)}")
for o, x, z, who in moved_lamps:
    say(f"     {o} at ({x:.0f}, {z:.0f}): {who}")
furn_hit = []
for fu in pl["furniture"]:
    d, who = near_my_deck(fu["x"], fu["z"], 20)
    if d < 2:
        furn_hit.append((fu["folder"], fu["name"], fu["x"], fu["z"], who))
    else:
        for pid, kind, q in PLACEPOLYS:
            if poly_dist(fu["x"], fu["z"], q) < 2:
                furn_hit.append((fu["folder"], fu["name"], fu["x"], fu["z"], kind + " " + pid))
                break
say(f"   signals / stop signs in the way: {len(furn_hit)}")
for f_ in furn_hit:
    say(f"     {f_}")
    fail(f"a signal or stop sign in the way: {f_}")
# sidewalk pieces crossed (cut) and their kept lengths
side_parts = []
for p in pl["parts"]:
    if own[p[0]] == "MXLand.SidewalksNH":
        R = p[6:15]
        rx, rz, bx, bz = R[0], R[6], R[2], R[8]
        sx, sz = p[15], p[17]
        poly = [(p[3] + rx * sx / 2 * a + bx * sz / 2 * c, p[5] + rz * sx / 2 * a + bz * sz / 2 * c) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        side_parts.append((p, poly))
CUTTERS = [(n, q) for n, q in MYQUADS] + [(pid, q) for pid, kind, q in PLACEPOLYS if kind == "paving-cut"]
cuts = []
for p, poly in side_parts:
    hits = [n for n, q in CUTTERS if sat(poly, q, 0.25)]
    if hits:
        cuts.append((p, poly, hits))
say(f"   sidewalk pieces to cut: {len(cuts)}")
for p, poly, hits in cuts:
    say(f"     piece at ({p[3]:.0f}, {p[5]:.0f}) {p[15]:.0f} x {p[17]:.0f}: {', '.join(sorted(set(hits)))}")
# the quest people keep their piece: the point under each still on a kept length (the piece minus the cutters' strips)
for nm, x, z in QUEST:
    for p, poly, hits in cuts:
        if poly_dist(x, z, poly) == 0:
            dd = min(poly_dist(x, z, q) for n, q in CUTTERS if n in hits)
            say(f"   {nm}'s sidewalk piece is cut elsewhere along it; {nm} stands {dd:.1f} from the nearest cut")
            if dd < 6:
                fail(f"{nm} within 6 of a sidewalk cut")
# anything else standing in a new deck's or a place's way (parts that are not road, sidewalk, fill, tree, lamp, signal)
other_hits = defaultdict(int)
for p in pl["parts"]:
    o = own[p[0]]
    if o.startswith(("Roads.", "MXLand.SidewalksNH", "MXBuildings.FillNH", "MXLand.PalmsNH", "MXLand.Roadside", "MXLand.Signals", "MXLand.StopSigns")):
        continue
    x, z = p[3], p[5]
    for name, q in MYQUADS:
        if poly_dist(x, z, q) < 1:
            other_hits[o + " / " + name] += 1
            break
say(f"   other standing parts over a new deck: {sum(other_hits.values())} {dict(other_hits) if other_hits else ''}")

# ---------------------------------------------------------------------------------------------------------------- F
say("F. the places")
stand_decks = STANDQUADS
bad = 0
for pid, kind, poly in PLACEPOLYS:
    if kind in ("paving", "paving-cut"):
        continue
    gap = {"building": 8, "landmark": 2, "bent": 0.5, "trees": 4, "benches": 2, "stalls": 1.5, "crates": 2, "reservoir": 6, "podium": 6, "parking": 6,
           "warehouse": 8, "ramp": 0}.get(kind, 2)
    for name, q in STANDQUADS + MYQUADS:
        if kind == "bent" and name == "ZHarborLine":
            continue
        if kind == "landmark" and pid == "HarborLight" and name == "ZPier1":
            continue
        if kind == "landmark" and pid == "ClockTower" and name == "ZCircus":
            continue
        if kind == "ramp" and name in ("WAv7",):
            continue
        if sat(poly, q, gap):
            bad += 1
            fail(f"place {pid} ({kind}) within {gap} of the deck of {name}")
            break
    for p, spoly in side_parts:
        if kind in ("ramp",):
            break
        if sat(poly, spoly, 0.5 if kind != "building" else 4):
            bad += 1
            fail(f"place {pid} ({kind}) on a sidewalk piece at ({p[3]:.0f}, {p[5]:.0f})")
            break
    for nm, x0, x1, z0, z1 in TAKEN:
        if sat(poly, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], 10):
            bad += 1
            fail(f"place {pid} within 10 of the kept lot {nm}")
    for nm, x, z in QUEST:
        if poly_dist(x, z, poly) < 8:
            bad += 1
            fail(f"place {pid} within 8 of {nm}")
    for node, other, cpoly in CORRIDORS:
        if kind != "bent" and sat(poly, cpoly, 2):
            bad += 1
            fail(f"place {pid} in the exit / merge lanes at {node} <- {other}")
# places against each other (buildings, plinths, decks, warehouses, landmarks, reservoir)
solid = [(pid, kind, poly) for pid, kind, poly in PLACEPOLYS if kind in ("building", "podium", "parking", "warehouse", "landmark", "reservoir")]
for i in range(len(solid)):
    for j in range(i + 1, len(solid)):
        a, b = solid[i], solid[j]
        if a[0] == b[0] or (a[0].startswith("PodiumTower") and b[1] == "podium") or (b[0].startswith("PodiumTower") and a[1] == "podium"):
            continue
        if sat(a[2], b[2], 5.5):
            bad += 1
            fail(f"places {a[0]} and {b[0]} closer than 6")
# pavings (flush surfaces) against the standing decks: they may touch a deck's edge, never lie over one by more than 0.5
for pid, kind, poly in PLACEPOLYS:
    if not kind.startswith("paving"):
        continue
    for name, q in STANDQUADS:
        if sat(poly, q, -0.5):
            bad += 1
            fail(f"paving {pid} over the deck of {name}")
            break
say(f"   places checked: {len(PLACEPOLYS)} footprints ({sum(1 for _ in Z['lots'])} lots, {len(Z['pavings'])} pavings, {len(Z['landmarks'])} landmarks, "
    f"{len(Z['bents'])} bents, {sum(len(p['list']) for p in Z['props'] if p['kind'] in ('trees', 'benches', 'stalls', 'crates'))} props); problems: {bad}")

# ---------------------------------------------------------------------------------------------------------------- G
say("G. parts and lights within 1,024 studs")
P = np.array([[p[3], p[5]] for p in pl["parts"]])
Lt = np.array([[l[1], l[3]] for l in pl["lights"]])
keep = np.ones(len(P), bool)
moved_set = set("MXBuildings.FillNH." + k for k in moved_fill)
for i, p in enumerate(pl["parts"]):
    if own[p[0]] in moved_set:
        keep[i] = False
keepL = np.ones(len(Lt), bool)
for i, l in enumerate(pl["lights"]):
    if l[4] in moved_set:
        keepL[i] = False
# moved trees (2.3 parts each) and lamps (3 parts, 1 light) at their places
rem_pts, rem_lts = [], []
for f_, x, z, h in moved_trees:
    rem_pts += [(x, z)] * 2
for o, x, z, who in moved_lamps:
    rem_pts += [(x, z)] * 3
    rem_lts.append((x, z))
# what is added, where (estimates; 71_structure_NH.lua "dry" counts the real ones in Studio)
add_pts, add_lts = [], []
for name in Z["chains"]:
    c = byName[name]
    pts = DECK[name][0]
    tris = DECK[name][1]
    nseg = len(pts) - 1
    for i in range(nseg):
        a, b = pts[i], pts[i + 1]
        mx, mz = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2
        straight = True
        if 0 < i < nseg - 1:
            pass
        add_pts += [(mx, mz)] * (2 if c.get("closed") or abs(math.atan2(b[2] - a[2], b[0] - a[0])) % (math.pi / 2) > 1e-3 else 1)
        if c.get("barriers"):
            add_pts += [(mx, mz)] * 2
    step = c.get("lampStep", 200)
    if step < 1e5:
        L = sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2]) for i in range(nseg))
        n = int(L / step * 2)
        for k in range(n):
            t = (k + 0.5) / max(1, n)
            # spread along the chain
            s = t * L
            acc = 0
            for i in range(nseg):
                seg = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2])
                if acc + seg >= s:
                    u = (s - acc) / seg
                    x = pts[i][0] + (pts[i + 1][0] - pts[i][0]) * u
                    z = pts[i][2] + (pts[i + 1][2] - pts[i][2]) * u
                    add_pts += [(x, z)] * 3
                    add_lts.append((x, z))
                    break
                acc += seg
    if c.get("piers"):
        L = sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2]) for i in range(nseg))
        add_pts += [(pts[-1][0], pts[-1][2])] * int(L / c.get("pierStep", 72) * 2)
    if c.get("endPad"):
        add_pts.append((pts[-1][0], pts[-1][2]))
COST = {"building": 40, "podium": 16, "parking": 40, "warehouse": 14, "reservoir": 30}
for L_ in Z["lots"]:
    add_pts += [(L_["cx"], L_["cz"])] * COST.get(L_["recipe"], 30)
for p in Z["pavings"]:
    add_pts += [(p["cx"], p["cz"])] * 1
for lm in Z["landmarks"]:
    n = {"clocktower": 30, "arch": 10, "mast": 14, "crane": 14, "lighthouse": 18}[lm["kind"]]
    add_pts += [(lm["x"], lm["z"])] * n
    if lm["kind"] == "lighthouse":
        add_lts.append((lm["x"], lm["z"]))
for b in Z["bents"]:
    add_pts += [(b["x"], b["z"])] * 3
for pr in Z["props"]:
    per = {"trees": 2.3, "benches": 4, "stalls": 4, "crates": 1, "watertanks": 7}[pr["kind"]]
    for q in pr["list"]:
        if isinstance(q, str):
            m = next((m for m in pl["models"] if m["name"] == q), None)
            if m:
                add_pts += [(m["rect"][0], m["rect"][1])] * int(per)
        else:
            add_pts += [(q["x"], q["z"])] * int(round(per))
for p, poly, hits in cuts:
    add_pts.append((p[3], p[5]))  # one more piece a cut, about
# THE SWAPS (Z1.swaps): standing fill buildings that carry lights, each put away and a catalogue building with none
# stood in its footprint (71_structure_NH.lua "swap"): their parts and lights out, 40 parts in
swaps = Z.get("swaps") or []
swapset = set("MXBuildings.FillNH." + s for s in swaps)
for i, p in enumerate(pl["parts"]):
    if own[p[0]] in swapset:
        keep[i] = False
for i, l in enumerate(pl["lights"]):
    if l[4] in swapset:
        keepL[i] = False
for s in swaps:
    m = next((m for m in pl["models"] if m["name"] == s), None)
    if m:
        add_pts += [(m["rect"][0], m["rect"][1])] * 40
AP = np.array(add_pts) if add_pts else np.zeros((0, 2))
AL = np.array(add_lts) if add_lts else np.zeros((0, 2))
RP = np.array(rem_pts) if rem_pts else np.zeros((0, 2))
RL = np.array(rem_lts) if rem_lts else np.zeros((0, 2))


def within(arr, x, z):
    if len(arr) == 0:
        return 0
    return int(((arr[:, 0] - x) ** 2 + (arr[:, 1] - z) ** 2 <= 1024 ** 2).sum())


worstB, worstA, worstLB, worstLA = (0, None), (0, None), (0, None), (0, None)
for x in range(-15500, -9300, 100):
    for z in range(-3800, 301, 100):
        b = within(P, x, z)
        lb = within(Lt, x, z)
        a = within(P[keep], x, z) - within(RP, x, z) + within(AP, x, z)
        la = within(Lt[keepL], x, z) - within(RL, x, z) + within(AL, x, z)
        if b > worstB[0]:
            worstB = (b, (x, z), lb)
        if a > worstA[0]:
            worstA = (a, (x, z), la)
        if lb > worstLB[0]:
            worstLB = (lb, (x, z), b)
        if la > worstLA[0]:
            worstLA = (la, (x, z), a)
say(f"   today (the download): the most parts within 1,024: {worstB[0]} at {worstB[1]} ({worstB[2]} lights there); the most lights: {worstLB[0]} at {worstLB[1]}")
say(f"   after Z1 (estimate: removed and added counted where they stand): the most parts: {worstA[0]} at {worstA[1]} ({worstA[2]} lights);"
    f" the most lights: {worstLA[0]} at {worstLA[1]} ({worstLA[2]} parts)")
say(f"   added in all (estimate): {len(AP)} parts, {len(AL)} lights; removed: {int((~keep).sum()) + len(RP)} parts, {int((~keepL).sum()) + len(RL)} lights")
for nm, (x, z) in (("the park's middle", (-12831, -1800)), ("the market", (-13633, -1953)), ("the Village", (-14700, -2200)), ("the Harbor Line", (-11110, -1800)),
                   ("the docks", (-10300, -1700))):
    b, lb = within(P, x, z), within(Lt, x, z)
    a = within(P[keep], x, z) - within(RP, x, z) + within(AP, x, z)
    la = within(Lt[keepL], x, z) - within(RL, x, z) + within(AL, x, z)
    say(f"   {nm} ({x}, {z}): {b} parts / {lb} lights today -> {a} / {la}")
if worstA[0] > 12500:
    fail("over 12,500 parts within 1,024 after Z1")
if worstLA[0] > worstLB[0]:
    fail("more lights in the densest circle after Z1 than before")
say(f"   swaps of lit fill buildings for unlit ones (Z1.swaps): {len(swaps)} {swaps}")
# what more it would take to bring every circle to 165 lights: the lit fill buildings in the circles still over, the most
# lights first (a suggestion for Z1.swaps; nothing here is applied)
LtA = Lt[keepL]
Lown = [l[4] for i, l in enumerate(pl["lights"]) if keepL[i]]
over = []
for x in range(-15500, -9300, 100):
    for z in range(-3800, 301, 100):
        la = within(LtA, x, z) - within(RL, x, z) + within(AL, x, z)
        if la > 165:
            over.append((x, z, la))
say(f"   probes (every 100) still over 165 lights after Z1: {len(over)}" + (f"; the worst {max(o[2] for o in over)}" if over else ""))
if over:
    lit = [m for m in pl["models"] if m["lights"] > 0 and m["name"] not in moved_fill and m["name"] not in swaps]
    chosen = []
    extra = defaultdict(int)  # lights taken out near each probe by the chosen
    remaining = list(over)
    while remaining:
        best, bestGain = None, 0
        for m in lit:
            if m["name"] in chosen:
                continue
            gain = sum(1 for (x, z, la) in remaining if (m["rect"][0] - x) ** 2 + (m["rect"][1] - z) ** 2 <= 1024 ** 2)
            score = gain * m["lights"]
            if score > bestGain:
                best, bestGain = m, score
        if not best:
            break
        chosen.append(best["name"])
        nxt = []
        for (x, z, la) in remaining:
            if (best["rect"][0] - x) ** 2 + (best["rect"][1] - z) ** 2 <= 1024 ** 2:
                la -= best["lights"]
            if la > 165:
                nxt.append((x, z, la))
        remaining = nxt
    say(f"   to bring them to 165 or less, swap also: {chosen} ({len(remaining)} probes left over)")

# ---------------------------------------------------------------------------------------------------------------- I
# THE NEW SIDEWALKS as 71_structure_NH.lua "apply" lays them (Z1.walks): from where the strip is 0.3+ clear of every
# standing deck and sidewalk piece to its end (a court: 32 short of it), on the side asked; each strip piece checked
# against every other deck, the standing sidewalks, the places and the other new strips
say("I. the new sidewalks (71_structure_NH.lua 'apply', Z1.walks)")


def sections2(pts):
    """lib's L.sections on flat points: per point (centre, right, mitre)"""
    n = len(pts)
    out = []
    for i in range(n):
        prev = pts[i - 1] if i > 0 else None
        nxt = pts[i + 1] if i < n - 1 else None
        tin = unit(pts[i][0] - prev[0], pts[i][1] - prev[1]) if prev else None
        tout = unit(nxt[0] - pts[i][0], nxt[1] - pts[i][1]) if nxt else None
        t = (tin[0] + tout[0], tin[1] + tout[1]) if (tin and tout) else (tin or tout)
        if math.hypot(*t) < 1e-4:
            t = tout or tin
        t = unit(*t)
        r = (-t[1], t[0])
        m = 1.0
        if tin and tout:
            rin = (-tin[1], tin[0])
            m = 1 / max(0.5, r[0] * rin[0] + r[1] * rin[1])
        out.append(((pts[i][0], pts[i][1]), r, m))
    return out


def sp2(S, off):
    return (S[0][0] + S[1][0] * off * S[2], S[0][1] + S[1][1] * off * S[2])


def bbox(poly):
    xs_, zs_ = [v[0] for v in poly], [v[1] for v in poly]
    return min(xs_), max(xs_), min(zs_), max(zs_)


STANDQ = [(c["name"], q) for c in chains[:nStand] for q in DECK[c["name"]][2]]
WALKS = []  # (chain, side, from, to, polys)
for wk in Z["walks"]:
    ch = byName[wk["chain"]]
    hw = ch["width"] / 2
    cpts = [(p[0], p[2]) for p in DECK[wk["chain"]][0]]
    secs = sections2(cpts)
    arc = [0.0]
    for i in range(1, len(secs)):
        arc.append(arc[-1] + math.hypot(secs[i][0][0] - secs[i - 1][0][0], secs[i][0][1] - secs[i - 1][0][1]))
    to = arc[-1] - (wk.get("court") or 0)

    def at(a, lat, secs=secs, arc=arc):
        i = 0
        while i < len(secs) - 2 and arc[i + 1] < a:
            i += 1
        A, B = secs[i], secs[i + 1]
        u = max(0.0, min(1.0, (a - arc[i]) / max(1e-9, arc[i + 1] - arc[i])))
        pa, pb = sp2(A, lat), sp2(B, lat)
        return (pa[0] + (pb[0] - pa[0]) * u, pa[1] + (pb[1] - pa[1]) * u)

    if wk["side"] == "both":
        sides = [1, -1]
    else:
        mid = secs[max(1, len(secs) // 2) - 1]
        sides = [1 if ((wk["side"] == "west") == (mid[1][0] < 0)) else -1]
    bx0, bx1 = min(s[0][0] for s in secs), max(s[0][0] for s in secs)
    bz0, bz1 = min(s[0][1] for s in secs), max(s[0][1] for s in secs)
    pad = hw + wk["w"] + 20
    obst = []
    for nm, q in STANDQ:
        a0, a1, c0, c1 = bbox(q)
        if a1 >= bx0 - pad and a0 <= bx1 + pad and c1 >= bz0 - pad and c0 <= bz1 + pad:
            obst.append(q)
    for p, poly in side_parts:
        a0, a1, c0, c1 = bbox(poly)
        if a1 >= bx0 - pad and a0 <= bx1 + pad and c1 >= bz0 - pad and c0 <= bz1 + pad:
            obst.append(poly)
    for s in sides:
        def clear(a, s=s):
            for k in range(5):
                p = at(a, s * (hw + wk["w"] * k / 4))
                for poly in obst:
                    if poly_dist(p[0], p[1], poly) < 0.3:
                        return False
            return True
        a = 0.0
        while a < to and not (clear(a) and clear(a + 0.5)):
            a += 0.5
        if to - a < 4:
            say(f"   {wk['chain']} side {s}: no room for a sidewalk")
            continue
        spts = [at(a, 0)] + [secs[i][0] for i in range(1, len(secs) - 1) if a + 0.5 < arc[i] < to - 0.5] + [at(to, 0)]
        ss = sections2(spts)
        lo, hi = (hw, hw + wk["w"]) if s == 1 else (-(hw + wk["w"]), -hw)
        polys = [[sp2(ss[i], lo), sp2(ss[i], hi), sp2(ss[i + 1], hi), sp2(ss[i + 1], lo)] for i in range(len(ss) - 1)]
        WALKS.append((wk["chain"], s, a, to, polys))
walk_bad = 0
for idx, (name, s, a, to, polys) in enumerate(WALKS):
    for q in polys:
        for p, poly in side_parts:
            if sat(q, poly, 0.0):
                walk_bad += 1
                fail(f"new sidewalk {name} side {s} over a standing sidewalk piece at ({p[3]:.0f}, {p[5]:.0f})")
                break
        for nm, dq in STANDQ + MYQUADS:
            if sat(q, dq, 0.0 if nm != name else -0.01):
                walk_bad += 1
                fail(f"new sidewalk {name} side {s} over the deck of {nm}")
                break
        for pid, kind, pq in PLACEPOLYS:
            if kind != "bent" and sat(q, pq, 0.0):
                walk_bad += 1
                fail(f"new sidewalk {name} side {s} over the place {pid} ({kind})")
                break
        for nm2, x0, x1, z0, z1 in TAKEN:
            if sat(q, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], 0.0):
                walk_bad += 1
                fail(f"new sidewalk {name} side {s} on the kept lot {nm2}")
        for nm2, x, z in QUEST:
            if poly_dist(x, z, q) < 4:
                walk_bad += 1
                fail(f"new sidewalk {name} within 4 of {nm2}")
        for jdx, (name2, s2, a2, to2, polys2) in enumerate(WALKS):
            if jdx > idx:
                for q2 in polys2:
                    if sat(q, q2, 0.0):
                        walk_bad += 1
                        fail(f"new sidewalks {name} and {name2} overlap")
                        break
    say(f"   {name:<14} side {s:+d}: from {a:6.1f} to {to:6.1f} along it ({to - a:5.1f} long, {len(polys)} pieces)")
say(f"   new sidewalk strips: {len(WALKS)}, {sum(len(w[4]) for w in WALKS)} pieces, {sum(w[3] - w[2] for w in WALKS):.0f} studs; problems: {walk_bad}")

# ---------------------------------------------------------------------------------------------------------------- J
# THE CATALOGUE'S PICKS (tools/z1_catalogue.py's dump of ServerStorage.MapProps.Buildings from the download): each lot's
# fitting buildings at 71_structure_NH.lua's scales and part caps; the pick here leaves out its little chance (Roblox's
# Random), so it is the likeliest one; every lot must have one
CATF = sys.argv[5] if len(sys.argv) > 5 else None
if CATF:
    say("J. the catalogue's buildings on the lots (71_structure_NH.lua's choose(), its chance left out)")
    cat = json.load(open(CATF))
    CAT = []
    for q in cat["protos"]:
        if q.get("missing"):
            fail(f"the catalogue has no {q['name']}")
            continue
        a = q.get("attrs", {})
        CAT.append({"name": q["name"], "pack": q["pack"], "w": a.get("Width", q["box"][0]), "d": a.get("Depth", q["box"][2]), "h": a.get("Height", q["box"][1]),
                    "parts": q["parts"], "lights": q["lights"]})
    say(f"   catalogue: {len(CAT)} buildings; MapProps.Fall holds {cat['fall']}")
    if "Tree1" not in cat["fall"] or "Tree3" not in cat["fall"]:
        fail("MapProps.Fall has no Tree1 / Tree3")
    SC = {True: (0.3, 0.8), False: (0.8, 1.15)}

    def ext(r, vx, vz):
        return 2 * (r["hw"] * abs(r["ux"] * vx + r["uz"] * vz) + r["hd"] * abs(-r["uz"] * vx + r["ux"] * vz))
    used_ = defaultdict(int)
    lots = [L_ for L_ in Z["lots"] if L_["recipe"] == "building"]
    for s_ in swaps:
        m = next((m for m in pl["models"] if m["name"] == s_), None)
        if m:
            cx, cz, ux, uz, hw_, hd_ = m["rect"]
            lots.append({"id": s_ + "Z1", "district": "Village", "cx": cx, "cz": cz, "ux": ux, "uz": uz, "hw": hw_, "hd": hd_, "fx": -uz, "fz": ux,
                         "maxH": min(140, m["height"] or 140)})
    tot_p, tot_max, tot_l = 0, 0, 0
    for L_ in lots:
        fac = ext(L_, -L_["fz"], L_["fx"]) - 2
        dep = ext(L_, L_["fx"], L_["fz"]) - 2
        cap = 320 if L_.get("tall") else (90 if L_.get("small") else 130)
        cands = []
        for c in CAT:
            lo_, hi_ = SC[c["pack"]]
            s_ = min(fac / c["w"], dep / c["d"], L_["maxH"] / c["h"], hi_)
            if s_ >= lo_ and c["parts"] <= cap:
                score = (c["w"] * s_) * (c["d"] * s_) / max(1, fac * dep) + (0.3 if L_.get("tall") and c["h"] * s_ > 120 else 0) - 0.12 * used_[c["name"]]
                cands.append((score, c, s_))
        if not cands:
            fail(f"lot {L_['id']}: no catalogue building fits ({fac:.0f} x {dep:.0f}, at most {L_['maxH']} tall)")
            continue
        cands.sort(key=lambda t: -t[0])
        score, c, s_ = cands[0]
        used_[c["name"]] += 1
        tot_p += c["parts"]
        tot_l += c["lights"]
        tot_max += max(t[1]["parts"] for t in cands)
        say(f"   {L_['id']:<14} {L_.get('district', ''):<8} {fac:5.0f} x {dep:4.0f}: {c['name']:<12} x{s_:.2f} ({c['w'] * s_:.0f} x {c['d'] * s_:.0f}, {c['h'] * s_:.0f} tall, "
            f"{c['parts']} parts); {len(cands)} fit")
    say(f"   {len(lots)} lots: the likeliest picks {tot_p} parts ({tot_l} lights, all taken out); at most {tot_max} parts (each lot's heaviest fitting building)")

# ---------------------------------------------------------------------------------------------------------------- H
X0, X1, Z0, Z1, S = -15500.0, -9300.0, -3800.0, 250.0, 3.2
W_, H_ = int((X1 - X0) / S), int((Z1 - Z0) / S)
HEAD = 70


def panel(after):
    img = Image.new("RGB", (W_, H_), (18, 20, 26))
    dr = ImageDraw.Draw(img)

    def px(x, z):
        return ((x - X0) / S, (z - Z0) / S)

    f = new["field"]
    b = f["box"]
    for r, row in enumerate(f["rows"]):
        z = b["z0"] + r * b["step"]
        for c, (sdf, h) in enumerate(row):
            x = b["x0"] + c * b["step"]
            col = (30, 46, 66) if sdf > 0 else (40, 48, 38)
            dr.rectangle([*px(x - b["step"] / 2, z - b["step"] / 2), *px(x + b["step"] / 2, z + b["step"] / 2)], fill=col)
    for p, poly in side_parts:
        dr.polygon([px(*q) for q in poly], fill=(84, 84, 80))
    for c in chains[:nStand]:
        for q in DECK[c["name"]][2]:
            dr.polygon([px(*v) for v in q], fill=(132, 132, 132) if c["kind"] == "highway" else (100, 100, 104))
    for m in pl["models"]:
        if after and m["name"] in moved_fill:
            continue
        dr.polygon([px(*v) for v in rect_poly(*m["rect"])], fill=(70, 78, 98), outline=(40, 44, 56))
    if after:
        DCOL = {"Midtown": (90, 170, 255), "Village": (230, 140, 90), "Uptown": (200, 200, 150), "Docks": (80, 200, 170)}
        for p in Z["pavings"]:
            dr.polygon([px(*v) for v in rect_poly(p["cx"], p["cz"], p["ux"], p["uz"], p["hw"], p["hd"])], fill=(150, 140, 120) if p["top"] > 0.5 else (95, 95, 100))
        for name, s, a, to, polys in WALKS:
            for q in polys:
                dr.polygon([px(*v) for v in q], fill=(176, 172, 160))
        for L_ in Z["lots"]:
            col = DCOL.get(L_.get("district"), (200, 200, 200))
            if L_["recipe"] == "reservoir":
                cx, cz, ln, r = L_["cx"], L_["cz"], L_["len"], L_["r"]
                dr.rectangle([*px(cx - ln / 2, cz - r), *px(cx + ln / 2, cz + r)], fill=(40, 110, 160))
                for e in (-1, 1):
                    q = px(cx + e * ln / 2, cz)
                    dr.ellipse([q[0] - r / S, q[1] - r / S, q[0] + r / S, q[1] + r / S], fill=(40, 110, 160))
                continue
            poly = rect_poly(L_["cx"], L_["cz"], L_["ux"], L_["uz"], L_["hw"], L_["hd"])
            fill = tuple(int(v * (0.55 if L_["recipe"] in ("podium", "parking") else 0.9)) for v in col)
            dr.polygon([px(*v) for v in poly], fill=fill, outline=(20, 20, 20))
            rp = L_.get("ramp")
            if rp:
                x0, x1 = min(rp["x0"], rp["x1"]), max(rp["x0"], rp["x1"])
                dr.rectangle([*px(x0, rp["z"] - rp["width"] / 2), *px(x1, rp["z"] + rp["width"] / 2)], fill=(240, 220, 120))
        for name in Z["chains"]:
            c = byName[name]
            if name == "ZHarborLine":
                pts = DECK[name][0]
                for i, q in enumerate(DECK[name][2]):
                    y = (pts[i][1] + pts[i + 1][1]) / 2
                    k = max(0.0, min(1.0, y / 26))
                    dr.polygon([px(*v) for v in q], fill=(int(150 + 105 * k), int(110 - 50 * k), 40))
                continue
            col = (70, 210, 235)
            if name.startswith("ZLane"):
                col = (235, 90, 200)
            elif name.startswith(("ZPier", "ZQuay")):
                col = (60, 230, 160)
            elif name.startswith(("ZPark", "ZCircus")):
                col = (150, 235, 110)
            for q in DECK[name][2]:
                dr.polygon([px(*v) for v in q], fill=col)
        for name, x, z, r, y in PADS:
            if name in MINE:
                q = px(x, z)
                dr.ellipse([q[0] - r / S, q[1] - r / S, q[0] + r / S, q[1] + r / S], fill=(70, 210, 235) if not name.startswith("ZPier") else (60, 230, 160))
        for bnt in Z["bents"]:
            q = px(bnt["x"], bnt["z"])
            dr.rectangle([q[0] - 2, q[1] - 2, q[0] + 2, q[1] + 2], fill=(255, 240, 0))
        for pr in Z["props"]:
            if pr["kind"] == "trees":
                for t in pr["list"]:
                    q = px(t["x"], t["z"])
                    dr.ellipse([q[0] - 2, q[1] - 2, q[0] + 2, q[1] + 2], fill=(60, 170, 70))
            elif pr["kind"] in ("stalls", "crates", "benches"):
                for t in pr["list"]:
                    q = px(t["x"], t["z"])
                    dr.rectangle([q[0] - 1, q[1] - 1, q[0] + 1, q[1] + 1], fill=(255, 200, 80))
        for lm in Z["landmarks"]:
            q = px(lm["x"], lm["z"])
            dr.regular_polygon((q[0], q[1], 9), 5, fill=(255, 70, 70), outline=(255, 255, 255))
    for nm, x0, x1, z0, z1 in TAKEN:
        dr.rectangle([*px(x0, z0), *px(x1, z1)], outline=(255, 60, 60), width=2)
    for nm, x, z in QUEST:
        q = px(x, z)
        dr.ellipse([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], fill=(255, 0, 255))
        dr.text((q[0] + 6, q[1] - 6), nm, fill=(255, 120, 255))
    return img


try:
    font = ImageFont.truetype("arial.ttf", 22)
    small = ImageFont.truetype("arial.ttf", 16)
except OSError:
    font = small = ImageFont.load_default()
left, right = panel(False), panel(True)
canvas = Image.new("RGB", (W_ * 2 + 30, H_ + HEAD + 120), (12, 13, 16))
canvas.paste(left, (0, HEAD))
canvas.paste(right, (W_ + 30, HEAD))
dr = ImageDraw.Draw(canvas)
dr.text((10, 12), "NEON HARBOR TODAY (the main place's download of 2026-11-22 21:02Z): the grid, its ring, the docks", fill=(230, 230, 230), font=font)
dr.text((W_ + 40, 12), "AFTER CONTRACT Z1 (standing in grey; new in colour)", fill=(230, 230, 230), font=font)
dr.text((10, 40), "roads grey, sidewalks light grey, fill buildings blue-grey; red boxes = lots kept for the bank and stores; magenta = quest people",
        fill=(170, 170, 170), font=small)
dr.text((W_ + 40, 40), "orange = the Harbor Line (brighter = higher, 26 up over the links; yellow = its bents); cyan = crescents, courts (their sidewalks "
        "light); green = the Commons' circus and drives; pink = lanes through blocks; teal = piers; tan / dark grey = pavings", fill=(170, 170, 170), font=small)
y0 = HEAD + H_ + 14
leg = [((90, 170, 255), "Midtown places"), ((230, 140, 90), "Village places"), ((200, 200, 150), "Uptown places"), ((80, 200, 170), "Docks places"),
       ((40, 110, 160), "reservoir"), ((60, 170, 70), "new trees"), ((255, 200, 80), "stalls / crates / benches"), ((255, 70, 70), "landmarks")]
x = W_ + 40
for col, txt in leg:
    dr.rectangle([x, y0, x + 18, y0 + 18], fill=col)
    dr.text((x + 24, y0), txt, fill=(220, 220, 220), font=small)
    x += 30 + 9 * len(txt)
# scale bar: 1,000 studs
bar = 1000 / S
dr.rectangle([20, y0 + 40, 20 + bar, y0 + 52], fill=(230, 230, 230))
dr.text((20, y0 + 58), "1,000 studs (north up: -z)", fill=(230, 230, 230), font=small)
dr.rectangle([W_ + 40, y0 + 40, W_ + 40 + bar, y0 + 52], fill=(230, 230, 230))
dr.text((W_ + 40, y0 + 58), "1,000 studs", fill=(230, 230, 230), font=small)
canvas.save(OUTPNG)
say(f"H. plan picture: {OUTPNG} ({canvas.size[0]} x {canvas.size[1]})")
say(f"RESULT: {len(fails)} failed")
with open(__file__.replace("z1_check.py", "z1_check_last.txt"), "w") as fh:
    fh.write("\n".join(lines) + "\n")
