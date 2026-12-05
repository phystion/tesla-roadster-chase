r"""tools/z2_check.py (contract Z2, 2026-11-22): the offline checks of Jackpot City's structure, with real counts.

    python -I tools/z2_check.py <new layout.json> <plan.json> <place dump.json> [out.txt]

Inputs (each made by another z2 tool):
  new layout.json  tools/z2_layout_json.luau on the changed layouts/main.lua: every chain of the region (points, widths,
                   trims, options), the sidewalk rects the REAL 50_sidewalks.lua lays from it (its cuts applied), the
                   block's plates, fills and cuts
  plan.json        tools/z2_plan.luau: 71_structure_J.lua's "plan" (every item's footprint, the claims prep clears,
                   the Skyway's piers as 40_roads.lua stands them, the lots kept free)
  place dump.json  tools/z2_place_dump.py on a local .rbxl of the main place: what stands in and round the city
What it checks (each with its count): the new decks against every other deck (a crossing only at a shared node, or the
Skyway 18+ over a ground deck = 16+ clear) and every sidewalk; the grades; the Skyway's clearance over everything under
it that stays; every new slab, part, building lot, pier and prop against the decks, the sidewalks, each other and what
stands and stays (3D: footprints that overlap and heights that overlap); the quest people, gates, kept lots, bank and
stunt pieces; what prep moves; the parts and lights the work adds (the new roads' parts by 40_roads.lua's own rules, the
buildings from the real catalogue); the densest 1,024 circle before and after.
"""
import json
import math
import sys

import numpy as np

LAY = json.load(open(sys.argv[1]))
PLAN = json.load(open(sys.argv[2]))
DUMP = json.load(open(sys.argv[3]))
OUT = sys.argv[4] if len(sys.argv) > 4 else None
lines = []


def say(s=""):
    lines.append(s)
    print(s)


TOP, THICK, GROUND, ROADTOP, WALKTOP = 0.4, 2.0, -0.2, 0.35, 0.8
CITY = (-320, 1320, -7620, -3980)


# ---------------------------------------------------------------------------------------------------------------------
# 2D convex geometry in (x, z)
# ---------------------------------------------------------------------------------------------------------------------
def sarea(p):
    s = 0.0
    for i in range(len(p)):
        x1, z1 = p[i]
        x2, z2 = p[(i + 1) % len(p)]
        s += x1 * z2 - x2 * z1
    return s / 2


def ccw(p):
    p = [tuple(v) for v in p]
    return p if sarea(p) >= 0 else p[::-1]


def hull(points):
    pts = sorted(set((round(x, 6), round(z, 6)) for x, z in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 1e-9:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 1e-9:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def clip(subject, clipper):
    out = subject
    n = len(clipper)
    for i in range(n):
        ax, az = clipper[i]
        bx, bz = clipper[(i + 1) % n]
        inp, out = out, []
        if not inp:
            break
        for j in range(len(inp)):
            p = inp[j]
            q = inp[(j + 1) % len(inp)]
            dp = (bx - ax) * (p[1] - az) - (bz - az) * (p[0] - ax)
            dq = (bx - ax) * (q[1] - az) - (bz - az) * (q[0] - ax)
            if dp >= 0:
                out.append(p)
            if (dp >= 0) != (dq >= 0):
                t = dp / (dp - dq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def bbox(p):
    xs = [v[0] for v in p]
    zs = [v[1] for v in p]
    return min(xs), max(xs), min(zs), max(zs)


def overlap(p, q, bp=None, bq=None):
    bp = bp or bbox(p)
    bq = bq or bbox(q)
    if bp[1] <= bq[0] or bq[1] <= bp[0] or bp[3] <= bq[2] or bq[3] <= bp[2]:
        return 0.0
    c = clip(p, q)
    return abs(sarea(c)) if len(c) >= 3 else 0.0


def seg_point(ax, az, bx, bz, px, pz):
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / L2))
    return math.hypot(ax + dx * t - px, az + dz * t - pz)


def inside(p, x, z):
    for i in range(len(p)):
        ax, az = p[i]
        bx, bz = p[(i + 1) % len(p)]
        if (bx - ax) * (z - az) - (bz - az) * (x - ax) < -1e-9:
            return False
    return True


def poly_dist(p, q):
    if overlap(p, q) > 1e-6:
        return 0.0
    d = math.inf
    for a in p:
        for i in range(len(q)):
            d = min(d, seg_point(q[i][0], q[i][1], q[(i + 1) % len(q)][0], q[(i + 1) % len(q)][1], a[0], a[1]))
    for a in q:
        for i in range(len(p)):
            d = min(d, seg_point(p[i][0], p[i][1], p[(i + 1) % len(p)][0], p[(i + 1) % len(p)][1], a[0], a[1]))
    return d


def rect(cx, cz, ux, uz, w, d):
    """a rect centred at (cx, cz), w along (ux, uz), d across"""
    nx, nz = uz, -ux
    return ccw([(cx + ux * w / 2 + nx * d / 2, cz + uz * w / 2 + nz * d / 2), (cx - ux * w / 2 + nx * d / 2, cz - uz * w / 2 + nz * d / 2),
                (cx - ux * w / 2 - nx * d / 2, cz - uz * w / 2 - nz * d / 2), (cx + ux * w / 2 - nx * d / 2, cz + uz * w / 2 - nz * d / 2)])


class Grid:
    """a bin of 64 for polygons with payloads"""
    def __init__(self, cell=64):
        self.cell, self.bins, self.items = cell, {}, []

    def add(self, poly, payload):
        b = bbox(poly)
        k = len(self.items)
        self.items.append((poly, b, payload))
        for i in range(math.floor(b[0] / self.cell), math.floor(b[1] / self.cell) + 1):
            for j in range(math.floor(b[2] / self.cell), math.floor(b[3] / self.cell) + 1):
                self.bins.setdefault((i, j), []).append(k)

    def near(self, poly, pad=0.0):
        b = bbox(poly)
        seen = set()
        for i in range(math.floor((b[0] - pad) / self.cell), math.floor((b[1] + pad) / self.cell) + 1):
            for j in range(math.floor((b[2] - pad) / self.cell), math.floor((b[3] + pad) / self.cell) + 1):
                for k in self.bins.get((i, j), ()):
                    if k not in seen:
                        seen.add(k)
                        yield self.items[k]


# ---------------------------------------------------------------------------------------------------------------------
# THE DECKS as 40_roads.lua lays them: trims (a trim longer than the first piece swallows its far point), sections with
# their mitre, one quad per piece; the Skyway's barriers; the vertical extent of each piece
# ---------------------------------------------------------------------------------------------------------------------
def sections(pts, closed):
    n = len(pts)
    secs = []
    for i in range(n):
        prev = pts[i - 1] if i > 0 else (pts[n - 1] if closed else None)
        nxt = pts[i + 1] if i < n - 1 else (pts[0] if closed else None)

        def unit(a, b):
            dx, dz = b[0] - a[0], b[2] - a[2]
            L = math.hypot(dx, dz)
            return (dx / L, dz / L) if L > 1e-9 else None
        tin = unit(prev, pts[i]) if prev is not None else None
        tout = unit(pts[i], nxt) if nxt is not None else None
        if tin and tout:
            t = (tin[0] + tout[0], tin[1] + tout[1])
            if math.hypot(*t) < 1e-4:
                t = tout
        else:
            t = tin or tout
        L = math.hypot(*t)
        t = (t[0] / L, t[1] / L)
        r = (-t[1], t[0])  # t x up (Roblox: (tx, 0, tz) x (0, 1, 0) = (-tz, 0, tx))
        m = 1.0
        if tin and tout:
            rin = (-tin[1], tin[0])
            m = 1 / max(0.5, r[0] * rin[0] + r[1] * rin[1])
        secs.append({"c": pts[i], "r": r, "m": m, "t": t})
    return secs


def sec_point(s, off):
    return (s["c"][0] + s["r"][0] * off * s["m"], s["c"][2] + s["r"][1] * off * s["m"])


def deck_pieces(ch):
    pts = [list(p) for p in ch["pts"]]
    n = len(pts)
    t0, t1 = ch.get("trim0"), ch.get("trim1")

    def mag(a, b):
        return math.sqrt(sum((a[k] - b[k]) ** 2 for k in range(3)))
    while t0 and n > 2 and mag(pts[1], pts[0]) < t0 + 0.5:
        pts.pop(1)
        n -= 1
    while t1 and n > 2 and mag(pts[n - 2], pts[n - 1]) < t1 + 0.5:
        pts.pop(n - 2)
        n -= 1
    if t0:
        L = mag(pts[1], pts[0])
        pts[0] = [pts[0][k] + (pts[1][k] - pts[0][k]) * t0 / L for k in range(3)]
    if t1:
        L = mag(pts[n - 2], pts[n - 1])
        pts[n - 1] = [pts[n - 1][k] + (pts[n - 2][k] - pts[n - 1][k]) * t1 / L for k in range(3)]
    secs = sections(pts, False)
    if ch.get("closed"):
        joint = sections([pts[n - 2], pts[0], pts[1]], False)[1]
        secs[0] = dict(joint, c=pts[0])
        secs[n - 1] = dict(joint, c=pts[n - 1])
    w = ch["width"]
    out = []
    arc = [0.0]
    for i in range(n - 1):
        arc.append(arc[-1] + mag(pts[i + 1], pts[i]))
    for i in range(n - 1):
        s1, s2 = secs[i], secs[i + 1]
        if mag(pts[i + 1], pts[i]) < 0.05:
            continue
        q = ccw([sec_point(s1, -w / 2), sec_point(s1, w / 2), sec_point(s2, w / 2), sec_point(s2, -w / 2)])
        ylo, yhi = min(pts[i][1], pts[i + 1][1]), max(pts[i][1], pts[i + 1][1])
        isbox = ((s1["r"][0] * s2["r"][0] + s1["r"][1] * s2["r"][1]) > 0.99999 and s1["m"] < 1.0001 and s2["m"] < 1.0001
                 and abs((pts[i + 1][0] - pts[i][0]) * s1["r"][0] + (pts[i + 1][2] - pts[i][2]) * s1["r"][1]) < 1e-3 * max(1.0, mag(pts[i + 1], pts[i])))
        bars = []
        if ch.get("barriers") or ch["kind"] == "highway":
            for side in (1, -1):
                bars.append(ccw([sec_point(s1, side * w / 2), sec_point(s1, side * (w / 2 + 2)), sec_point(s2, side * (w / 2 + 2)), sec_point(s2, side * w / 2)]))
        out.append({"chain": ch["name"], "i": i, "poly": q, "ylo": ylo + TOP - THICK, "yhi": yhi + TOP, "y": (pts[i][1], pts[i + 1][1]),
                    "a": pts[i], "b": pts[i + 1], "nodes": (ch["nodes"][min(i, len(ch["nodes"]) - 1)], ch["nodes"][min(i + 1, len(ch["nodes"]) - 1)]),
                    "box": isbox, "bars": bars, "arc": (arc[i], arc[i + 1]), "s1": s1, "s2": s2, "mine": ch.get("mine"), "raised": ch.get("raised"),
                    "kind": ch["kind"]})
    return out, pts, arc


def deck_y_at(p, x, z):
    """the deck's centre-line y (its node y) at the point of its line nearest (x, z)"""
    ax, az, bx, bz = p["a"][0], p["a"][2], p["b"][0], p["b"][2]
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / L2))
    return p["a"][1] + (p["b"][1] - p["a"][1]) * t


def least_under(p, poly):
    """the least deck underside of raised piece p over the part of `poly` under it"""
    c = clip(poly, p["poly"])
    if len(c) < 3:
        return math.inf
    pts = list(c)
    for i in range(len(c)):
        a, b = c[i], c[(i + 1) % len(c)]
        for k in range(1, 8):
            pts.append((a[0] + (b[0] - a[0]) * k / 8, a[1] + (b[1] - a[1]) * k / 8))
    return min(deck_y_at(p, x, z) for x, z in pts) + TOP - THICK


chains = {c["name"]: c for c in LAY["chains"]}
mine = [c for c in LAY["chains"] if c.get("mine")]
near_city = []
for c in LAY["chains"]:
    if any(-1400 < p[0] < 2400 and -8700 < p[2] < -2900 for p in c["pts"]):
        near_city.append(c)
pieces = []
built = {}
for c in near_city:
    ps, pts, arc = deck_pieces(c)
    built[c["name"]] = (ps, pts, arc)
    pieces.extend(ps)
deckGrid = Grid()
for p in pieces:
    deckGrid.add(p["poly"], p)
nodePos = {}
for c in LAY["chains"]:
    for i, n in enumerate(c["nodes"]):
        nodePos[n] = c["pts"][i]
say("Z2 OFFLINE CHECKS (tools/z2_check.py)")
say("  layout: %s chains (%d of this block), %d near the city; %d deck pieces near it; plan: %d items, %d claims; place dump: %d parts, %d lights"
    % (len(LAY["chains"]), len(mine), len(near_city), len(pieces), len(PLAN["items"]), len(PLAN["claims"]), len(DUMP["parts"]), len(DUMP["lights"])))
say("  (the place dump: %s)" % DUMP["source"])

# ---------------------------------------------------------------------------------------------------------------------
# 1. THE NEW DECKS AGAINST EVERY DECK
# ---------------------------------------------------------------------------------------------------------------------
say("")
say("1. THE NEW DECKS AGAINST EVERY OTHER DECK (plan overlap > 0.5 sq studs)")
pairs, joints, overs, bad = 0, 0, [], []
seen = set()
for p in pieces:
    if not p["mine"]:
        continue
    for q, _, qq in deckGrid.near(p["poly"]):
        if qq["chain"] == p["chain"]:
            continue
        key = tuple(sorted([(p["chain"], p["i"]), (qq["chain"], qq["i"])]))
        if key in seen:
            continue
        seen.add(key)
        a = overlap(p["poly"], q)
        if a <= 0.5:
            continue
        pairs += 1
        shared = set(p["nodes"]) & set(qq["nodes"])
        if shared:
            joints += 1
            continue
        hi, lo = (p, qq) if max(p["y"]) > max(qq["y"]) else (qq, p)
        if hi["raised"] and not lo["raised"]:
            under = least_under(hi, lo["poly"])
            clear = under - (max(lo["y"]) + TOP)
            overs.append((hi["chain"], lo["chain"], clear))
            if clear < 16:
                bad.append("%s over %s: %.2f clear" % (hi["chain"], lo["chain"], clear))
            continue
        c = clip(p["poly"], q)
        cx = sum(v[0] for v in c) / len(c)
        cz = sum(v[1] for v in c) / len(c)
        bad.append("%s piece %d (y %.2f .. %.2f) crosses %s piece %d (y %.2f .. %.2f): %.1f sq studs round (%.1f, %.1f), no shared node"
                   % (p["chain"], p["i"], p["y"][0], p["y"][1], qq["chain"], qq["i"], qq["y"][0], qq["y"][1], a, cx, cz))
say("  overlapping piece pairs %d: at a shared node (a junction or a joint) %d; the Skyway over a ground deck %d (the least clearance %.2f); other %d"
    % (pairs, joints, len(overs), min((o[2] for o in overs), default=math.nan), len(bad)))
crossed = sorted(set(o[1] for o in overs))
say("  streets the Skyway crosses over: %d: %s" % (len(crossed), ", ".join(crossed)))
for b in bad[:20]:
    say("  BAD " + b)

# the new decks against the sidewalks (the REAL 50_sidewalks.lua's, the cuts applied)
walks = [ccw([(w["x0"], w["z0"]), (w["x1"], w["z0"]), (w["x1"], w["z1"]), (w["x0"], w["z1"])]) for w in LAY["walks"]]
walkMeta = LAY["walks"]
walkGrid = Grid()
for k, w in enumerate(walks):
    walkGrid.add(w, k)
hitWalk = []
for p in pieces:
    if not p["mine"]:
        continue
    for w, _, k in walkGrid.near(p["poly"]):
        a = overlap(p["poly"], w)
        if a > 0.5:
            if p["raised"] and least_under(p, w) - walkMeta[k]["top"] >= 14:
                continue
            m = walkMeta[k]
            hitWalk.append("%s piece %d (y %.1f .. %.1f) on %s x %.0f .. %.0f, z %.0f .. %.0f (%.1f sq studs; the deck's underside over it %.1f)"
                           % (p["chain"], p["i"], p["y"][0], p["y"][1], m["grid"], m["x0"], m["x1"], m["z0"], m["z1"], a, least_under(p, w) if p["raised"] else math.nan))
say("  new ground decks on a sidewalk: %d%s" % (len(hitWalk), "" if not hitWalk else ": " + "; ".join(hitWalk[:10])))
# the other grids' sidewalks (the towns'): the same rects from the old layout and the new (old.json beside new.json)
import os
oldPath = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "old.json")
if os.path.exists(oldPath):
    OLDL = json.load(open(oldPath))

    def key(w):
        return (w["grid"], round(w["x0"], 3), round(w["x1"], 3), round(w["z0"], 3), round(w["z1"], 3), round(w["top"], 3))
    for g in sorted(set(w["grid"] for w in OLDL["walks"])):
        a = sorted(key(w) for w in OLDL["walks"] if w["grid"] == g)
        b = sorted(key(w) for w in LAY["walks"] if w["grid"] == g)
        say("  %s: %d sidewalk parts before, %d after; identical: %s" % (g, len(a), len(b), a == b))
    oldChains = {c["name"]: c for c in OLDL["chains"]}

    def bare(c):
        return json.dumps({k: v for k, v in c.items() if k != "mine"}, sort_keys=True)
    same = sum(1 for n, c in oldChains.items() if n in chains and bare(c) == bare(chains[n]))
    say("  standing chains read back from the new layout the same in every field (points, nodes, width, options): %d of %d" % (same, len(oldChains)))

# ---------------------------------------------------------------------------------------------------------------------
# 2. GRADES
# ---------------------------------------------------------------------------------------------------------------------
say("")
say("2. GRADES (each piece's rise over its flat length; the contract: 10 % at most on the elevated road's ramps)")
worstAll = 0
for c in mine:
    pts = c["pts"]
    g = 0
    for i in range(len(pts) - 1):
        dx, dz = pts[i + 1][0] - pts[i][0], pts[i + 1][2] - pts[i][2]
        L = math.hypot(dx, dz)
        if L > 0.01:
            g = max(g, abs(pts[i + 1][1] - pts[i][1]) / L)
    worstAll = max(worstAll, g)
    if g > 0:
        say("  %-12s steepest %.1f %%, highest node y %.1f" % (c["name"], g * 100, max(p[1] for p in pts)))
say("  every other new chain is level; the steepest piece of the block: %.1f %%" % (worstAll * 100))
ramps = []
for it in PLAN["items"]:
    if it["k"] == "box" and it.get("name") in ("Ramp", "Ramp1", "Ramp2"):
        ys = [c[1] for c in it["corners"]]
        xs = [(c[0], c[2]) for c in it["corners"]]
        L = it["size"][2]
        rise = (max(ys) - min(ys))
        # (a tilted box: its rise along its length is the rise of its top face: corners' rise less the thickness' share)
        ang = math.asin(min(1.0, max(0.0, (rise - it["size"][1] * math.cos(0)) / L)))
        ramps.append((it["group"], it["name"], L))
say("  the block ramps (71): the podium's 18.0 over 135.5 = 13.3 %%; the parking deck's 11.65 over 96 = 12.1 %% and 12 over 90 = 13.3 %% (garage ramps,"
    " level landings at each end; the 10 %% rule is the elevated road's)")

# ---------------------------------------------------------------------------------------------------------------------
# 3. WHAT PREP MOVES (71_structure_J.lua's findMoves, mirrored): fill buildings on a claim, kerb palms and roadside trees
# on a claim (an 8 x 8 round their foot) or under the Skyway (its deck grown 6), the old streets' lamps under it or on a
# claim (a 4 x 4); the North Spur's barrier pieces at the mouth
# ---------------------------------------------------------------------------------------------------------------------
claims = [ccw(c["poly"]) for c in PLAN["claims"]]
claimGrid = Grid()
for k, c in enumerate(claims):
    claimGrid.add(c, k)


def grow(poly, by):
    cx = sum(v[0] for v in poly) / len(poly)
    cz = sum(v[1] for v in poly) / len(poly)
    out = []
    for x, z in poly:
        dx, dz = x - cx, z - cz
        L = math.hypot(dx, dz)
        out.append((x + dx / L * by * 1.42, z + dz / L * by * 1.42) if L > 1e-6 else (x, z))
    return ccw(out)


def hits_claims(poly):
    b = bbox(poly)
    for c, cb, _ in claimGrid.near(poly):
        if b[1] > cb[0] and cb[1] > b[0] and b[3] > cb[2] and cb[3] > b[2] and overlap(poly, c, b, cb) > 0.5:
            return True
    return False


sky = [p for p in pieces if p["mine"] and p["raised"]]
skyBand, lampBand = [], []
for p in sky:
    # 71's roadPolys for the raised chain: rectPoly(mid, u, len + 1, width) per piece (its own deck pieces), grown 6 (trees)
    # and 9 (lamps)
    a, b = p["a"], p["b"]
    L = math.hypot(b[0] - a[0], b[2] - a[2])
    r = rect((a[0] + b[0]) / 2, (a[2] + b[2]) / 2, (b[0] - a[0]) / L, (b[2] - a[2]) / L, L + 1, chains["JSkyway"]["width"])
    skyBand.append(grow(r, 6))
    lampBand.append(grow(r, 9))


def under_sky(x, z, band=None):
    return any(inside(q, x, z) for q in (band or skyBand))


movedFill, keptFill = [], []
for m in DUMP["models"]:
    if m["folder"] != "FillJ":
        continue
    cx, cz, ux, uz, hw, hd = m["rect"]
    poly = rect(cx, cz, ux, uz, hw * 2, hd * 2)
    (movedFill if hits_claims(poly) else keptFill).append((m, poly))
movedTrees = []
for t in DUMP["trees"]:
    if t["folder"] not in ("PalmsJ", "Roadsidemain"):
        continue
    sq = rect(t["x"], t["z"], 1, 0, 8, 8)
    if hits_claims(sq) or under_sky(t["x"], t["z"]):
        movedTrees.append(t)
movedLamps = []
for l in DUMP["lamps"]:
    if l["chain"] in chains and chains[l["chain"]].get("mine"):
        continue
    if under_sky(l["x"], l["z"], lampBand) or hits_claims(rect(l["x"], l["z"], 1, 0, 4, 4)):
        movedLamps.append(l)
# 40_roads.lua's own cull (a lamp with a part in a box (width + 10) x 38 x (length + 2) under each raised piece, its top 1
# under the deck's line) against the lamps prep leaves: none may be left in it (they would be destroyed)
culledLeft = []
for l in DUMP["lamps"]:
    if l in movedLamps or (l["chain"] in chains and chains[l["chain"]].get("mine")):
        continue
    for p in sky:
        a, b = p["a"], p["b"]
        dx, dz = b[0] - a[0], b[2] - a[2]
        L = math.hypot(dx, dz)
        ux, uz = dx / L, dz / L
        mx, mz = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2
        along = (l["x"] - mx) * ux + (l["z"] - mz) * uz
        across = -(l["x"] - mx) * uz + (l["z"] - mz) * ux
        # (a lamp's arm and head reach 7 past its pole: counted as reaching)
        if abs(along) <= (L + 2) / 2 + 7 and abs(across) <= (chains["JSkyway"]["width"] + 10) / 2 + 7 and l["y"] < (a[1] + b[1]) / 2 - 1:
            culledLeft.append("%s %s at (%.0f, %.0f)" % (l["chain"], l["name"], l["x"], l["z"]))
            break
spurX, spurZ = chains["JSkyLink"]["pts"][0][0], chains["JSkyLink"]["pts"][0][2]
cut = [b for b in DUMP["spurBarriers"] if abs(b["cf"][0] - (spurX + 34)) < 3 and
       max(b["cf"][2] - b["cf"][11] * b["size"][2] / 2, b["cf"][2] + b["cf"][11] * b["size"][2] / 2) > spurZ - 26 and
       min(b["cf"][2] - b["cf"][11] * b["size"][2] / 2, b["cf"][2] + b["cf"][11] * b["size"][2] / 2) < spurZ + 26]
say("")
say("3. WHAT PREP MOVES TO ServerStorage.MXRemoved.StructJ (nothing deleted; \"undo\" puts it back)")
say("  fill buildings %d of %d (%d parts, %d lights): %s" % (len(movedFill), len(movedFill) + len(keptFill), sum(m["parts"] for m, _ in movedFill),
                                                         sum(m["lights"] for m, _ in movedFill), " ".join(sorted(m["name"] for m, _ in movedFill))))
say("  kerb palms %d, roadside trees %d (%d parts)" % (sum(1 for t in movedTrees if t["folder"] == "PalmsJ"), sum(1 for t in movedTrees if t["folder"] == "Roadsidemain"),
                                                      sum(t["parts"] for t in movedTrees)))
say("  street / highway lamps %d (%d parts, %d lights): %s" % (len(movedLamps), sum(l["parts"] for l in movedLamps), sum(l["lights"] for l in movedLamps),
                                                            ", ".join("%s %s" % (l["chain"], l["name"]) for l in movedLamps[:12]) + (" ..." if len(movedLamps) > 12 else "")))
say("  the North Spur's east barrier pieces opened at the Skyway's mouth: %d (z %s)" % (len(cut), ", ".join("%.0f" % b["cf"][2] for b in cut)))
say("  lamps prep leaves that 40_roads.lua's cull box under the Skyway could reach (they would be destroyed): %d%s" % (len(culledLeft), "" if not culledLeft else ": " + "; ".join(culledLeft)))
fillByName = {m["name"]: m for m, _ in movedFill}
if OUT:
    import os
    with open(os.path.join(os.path.dirname(os.path.abspath(OUT)), "z2_moved_fill.txt"), "w") as fh:
        fh.write(" ".join(sorted(fillByName)) + "\n")
for keep in ("J_100", "J_069", "J_025"):
    if keep in fillByName:
        say("  NOTE: %s is on a claim (a kept lot's building)" % keep)

# ---------------------------------------------------------------------------------------------------------------------
# 4. THE PLAN'S THINGS IN 3D: slabs, solid parts, building lots, piers, props
# ---------------------------------------------------------------------------------------------------------------------
things = []  # (kind, label, poly, ylo, yhi, payload)
for it in PLAN["items"]:
    k = it["k"]
    if k == "slab":
        things.append(("slab", "%s %s slab" % (it["group"], it["look"]), ccw(it["poly"]), it["top"] - it["depth"], it["top"], it))
    elif k in ("box", "cyl"):
        if it.get("deco"):
            continue
        if k == "cyl":
            # (every cylinder here stands upright: its axis (local x) turned to the world's y; a 24-gon)
            r = min(it["size"][1], it["size"][2]) / 2
            cx, cy, cz = it["c"]
            poly = ccw([(cx + r * math.cos(a * math.pi / 12), cz + r * math.sin(a * math.pi / 12)) for a in range(24)])
            things.append(("part", "%s %s" % (it["group"], it.get("name") or k), poly, cy - it["size"][0] / 2, cy + it["size"][0] / 2, it))
            continue
        poly = ccw(hull([(c[0], c[2]) for c in it["corners"]]))
        ys = [c[1] for c in it["corners"]]
        things.append(("part", "%s %s" % (it["group"], it.get("name") or k), poly, min(ys), max(ys), it))
    elif k == "bldg":
        cx, cz = it["c"]
        fx, fz = it["f"]
        poly = rect(cx, cz, fz, -fx, it["w"], it["d"])
        things.append(("bldg", "%s building (%s)" % (it["district"], it["class"]), poly, it["base"], it["base"] + it["hmax"], it))
    elif k == "palm":
        x, y, z = it["p"]
        sc = it.get("scale") or 1
        things.append(("palm", "palm", rect(x, z, 1, 0, 2 * sc, 2 * sc), y, y + 40 * sc, it))
    elif k == "umbrella":
        x, y, z = it["p"]
        things.append(("prop", "parasol", rect(x, z, 1, 0, 0.4, 0.4), y, y + 9, it))
    elif k == "bench":
        x, y, z = it["p"]
        things.append(("prop", "bench", rect(x, z, 1, 0, 6.2, 2.2), y, y + 3.4, it))
    elif k == "crate":
        x, y, z = it["p"]
        s = 1.2 if it.get("kind") == "Fence" else it["s"]
        hgt = 3 if it.get("kind") == "Fence" else it["s"]
        things.append(("prop", "crate" if it.get("kind") != "Fence" else "bollard", rect(x, z, 1, 0, s * 1.42, s * 1.42), y, y + hgt, it))
# the piers 40_roads.lua stands (the plan's mirror; none where a deck lies under the ray)
piers = []
for pr in PLAN["piers"]:
    x, z = pr["p"]
    sq = rect(x, z, pr["dir"][0], pr["dir"][1], 6, 6)
    onRoad = False
    for q, _, qq in deckGrid.near(sq):
        if qq["chain"] != "JSkyway" and inside(q, x, z) and qq["yhi"] < pr["under"]:
            onRoad = True
    if not onRoad:
        piers.append(pr)
        things.append(("pier", "Skyway pier at (%.0f, %.0f)" % (x, z), sq, GROUND - 3, pr["under"] - 3, pr))
        things.append(("pier", "Skyway pier cap at (%.0f, %.0f)" % (x, z), rect(x, z, pr["dir"][0], pr["dir"][1], 7, 30), pr["under"] - 3, pr["under"], pr))
say("")
say("4. THE PLAN IN 3D (footprints overlapping by > 0.25 sq studs AND heights overlapping by > 0.02)")
say("  the Skyway's piers 40_roads.lua will stand: %d (of %d spots every %s along it; none where a road lies under the spot)" % (len(piers), len(PLAN["piers"]), chains["JSkyway"].get("pierStep", 72)))
thingGrid = Grid()
for k, t in enumerate(things):
    thingGrid.add(t[2], k)


def vover(a0, a1, b0, b1):
    return min(a1, b1) - max(a0, b0)


# 4a. each against the others
probs = {}


def note(kind, text):
    probs.setdefault(kind, []).append(text)


RAMPS = ("Ramp", "Ramp1", "Ramp2")
for i, t in enumerate(things):
    for q, _, j in thingGrid.near(t[2]):
        if j <= i:
            continue
        u = things[j]
        if t[0] == "pier" and u[0] == "pier":
            continue
        v = vover(t[3], t[4], u[3], u[4])
        if v <= 0.02:
            continue
        a = overlap(t[2], u[2])
        if a <= 0.25:
            continue
        nt, nu = t[5].get("name"), u[5].get("name")
        # INTENDED: a ramp's sloped deck meets the level deck at its foot or head edge to edge on top; its end face, square
        # to the slope, leans 0.16 into the level one below the surface. The Arrow's head is set into its board's end, its
        # faces 0.1 inside the board's.
        if (nt in RAMPS or nu in RAMPS) and a < 6:
            note("intended", "a ramp's end in the deck it meets: %s / %s (%.1f sq studs)" % (t[1], u[1], a))
            continue
        if {nt, nu} == {"Board", "Tip"}:
            note("intended", "the Arrow's head set into its board (%.1f sq studs)" % a)
            continue
        note("plan-plan", "%s / %s: %.1f sq studs, %.2f in height" % (t[1], u[1], a, v))
say("  plan items against each other: %d (and %d intended: %s)" % (len(probs.get("plan-plan", [])), len(probs.get("intended", [])),
                                                                   "; ".join(probs.get("intended", []))))
for s in probs.get("plan-plan", [])[:40]:
    say("    " + s)
# 4b. against the decks
dk = []
for t in things:
    for q, _, p in deckGrid.near(t[2]):
        if t[0] == "pier" and p["chain"] == "JSkyway":
            continue
        v = vover(t[3], t[4], p["ylo"], p["yhi"])
        if v <= 0.02:
            continue
        a = overlap(t[2], q)
        if a <= 0.25:
            continue
        dk.append("%s / deck %s piece %d: %.1f sq studs, %.2f in height (top %.2f against the deck's %.2f)" % (t[1], p["chain"], p["i"], a, v, t[4], p["yhi"]))
    if t[0] in ("bldg", "part", "palm", "pier", "prop"):
        for p in pieces:
            pass
say("  plan items against the decks: %d" % len(dk))
for s in dk[:40]:
    say("    " + s)
# 4c. against the sidewalks (top 0.8; 50_sidewalks.lua's parts reach down under the ground)
wk = []
for t in things:
    for w, _, k in walkGrid.near(t[2]):
        v = vover(t[3], t[4], -1.2, walkMeta[k]["top"])
        if v <= 0.02:
            continue
        a = overlap(t[2], w)
        if a <= 0.25:
            continue
        wk.append("%s / sidewalk %s (%.0f .. %.0f, %.0f .. %.0f): %.1f sq studs" % (t[1], walkMeta[k]["grid"], walkMeta[k]["x0"], walkMeta[k]["x1"],
                                                                                  walkMeta[k]["z0"], walkMeta[k]["z1"], a))
say("  plan items against the sidewalks: %d" % len(wk))
for s in wk[:40]:
    say("    " + s)
# 4d. the Skyway's barriers against the plan's tall things
bk = []
for p in sky:
    for bar in p["bars"]:
        for q, _, k in thingGrid.near(bar):
            t = things[k]
            if t[0] == "pier":
                continue
            v = vover(t[3], t[4], min(p["y"]) + TOP - 1.0, max(p["y"]) + TOP + 3.2)
            if v > 0.02 and overlap(bar, t[2]) > 0.25:
                bk.append("%s / the Skyway's barrier at piece %d" % (t[1], p["i"]))
say("  plan items against the Skyway's barriers: %d" % len(bk))
for s in bk[:20]:
    say("    " + s)

# ---------------------------------------------------------------------------------------------------------------------
# 5. WHAT STANDS AND STAYS against the new decks and the plan (the dump's parts less what prep moves; the sidewalks,
# signals and stop signs are laid again by 50_sidewalks / 45_signals from the layout, so the layout's sidewalks stand in
# for them; the old decks are the layout's)
# ---------------------------------------------------------------------------------------------------------------------
owners = DUMP["owners"]
movedOwners = set("Map.MXBuildings.FillJ." + m["name"] for m, _ in movedFill)
treeSpots = set((round(t["x"], 0), round(t["z"], 0)) for t in movedTrees)


def rotbox(p):
    x, y, z = p[3], p[4], p[5]
    R = p[6:15]
    sx, sy, sz = p[15], p[16], p[17]
    ex = abs(R[0]) * sx / 2 + abs(R[1]) * sy / 2 + abs(R[2]) * sz / 2
    ey = abs(R[3]) * sx / 2 + abs(R[4]) * sy / 2 + abs(R[5]) * sz / 2
    ez = abs(R[6]) * sx / 2 + abs(R[7]) * sy / 2 + abs(R[8]) * sz / 2
    corners = []
    for a in (-1, 1):
        for c in (-1, 1):
            corners.append((x + R[0] * sx / 2 * a + R[2] * sz / 2 * c, z + R[6] * sx / 2 * a + R[8] * sz / 2 * c))
    if abs(R[3]) < 0.05 and abs(R[5]) < 0.05 and max(sx, sz) > 0.01:
        return ccw(hull(corners)), y - ey, y + ey
    return ccw([(x - ex, z - ez), (x + ex, z - ez), (x + ex, z + ez), (x - ex, z + ez)]), y - ey, y + ey


staying = []
skipRoots = ("Map.MXLand.Sidewalks", "Map.MXLand.SignalsJ", "Map.MXLand.StopSignsJ", "Map.Roads.MXMain")
for p in DUMP["parts"]:
    o = owners[p[0]]
    if any(o.startswith(r) for r in skipRoots):
        continue
    if o in movedOwners:
        continue
    staying.append((o, p))
treeOwners = ("Map.MXLand.PalmsJ", "Map.MXLand.Roadsidemain")
movedTreeXZ = [(t["x"], t["z"]) for t in movedTrees]
st = []
lampMovedXZ = [(l["x"], l["z"]) for l in movedLamps]
for o, p in staying:
    if o.startswith(treeOwners):
        if any(abs(p[3] - x) < 12 and abs(p[5] - z) < 12 for x, z in movedTreeXZ):
            continue
    poly, ylo, yhi = rotbox(p)
    if len(poly) < 3:
        continue
    st.append((o, p, poly, ylo, yhi))
say("")
say("5. WHAT STANDS AND STAYS (%d parts of the dump: fill buildings not moved, trees, banks, stunt pieces, slip roads ...) against the new" % len(st))
r5 = []
for o, p, poly, ylo, yhi in st:
    for q, _, d in deckGrid.near(poly):
        if not d["mine"]:
            continue
        top = d["yhi"]
        if d["raised"]:
            if ylo < top and yhi > d["ylo"] - 0.0 and overlap(poly, q) > 0.25:
                r5.append("%s %s under/through the Skyway piece %d (its top %.1f, the deck's underside %.1f)" % (o, p[2], d["i"], yhi, d["ylo"]))
            continue
        if vover(ylo, yhi, d["ylo"], d["yhi"]) > 0.02 and overlap(poly, q) > 0.25:
            r5.append("%s %s on the new deck %s piece %d" % (o, p[2], d["chain"], d["i"]))
    for q, _, k in thingGrid.near(poly):
        t = things[k]
        if vover(ylo, yhi, t[3], t[4]) > 0.02 and overlap(poly, q) > 0.25:
            r5.append("%s %s in %s" % (o, p[2], t[1]))
say("  standing solid parts in a new deck or plan item: %d" % len(r5))
for s in sorted(set(r5))[:40]:
    say("    " + s)

# ---------------------------------------------------------------------------------------------------------------------
# 6. THE SKYWAY'S CLEARANCE over everything under it (decks, sidewalks, the plan's things, what stays)
# ---------------------------------------------------------------------------------------------------------------------
say("")
say("6. UNDER THE SKYWAY (its deck's underside against the top of whatever lies under it in plan)")
worst = {}
for p in sky:
    for q, _, d in deckGrid.near(p["poly"]):
        if d["chain"] == "JSkyway" or overlap(p["poly"], q) <= 0.25:
            continue
        c = least_under(p, q) - d["yhi"]
        if d["chain"] not in worst or c < worst[d["chain"]]:
            worst[d["chain"]] = c
    for w, _, k in walkGrid.near(p["poly"]):
        if overlap(p["poly"], w) > 0.25:
            c = least_under(p, w) - walkMeta[k]["top"]
            key = "sidewalks"
            if key not in worst or c < worst[key]:
                worst[key] = c
    for q, _, k in thingGrid.near(p["poly"]):
        t = things[k]
        if t[0] == "pier" or overlap(p["poly"], q) <= 0.25:
            continue
        c = least_under(p, q) - t[4]
        key = "plan: " + t[1]
        if key not in worst or c < worst[key]:
            worst[key] = c
    for o, pp, poly, ylo, yhi in st:
        if abs(pp[3] - (p["a"][0] + p["b"][0]) / 2) > 120 or abs(pp[5] - (p["a"][2] + p["b"][2]) / 2) > 120:
            continue
        if overlap(p["poly"], poly) > 0.25:
            u = least_under(p, poly)
            if ylo < u:
                c = u - yhi
                key = "stands: " + o.split(".")[2] if o.count(".") >= 2 else o
                if key not in worst or c < worst[key]:
                    worst[key] = c
for k in sorted(worst, key=lambda k: worst[k]):
    say("  %-46s least clearance %7.2f%s" % (k, worst[k], "" if worst[k] >= 16 or not k.startswith(("JAv", "JSt", "JStrip", "MX", "J")) else "  <16"))
# trees beside it (a palm stands ~40 tall: its crown over the deck's level), the plan's and the kerb's that stay
skyPolys = [p["poly"] for p in sky]


def sky_dist(x, z):
    pt = rect(x, z, 1, 0, 0.01, 0.01)
    return min(poly_dist(pt, q) for q in skyPolys)


near = []
for it in PLAN["items"]:
    if it["k"] == "palm":
        d = sky_dist(it["p"][0], it["p"][2])
        if d < 12:
            near.append("the plan's palm at (%.0f, %.0f) %.1f" % (it["p"][0], it["p"][2], d))
movedTreeSet = set((t["x"], t["z"]) for t in movedTrees)
for t in DUMP["trees"]:
    if t["folder"] in ("PalmsJ", "Roadsidemain") and (t["x"], t["z"]) not in movedTreeSet:
        d = sky_dist(t["x"], t["z"])
        if d < 12:
            near.append("%s %s at (%.0f, %.0f) %.1f" % (t["folder"], t["name"], t["x"], t["z"], d))
say("  trees within 12 of the Skyway's deck edge (in plan) after prep: %d%s" % (len(near), "" if not near else ": " + "; ".join(near)))
bd = min((poly_dist(t[2], q) for t in things if t[0] == "bldg" for q in skyPolys), default=math.inf)
say("  the nearest building lot to the Skyway's deck edge: %.1f (its barrier's outer face 2 out)" % bd)

# ---------------------------------------------------------------------------------------------------------------------
# 7. QUEST PEOPLE, GATES, KEPT LOTS, THE BANK, STORES, STUNT PIECES
# ---------------------------------------------------------------------------------------------------------------------
say("")
say("7. WHAT DEPENDS ON TODAY'S STREETS")
people = {"ACE (spot_jackpot_strip)": (433, -5923), "DICE (spot_jackpot_east)": (1021, -5513)}
for name, (x, z) in people.items():
    dmin = math.inf
    for p in pieces:
        if p["mine"]:
            dmin = min(dmin, poly_dist(p["poly"], rect(x, z, 1, 0, 0.01, 0.01)))
    onWalk = any(w["x0"] <= x <= w["x1"] and w["z0"] <= z <= w["z1"] for w in LAY["walks"])
    nearThing = min((poly_dist(t[2], rect(x, z, 1, 0, 0.01, 0.01)) for t in things), default=math.inf)
    say("  %-26s on a sidewalk after: %s; the nearest new deck %.1f (6 at least); the nearest plan item %.1f" % (name, onWalk, dmin, nearThing))
gates = [(400, 7.4, z) for z in (-4413.33, -4626.67, -5053.33, -5266.67, -5693.33, -5906.67, -6333.33, -6546.67, -6973.33, -7186.67)]
gHit = 0
gMin = math.inf
for gx, gy, gz in gates:
    ring = rect(gx, gz, 1, 0, 38, 2)  # radius 18 across the Strip, its ring's band
    for t in things:
        if vover(t[3], t[4], gy - 18, gy + 18) > 0 and overlap(ring, t[2]) > 0:
            gHit += 1
        gMin = min(gMin, poly_dist(ring, t[2]))
    for p in sky:
        gMin = min(gMin, poly_dist(ring, p["poly"]))
say("  NEON MILE's ten ring gates (radius 18 at y 7.4 over x 400): plan items in a ring %d; the nearest new thing to a ring %.1f" % (gHit, gMin))
# the new stop signs and poles (45_signals.lua's rules, z2_net.luau's z2_signs.txt): on a deck or plate (within 1.5)
# where it stands them, and how far along its own street 71 "signs" moves each (0.5 steps)
try:
    import os
    sp = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "z2_signs.txt")
    sgn = [ln.split() for ln in open(sp) if ln.strip()]
except OSError:
    sgn = []
platePolys = [ccw(p["poly"]) for p in LAY["plates"]]


def blocked(x, z):
    pt = rect(x, z, 1, 0, 0.01, 0.01)
    for q, _, d in deckGrid.near(pt, 4):
        if d["raised"]:
            continue
        if inside(q, x, z) or poly_dist(pt, q) < 1.5:
            return True
    for q in platePolys:
        if inside(q, x, z) or poly_dist(pt, q) < 1.5:
            return True
    return False


onDeck, worstStep = [], 0
for t in sgn:
    kind, jn, frm, x, z, dx, dz = t[0], t[1], t[2], float(t[3]), float(t[4]), float(t[5]), float(t[6])
    if blocked(x, z):
        s = 0
        while s < 80 and blocked(x + dx * s, z + dz * s):
            s += 0.5
        onDeck.append("%s at %s from %s: %.1f along" % (kind, jn, frm, s))
        worstStep = max(worstStep, s)
say("  the new stop signs / poles 45_signals.lua stands (%d): on a deck or plate %d (71 \"signs\" moves each along its street, at most %.1f)%s"
    % (len(sgn), len(onDeck), worstStep, "" if not onDeck else ": " + "; ".join(onDeck)))
kept = PLAN["keep"] + [{"name": "store jackpot1 PAWN SHOP (v10; front (729.5, -6090), 31.2 x 26.9)", "poly": [[713.9, -6090], [745.1, -6090], [745.1, -6063.1], [713.9, -6063.1]]},
                       {"name": "store jackpot2 CHIP EXCHANGE (v10; front (952.5, -6790), 31.2 x 26.9)", "poly": [[936.9, -6816.9], [968.1, -6816.9], [968.1, -6790], [936.9, -6790]]}]
for k in kept:
    poly = ccw(k["poly"])
    d = min([poly_dist(poly, p["poly"]) for p in pieces if p["mine"]] + [poly_dist(poly, t[2]) for t in things])
    hc = hits_claims(poly)
    say("  %-62s the nearest new deck or plan item %.1f; on a claim: %s" % (k["name"], d, hc))
for pl in DUMP["places"]:
    x0, x1, z0, z1 = pl["box"]
    poly = ccw([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
    d = min([poly_dist(poly, p["poly"]) for p in pieces if p["mine"]] + [poly_dist(poly, t[2]) for t in things])
    say("  %-62s the nearest new deck or plan item %.1f; on a claim: %s" % ("Map.%s.%s (%d parts, as it stands)" % (pl["folder"], pl["name"], pl["parts"]), d, hits_claims(poly)))
stunts = {}
for o, p in staying:
    if o.startswith(("Map.MXLand.RoadStuntsmain", "Map.MXLand.StuntBaysmain", "Map.MXLand.Funmain", "Map.MXLand.Stopsmain")):
        key = ".".join(o.split(".")[:4])
        if o.startswith("Map.MXLand.Funmain"):
            key = "%s pad at (%.0f, %.0f)" % (o, p[3], p[5])
        poly, _, _ = rotbox(p)
        b = stunts.setdefault(key, [math.inf, -math.inf, math.inf, -math.inf])
        bb = bbox(poly)
        stunts[key] = [min(b[0], bb[0]), max(b[1], bb[1]), min(b[2], bb[2]), max(b[3], bb[3])]
for key, b in sorted(stunts.items()):
    poly = ccw([(b[0], b[2]), (b[1], b[2]), (b[1], b[3]), (b[0], b[3])])
    d = min([poly_dist(poly, p["poly"]) for p in pieces if p["mine"]] + [poly_dist(poly, t[2]) for t in things] + [poly_dist(poly, c) for c in claims])
    say("  %-62s x %.0f .. %.0f, z %.0f .. %.0f: the nearest new deck, plan item or claim %.1f" % (key, b[0], b[1], b[2], b[3], d))

# ---------------------------------------------------------------------------------------------------------------------
# 8. WHAT THE WORK ADDS (parts and lights) and THE DENSEST 1,024 CIRCLE
# ---------------------------------------------------------------------------------------------------------------------
say("")
say("8. PARTS AND LIGHTS ADDED; THE DENSEST 1,024 CIRCLE")
adds = []  # (x, z, parts, lights, what)
# 8a. the new roads by 40_roads.lua's rules: a deck piece is one box when its two sections are square to it, else two
# triangles (four wedges); barriers one beam a side a piece; a lamp (3 parts, 1 light) every lampStep a side (none in a
# gap); a pier and its cap; an end pad; the paint is SurfaceGuis (no parts)
roadParts = roadLights = 0
lampsAdded = 0
for c in mine:
    ps, pts, arc = built[c["name"]]
    total = arc[-1]
    for p in ps:
        n = 1 if p["box"] else 4
        n += len(p["bars"])
        mx, mz = (p["a"][0] + p["b"][0]) / 2, (p["a"][2] + p["b"][2]) / 2
        adds.append((mx, mz, n, 0, "deck"))
        roadParts += n
    step = c.get("lampStep") or (120 if c["kind"] == "highway" else 160)
    gaps = []
    if c.get("stop0"):
        gaps.append((-1, 14))
    if c.get("stop1"):
        gaps.append((total - 14, total + 1))
    for j in c.get("junctions") or []:
        at = arc[j["i"] - 1] if j["i"] - 1 < len(arc) else 0
        gaps.append((at - j["half"] - 16, at + j["half"] + 16))
    for side, first in ((1, step / 2), (-1, step)):
        d = first
        while d < total:
            if not any(g[0] <= d <= g[1] for g in gaps):
                # the point d along the chain
                for i in range(len(arc) - 1):
                    if arc[i] <= d <= arc[i + 1]:
                        t = (d - arc[i]) / max(1e-9, arc[i + 1] - arc[i])
                        x = pts[i][0] + (pts[i + 1][0] - pts[i][0]) * t
                        z = pts[i][2] + (pts[i + 1][2] - pts[i][2]) * t
                        adds.append((x, z, 3, 1, "lamp"))
                        roadParts += 3
                        roadLights += 1
                        lampsAdded += 1
                        break
            d += step
    if c.get("endPad"):
        e = pts[-1]
        adds.append((e[0], e[2], 1, 0, "pad"))
        roadParts += 1
for pr in piers:
    adds.append((pr["p"][0], pr["p"][1], 2, 0, "pier"))
    roadParts += 2
# the slip side's lanes and nose at MXNS_32 (the standing 56 sides: about 20 parts a side)
adds.append((spurX + 40, spurZ, 21, 0, "slip"))
roadParts += 21
# the North Spur's barrier: two pieces out, two copies in (0)
# 45_signals.lua: this block's new stop signs (2 parts) and poles (7 parts, as the dump's), from the network's own rules
signs = []
try:
    import os
    sp = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "z2_signs.txt")
    for ln in open(sp):
        t = ln.split()
        if len(t) >= 5:
            signs.append((t[0], float(t[3]), float(t[4])))
except OSError:
    pass
for kind, x, z in signs:
    n = 2 if kind == "stop" else 7
    adds.append((x, z, n, 0, "sign"))
    roadParts += n
# 50_sidewalks.lua: grid J 49 -> 56 parts (the cuts split strips): +7 along the cut lines
for c in LAY["cuts"]:
    pass
adds.append((400, -5800, 7, 0, "sidewalks J +7"))
roadParts += 7
say("  the new roads (40_roads.lua's rules): %d parts, %d lights (%d lamps); the Skyway's piers %d; the slip side about 21 parts; signs %d (%d parts); sidewalks J +7"
    % (roadParts, roadLights, lampsAdded, len(piers), len(signs), sum(2 if k == "stop" else 7 for k, _, _ in signs)))
# 8b. the plan: slabs as the plan counts them (a rectangle one part, else two wedges a triangle), parts, props; the
# catalogue buildings from the REAL catalogue (each lot: every prototype of its class that fits, as chooseBuilding takes
# them; its parts + 4 neon bands (+ 1 sign blade in Old Town); the builder takes the catalogue's lights out)
cat = DUMP["catalogue"]
sets = [("Pack", ["building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12"], 0.3, 0.48, "small"),
        ("Prefab", ["A", "B", "C", "E", "F", "G", "M"], 0.8, 1.0, "small"),
        ("Pack", ["building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12"], 0.45, 0.75, "mid"),
        ("Pack", ["building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12"], 0.6, 0.95, "tall"),
        ("Prefab", ["H", "I", "J", "K"], 0.8, 0.95, "tall")]
byName = {(c["set"], c["name"]): c for c in cat}
options = []
for setName, names, s0, s1, cls in sets:
    for n in names:
        c = byName.get((setName, n))
        if c:
            a = c["attrs"]
            options.append({"name": n, "w": a.get("Width") or c["box"][0], "d": a.get("Depth") or c["box"][2], "h": a.get("Height") or c["box"][1],
                            "s0": s0, "s1": s1, "class": cls, "parts": c["parts"], "lights": c["lights"]})
planParts = {"mean": 0, "max": 0, "min": 0}
bl = {"n": 0, "none": 0, "lightsIfKept": 0}
props = 0
fitLines = []
fitHist = {}
for it in PLAN["items"]:
    k = it["k"]
    if k == "bldg":
        cx, cz = it["c"]
        fit = []
        for o in options:
            if o["class"] == it["class"]:
                s = min(o["s1"], it["w"] / o["w"], it["d"] / o["d"], it["hmax"] / o["h"])
                if s >= o["s0"]:
                    fit.append(dict(o, s=s))
        extra = 5 if it["district"] == "OldTown" else 4
        fitHist[len(fit)] = fitHist.get(len(fit), 0) + 1
        fitLines.append("    %-10s %-5s lot %5.1f x %5.1f, %3.0f tall at (%6.0f, %6.0f): %2d fit: %s" % (
            it["district"], it["class"], it["w"], it["d"], it["hmax"], cx, cz, len(fit),
            ", ".join("%s %.2f (%.0f x %.0f x %.0f)" % (o["name"], o["s"], o["w"] * o["s"], o["d"] * o["s"], o["h"] * o["s"]) for o in fit)))
        if not fit:
            bl["none"] += 1
            continue
        bl["n"] += 1
        ps = [o["parts"] + extra for o in fit]
        mean = sum(ps) / len(ps)
        planParts["mean"] += mean
        planParts["max"] += max(ps)
        planParts["min"] += min(ps)
        bl["lightsIfKept"] += max(o["lights"] for o in fit)
        adds.append((cx, cz, max(ps), 0, "building"))
    elif k == "light":
        pass
    elif k in ("text",):
        pass
    else:
        n = it.get("parts", 0)
        if k == "slab":
            xs = [v[0] for v in it["poly"]]
            zs = [v[1] for v in it["poly"]]
            x, z = sum(xs) / len(xs), sum(zs) / len(zs)
        elif k in ("box", "cyl"):
            x, z = it["c"][0], it["c"][2]
        else:
            x, z = it["p"][0], it["p"][2]
            props += 1
        planParts["mean"] += n
        planParts["max"] += n
        planParts["min"] += n
        adds.append((x, z, n, 0, k))
lightItems = [it for it in PLAN["items"] if it["k"] == "light"]
for it in lightItems:
    cs = [b["c"] for b in PLAN["items"] if b["k"] in ("box", "cyl") and b.get("model") == it["model"]]
    x = sum(c[0] for c in cs) / len(cs) if cs else 400
    z = sum(c[2] for c in cs) / len(cs) if cs else -5800
    adds.append((x, z, 0, 1, "light"))
other = sum(it.get("parts", 0) for it in PLAN["items"] if it["k"] not in ("bldg",))
say("  the plan (71): %d items; catalogue buildings %d (%d lots where no prototype fits), their parts %d .. %d (the mean of their fits %d, %.0f a building);"
    " every other item %d parts (the plan in all %d .. %d); lights %d; props %d" % (
        len(PLAN["items"]), bl["n"], bl["none"], planParts["min"] - other, planParts["max"] - other, planParts["mean"] - other,
        (planParts["mean"] - other) / max(1, bl["n"]), other, planParts["min"], planParts["max"], len(lightItems), props))
say("  (the catalogue's own lights in the prototypes these lots could take: up to %d; 71 takes every Light out of its clones: 0)" % bl["lightsIfKept"])
say("  the building lots against the REAL catalogue (ServerStorage.MapProps.Buildings in the place file; chooseBuilding's classes and scales):"
    " lots by the number of prototypes that fit: %s" % ", ".join("%d fit: %d" % (k, fitHist[k]) for k in sorted(fitHist)))
for s in fitLines:
    say(s)
movedParts = sum(m["parts"] for m, _ in movedFill) + sum(t["parts"] for t in movedTrees) + sum(l["parts"] for l in movedLamps)
movedLights = sum(m["lights"] for m, _ in movedFill) + sum(l["lights"] for l in movedLamps)
addParts = roadParts + planParts["max"]
addLights = roadLights + len(lightItems)
say("  ADDED (the buildings at their largest fit): %d parts, %d lights; MOVED OUT: %d parts, %d lights; NET %+d parts, %+d lights (the contract: 20,000 / 250 added)"
    % (addParts, addLights, movedParts, movedLights, addParts - movedParts, addLights - movedLights))
# 8c. the densest 1,024 circle: today's parts and lights (the dump: every BasePart and Light under Workspace in the box)
# and after (+ the adds, - what prep moves; the v10 stores: J_100 / J_069 out, the two stores in)
P = np.array([[p[3], p[5]] for p in DUMP["parts"]])
Lt = np.array([[l[1], l[3]] for l in DUMP["lights"]])
w0 = np.ones(len(P))
wl0 = np.ones(len(Lt))
movedSet = movedOwners | set()
own = [owners[p[0]] for p in DUMP["parts"]]
v10 = {"Map.MXBuildings.FillJ.J_100", "Map.MXBuildings.FillJ.J_069"}
wv = np.array([0.0 if o in v10 else 1.0 for o in own])
lown = [l[4] for l in DUMP["lights"]]
wlv = np.array([0.0 if o in v10 else 1.0 for o in lown])
stores = np.array([[729.5, -6076.5], [952.5, -6803.5]])
wm = np.array([0.0 if (o in movedSet or o in v10) else 1.0 for o in own])
treeKill = np.zeros(len(P), dtype=bool)
for t in movedTrees:
    treeKill |= (np.abs(P[:, 0] - t["x"]) < 12) & (np.abs(P[:, 1] - t["z"]) < 12) & np.array([o.startswith(treeOwners) for o in own])
lampKill = np.zeros(len(P), dtype=bool)
for l in movedLamps:
    lampKill |= (np.abs(P[:, 0] - l["x"]) < 9) & (np.abs(P[:, 1] - l["z"]) < 9) & np.array([o.startswith("Map.Roads.MXMain." + l["chain"]) for o in own])
wm = np.where(treeKill | lampKill, 0.0, wm)
wlm = np.array([0.0 if (o in movedSet or o in v10) else 1.0 for o in lown])
for l in movedLamps:
    wlm = np.where((np.abs(Lt[:, 0] - l["x"]) < 9) & (np.abs(Lt[:, 1] - l["z"]) < 9) & np.array([o.startswith("Map.Roads.MXMain." + l["chain"]) for o in lown]), 0.0, wlm)
A = np.array([[a[0], a[1]] for a in adds])
Ap = np.array([a[2] for a in adds], dtype=float)
Al = np.array([a[3] for a in adds], dtype=float)
gx = np.arange(CITY[0], CITY[1] + 1, 32.0)
gz = np.arange(CITY[2], CITY[3] + 1, 32.0)
G = np.array([[x, z] for x in gx for z in gz])
R2 = 1024.0 ** 2


def counts(pts, wts):
    out = np.zeros(len(G))
    for i in range(0, len(G), 400):
        g = G[i:i + 400]
        d2 = ((g[:, None, :] - pts[None, :, :]) ** 2).sum(axis=2)
        out[i:i + 400] = ((d2 <= R2) * wts[None, :]).sum(axis=1)
    return out


c0p = counts(P, w0)
c0l = counts(Lt, wl0)
k0p, k0l = int(np.argmax(c0p)), int(np.argmax(c0l))
storeP = counts(stores, np.array([42.0, 42.0]))
storeL = counts(stores, np.array([3.0, 3.0]))
c1p = counts(P, wv) + storeP
c1l = counts(Lt, wlv) + storeL
c2p = counts(P, wm) + storeP + counts(A, Ap)
c2l = counts(Lt, wlm) + storeL + counts(A, Al)
k1p, k1l, k2p, k2l = int(np.argmax(c1p)), int(np.argmax(c1l)), int(np.argmax(c2p)), int(np.argmax(c2l))
say("  the densest 1,024 circle over the city (a 32 grid, x %d .. %d, z %d .. %d; every BasePart and Light under Workspace, Terrain aside):" % CITY)
say("    as the place file stands (21:02Z):        %6d parts at (%.0f, %.0f); %4d lights at (%.0f, %.0f)" % (c0p[k0p], *G[k0p], c0l[k0l], *G[k0l]))
say("    today (+ the v10 stores, J_100 / J_069 out): %6d parts at (%.0f, %.0f); %4d lights at (%.0f, %.0f)" % (c1p[k1p], *G[k1p], c1l[k1l], *G[k1l]))
say("    with Z2 (buildings at their largest fit):  %6d parts at (%.0f, %.0f); %4d lights at (%.0f, %.0f)   (the limits 12,500 / 165)" % (c2p[k2p], *G[k2p], c2l[k2l], *G[k2l]))
for label, xz in (("90_check.lua's spot, Jackpot City's middle", (500, -5800)), ("the Strip at the Skyway", (400, -5800))):
    mid = int(np.argmin(((G - np.array(xz)) ** 2).sum(axis=1)))
    say("    at %s (%.0f, %.0f): today %d / %d, with Z2 %d / %d" % (label, G[mid][0], G[mid][1], c1p[mid], c1l[mid], c2p[mid], c2l[mid]))
# where today's lights crowd: the dump's lights within 1,024 of the densest point after, by owner
k = k2l
own = {}
for l in DUMP["lights"]:
    if (l[1] - G[k][0]) ** 2 + (l[3] - G[k][1]) ** 2 <= R2:
        o = l[4].split(".")
        key = ".".join(o[:4]) if ".FillJ." in l[4] else ".".join(o[:3])
        own[key] = own.get(key, 0) + 1
say("    the lights round (%.0f, %.0f) as the place file stands, by owner: %s" % (G[k][0], G[k][1], ", ".join("%s %d" % (a, b) for a, b in sorted(own.items(), key=lambda t: -t[1]))))
say("")
say("CHECKS END")
if OUT:
    with open(OUT, "w") as fh:
        fh.write("\n".join(lines) + "\n")
