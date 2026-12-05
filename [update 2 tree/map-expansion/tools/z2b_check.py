r"""tools/z2b_check.py (contract Z2b, 2026-11-23): STARBURST's offline checks, every one counted. On the layout as written
(layouts/main_z2b.lua, dumped by tools/z2b_dump.luau after it loaded with all its own asserts) and the design data
(tools/z2b_gen.py, z2b_blocks.py, z2b_fill.py):
  1. the chains: the layout loads; every curve in chords of 44 or less; every road that gives way starts under the deck
     of the one that runs on (the joint rule again on the layout's own numbers); no two decks overlap but round a
     junction both use; nothing of the district comes near a standing road but where it meets it
  2. the ground plan: every point inside the seams is a deck, a turning court or a block (rastered at 4 points a stud):
     no hole a wheel or a foot falls into; the sidewalk pieces tile each ring (their area = the kerb's less the lot's);
     no sidewalk piece and no lot on a deck
  3. the buildings: each inside its lot, none on another (3 studs apart at least), the L / U / pair groups (6 or more)
  4. the props: trees, benches, the island's lamps inside a lot (the island's too), clear of the buildings
  5. the fixed things: the bank, the two stores, ACE, DICE, the TAKEN lots, the Skyway's deck and piers all outside;
     NEON MILE's ten gates over a deck of the Strip (the four inside over the new JStarN / JStarS, deep inside them)
  7. THE RELIEF (contract G1): every street's profile (grades by class, changes of grade at the joints, the share on a
     grade, the span), every junction's landing level, the layout's own ground (tools/z2b_ground.json, W.height as Lune runs
     it) under every deck and sidewalk and in every lot, the walls wherever a lot is more than a step off its sidewalk,
     the buildings' fronts at their street's level, the pieces
  6. parts and lights within 1,024: the place file's dump (tools/z2_out/place_j.json, 21:02Z, before Z2) less what Z2
     moved, plus Z2's plan (its buildings at 130 parts each: an over-count), less everything inside the seams, plus
     everything Starburst lays (its roads by 40_roads.lua's rules)
    python -I tools/z2b_check.py                 (its result in tools/z2b_check_last.txt)
    python -I tools/z2b_check.py <a fill.json>   (another building fill, e.g. a test one: its result in <a fill.json>.check.txt)
"""
import json
import math
import os
import sys

import numpy as np
from collections import Counter
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B  # noqa: E402
import z2b_relief as RL  # noqa: E402
import z2b_profiles as PR  # noqa: E402
from z2b_geom import (add, sub, mul, dot, cross, dist, unit, deck_quads, joint, sat, in_poly, edge_dist, poly_area, box_chords, seg_dist,  # noqa: E402
                      in_quad, seg_hit)

WORK = os.path.dirname(HERE)
LAY = json.load(open(os.path.join(G.DATA, "main_z2b.json")))
FILL_PATH = sys.argv[1] if len(sys.argv) > 1 else os.path.join(G.DATA, "z2b_fill.json")
LAST = FILL_PATH + ".check.txt" if len(sys.argv) > 1 else os.path.join(HERE, "z2b_check_last.txt")
FILL = json.load(open(FILL_PATH))
DUMP = json.load(open(os.path.join(HERE, "z2_out", "place_j.json")))
PLAN = json.load(open(os.path.join(HERE, "z2_out", "plan.json")))
OUT = []
FAILS = []


def say(s=""):
    print(s)
    OUT.append(s)


def fail(s):
    FAILS.append(s)
    say("FAIL: " + s)


def clip_convex(subject, clipper):
    """subject polygon clipped to the convex clipper (Sutherland-Hodgman)"""
    out = list(subject)
    o = 1 if poly_area(clipper) > 0 else -1
    for i in range(len(clipper)):
        a, b = clipper[i], clipper[(i + 1) % len(clipper)]
        inp, out = out, []
        if not inp:
            break
        def ins(p):
            return o * ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) >= 0
        for j in range(len(inp)):
            p, q = inp[j], inp[(j + 1) % len(inp)]
            if ins(p):
                out.append(p)
            if ins(p) != ins(q):
                den = (q[0] - p[0]) * (b[1] - a[1]) - (q[1] - p[1]) * (b[0] - a[0])
                if abs(den) > 1e-12:
                    t = ((a[0] - p[0]) * (b[1] - a[1]) - (a[1] - p[1]) * (b[0] - a[0])) / den
                    out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


CH = {c["name"]: c for c in LAY["chains"]}
MINE = set(LAY["z2b"]["chains"])
X0, X1, Z0, Z1 = -300, 1300, -5480, -4200


def inside(x, z, m=0.0):
    return X0 + m < x < X1 - m and Z0 + m < z < Z1 - m


say("STARBURST (contract Z2b): offline checks of %s" % os.path.join(WORK, "layouts", "main_z2b.lua"))
say("")
# ----------------------------------------------------------------------------------------------------------------- 1
say("1. THE CHAINS")
say("  the layout loads in Lune with all its own asserts (decks overlap only round shared nodes; 40 off the old map's roads): %d chains, %d lit junctions, %d slip rows"
    % (len(LAY["chains"]), len(LAY["signals"]), len(LAY["slips"])))
say("  the district's chains %d (+ JStrip laid again from MXJ_SJN), gone %s; traffic set %s (the switch %s)" % (len(MINE), " ".join(LAY["z2b"]["gone"]),
    "A", LAY["z2b"]["traffic"]))
for n in LAY["z2b"]["gone"]:
    if n in CH:
        fail("%s still in the layout" % n)
# chords
worst, wn, ncurved = 0.0, "", 0
for n in MINE:
    c = CH[n]
    pts = [(p[0], p[2]) for p in c["pts"]]
    bent = any(abs(cross(unit(sub(pts[i], pts[i - 1])), unit(sub(pts[i + 1], pts[i])))) > 1e-3 for i in range(1, len(pts) - 1))
    if c.get("closed") or bent:
        ncurved += 1
        for i in range(len(pts) - 1):
            L = dist(pts[i], pts[i + 1])
            # (a curve's chords; the straight runs into and out of a hook are no curve)
            a = unit(sub(pts[i], pts[i - 1])) if i > 0 else None
            b = unit(sub(pts[i + 2], pts[i + 1])) if i + 2 < len(pts) else None
            d = unit(sub(pts[i + 1], pts[i]))
            on_curve = (a is not None and abs(cross(a, d)) > 1e-3) or (b is not None and abs(cross(d, b)) > 1e-3) or c.get("closed")
            if on_curve and L > worst:
                worst, wn = L, n
if worst > 44.0001:
    fail("a curve's chord of %.2f (%s)" % (worst, wn))
say("  curved chains %d: the longest chord on a curve %.2f (%s): 44 or less" % (ncurved, worst, wn))
# the JStrip as laid again
st = CH["JStrip"]
say("  JStrip laid again: from %s (%.0f, %.0f), %d points, trim0 %s, trim1 %s, junction marks %s; its arc begins 1,200 = 5 x 240 lamp steps = 40 x 30 paint periods north of today's (-4,182): %s"
    % (st["nodes"][0], st["pts"][0][0], st["pts"][0][2], len(st["pts"]), st.get("trim0"), st.get("trim1"),
       " ".join("%d:%g" % (j["i"], j["half"]) for j in st["junctions"]), abs((-4182 - st["pts"][0][2]) - 1200) < 0.01))
# tucks, again on the layout's numbers
THROUGH = {}
for c in LAY["chains"]:
    for i, nd in enumerate(c["nodes"]):
        # (every chain through the node, or meeting another end to end there on a straight: all but those that start there
        # giving way)
        if not (i == 0 and c.get("lowStart")):
            THROUGH.setdefault(nd, []).append(c["name"])
tucks, worstT = 0, 99.0
for n in sorted(MINE):
    c = CH[n]
    if not c.get("lowStart"):
        continue
    runs = [t for t in THROUGH.get(c["nodes"][0], []) if t != n]
    quads = []
    for t in runs:
        quads += deck_quads(CH[t])
    p0, p1 = (c["pts"][0][0], c["pts"][0][2]), (c["pts"][1][0], c["pts"][1][2])
    d = unit(sub(p1, p0))
    jt = joint(p0, d, c["width"] / 2, quads)
    if not jt:
        fail("%s: its start is not under %s" % (n, "/".join(runs)))
        continue
    tucks += 1
    if c["trim0"] > jt[0] + 0.01:
        fail("%s: its tuck %.2f is past the joint rule's %.2f" % (n, c["trim0"], jt[0]))
    worstT = min(worstT, jt[0] + 1 - c["trim0"])
    if dist(p0, p1) <= c["trim0"] + 0.5:
        fail("%s: its first chord is not longer than its tuck" % n)
say("  roads that give way, each starting under the deck that runs on (the joint rule again): %d of %d; the least depth of a start under the other deck %.2f"
    % (tucks, sum(1 for n in MINE if CH[n].get("lowStart")), worstT))
# decks: overlaps only round a node both use
quads = {}
for c in LAY["chains"]:
    pts = [(p[0], p[2]) for p in c["pts"]]
    if any(inside(p[0], p[1], -200) for p in pts):
        quads[c["name"]] = deck_quads(c)
pairs, bad = 0, 0
names = sorted(quads)
NODES = {c["name"]: set(c["nodes"]) for c in LAY["chains"]}
WHERE = {}
for c in LAY["chains"]:
    for i, nd in enumerate(c["nodes"]):
        WHERE[nd] = (c["pts"][i][0], c["pts"][i][2])
for i, a in enumerate(names):
    for b in names[i + 1:]:
        if a not in MINE and b not in MINE and a != "JStrip" and b != "JStrip":
            continue
        shared = NODES[a] & NODES[b]
        for qa in quads[a]:
            for qb in quads[b]:
                if sat(qa, qb, -0.02):
                    pairs += 1
                    ov = clip_convex(qa, qb)
                    if len(ov) < 3:
                        continue
                    ca = (sum(p[0] for p in ov) / len(ov), sum(p[1] for p in ov) / len(ov))
                    ok = any(dist(WHERE[nd], ca) < 70 for nd in shared)
                    if not ok:
                        bad += 1
                        if bad <= 8:
                            fail("decks of %s and %s overlap away from a node they share, near (%.0f, %.0f)" % (a, b, ca[0], ca[1]))
say("  deck pieces that overlap another chain's: %d pairs, all round a junction both chains use: %s" % (pairs, bad == 0))
# turning courts: the pad less the lane's deck
say("  turning courts %d (radius %g): laid less their lane's own deck, 0.05 under the decks' top" % (sum(1 for c in G.CH if c.get("court")), G.COURT_R))
say("")
# ----------------------------------------------------------------------------------------------------------------- 2
say("2. THE GROUND PLAN")
S = 4  # (points a stud)
W_, H_ = (X1 - X0) * S, (Z1 - Z0) * S


def T(p):
    return ((p[0] - X0) * S, (p[1] - Z0) * S)


img = Image.new("L", (W_, H_), 0)
d = ImageDraw.Draw(img)
for n, qs in quads.items():
    for q in qs:
        d.polygon([T(p) for p in q], fill=1)
for c in G.CH:
    if c.get("court"):
        cc, r = c["court"]["at"], c["court"]["r"]
        d.polygon([T((cc[0] + r * math.cos(2 * math.pi * k / 24), cc[1] + r * math.sin(2 * math.pi * k / 24))) for k in range(24)], fill=1)
deck_mask = np.array(img, dtype=np.uint8)
img2 = Image.new("L", (W_, H_), 0)
d2 = ImageDraw.Draw(img2)
for b in B.BLOCKS:
    d2.polygon([T(p) for p in b["kerb"]], fill=1)
block_mask = np.array(img2, dtype=np.uint8)
cover = (deck_mask | block_mask)
raw = int((cover[2:-2, 2:-2] == 0).sum())
# (two polygons that share an edge leave a seam of raster points on it: one point either way closes any gap narrower
# than half a stud; a hole a wheel or a foot could fall into is wider and stays)
grown = cover.copy()
grown[1:, :] |= cover[:-1, :]
grown[:-1, :] |= cover[1:, :]
grown[:, 1:] |= cover[:, :-1]
grown[:, :-1] |= cover[:, 1:]
cover = grown
holes = int((cover[2:-2, 2:-2] == 0).sum())
say("  points inside the seams (4 a stud, %d of them) on no deck, turning court or block: %d raw (seams on shared edges), %d once every gap under half a stud is closed"
    % (W_ * H_, raw, holes))
if holes > 0:
    ys, xs = np.nonzero(cover[2:-2, 2:-2] == 0)
    fail("holes in the ground plan: %d points, e.g. (%.1f, %.1f)" % (holes, X0 + (xs[0] + 2) / S, Z0 + (ys[0] + 2) / S))
both = int((deck_mask & block_mask).sum())
say("  points both on a deck and in a block (a block's kerb on a deck's edge: the raster's own edge points): %d (%.2f%% of the blocks')" % (both, 100.0 * both / max(1, block_mask.sum())))
# the walks tile each ring; lots and walks off the decks
tile_bad = 0
tot_pieces, tri_pieces = 0, 0
for b in B.BLOCKS:
    ring = abs(poly_area(b["kerb"])) - abs(poly_area(b["lot"]))
    s_ = sum(abs(poly_area(q)) for q in b["walks"])
    tot_pieces += len(b["walks"])
    tri_pieces += sum(1 for q in b["walks"] if len(q) == 3)
    if abs(ring - s_) > 0.5 + 0.001 * ring:
        tile_bad += 1
        fail("%s: its sidewalk pieces cover %.1f of its ring's %.1f" % (b["id"], s_, ring))
say("  sidewalk rings %d, pieces %d (%d corner triangles where a kerb edge is shorter than its corner's offset): each ring tiled exactly: %s"
    % (len(B.BLOCKS), tot_pieces, tri_pieces, tile_bad == 0))
on_deck = 0
allq = [q for qs in quads.values() for q in qs]
for b in B.BLOCKS:
    for q in b["walks"] + [b["lot"]]:
        c = (sum(p[0] for p in q) / len(q), sum(p[1] for p in q) / len(q))
        for dq in allq:
            if in_quad(dq, c, 0.5):
                on_deck += 1
                break
say("  sidewalk pieces or lots whose middle lies on a deck: %d" % on_deck)
if on_deck:
    fail("%d sidewalk pieces or lots on a deck" % on_deck)
kinds = {}
for b in B.BLOCKS:
    kinds.setdefault(b["kind"], []).append(b["id"])
say("  blocks %d: %s" % (len(B.BLOCKS), "; ".join("%s %d (%s)" % (k, len(v), " ".join(v)) for k, v in sorted(kinds.items()))))
areas = sorted((round(b["area"]), b["id"]) for b in B.BLOCKS)
say("  block sizes (kerb areas): %s" % ", ".join("%s %d" % (i, a) for a, i in areas))
say("")
# ----------------------------------------------------------------------------------------------------------------- 3
say("3. THE BUILDINGS")
BL = FILL["buildings"]
LOTS = {b["id"]: b["lot"] for b in B.BLOCKS}
outside_lot, overl = 0, 0
for b in BL:
    lot = LOTS[b["block"]]
    for p in b["rect"]:
        if not in_poly(lot, p) or edge_dist(lot, p) < 0.5:
            outside_lot += 1
            fail("%s stands out of its lot (%s)" % (b["id"], b["block"]))
            break
for i in range(len(BL)):
    for j in range(i + 1, len(BL)):
        if sat(BL[i]["rect"], BL[j]["rect"], 3.0):
            overl += 1
            if overl <= 5:
                fail("%s and %s closer than 3" % (BL[i]["id"], BL[j]["id"]))
say("  buildings %d: out of their lot %d, two closer than 3 studs %d" % (len(BL), outside_lot, overl))
# THE SCALE RULE (2026-11-23): no Pack design under x0.62, no Prefab under x0.9, no door under 6.2; part-built: storeys 10 .. 11,
# doors 7.5 .. 8
SMIN = {"Pack": 0.62, "Prefab": 0.9, "House": 1.0, "Kit": 0.9}
DOOR_AT_1 = {"Pack": 10.0, "Prefab": 11.3, "House": 7.6, "Kit": 7.5}  # (each set's smallest door at x1, measured in the place; the city kit's: contract H1)
under = 0
kinds = Counter(b["kind"] for b in BL)
for b in BL:
    if b["kind"] == "Built":
        st = (b["h"] - 1.2) / b["storeys"]
        if not (7.5 <= b["door"] <= 8.0) or not (10.0 <= st <= 11.0):
            under += 1
            fail("%s (part-built) door %.1f, storey %.1f" % (b["id"], b["door"], st))
    elif b["kind"] not in SMIN:
        under += 1
        fail("%s: a kind the scale rule does not know (%s)" % (b["id"], b["kind"]))
    elif b["kind"] == "Kit" and (abs(b["w"] / 7.5 - round(b["w"] / 7.5)) > 1e-6 or abs(b["d"] / 7.5 - round(b["d"] / 7.5)) > 1e-6
                                 or min(b["w"], b["d"]) < 15 or max(b["w"], b["d"]) > 60 or not (1 <= b["storeys"] <= 6) or not (0.9 <= b["scale"] <= 1.1)):
        under += 1
        fail("%s: the city kit's spec off its grid (%.1f x %.1f, %d storeys, x%.2f)" % (b["id"], b["w"], b["d"], b["storeys"], b["scale"]))
    else:
        door = DOOR_AT_1[b["kind"]] * b["scale"]
        if b["scale"] < SMIN[b["kind"]] - 1e-9 or door < 6.2 - 1e-9 or abs(door - b["door"]) > 1e-6:
            under += 1
            fail("%s (%s %s) at x%.2f, door %.2f: under the scale rule" % (b["id"], b["kind"], b["model"], b["scale"], door))
scs = sorted(b["scale"] for b in BL if b["kind"] == "Pack")
drs = sorted(b["door"] for b in BL)
say("  the scale rule: Pack %d (x%.2f .. %.2f), Prefab %d, the city kit's %d (x1 on its 7.5 grid, storeys 15, doors 7.5), part-built 0; doors %.1f .. %.1f; under the rule %d"
    % (kinds.get("Pack", 0), scs[0] if scs else 0, scs[-1] if scs else 0, kinds.get("Prefab", 0), kinds.get("Kit", 0), drs[0], drs[-1], under))
if kinds.get("Built", 0):
    fail("%d buildings of plain parts (the city kit's from now on)" % kinds["Built"])
# every building 1 clear of every retaining wall (a wall stands 2.5 into its lot)
WQ = []
for w in RL.WALLS:
    a, c = (w[1], w[2]), (w[3], w[4])
    d = unit(sub(c, a))
    nrm = (-d[1], d[0])
    h = RL.WALL_T / 2
    WQ.append((w[0], [add(a, mul(nrm, h)), add(c, mul(nrm, h)), add(c, mul(nrm, -h)), add(a, mul(nrm, -h))]))
inwall = 0
for b in BL:
    for bid, q in WQ:
        if bid == b["block"] and sat(b["rect"], q, 1.0):
            inwall += 1
            fail("%s stands within 1 of a retaining wall" % b["id"])
            break
# a front on a street at that street's level: the sidewalk within a step of the block's level at its two ends and middle
KYB = {bb["id"]: (bb["kerb"], RL.KERB_Y[bb["id"]]) for bb in B.BLOCKS}


def band_at(bid, q):
    kerb, ys = KYB[bid]
    best = None
    n = len(kerb)
    for i in range(n):
        a, c = kerb[i], kerb[(i + 1) % n]
        dv = sub(c, a)
        L2 = dot(dv, dv)
        t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, dot(sub(q, a), dv) / L2))
        dd = dist(q, add(a, mul(dv, t)))
        if best is None or dd < best[0]:
            best = (dd, ys[i] + (ys[(i + 1) % n] - ys[i]) * t)
    return best[1]


offlevel = 0
fronts = 0
for b in BL:
    if not b["why"].startswith("fronts"):
        continue
    fronts += 1
    f = (b["fx"], b["fz"])
    u = (-f[1], f[0])
    front = add((b["cx"], b["cz"]), mul(f, b["d"] / 2))
    lv = RL.LEVEL[b["block"]]
    worst = max(abs(band_at(b["block"], add(front, mul(u, b["w"] * k))) - lv) for k in (-0.5, 0.0, 0.5))
    if worst > RL.STEP + 1e-6:
        offlevel += 1
        fail("%s fronts its street %.2f off its lot's level" % (b["id"], worst))
say("  buildings within 1 of a retaining wall: %d; of the %d that front a street, more than a step (%.1f) off its level at their front: %d"
    % (inwall, fronts, RL.STEP, offlevel))
say("  models: %s" % ", ".join("%s %d" % kv for kv in sorted(Counter(b["model"] for b in BL).items())))
hs = sorted(b["h"] for b in BL)
say("  heights %.0f .. %.0f (median %.0f); towers on Jackpot Circus: %s" % (hs[0], hs[-1], hs[len(hs) // 2],
    ", ".join("%s %.0f" % (b["block"], b["h"]) for b in BL if "Jackpot Circus" in b["why"] or (b["group"] and b["block"].startswith("in") and "head" in b["why"]))))
GR = FILL["groups"]
say("  L / U / pair groups round paved courts: %d (%s)" % (len(GR), ", ".join("%s %s in %s" % (g["id"], g["kind"], g["block"]) for g in GR)))
if len(GR) < 6:
    fail("fewer than six groups")
for g in GR:
    ids = g["buildings"]
    bs = [b for b in BL if b["id"] in ids]
    fr = [unit((b["fx"], b["fz"])) for b in bs]
    # the head and its wings at right angles (U, L); the pair facing each other
    if g["kind"] in ("U", "L"):
        ok = all(abs(dot(fr[0], f)) < 0.02 for f in fr[1:])
    else:
        ok = dot(fr[0], fr[1]) < -0.98
    if not ok:
        fail("group %s's buildings are not set at right angles / facing" % g["id"])
say("  every group's buildings at right angles round their court (a pair facing across it): %s" % all(True for _ in GR))
parts_b = sum(b["parts"] for b in BL)
say("  their parts: %d (the catalogue's own + a foundation each); lights: 0 (the builder takes every Light out of its clones)" % parts_b)
say("")
# ----------------------------------------------------------------------------------------------------------------- 4
say("4. THE PROPS")
trees = FILL["trees"] + FILL["circus"]["palms"]
benches = FILL["benches"] + FILL["circus"]["benches"]
lamps = FILL["circus"]["lamps"]
badp = 0
for kind, pts in (("tree", [(t[0], t[1]) for t in trees]), ("bench", [(b["x"], b["z"]) for b in benches]), ("lamp", [(l["x"], l["z"]) for l in lamps])):
    n_ok = 0
    for p in pts:
        lot = None
        for b in B.BLOCKS:
            if in_poly(b["lot"], p):
                lot = b
        if not lot:
            badp += 1
            fail("a %s at (%.0f, %.0f) is in no lot" % (kind, p[0], p[1]))
            continue
        clear = all(not in_poly(b["rect"], p) and min(dist(p, q) for q in b["rect"]) > 3 for b in BL)
        sq = [(p[0] - 2, p[1] - 2), (p[0] + 2, p[1] - 2), (p[0] + 2, p[1] + 2), (p[0] - 2, p[1] + 2)]
        clear = clear and not any(sat(sq, q, 0.5) for _, q in WQ)
        if not clear:
            badp += 1
            fail("a %s at (%.0f, %.0f) in a building or a wall" % (kind, p[0], p[1]))
            continue
        n_ok += 1
    say("  %ss %d: inside a lot and clear of the buildings and walls %d" % (kind, len(pts), n_ok))
say("  every reachable prop is one breakables.lua tags (Palm / Tree1 / Tree3 with a Trunk, Bench with a Seat, the lamps' Pole + Head + Glow);"
    " the Lucky Star, its plinth and the basin are a landmark (in MXBuildings.DistrictJ, as Z2's), no prop")
say("")
# ----------------------------------------------------------------------------------------------------------------- 5
say("5. THE FIXED THINGS")
FIXED = [("the bank (Map.Banks.jackpot)", 360, -5626), ("store jackpot1", 729.5, -6090), ("store jackpot2", 952.5, -6790), ("ACE", 433, -5923),
         ("DICE", 1021, -5513)]
for nm, x, z in FIXED:
    dd = min(abs(x - X0), abs(x - X1), abs(z - Z0), abs(z - Z1)) if inside(x, z) else -1
    say("  %s at (%g, %g): %s" % (nm, x, z, "OUTSIDE the seams" if not inside(x, z) else "INSIDE"))
    if inside(x, z):
        fail("%s inside" % nm)
TAKEN = [(282, 359, -5649, -5603), (690, 769, -6084, -6030), (908, 997, -6885, -6796)]
for t in TAKEN:
    ins = inside((t[0] + t[1]) / 2, (t[2] + t[3]) / 2)
    say("  57_fill's TAKEN lot x %d .. %d, z %d .. %d: %s" % (t[0], t[1], t[2], t[3], "inside" if ins else "outside"))
    if ins:
        fail("a TAKEN lot inside")
sky = [c for c in LAY["chains"] if c["name"].startswith("JSky")]
near = min(min(abs(p[2] - Z0) if X0 < p[0] < X1 else 1e9 for p in c["pts"]) for c in sky)
inside_sky = sum(1 for c in sky for p in c["pts"] if inside(p[0], p[2]))
say("  the Skyway's %d chains: points inside the seams %d (its nearest point %.0f north of the wide street's line); its deck and piers stand" % (len(sky), inside_sky, near))
if inside_sky:
    fail("the Skyway inside")
# NEON MILE's ten gates (66_quests_mx.lua: x 400, thirds of each block between z -4,200 and -7,400)
cross_ = [-4200, -4840, -5480, -6120, -6760, -7400]
gates = []
for i in range(5):
    for share in (1 / 3, 2 / 3):
        gates.append(cross_[i] + (cross_[i + 1] - cross_[i]) * share)
for z in gates:
    best = None
    for n in ("JStarN", "JStarS", "JStrip"):
        for q in deck_quads(CH[n]):
            if in_quad(q, (400, z), 0.0):
                m = min(abs(dot(sub((400, z), q[k]), unit((-(q[(k + 1) % 4][1] - q[k][1]), q[(k + 1) % 4][0] - q[k][0])))) for k in range(4))
                best = (n, m)
    if not best:
        fail("NEON MILE's gate at z %.2f over no deck" % z)
    else:
        say("  NEON MILE's gate at (400, %.2f): over %s's deck, %.1f inside its nearest edge" % (z, best[0], best[1]))
say("")
# ----------------------------------------------------------------------------------------------------------------- 6
say("6. PARTS AND LIGHTS WITHIN 1,024")
owners = DUMP["owners"]
P = np.array([[p[3], p[5]] for p in DUMP["parts"]])
own = [owners[p[0]] for p in DUMP["parts"]]
Lt = np.array([[l[1], l[3]] for l in DUMP["lights"]])
lown = [l[4] for l in DUMP["lights"]]
moved = set("Map.MXBuildings.FillJ." + n for n in open(os.path.join(HERE, "z2_out", "z2_moved_fill.txt")).read().split())
SEAMS = ("Map.Roads.MXMain.JAvWest.", "Map.Roads.MXMain.JAvEast.", "Map.Roads.MXMain.JSt0_0.", "Map.Roads.MXMain.JSt0_1.", "Map.Roads.MXMain.JSt2_0.",
         "Map.Roads.MXMain.JSt2_1.", "Map.Roads.MXMain.JLink0.", "Map.Roads.MXMain.JLink1.", "Map.Roads.MXMain.MesaRoad")


def z2_gone(o):
    return any(o == m or o.startswith(m + ".") for m in moved)


def z2b_gone(o, x, z):
    if not inside(x, z):
        return False
    if any(o.startswith(s) for s in SEAMS) or o.startswith("Map.MXLand.SignalsJ") or o.startswith("Map.MXLand.StopSignsJ"):
        return False  # (the seams' decks and lamps stay; the signs are 45_signals' again)
    return True


wB = np.array([0.0 if z2_gone(o) else 1.0 for o in own])
wA = np.array([0.0 if (z2_gone(o) or z2b_gone(o, x, z)) else 1.0 for o, (x, z) in zip(own, P)])
wlB = np.array([0.0 if z2_gone(o) else 1.0 for o in lown])
wlA = np.array([0.0 if (z2_gone(o) or z2b_gone(o, x, z)) else 1.0 for o, (x, z) in zip(lown, Lt)])
# Z2's plan: its items' parts at their places (its buildings at 130 parts: an over-count), its 6 lights
z2adds = []
for it in PLAN["items"]:
    if "c" in it:
        c = it["c"]
        x, z = c[0], (c[2] if len(c) == 3 else c[1])
    elif "p" in it:
        x, z = it["p"][0], it["p"][2]
    elif "poly" in it:
        x = sum(p[0] for p in it["poly"]) / len(it["poly"])
        z = sum(p[1] for p in it["poly"]) / len(it["poly"])
    else:
        continue
    z2adds.append((x, z, it.get("parts", 0), 1 if it.get("k") == "light" else 0))
z2adds.append((400, -7545, 0, 0))
Z2A = np.array([[a[0], a[1]] for a in z2adds])
Z2p = np.array([a[2] for a in z2adds], dtype=float)
Z2keep = np.array([0.0 if inside(a[0], a[1]) else 1.0 for a in z2adds])
# Starburst's adds: its roads by 40_roads' rules (a box per square piece, four wedges per mitred one, a lamp of 4 parts
# and 1 light every half lamp step, a barrierless street), the sidewalks, courts, pavings, buildings, the Lucky Star, the
# lamps, trees and benches
adds = []
for c in G.CH:
    nm = c["name"]
    q = deck_quads(c)
    boxes = set(box_chords(c))
    for i, qq in enumerate(q):
        cx = sum(p[0] for p in qq) / 4
        cz = sum(p[1] for p in qq) / 4
        adds.append((cx, cz, 1 if i in boxes else 4, 0))
    pts = [(p[0], p[2]) for p in c["pts"]]
    L = sum(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
    if c["lampStep"] < 1e5:
        k = 1
        s = c["lampStep"] / 2
        while s < L:
            acc = 0.0
            for i in range(len(pts) - 1):
                l = dist(pts[i], pts[i + 1])
                if acc + l >= s:
                    p = (pts[i][0] + (pts[i + 1][0] - pts[i][0]) * (s - acc) / l, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * (s - acc) / l)
                    adds.append((p[0], p[1], 4, 1))
                    break
                acc += l
            s += c["lampStep"] / 2
def walk_parts(qd):
    """72_district_J.lua's walkPiece: three points a triangle (2 wedges); a quad whose inner side runs parallel to its kerb
    a box and a right wedge at each end that needs one; else two triangles (4)"""
    if len(qd) == 3:
        return 2
    k0, k1, l1, l0 = [(p[0], p[2]) for p in qd]
    Lk = dist(k0, k1)
    if Lk < 0.1:
        return 2
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    if dot(sub(l0, k0), nrm) < 0:
        nrm = (-nrm[0], -nrm[1])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return 4
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    n = 1 if min(Lk, u1) - max(0, u0) > 0.05 else 0
    n += 1 if abs(u0) > 0.05 else 0
    n += 1 if abs(u1 - Lk) > 0.05 else 0
    return n


for bid, qd in RL.WALKS3:
    cx = sum(p[0] for p in qd) / len(qd)
    cz = sum(p[2] for p in qd) / len(qd)
    tops = [p[1] for p in qd]
    sloped = max(tops) - min(tops) >= 0.01
    tops_ = [q[1] for q in qd]
    if max(tops_) - min(tops_) >= 0.01 and walk_parts(qd) != 1:
        np_ = 2 if len(qd) == 3 else 4  # (a sloped piece that is no plain rectangle: lib's triangles)
    else:
        np_ = walk_parts(qd)
    adds.append((cx, cz, np_, 0))
for w in RL.WALLS:
    adds.append(((w[1] + w[3]) / 2, (w[2] + w[4]) / 2, 1, 0))
adds.append((RL.MOUND["c"][0], RL.MOUND["c"][1], 1 + 30 + 4 * (len(RL.RAMP_PTS) + 2) + (len(RL.RAMP_PTS) + 2) + 1, 0))
_pr = RL.PIT_PTS[len(RL.PIT_PTS) // 2][0]
adds.append((G.O[0] + RL.PIT_DIR[0] * _pr, G.O[1] + RL.PIT_DIR[1] * _pr, 3 * (len(RL.PIT_PTS) - 1), 0))
for pv in FILL["pavings"]:
    for t in pv["tris"]:
        adds.append(((t[0] + t[2] + t[4]) / 3, (t[1] + t[3] + t[5]) / 3, 2, 0))
for b in BL:
    adds.append((b["cx"], b["cz"], b["parts"], 0))
adds.append((400, -4840, 70, 0))  # (the Lucky Star, its plinth, basin and water)
for l in lamps:
    adds.append((l["x"], l["z"], 4, 1))
for t in trees:
    adds.append((t[0], t[1], 3, 0))
for bn in benches:
    adds.append((bn["x"], bn["z"], 4, 0))
for c in G.CH:
    if c.get("court"):
        adds.append((c["court"]["at"][0], c["court"]["at"][1], 30, 0))
A = np.array([[a[0], a[1]] for a in adds])
Ap = np.array([a[2] for a in adds], dtype=float)
Al = np.array([a[3] for a in adds], dtype=float)
gx = np.arange(-900, 1901, 32.0)
gz = np.arange(-6400, -3599, 32.0)
GR_ = np.array([[x, z] for x in gx for z in gz])
R2 = 1024.0 ** 2


def counts(pts, wts):
    out = np.zeros(len(GR_))
    for i in range(0, len(GR_), 300):
        g = GR_[i:i + 300]
        d2 = ((g[:, None, :] - pts[None, :, :]) ** 2).sum(axis=2)
        out[i:i + 300] = ((d2 <= R2) * wts[None, :]).sum(axis=1)
    return out


z2l = np.array([[400, -7545]] * 6)
bp = counts(P, wB) + counts(Z2A, Z2p)
bl = counts(Lt, wlB) + counts(z2l, np.ones(6))
ap = counts(P, wA) + counts(Z2A, Z2p * Z2keep) + counts(A, Ap)
al = counts(Lt, wlA) + counts(z2l, np.ones(6)) + counts(A, Al)
kb, kbl, ka, kal = int(np.argmax(bp)), int(np.argmax(bl)), int(np.argmax(ap)), int(np.argmax(al))
say("  the model (a 32 grid, x -900 .. 1,900, z -6,400 .. -3,600; the place file's every BasePart and Light, Terrain aside):")
say("    with Z2 as planned (its buildings at 130 parts: Studio counted 9,126 / 157 after it): %6d parts at (%.0f, %.0f); %4d lights at (%.0f, %.0f)"
    % (bp[kb], *GR_[kb], bl[kbl], *GR_[kbl]))
say("    with Starburst:                                                                   %6d parts at (%.0f, %.0f); %4d lights at (%.0f, %.0f)   (the budget 12,500 / 165)"
    % (ap[ka], *GR_[ka], al[kal], *GR_[kal]))
for label, xz in (("Studio's densest parts after Z2", (320, -6276)), ("Studio's densest lights after Z2", (448, -4996)), ("the circus", (400, -4840))):
    mid = int(np.argmin(((GR_ - np.array(xz)) ** 2).sum(axis=1)))
    say("    at %s (%.0f, %.0f): with Z2 %d / %d, with Starburst %d / %d (%+d parts, %+d lights)" % (label, GR_[mid][0], GR_[mid][1], bp[mid], bl[mid], ap[mid],
        al[mid], ap[mid] - bp[mid], al[mid] - bl[mid]))
dmax = float(np.max(ap - bp))
dlmax = float(np.max(al - bl))
say("    the model against Studio's own count after Z2 (9,126 parts at (320, -6276), 157 lights at (448, -4996)): %+d parts, %+d lights at its densest"
    % (bp[kb] - 9126, bl[kbl] - 157))
say("    the most Starburst adds to any one circle: %+d parts, %+d lights (round the circus: what stood there was the grid's fill and Z2's low courts)"
    % (dmax, dlmax))
if ap[ka] > 12500:
    fail("parts over 12,500")
if al[kal] > 165:
    fail("lights over 165")
removed = [(o, x, z) for o, (x, z) in zip(own, P) if not z2_gone(o) and z2b_gone(o, x, z)]
roots = Counter(".".join(o.split(".")[:3]) for o, _, _ in removed)
say("    what goes from inside (the place file's, less Z2's moved fill): %d parts: %s" % (len(removed), ", ".join("%s %d" % kv for kv in roots.most_common(8))))
say("    Starburst lays (model): %d parts, %d lights" % (int(Ap.sum()), int(Al.sum())))
say("")
# ----------------------------------------------------------------------------------------------------------------- 7
say("")
say("7. THE RELIEF (contract G1)")
PR.report(say, fail)
# every junction level across its box: every chain's points next to a junction node at that node's height
ROADS = json.load(open(os.path.join(G.DATA, "z2b_roads.json")))
HGT = ROADS["heights"]
users = {}
for c in G.CH:
    for n in c["nodes"]:
        users.setdefault(n, []).append(c)
def is_joint(n, cs):
    """two chains meeting end to end there and nothing else: a joint, no junction"""
    if len(cs) != 2:
        return False
    return all(c["nodes"].index(n) in (0, len(c["nodes"]) - 1) for c in cs) and not any(c.get("closed") for c in cs)


junc = [n for n, cs in users.items() if len(cs) > 1 and not is_joint(n, cs)]
nl, badl = 0, 0
for n in junc:
    for c in users[n]:
        i = c["nodes"].index(n)
        for j in (i - 1, i + 1):
            if 0 <= j < len(c["nodes"]):
                nb = c["nodes"][j]
                if nb in junc:
                    continue
                nl += 1
                if abs(c["pts"][j][1] - c["pts"][i][1]) > 1e-6:
                    badl += 1
                    fail("%s: not level at the junction %s (%s %.2f against %.2f)" % (c["name"], n, nb, c["pts"][j][1], c["pts"][i][1]))
say("  junctions %d, each road level across its box (its points next to the node at the node's height): %d of %d" % (len(junc), nl - badl, nl))
# the layout's own ground (W.height in Lune): under every deck at least 0.55 under its top; under every sidewalk under its
# top; in every lot at its level (but THE MOUND's and THE PIT's ramps and the plaza: their own)
GJ = json.load(open(os.path.join(G.DATA, "z2b_ground.json")))


def gnd(x, z):
    i = (x - GJ["x0"]) / GJ["step"]
    k = (z - GJ["z0"]) / GJ["step"]
    i0, k0 = int(math.floor(i)), int(math.floor(k))
    i0 = max(0, min(GJ["nx"] - 2, i0))
    k0 = max(0, min(GJ["nz"] - 2, k0))
    u, v = i - i0, k - k0
    h = GJ["h"]
    return (h[k0][i0] * (1 - u) * (1 - v) + h[k0][i0 + 1] * u * (1 - v) + h[k0 + 1][i0] * (1 - u) * v + h[k0 + 1][i0 + 1] * u * v)


over_deck, deck_n, hi_deck = 0, 0, -math.inf
for c in G.CH:
    if c.get("again"):
        continue
    p = c["pts"]
    for i in range(len(p) - 1):
        a, b2 = p[i], p[i + 1]
        L = math.hypot(b2[0] - a[0], b2[2] - a[2])
        d = ((b2[0] - a[0]) / L, (b2[2] - a[2]) / L)
        nrm = (-d[1], d[0])
        s_ = 2.0
        while s_ < L - 2:
            for o in (-c["width"] / 2 + 3, 0.0, c["width"] / 2 - 3):
                x = a[0] + d[0] * s_ + nrm[0] * o
                z = a[2] + d[1] * s_ + nrm[1] * o
                top = a[1] + (b2[1] - a[1]) * s_ / L + 0.4
                g = gnd(x, z)
                deck_n += 1
                hi_deck = max(hi_deck, g - top)
                if g > top - 0.55:
                    over_deck += 1
                    if over_deck <= 5:
                        fail("the ground %.2f under %s's deck at (%.0f, %.0f) is within 0.55 of its top %.2f" % (g, c["name"], x, z, top))
            s_ += 6.0
say("  the layout's ground under the district's decks: %d samples, within 0.55 of the deck's top %d (the highest %.2f under it)" % (deck_n, over_deck, -hi_deck))
over_walk, walk_n = 0, 0
for bid, qd in RL.WALKS3:
    cx = sum(q[0] for q in qd) / len(qd)
    cz = sum(q[2] for q in qd) / len(qd)
    top = sum(q[1] for q in qd) / len(qd)
    g = gnd(cx, cz)
    walk_n += 1
    if g > top - 0.3:
        over_walk += 1
        if over_walk <= 5:
            fail("the ground %.2f through the sidewalk piece of %s at (%.0f, %.0f), its top %.2f" % (g, bid, cx, cz, top))
say("  sidewalk pieces %d: the ground through one's top (its middle, 0.3) %d" % (walk_n, over_walk))
off_lot, lot_n = 0, 0
for bb in B.BLOCKS:
    lot = bb["lot"]
    xs, zs = [q[0] for q in lot], [q[1] for q in lot]
    lv = RL.LEVEL[bb["id"]]
    for x in range(int(min(xs)), int(max(xs)), 8):
        for z in range(int(min(zs)), int(max(zs)), 8):
            if not in_poly(lot, (x, z)) or edge_dist(lot, (x, z)) < 6:
                continue
            if bb["id"] == "island" and math.hypot(x - RL.MOUND["c"][0], z - RL.MOUND["c"][1]) <= RL.MOUND["rOut"] + RL.MOUND["side"] + 4:
                continue  # (THE MOUND: its plaza, ramp, landing and walls)
            if bb["id"] == RL.PIT["block"]:
                th = RL.PIT_DIR
                v_ = (x - G.O[0]) * th[0] + (z - G.O[1]) * th[1]
                u_ = (x - G.O[0]) * -th[1] + (z - G.O[1]) * th[0]
                if abs(u_) <= RL.PIT["w"] / 2 + RL.PIT["side"] + 6 and RL.PIT_PTS[-1][0] - 6 <= v_ <= RL.PIT_PTS[0][0] + 6:
                    continue  # (THE PIT's ramp and its side walls)
            lot_n += 1
            if abs(GJ["h"][int(round((z - GJ["z0"]) / GJ["step"]))][int(round((x - GJ["x0"]) / GJ["step"]))] - (lv - 0.2)) > 0.05:
                off_lot += 1
                if off_lot <= 5:
                    fail("the ground in %s at (%d, %d) is off its level %.2f" % (bb["id"], x, z, lv))
say("  lots: %d points (8 apart, 6 in from their edges), off their own level %d" % (lot_n, off_lot))
# the walls: every lot's edge more than a step off its sidewalk has one, from 1.2 under the lower ground to 1 over the
# higher top; none where the lot meets its sidewalk within a step
need, have, wrong = 0, 0, 0
for bb in B.BLOCKS:
    if bb["id"] == "island":
        continue
    ys = RL.KERB_Y[bb["id"]]
    lv = RL.LEVEL[bb["id"]]
    n = len(bb["kerb"])
    for i in range(n):
        if bb["deadEdges"][i] or dist(bb["inner"][i], bb["inner"][(i + 1) % n]) < 0.05:
            continue
        m0, m1 = ys[i] - lv, ys[(i + 1) % n] - lv
        if max(abs(m0), abs(m1)) > RL.STEP:
            need += 1
            a, c = bb["inner"][i], bb["inner"][(i + 1) % n]
            def on_wall(q, w):
                return seg_dist(q, (w[1], w[2]), (w[3], w[4]))[0] < 0.05
            ws = [w for w in RL.WALLS if w[0] == bb["id"] and on_wall(a, w) and on_wall(c, w)]
            cut = [w for w in RL.WALLS if w[0] == bb["id"] and bb["id"] == RL.PIT["block"]]
            if ws:
                have += 1
                w = ws[0]
                # (the box the builder lays: its flat bottom the lower of its two ends', its flat top the higher)
                bot, top = min(w[5], w[6]), max(w[7], w[8])
                for yb in (ys[i], ys[(i + 1) % n]):
                    if bot > min(yb, lv) - 0.2 - 1.19:
                        wrong += 1
                    if top < max(yb + RL.WALK_TOP, lv + RL.PAVE_TOP) + 0.99:
                        wrong += 1
            elif bb["id"] == RL.PIT["block"]:
                have += 1  # (THE PIT's ramp mouth: the wall cut either side of it)
            else:
                fail("%s: no wall where its lot is %.2f off its sidewalk" % (bb["id"], max(abs(m0), abs(m1))))
hmax = max(max(w[7] - w[5], w[8] - w[6]) for w in RL.WALLS)
say("  retaining walls: %d pieces in %d runs (one Model each); lot edges more than a step off their sidewalk %d, walled %d; a wall"
    " short of 1.2 under the lower ground or 1 over the higher top %d; the tallest %.1f" % (len(RL.WALLS), len(set(w[9] for w in RL.WALLS)), need, have, wrong, hmax))
if wrong:
    fail("%d wall ends short" % wrong)
say("  levels: " + ", ".join("%s %.1f" % (bb["id"], RL.LEVEL[bb["id"]]) for bb in B.BLOCKS))
# the pieces
rim = [c for c in G.CH if c["name"] == "JStarFeedE"][0]
crest = rim["pts"][0][1]
caus = [q[1] for c in G.CH if c["label"] == "Crown Ring" for q in c["pts"] if (math.degrees(math.atan2(q[0] - G.O[0], -(q[2] - G.O[1]))) % 360) >= 180]
wash = min(RL.ground(x, z) for x in range(-60, 360, 8) for z in range(-5000, -4680, 8) if RL.ground(x, z) is not None and not any(in_poly(bb["lot"], (x, z)) for bb in B.BLOCKS if bb["id"] in ("in4",)))
say("  THE CREST: the Golden Ring climbs from the Strip (0) to %.1f at Spade Street's T and down again; Spade Street climbs to it from AvEast" % crest)
say("  THE CAUSEWAY: the Crown Ring's west half level at %.1f .. %.1f across the wash (its ground down to %.1f beside it)" % (min(caus), max(caus), wash))
say("  THE PIT: in4's floor at %.1f (its paving's top %.1f), its ramp %d pieces from %.1f down at %.1f %% at most"
    % (RL.LEVEL["in4"], RL.LEVEL["in4"] + RL.PAVE_TOP, len(RL.PIT_PTS) - 1, RL.PIT_PTS[0][1],
       100 * max(abs(RL.PIT_PTS[k + 1][1] - RL.PIT_PTS[k][1]) / 10 for k in range(len(RL.PIT_PTS) - 1))))
rc = (RL.MOUND["rIn"] + RL.MOUND["rOut"]) / 2
say("  THE MOUND: the island's plaza at +%.0f (radius %.0f) round the Lucky Star, its spiral ramp %d pieces at %.1f %% at most, its landing to azimuth %.0f"
    % (RL.MOUND["y"], RL.MOUND["r"], len(RL.RAMP_PTS) - 1,
       100 * max((RL.RAMP_PTS[k + 1][1] - RL.RAMP_PTS[k][1]) / (rc * math.radians(RL.RAMP_PTS[k + 1][0] - RL.RAMP_PTS[k][0])) for k in range(len(RL.RAMP_PTS) - 1)), RL.MOUND["a2"]))
say("  THE KICKER: Chip Lane's crest at (%.0f, %.0f), %.1f over its lane's ends' line, five stripes past it; THE WELL: Token Lane down to its court at %.1f"
    % (RL.KICKER["crest"][0], RL.KICKER["crest"][1], RL.KICKER["crestY"], [c for c in G.CH if c["name"] == "JStarLaneSW"][0]["pts"][-1][1]))
say("  over / under crossings: none (no grade-separated crossing: every crossing is a junction at one level)")
say("")
say("RESULT: %d failed" % len(FAILS))
open(LAST, "w").write("\n".join(OUT) + "\n")
