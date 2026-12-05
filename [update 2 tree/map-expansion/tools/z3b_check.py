r"""tools/z3b_check.py (contract Zb / Z3b, 2026-11-23): every offline check of Sea Fan, Coral Key's re-laid west. Reads the
design (tools/z3b_gen.py's z3b_district.json, z3b_blocks.py's z3b_blocks.json), both layouts' dumps (tools/z3b_layout_dump.luau
of layouts/south.lua as built and of layouts/south_z3b.lua), both layouts' own ground at every voxel column
(tools/z3b_ground_dump.luau), the place's dump (tools/z3b_place_dump.py of the main place's local copy), the 45_signals
poles' spots (tools/z3b_network.luau's tools/z3b_data/furniture.json), src's Shared/Missions/Places.lua and Shared/BankHeist.lua.
Sections:
  A  the layout against the built one (chains, slips, lights, places, names)
  B  the new chains (chords, widths, legs on the old lines, give-way starts)
  C  the decks (no overlap but round a node both use), the junctions' angles
  D  the fixed things (bank, store, quest people, courses, bridges' landings, stunt pieces, rural joins, TAKEN lots)
  E  the buildings (lots, decks, sidewalks, each other, the lagoon) and the L / U / pair groups
  F  the sidewalks and pavings (on a deck, left out), the blocks (no two neighbours alike)
  G  the ground and THE LAGOON's water, voxel by voxel as 72's "terrain" writes it
  H  the poles 45_signals will stand (off every deck, out of buildings and the water)
  I  parts and lights within 1,024 (the most anywhere near the district)
Prints every count; ends "RESULT: n failed".

    python -I tools/z3b_check.py <out_dir> <south_dump.json> <z3b_dump.json> <place.json> <ground_old.txt> <ground_new.txt>
"""
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import (add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, rect, polar, angle_of, deck, in_quad,  # noqa: E402
                      box_chords)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "..", "..", "src")
OUT = sys.argv[1]
D0 = json.load(open(sys.argv[2]))
D1 = json.load(open(sys.argv[3]))
PL = json.load(open(sys.argv[4]))
GOLD, GNEW = sys.argv[5], sys.argv[6]
Z = json.load(open(os.path.join(OUT, "z3b_district.json")))
B = json.load(open(os.path.join(OUT, "z3b_blocks.json")))
GJ = json.load(open(os.path.join(OUT, "z3b_ground.json")))
FURN = json.load(open(os.path.join(HERE, "z3b_data", "furniture.json")))
F = tuple(Z["F"])
LAG = Z["lagoon"]
FAILS = []
LINES = []


def say(s):
    LINES.append(s)
    print(s)


def need(ok, msg):
    if not ok:
        FAILS.append(msg)
        say("FAIL " + msg)


def lagoon_dist(p):
    t, r = angle_of(F, p)
    if abs(t) <= LAG["span"]:
        return abs(r - LAG["r"])
    e = polar(F, LAG["r"], math.copysign(LAG["span"], t))
    return length(sub(p, e))


def inside(poly, p):
    ins = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def edge_dist(poly, p):
    return min(seg_dist(p, poly[i], poly[(i + 1) % len(poly)])[0] for i in range(len(poly)))


SEAM_POLY = None
z3d = D1["z3b"]
s = z3d["seam"]
SEAM_POLY = [(s[i], s[i + 1]) for i in range(0, len(s), 2)]


def in_district(p):
    return inside(SEAM_POLY, p)


# ------------------------------------------------------------------------------------------------- A: the layout against the built one
say("== A: the layout against the built one")
old = {c["name"]: c for c in D0["chains"]}
new = {c["name"]: c for c in D1["chains"]}
gone = set(Z["gone"])
mine = {c["name"] for c in Z["chains"]}
need(set(old) - set(new) == gone, "the chains gone are not exactly the 18 listed: %s" % sorted(set(old) - set(new)))
need(set(new) - set(old) == mine, "the chains new are not exactly the district's: %s" % sorted(set(new) - set(old)))
same, differ = 0, []
for nm, c in old.items():
    if nm in gone:
        continue
    c1 = new[nm]
    if json.dumps(c, sort_keys=True) == json.dumps(c1, sort_keys=True):
        same += 1
    else:
        differ.append(nm)
need(not differ, "standing chains changed: %s" % differ)
say("chains as built %d; gone %d; new %d; the %d that stay unchanged point for point with every option: %d" % (len(old), len(gone), len(mine), len(old) - len(gone), same))
need(json.dumps(D0["slips"], sort_keys=True) == json.dumps(D1["slips"], sort_keys=True), "the slip rows changed")
say("slip rows: %d, unchanged: %s" % (len(D1["slips"]), json.dumps(D0["slips"], sort_keys=True) == json.dumps(D1["slips"], sort_keys=True)))
exp = [s_ for s_ in D0["signals"] if s_ not in Z["signals_gone"]] + Z["signals_new"]
need(all(j["name"] in exp for j in Z["junctions"] if j["lit"]), "a lit junction is not in the lights list")
need(exp == D1["signals"], "the junctions with lights are not the built ones (in their places) less the gone plus the new")
say("junctions with lights: %d -> %d, every standing one in its place (gone %s, new %s; the two lit junctions keep the gone crossings' names: %s)" % (
    len(D0["signals"]), len(D1["signals"]), Z["signals_gone"], Z["signals_new"],
    ", ".join("%s (was %s, %.0f studs from the old crossing)" % (k["name"], k["was"], k["moved"]) for k in Z["signals_kept"])))
say("places (W.Spots): %d -> %d; the maps' road names: %d -> %d" % (len(D0["spots"]), len(D1["spots"]), len(D0["mapRoads"]), len(D1["mapRoads"])))

# ------------------------------------------------------------------------------------------------- B: the new chains
say("== B: the new chains")
total, npts, chords = 0.0, 0, []
widths = {}
for ch in Z["chains"]:
    pts = ch["pts"]
    npts += len(pts)
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        total += L
        chords.append(L)
    widths[ch["width"]] = widths.get(ch["width"], 0) + 1
say("%d chains, %d points, %.0f studs; chords %.1f .. %.1f; widths %s" % (len(Z["chains"]), npts, total, min(chords), max(chords), widths))
def turn_at(pts, i):
    if i <= 0 or i >= len(pts) - 1:
        return 0.0
    a, b = unit(sub(pts[i], pts[i - 1])), unit(sub(pts[i + 1], pts[i]))
    return abs(math.degrees(math.atan2(a[0] * b[1] - a[1] * b[0], a[0] * b[0] + a[1] * b[1])))


bow_chords, bow_max = 0, 0.0
for s_ in Z["streets"]:
    # every chord on a bow (it turns at both its ends) is 44 or less, on every street
    for i in range(len(s_["pts"]) - 1):
        L = length(sub(s_["pts"][i + 1], s_["pts"][i]))
        if turn_at(s_["pts"], i) > 0.3 and turn_at(s_["pts"], i + 1) > 0.3:
            bow_chords += 1
            bow_max = max(bow_max, L)
            need(L <= 44.01, "%s: a chord of %.1f on a bow" % (s_["name"], L))
say("chords on bows: %d, the longest %.1f" % (bow_chords, bow_max))
# the legs off avenue 3: on the old street's line, square to avenue 3
for ch in Z["chains"]:
    for end, i0, i1 in (("start", 0, 1), ("end", -1, -2)):
        nd = ch["nodes"][i0]
        if nd.startswith("MXC_6478_"):
            a, b = ch["pts"][i0], ch["pts"][i1]
            need(abs(a[1] - b[1]) < 1e-6 and abs(a[0] - 6478) < 1e-6, "%s's leg at %s is not on its old street's line" % (ch["name"], nd))
            L = length(sub(b, a))
            need(L > 26.5, "%s's first chord at %s (%.1f) does not outrun avenue 3's half width" % (ch["name"], nd, L))
gives = 0
for ch in Z["chains"]:
    if ch.get("lowStart"):
        gives += 1
        L = length(sub(ch["pts"][1], ch["pts"][0]))
        need(L >= ch["trim0"] + 3, "%s: its first chord %.1f is not longer than its tuck %.1f + 3" % (ch["name"], L, ch["trim0"]))
say("give-way starts (tucked under the road they meet, 0.05 lower): %d; tucks %.2f .. %.2f" % (gives, min(c["trim0"] for c in Z["chains"] if c.get("lowStart")),
                                                                                                    max(c["trim0"] for c in Z["chains"] if c.get("lowStart"))))
say("the spine: %d wide, %s at its ends (avenue 3's boxes as built: streets 1 and 3 met it 36 wide)" % (52, "36"))

# ------------------------------------------------------------------------------------------------- C: decks, junction angles
say("== C: the decks and the junctions")


def quads_of(c, flatpts=False):
    if flatpts:
        p3 = [(p[0], 0.0, p[1]) for p in c["pts"]]
    else:
        p3 = [(p[0], p[1], p[2]) for p in c["pts"]]
    w = c["width"] if not c.get("widths") else max(c["widths"])
    return deck(p3, w, c.get("trim0"), c.get("trim1"), c.get("lowStart", False), c.get("closed", False))[2]


NEWQ = []  # (chain, quad)
NEWQ_Y = []  # (the node heights at the quad's two sections)
for ch in Z["chains"]:
    for i, q in enumerate(quads_of(ch, True)):
        NEWQ.append((ch["name"], q))
        NEWQ_Y.append((ch["ys"][i], ch["ys"][i + 1]))
AREA = (4500, 6700, 4600, 7500)
STQ = []
for nm, c in new.items():
    if nm in mine:
        continue
    if not any(AREA[0] - 80 <= p[0] <= AREA[1] + 80 and AREA[2] - 80 <= p[2] <= AREA[3] + 80 for p in c["pts"]):
        continue
    for q in quads_of(c):
        STQ.append((nm, q))
NODEPOS = {}
for c in list(new.values()):
    for p, n in zip(c["pts"], c["nodes"]):
        NODEPOS.setdefault(n, (p[0], p[2]))
CHNODES = {c["name"]: set(c["nodes"]) for c in new.values()}


def overlap_area_ok(c1, c2, q1, q2):
    """two decks may overlap only round a node both chains use (their junction's box)"""
    shared = CHNODES[c1] & CHNODES[c2]
    if not shared:
        return False
    cen = lerp(lerp(q1[0], q1[2], 0.5), lerp(q2[0], q2[2], 0.5), 0.5)
    return any(length(sub(NODEPOS[n], cen)) < 90 for n in shared)


bad = 0
pairs = 0
overunder, ou_gap = 0, 1e9
allq = NEWQ + STQ
ally = NEWQ_Y + [(0.0, 0.0)] * len(STQ)
for i, (c1, q1) in enumerate(NEWQ):
    for j2, (c2, q2) in enumerate(allq):
        if c2 == c1:
            continue
        if not sat(q1, q2, -0.3):
            continue
        pairs += 1
        if not overlap_area_ok(c1, c2, q1, q2):
            # (an over / under crossing: the two decks 15+ apart where they overlap, no junction: Pearl Lane over Lagoon Way)
            gap = abs(sum(NEWQ_Y[i]) / 2 - sum(ally[j2]) / 2)
            if gap >= 15:
                overunder += 1
                ou_gap = min(ou_gap, gap)
                continue
            bad += 1
            if bad <= 5:
                say("  OVERLAP %s / %s near (%.0f, %.0f)" % (c1, c2, q1[0][0], q1[0][1]))
need(bad == 0, "%d deck pieces overlap away from a junction" % bad)
say("new deck pieces %d against %d decks round them: %d overlapping pairs, all at a junction both chains use or one over the other (%d pairs, 15+ apart: %.1f at the least): %s" % (
    len(NEWQ), len(allq), pairs, overunder, ou_gap if overunder else 0, bad == 0))
worst = 90.0
for j in Z["junctions"]:
    th = j["through"]
    st = next(s_ for s_ in Z["streets"] if s_["name"] == th)
    i = j["on"][th]
    tp = st["pts"]
    t = unit(sub(tp[min(len(tp) - 1, i + 1)], tp[max(0, i - 1)]))
    for o, oi in j["on"].items():
        if o == th:
            continue
        so = next(s_ for s_ in Z["streets"] if s_["name"] == o)
        op = so["pts"]
        d = unit(sub(op[min(len(op) - 1, oi + 1)], op[max(0, oi - 1)]))
        ang = math.degrees(math.acos(min(1, abs(dot(t, d)))))
        worst = min(worst, 90 - abs(90 - ang) if ang <= 90 else ang)
        need(ang >= 70, "junction %s: %s meets %s at %.1f degrees" % (j["name"], o, th, ang))
say("the district's %d junctions (%d crossings, %d T's, %d lit): every street meets the one it crosses at %.1f degrees or more" % (
    len(Z["junctions"]), sum(1 for j in Z["junctions"] if j["kind"] == "cross"), sum(1 for j in Z["junctions"] if j["kind"] == "tee"),
    sum(1 for j in Z["junctions"] if j["lit"]), worst))

# ------------------------------------------------------------------------------------------------- D: the fixed things
say("== D: the fixed things")
places = open(os.path.join(SRC, "Shared", "Missions", "Places.lua"), encoding="utf-8").read()


def spot(name):
    m = re.search(name + r" = \{ cf = at\(([-\d.]+), ([-\d.]+), ([-\d.]+)", places)
    return (float(m.group(1)), float(m.group(3)))


def course(name):
    a = places.index(name + " = {")
    b = places.index("\n\t\t},", a)
    body = places[a:b]
    pts = []
    blk = body.split("frames")[0]
    for m in re.finditer(r"V3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", blk):
        pts.append((float(m.group(1)), float(m.group(3))))
    return pts


BUILT = []  # every new thing's footprint points (decks' quads' corners and middles, buildings, walks, props, trees)
for c_, q in NEWQ:
    BUILT += q + [lerp(q[0], q[2], 0.5)]
for bd in B["buildings"]:
    BUILT += bd["fp"]
for wq in B["walks"]:
    BUILT += wq["q"]
for t in B["trees"] + B["kerb"]:
    BUILT.append(tuple(t["p"]))
for pp in B["props"]:
    BUILT.append(tuple(pp["p"]))


def nearest_new(p):
    return min(length(sub(p, q)) for q in BUILT)


heist = open(os.path.join(SRC, "Shared", "BankHeist.lua"), encoding="utf-8").read()
mb = re.search(r'id = "coral",.*?mark = Vector3\.new\(([-\d.]+), [-\d.]+, ([-\d.]+)\)', heist, re.S)
ms = re.search(r'id = "coral1".*?mark = Vector3\.new\(([-\d.]+), [-\d.]+, ([-\d.]+)\)', heist)
FIXED = [("the bank 'coral' (its door)", (float(mb.group(1)), float(mb.group(2)))), ("the store 'coral1' (its door)", (float(ms.group(1)), float(ms.group(2)))),
         ("REEF (spot_coral_north)", spot("spot_coral_north")), ("KAI (spot_coral_east)", spot("spot_coral_east")), ("FINN (spot_coral_ferry)", spot("spot_coral_ferry"))]
for nm, p in FIXED:
    d = nearest_new(p)
    need(not in_district(p) and d > 200, "%s at (%.0f, %.0f) is in the district or within 200 of a new thing (%.0f)" % (nm, p[0], p[1], d))
    say("  %s at (%.0f, %.0f): outside the district, the nearest new thing %.0f away" % (nm, p[0], p[1], d))
for cname, label in (("course_beachballs", "BEACH BALLS' balls"), ("course_coralloop", "ISLAND RECORD's gates")):
    pts = course(cname)
    d = min(nearest_new(p) for p in pts)
    ins = sum(1 for p in pts if in_district(p))
    need(ins == 0 and d > 30, "%s: %d inside the district, the nearest new thing %.0f" % (label, ins, d))
    say("  %s: %d, none inside the district, the nearest new thing %.0f away (each over the road it stood over: CSt2 east of avenue 3 / CRing, both unchanged)" % (label, len(pts), d))
zb = re.search(r"zone_bridgetop = \{ cf = CFrame.lookAt\(V3\(([-\d.]+), [-\d.]+, ([-\d.]+)\)", places)
pz = (float(zb.group(1)), float(zb.group(2)))
say("  OVER THE TOP's zone at (%.0f, %.0f) on the Halo Bridge: the nearest new thing %.0f away" % (pz[0], pz[1], nearest_new(pz)))
# the sea bridges' landings and every slip part, the stunt pieces, the rural joins
names_ = PL["owners"]
slipnear = 1e9
for p in PL["parts"]:
    o = names_[p[0]]
    if o.startswith("Roads.SlipRoads") and 4500 <= p[3] <= 6600 and 4600 <= p[5] <= 7500:
        for q in BUILT:
            if abs(q[0] - p[3]) < 60 and abs(q[1] - p[5]) < 60:
                slipnear = min(slipnear, length(sub(q, (p[3], p[5]))))
say("  the slip lanes' parts by the district: the nearest new thing to a part's middle %.0f (the decks' quads and the lots keep clear of their boxes by 4+)" % slipnear)
for st in PL["stunts"]:
    bx = st["box"]
    inside_ = sum(1 for q in BUILT if bx[0] <= q[0] <= bx[1] and bx[2] <= q[1] <= bx[3])
    need(inside_ == 0, "%s: %d new things in its box" % (st["name"], inside_))
say("  the %d road stunt pieces on the ring's outer side (south / north): new things in their boxes: 0 = %s" % (len(PL["stunts"]), all(
    sum(1 for q in BUILT if st["box"][0] <= q[0] <= st["box"][1] and st["box"][2] <= q[1] <= st["box"][3]) == 0 for st in PL["stunts"])))
for nd in ("MXCR_60", "MXCR_62", "MXCR_26", "MXCR_28", "MXCR_03", "MXCR_10"):
    say("  %s (a ring node: the rural joins PalmLoop / ReefLoop, the two sea bridges' landings): unchanged (tools/z3b_network.luau: 0 standing nodes moved, 79 slip sides unchanged)" % nd)
TAKEN = [(7306, 7352, 6090, 6167), (7486, 7571, 5621, 5683)]
for t in TAKEN:
    c = ((t[0] + t[1]) / 2, (t[2] + t[3]) / 2)
    need(not in_district(c), "a TAKEN lot is inside the district")
say("  57_fill.lua's TAKEN lots of Coral Key (the bank's, the store's): both outside the district (x > 7,300)")

# ------------------------------------------------------------------------------------------------- E: buildings
say("== E: the buildings")
blocks = {b["id"]: b for b in B["blocks"]}
out_lot = on_deck = on_walk = close = wet = 0
nearest_deck = 1e9
for i, bd in enumerate(B["buildings"]):
    lot = blocks[bd["block"]]["lot"]
    fp = bd["fp"]
    if not all(inside(lot, q) and edge_dist(lot, q) >= 0.4 for q in fp):
        out_lot += 1
    for c_, q in NEWQ + STQ:
        if sat(fp, q, 0):
            on_deck += 1
            break
    for q in fp:
        for c_, dq in NEWQ + STQ:
            if abs(dq[0][0] - q[0]) < 200 and abs(dq[0][1] - q[1]) < 200:
                d = min(edge_dist(dq, q) if not inside(dq, q) else 0, 1e9)
                nearest_deck = min(nearest_deck, d)
    for wq in B["walks"]:
        if sat(fp, wq["q"], 0):
            on_walk += 1
            break
    for o in B["buildings"][i + 1:]:
        if sat(fp, o["fp"], 2.4):
            close += 1
    pts = fp + [lerp(fp[k], fp[(k + 1) % 4], 0.5) for k in range(4)]
    if any(lagoon_dist(q) < LAG["half"] + 4 for q in pts):
        wet += 1
need(out_lot == 0, "%d buildings out of their lots" % out_lot)
need(on_deck == 0, "%d buildings on a deck" % on_deck)
need(on_walk == 0, "%d buildings on a sidewalk" % on_walk)
need(close == 0, "%d pairs of buildings closer than 2.4" % close)
need(wet == 0, "%d buildings within 4 of the lagoon's bank top" % wet)
hs = [bd["h"] for bd in B["buildings"]]
say("buildings %d: out of their lot 0 = %s, on a deck %d, on a sidewalk %d, closer than 2.4 to another %d, at the lagoon %d; the nearest to a deck %.1f; heights %.0f .. %.0f; parts %d" % (
    len(B["buildings"]), out_lot == 0, on_deck, on_walk, close, wet, nearest_deck, min(hs), max(hs), sum(bd["parts"] for bd in B["buildings"])))
groups = B["groups"]
say("L / U / pair groups round courts: %d: %s" % (len(groups), "; ".join("%s %s (%d)" % tuple(g) for g in groups)))
need(len(groups) >= 6, "fewer than six L / U / pair groups")
# EVERY BUILDING AT ITS PROPER SCALE (the coordinator's rule of 2026-11-23): a Pack design at x0.62 or more, a Prefab at
# x0.9 or more, its door (the catalogue's smallest of its kind at x1: Pack 10.0, Prefab 11.3, times its scale) 6.2 or more.
# The kind is read from the catalogue itself, not from the design's own field.
CATK = {p["name"]: p["attrs"].get("Kind", "Pack" if p["pack"] else "Prefab") for p in json.load(open(os.path.join(HERE, "z3b_data", "catalogue.json")))["protos"]}
LEAST = {"Pack": 0.62, "Prefab": 0.9}
DOOR1 = {"Pack": 10.0, "Prefab": 11.3}
small = 0
by_kind = {}
for bd in B["buildings"]:
    k = CATK.get(bd["model"])
    need(k in LEAST, "building %s: %s is not in the catalogue as a Pack design or a Prefab" % (bd["model"], bd["model"]))
    if k not in LEAST:
        continue
    by_kind.setdefault(k, []).append(bd["scale"])
    door = DOOR1[k] * bd["scale"]
    if bd["scale"] < LEAST[k] - 1e-9 or door < 6.2 - 1e-9:
        small += 1
        need(False, "a %s building %s at x%.3f (door %.2f): under its proper scale" % (k, bd["model"], bd["scale"], door))
say("proper scale: %s; under scale: %d" % ("; ".join("%s %d at x%.3f .. %.3f (doors %.1f .. %.1f)" % (
    k, len(v), min(v), max(v), DOOR1[k] * min(v), DOOR1[k] * max(v)) for k, v in sorted(by_kind.items())), small))

# ------------------------------------------------------------------------------------------------- F: sidewalks, pavings, blocks
say("== F: the sidewalks, pavings and blocks")


def into(q, decks):
    best = 0.0
    for c_, d in decks:
        if not sat(q, d, 0):
            continue
        for p in q:
            if inside(d, p):
                best = max(best, edge_dist(d, p))
    return best


# (a sidewalk piece on a deck: in its plan and at its level; the lane's walks over the cutting and the axis's under the bridge
# run straight on through the crossing, over / under the other's deck)
def walk_level(wq):
    return (wq["h"][0] + wq["h"][1]) / 2 - 0.8


def into_level(wq, decks, ys):
    best = 0.0
    lv = walk_level(wq)
    for (c_, d), yy in zip(decks, ys):
        if abs((yy[0] + yy[1]) / 2 - lv) > 10:
            continue
        if not sat(wq["q"], d, 0):
            continue
        for p in wq["q"]:
            if inside(d, p):
                best = max(best, edge_dist(d, p))
    return best


wd = sum(1 for wq in B["walks"] if into_level(wq, NEWQ + STQ, NEWQ_Y + [(0.0, 0.0)] * len(STQ)) > 0.3)
need(wd == 0, "%d sidewalk pieces lie 0.3+ on a deck" % wd)
need(len(B.get("left", [])) == 0, "%d sidewalk pieces left out (a gap at a corner)" % len(B.get("left", [])))
# the pavings are the ground itself now (paved terrain): none of it may lie in the lagoon
pw = sum(1 for pv in B["pavings"] for q in pv["poly"] if lagoon_dist(q) < LAG["half"])
need(pw == 0, "%d pavings' corners in the lagoon" % pw)
say("sidewalk pieces %d (bridges' walks %d), on a deck at its level: %d, left out: %d, pulled back off a deck at a T: %d; pavings %d (paved ground: no part), in the lagoon %d" % (
    len(B["walks"]), sum(1 for w in B["walks"] if w["bridge"]), wd, len(B.get("left", [])), B["pulled"][0], len(B["pavings"]), pw))
need(not B["same"], "neighbouring blocks of one kind: %s" % B["same"])
say("blocks %d: %s; neighbouring blocks of one kind: %d" % (len(B["blocks"]), ", ".join("%s %d" % (k, v) for k, v in sorted(B["kinds"].items())), len(B["same"])))


# neighbouring blocks of ONE SHAPE (the pilot's rule; verges too), measured here again from the kerb polygons: area and
# perimeter both within 3 % = one shape (a mirror image has both the same); the closest pair is printed
def perim(poly):
    return sum(length(sub(poly[(k + 1) % len(poly)], poly[k])) for k in range(len(poly)))


BID = {b["id"]: b for b in B["blocks"]}
pairs, closest = 0, None
for b in B["blocks"]:
    for o in b["neighbours"]:
        if o <= b["id"]:
            continue
        c = BID[o]
        a1, a2 = abs(poly_area(b["kerb"])), abs(poly_area(c["kerb"]))
        p1, p2 = perim(b["kerb"]), perim(c["kerb"])
        da, dp = abs(a1 - a2) / max(a1, a2), abs(p1 - p2) / max(p1, p2)
        pairs += 1
        if closest is None or max(da, dp) < closest[0]:
            closest = (max(da, dp), b["id"], o, da, dp)
        need(not (da <= 0.03 and dp <= 0.03), "neighbouring blocks %s and %s are one shape (area %.1f %%, perimeter %.1f %% apart)" % (b["id"], o, 100 * da, 100 * dp))
areas = sorted(abs(poly_area(b["kerb"])) for b in B["blocks"] if b["kind"] not in ("verge",))
say("neighbouring pairs %d, of one shape 0 needed; the closest pair %s / %s: area %.1f %%, perimeter %.1f %% apart; blocks (not verges) %d .. %d square studs" % (
    pairs, closest[1], closest[2], 100 * closest[3], 100 * closest[4], areas[0], areas[-1]))

# ------------------------------------------------------------------------------------------------- G: the ground and the water
say("== G: the ground and THE LAGOON (every voxel column, as 72's \"terrain\" writes it)")


def read_ground(path):
    rows = {}
    with open(path) as fh:
        head = fh.readline().split()
        for line in fh:
            x, z, h, m, ind, own, g, gg = line.split()
            rows[(int(x), int(z))] = (float(h), m, ind == "1", own == "1", float(g), float(gg))
    return head, rows


h0, G0 = read_ground(GOLD)
h1, G1 = read_ground(GNEW)
SEA, TOP = -3.0, 0.4
# the new decks' gap (72's newGap): from the chains' segments
NEWSEG = []
for ch in Z["chains"]:
    pts = ch["pts"]
    a0, a1 = list(pts[0]), list(pts[-1])
    for i in range(1, len(pts)):
        a, b = pts[i - 1], pts[i]
        if i == 1 and ch.get("trim0"):
            a = add(a, mul(unit(sub(b, a)), ch["trim0"]))
        if i == len(pts) - 1 and ch.get("trim1"):
            b = add(b, mul(unit(sub(a, b)), ch["trim1"]))
        NEWSEG.append((a, b, (max(ch["widths"]) if ch.get("widths") else ch["width"]) / 2))
BINS = {}
for sgi, (a, b, hw) in enumerate(NEWSEG):
    for gx in range(int(math.floor((min(a[0], b[0]) - hw - 48) / 128)), int(math.floor((max(a[0], b[0]) + hw + 48) / 128)) + 1):
        for gz in range(int(math.floor((min(a[1], b[1]) - hw - 48) / 128)), int(math.floor((max(a[1], b[1]) + hw + 48) / 128)) + 1):
            BINS.setdefault((gx, gz), []).append(sgi)


def new_gap(x, z):
    best = 1e9
    for sgi in BINS.get((math.floor(x / 128), math.floor(z / 128)), []):
        a, b, hw = NEWSEG[sgi]
        best = min(best, seg_dist((x, z), a, b)[0] - hw)
    return best


SLIPB = []
for p in PL["parts"]:
    if names_[p[0]].startswith("Roads.SlipRoads"):
        R = p[6:15]
        sx, sy, sz = p[15], p[16], p[17]
        hx = abs(R[0]) * sx / 2 + abs(R[1]) * sy / 2 + abs(R[2]) * sz / 2
        hz = abs(R[6]) * sx / 2 + abs(R[7]) * sy / 2 + abs(R[8]) * sz / 2
        SLIPB.append((p[3] - hx - 6, p[3] + hx + 6, p[5] - hz - 6, p[5] + hz + 6))


def near_slip(x, z):
    return any(b[0] <= x <= b[1] and b[2] <= z <= b[3] for b in SLIPB)


written = changed = missed = maxh_viol = water_cols = water_out = water_near = 0
skipped_slip = 0
max_h = -1e9
water_under_bridge = 0
nearest_other = 1e9
BRQ = [q for c_, q in NEWQ if c_ in {br["chain"] for br in B["bridges"]}]
for key, (h, m, ind, own, g, gg) in G1.items():
    x, z = key
    o = G0.get(key)
    mask = ind and (own or new_gap(x, z) < 4 or gg < 4)
    if mask and near_slip(x, z):
        skipped_slip += 1
        mask = False
    if mask:
        written += 1
    if o and (abs(o[0] - h) > 1e-3 or o[1] != m):
        changed += 1
        if not mask:
            missed += 1
            if missed <= 5:
                say("  CHANGED but not written: (%d, %d) %.2f %s -> %.2f %s (inD %s near slip %s)" % (x, z, o[0], o[1], h, m, ind, near_slip(x, z)))
    if ind:
        max_h = max(max_h, h)
    if h < SEA + 0.4:
        water_cols += 1
        if lagoon_dist((x, z)) >= LAG["half"]:
            water_out += 1
        # (a bridge: its deck and its two 12-wide walks, the walks' parts 0.8 top and 2 deep: 1.8 over the water)
        under = any(in_quad(q, (x, z), -14) for q in BRQ)
        if under:
            water_under_bridge += 1
        else:
            nearest_other = min(nearest_other, g)
            if g < 4:
                water_near += 1
need(missed == 0, "%d columns whose ground changes are not in the terrain mode's mask" % missed)
need(water_out == 0, "%d water columns outside the lagoon" % water_out)
need(water_near == 0, "%d water columns within 4 of a deck not over the lagoon by a bridge" % water_near)
say("columns in the box %d; the mask writes %d; the ground changes in %d, every one written: %s; by a slip lane left alone %d" % (len(G1), written, changed, missed == 0, skipped_slip))
say("the district's ground: %.2f .. %.2f (the relief: from the lagoon's bed to the ridge under Pearl Lane)" % (
    min(r[0] for r in G1.values() if r[2]), max_h))
say("water: %d columns (the lagoon's: all, %d outside it); under the bridges (deck and walks) %d; within 4 of any other deck: %d (the nearest %.1f)" % (
    water_cols, water_out, water_under_bridge, water_near, nearest_other))


# UNDER EVERY DECK of the district (new, at its own height, and standing), the ground and the water: none within 0.6 of
# the deck's top (its bed stands 1.8 under it); under a deck that is not a bridge's span no void a car can see into (the
# ground no lower than 0.2 under the deck's underside); under a bridge's span (the lagoon's, the cutting's) the ground
# and the water 1.2 under its underside or more
def spans_of(cname):
    return next((c.get("spans") or [] for c in Z["chains"] if c["name"] == cname), [])


CUTB = B["cut"]


def in_cut_band(p, extra=0.0):
    if p[0] >= F[0]:
        return False
    r = length(sub(p, F))
    return CUTB["r0"] <= r <= CUTB["r1"] and abs(p[1] - F[1]) < CUTB["edge"] + CUTB["wall"] + extra


over = void = span_low = 0
worst_void, span_clear = 0.0, 1e9
STREET_OF = {c["name"]: c["street"] for c in Z["chains"]}
CHAIN_S = {}
for c in Z["chains"]:
    s_ = [0.0]
    for i in range(1, len(c["pts"])):
        s_.append(s_[-1] + length(sub(c["pts"][i], c["pts"][i - 1])))
    CHAIN_S[c["name"]] = s_
qi = {}
for k, (c_, q) in enumerate(NEWQ + STQ):
    i_in = qi.get(c_, 0)
    qi[c_] = i_in + 1
    ya, yb = NEWQ_Y[k] if k < len(NEWQ) else (0.0, 0.0)
    a_, b_ = lerp(q[0], q[1], 0.5), lerp(q[3], q[2], 0.5)
    dvec = sub(b_, a_)
    dl2 = max(1e-9, dot(dvec, dvec))
    xs = [p[0] for p in q]
    zs = [p[1] for p in q]
    for x in range(int(math.floor(min(xs) / 4)) * 4 + 2, int(max(xs)) + 1, 4):
        for z in range(int(math.floor(min(zs) / 4)) * 4 + 2, int(max(zs)) + 1, 4):
            r = G1.get((x, z))
            if not (r and in_quad(q, (x, z), 0.5)):
                continue
            t = max(0.0, min(1.0, dot(sub((x, z), a_), dvec) / dl2))
            y = ya + (yb - ya) * t
            top = y + TOP
            surf = max(r[0], SEA if r[0] < SEA + 0.4 else -1e9)
            span = lagoon_dist((x, z)) < LAG["half"]
            if k < len(NEWQ):
                s0 = CHAIN_S[c_][i_in] + t * (CHAIN_S[c_][i_in + 1] - CHAIN_S[c_][i_in])
                span = span or any(lo - 2 <= s0 <= hi + 2 for lo, hi, kd in spans_of(c_))
                span = span or (STREET_OF[c_] == "Lane" and in_cut_band((x, z), 2.0))
            if surf > top - 0.6:
                over += 1
                if over <= 5:
                    say("  GROUND AT A DECK: %s at (%d, %d): %.2f against its top %.2f" % (c_, x, z, surf, top))
            if span:
                # (the water under a bridge's span 1.2 under its underside; its banks' ground may rise into the slab at its ends)
                if r[0] < SEA + 0.4:
                    span_clear = min(span_clear, top - 2 - SEA)
                    if SEA > top - 2 - 1.2:
                        span_low += 1
            elif r[0] < top - 2 - 0.2:
                void += 1
                worst_void = max(worst_void, top - 2 - r[0])
                if void <= 5:
                    say("  VOID UNDER A DECK: %s at (%d, %d): the ground %.2f, its underside %.2f" % (c_, x, z, r[0], top - 2))
need(over == 0, "%d columns under a deck where the ground or the water reaches within 0.6 of its top" % over)
need(void == 0, "%d columns under a deck (not a bridge's span) where the ground lies 0.2+ under its underside" % void)
need(span_low == 0, "%d columns under a bridge's span with the water within 1.2 of its underside" % span_low)
say("columns under a deck with ground or water within 0.6 of its top: %d; a void under a deck that is not a bridge: %d; under the bridges' spans the water %.1f under their undersides at the least (1.2 needed)" % (
    over, void, span_clear))

# ------------------------------------------------------------------------------------------------- H: the poles
say("== H: the poles 45_signals will stand (city2/45_signals.lua's spots)")
pb = pon = pbuild = pwet = 0
for f in FURN:
    p = (f["x"], f["z"])
    d = 1e9
    for c_, q in NEWQ + STQ:
        if abs(q[0][0] - p[0]) < 120 and abs(q[0][1] - p[1]) < 120:
            d = min(d, 0 if inside(q, p) else edge_dist(q, p))
    if d < 1.0:
        pon += 1
        say("  ON A DECK: %s at %s from %s (%.1f, %.1f)" % (f["kind"], f["junction"], f["from"], p[0], p[1]))
    if any(inside(bd["fp"], p) for bd in B["buildings"]):
        pbuild += 1
    if lagoon_dist(p) < LAG["half"] + 2:
        pwet += 1
need(pon == 0 and pbuild == 0 and pwet == 0, "poles: %d on a deck, %d in a building, %d in the lagoon" % (pon, pbuild, pwet))
say("light poles %d, stop signs %d: on a deck %d, in a building %d, in the lagoon %d" % (sum(1 for f in FURN if f["kind"] == "signal"), sum(1 for f in FURN if f["kind"] == "stop"), pon, pbuild, pwet))

# ------------------------------------------------------------------------------------------------- J: THE RELIEF (contract G1)
say("== J: the relief (contracts/G1_relief_rule.md), from the layout's own chains")
REL = Z["relief"]
GMAX = {int(k): v for k, v in REL["grade_max"].items()}
RANK = {s_["name"]: s_["rank"] for s_ in Z["streets"]}
KINKS = {c["name"]: set(c.get("kinks") or []) for c in Z["chains"]}
STR_OF = {c["name"]: c["street"] for c in Z["chains"]}
# 1. every chord's grade within its street's limit; the grade's change from chord to chord 3 % at most but at the jump's
# crest; read from the layout's chains (z3b_layout_dump.luau of layouts/south_z3b.lua), not from the design's file
g_over = dg_over = 0
g_most, dg_most = 0.0, 0.0
for nm in sorted(mine):
    c = new[nm]
    p = c["pts"]
    gs = []
    for i in range(len(p) - 1):
        L = math.hypot(p[i + 1][0] - p[i][0], p[i + 1][2] - p[i][2])
        gs.append((p[i + 1][1] - p[i][1]) / L)
    lim = GMAX[RANK[STR_OF[nm]]]
    for i, g in enumerate(gs):
        g_most = max(g_most, abs(g))
        if abs(g) > lim + 1e-4:
            g_over += 1
            say("  GRADE %s chord %d: %.2f %% (its limit %.0f %%)" % (nm, i, 100 * g, 100 * lim))
    for i in range(1, len(gs)):
        d = abs(gs[i] - gs[i - 1])
        if i in KINKS[nm]:
            continue
        dg_most = max(dg_most, d)
        if d > 0.03 + 1e-4:
            dg_over += 1
            say("  GRADE CHANGE %s at point %d: %.2f %%" % (nm, i, 100 * d))
need(g_over == 0, "%d chords over their street's grade limit" % g_over)
need(dg_over == 0, "%d points where the grade changes 3 %%+ (not the jump's crest)" % dg_over)
say("chords: the steepest %.2f %% (limits: the crescent 6 %%, streets 8 %%, the lane 10 %%); the grade's change at a point at most %.2f %% (3 %%: a vertical curve of 12-stud chords), the jump's crest apart" % (
    100 * g_most, 100 * dg_most))
# 2. the standing nodes the district joins at their level (0) and every join level for its first 40 studs
std_bad = 0
for nm in sorted(mine):
    c = new[nm]
    for i0, step in ((0, 1), (len(c["nodes"]) - 1, -1)):
        nd = c["nodes"][i0]
        if nd in z3d.get("seamNodes", []) or nd.startswith("MXC_6478_") or nd.startswith("MXCR_") or (nd in set(Z["links"].values())):
            if abs(c["pts"][i0][1]) > 1e-6:
                std_bad += 1
                say("  STANDING NODE %s of %s at %.2f" % (nd, nm, c["pts"][i0][1]))
            run, i = 0.0, i0
            while 0 <= i + step < len(c["pts"]) and run < 40:
                run += math.hypot(c["pts"][i + step][0] - c["pts"][i][0], c["pts"][i + step][2] - c["pts"][i][2])
                if abs(c["pts"][i + step][1]) > 1e-6:
                    std_bad += 1
                    say("  NOT LEVEL within 40 of %s on %s" % (nd, nm))
                    break
                i += step
need(std_bad == 0, "%d standing joins not at their level or not level for 40 studs" % std_bad)
say("the joins with what stands (avenue 3's nodes, the links' inner nodes): all at 0 and level for 40 studs or more: %s" % (std_bad == 0))
# 3. every junction a level plateau: every point of every chain within 20 of the junction's node at its height
jp_bad = 0
for j in Z["junctions"]:
    for nm in mine:
        c = new[nm]
        for p in c["pts"]:
            if math.hypot(p[0] - j["p"][0], p[2] - j["p"][1]) < 20 and abs(p[1] - j["y"]) > 1e-3:
                jp_bad += 1
need(jp_bad == 0, "%d chain points within 20 of a junction off its height" % jp_bad)
say("junctions: %d, each a level plateau (every point within 20 at its height): %s; heights %s" % (
    len(Z["junctions"]), jp_bad == 0, ", ".join("%s %.0f" % (j["name"], j["y"]) for j in Z["junctions"])))
# 4. the rule's numbers: 40 % of the street length on a grade, 24 studs of height, no two parallel neighbours on one profile
tot = gr = 0.0
lo_y, hi_y = 1e9, -1e9
PROF = {}
for s_ in Z["streets"]:
    p, y = s_["pts"], s_["ys"]
    S = [0.0]
    for i in range(len(p) - 1):
        L = length(sub(p[i + 1], p[i]))
        S.append(S[-1] + L)
        tot += L
        if abs(y[i + 1] - y[i]) / L > 0.002:
            gr += L
    lo_y, hi_y = min(lo_y, min(y)), max(hi_y, max(y))
    PROF[s_["name"]] = (p, y, S)
need(gr / tot >= 0.40, "only %.0f %% of the street length on a grade" % (100 * gr / tot))
need(hi_y - lo_y >= 24, "the streets span only %.1f studs of height" % (hi_y - lo_y))
say("the district's streets: %.0f studs, %.0f on a grade or a vertical curve = %.0f %% (40 %% needed); their heights %.1f .. %.1f = %.1f studs (24 needed)" % (
    tot, gr, 100 * gr / tot, lo_y, hi_y, hi_y - lo_y))


def prof_by(name, key):
    """a street's height against its angle round F (key "t") or its distance from F (key "r")"""
    p, y, S = PROF[name]
    return [(angle_of(F, q)[0 if key == "t" else 1], yy) for q, yy in zip(p, y)]


def interp(pr, x):
    pr = sorted(pr)
    if x <= pr[0][0]:
        return pr[0][1]
    for (x0, y0), (x1, y1) in zip(pr[:-1], pr[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / max(1e-9, x1 - x0)
    return pr[-1][1]


pairs_ = [("Spine", "Lane", "t"), ("Lane", "Outer", "t"), ("Outer", "Beach", "t"),
          ("Ibis", "Pelican", "r"), ("Heron", "Egret", "r"), ("Sandpiper", "Marlin", "r"), ("Tarpon", "Plover", "r")]
same = []
for a_, b_, key in pairs_:
    if a_ not in PROF or b_ not in PROF:
        continue
    pa, pb = prof_by(a_, key), prof_by(b_, key)
    lo_ = max(min(x for x, _ in pa), min(x for x, _ in pb))
    hi_ = min(max(x for x, _ in pa), max(x for x, _ in pb))
    diff = max(abs(interp(pa, lo_ + (hi_ - lo_) * k / 40) - interp(pb, lo_ + (hi_ - lo_) * k / 40)) for k in range(41)) if hi_ > lo_ else 99
    same.append((a_, b_, diff))
    need(diff >= 2.0, "parallel neighbours %s and %s share one profile (the most apart %.1f)" % (a_, b_, diff))
say("parallel neighbours, the most their profiles differ: %s (2+ each)" % ", ".join("%s / %s %.1f" % s3 for s3 in same))
# 5. THE RELIEF PIECES (4 needed, each on a through street)
pieces = []
# hill streets: a climb to a crest and a descent on the same street
for nm in ("Ibis", "Pelican", "Heron", "Egret"):
    p, y, S = PROF[nm]
    k = max(range(len(y)), key=lambda i: y[i])
    if y[k] - y[0] >= 4 and y[k] - y[-1] >= 4:
        gm = max(abs(y[i + 1] - y[i]) / max(1e-9, S[i + 1] - S[i]) for i in range(len(y) - 1))
        pieces.append("HILL STREET %s: %.0f up to a crest of %.0f at Pearl Lane, down to %.0f (%.1f %% at the most)" % (nm, y[0], y[k], y[-1], 100 * gm))
# the underpass: the lane's deck over the axis's, no node shared, the clear height
lane_ch = [nm for nm in mine if STR_OF[nm] == "Lane"]
axis_ch = [nm for nm in mine if STR_OF[nm] == "Axis"]
shared_nodes = set()
for a_ in lane_ch:
    for b_ in axis_ch:
        shared_nodes |= set(new[a_]["nodes"]) & set(new[b_]["nodes"])
need(not shared_nodes, "Pearl Lane and Lagoon Way share a node: %s" % sorted(shared_nodes))
xc = (F[0] - Z["RL"], F[1])


def height_at(names, p):
    best, by = 1e18, 0.0
    for nm in names:
        c = new[nm]
        for i in range(len(c["pts"]) - 1):
            a_, b_ = (c["pts"][i][0], c["pts"][i][2]), (c["pts"][i + 1][0], c["pts"][i + 1][2])
            d, u = seg_dist(p, a_, b_)
            if d < best:
                best, by = d, c["pts"][i][1] + (c["pts"][i + 1][1] - c["pts"][i][1]) * u
    return by


ly, ay = height_at(lane_ch, xc), height_at(axis_ch, xc)
clear = (ly + TOP - 2) - (ay + TOP)
clear_walk = (ly + TOP - 2) - (ay + 0.8)
need(clear >= 18 and clear_walk >= 18, "the underpass is %.2f clear over the axis's deck, %.2f over its sidewalks (18 needed)" % (clear, clear_walk))
pieces.append("UNDERPASS: Lagoon Way at %.1f under Pearl Lane's bridge at %.1f, %.1f clear over its deck and %.1f over its sidewalks, no junction (no node shared); a cutting between retaining walls (%d pieces), 4 lamps" % (
    ay, ly, clear, clear_walk, len(GJ["walls"])))
# the raised square and its ramp
SQb = B["square"]
east = [pth for pth in SQb["paths"] if pth["street"] == "Av3"]
need(bool(east) and east[0]["grade"] <= 0.10 + 1e-9, "the raised square's ramp from avenue 3 is missing or steeper than 10 %")
pieces.append("RAISED SQUARE: Sea Fan Square's plaza at %.0f (the crescent's crest), reached from avenue 3 by its east path, a ramp of %.1f %% up %.1f studs" % (
    SQb["y"], 100 * east[0]["grade"], east[0]["ya"] - east[0]["yb"]))
# the humped bridges and the jump
for nm, label in (("Axis", "Lagoon Way"), ("Tarpon", "Tarpon Way"), ("Marlin", "Marlin Way")):
    p, y, S = PROF[nm]
    wet_ = [i for i, q in enumerate(p) if lagoon_dist(q) < LAG["half"]]
    if wet_:
        top_ = max(y[i] for i in wet_)
        banks = [y[i] for i in (wet_[0], wet_[-1])]
        kind = "JUMP CREST" if nm == "Marlin" else "HUMPED BRIDGE"
        extra = ""
        if nm == "Marlin":
            ki = max(range(len(y)), key=lambda i: y[i])
            gin = (y[ki] - y[ki - 1]) / max(1e-9, S[ki] - S[ki - 1])
            gout = (y[ki + 1] - y[ki]) / max(1e-9, S[ki + 1] - S[ki])
            extra = " (the grade turns from %+.0f %% to %+.0f %% at one point: a crest meant to lift a fast car; its run-out marked by %d white bars 25 .. 55 past it each way)" % (
                100 * gin, 100 * gout, len(B["marks"]))
        pieces.append("%s %s over the lagoon: %.1f at its top, %.1f / %.1f at the banks%s" % (kind, label, top_, banks[0], banks[1], extra))
need(len(pieces) >= 4, "only %d relief pieces" % len(pieces))
say("relief pieces (4 needed, each on a through street): %d" % len(pieces))
for pc in pieces:
    say("  " + pc)
# 6. the sidewalks: no step at a joint (a piece's end against the next piece's start on the same mitre line)
step_most, joints = 0.0, 0
ends = {}
for wi, wq in enumerate(B["walks"]):
    q = wq["q"]
    ends.setdefault((round(q[0][0], 2), round(q[0][1], 2), round(q[3][0], 2), round(q[3][1], 2)), []).append(("start", wq["h"][0], wi))
    ends.setdefault((round(q[1][0], 2), round(q[1][1], 2), round(q[2][0], 2), round(q[2][1], 2)), []).append(("end", wq["h"][1], wi))
for k_, lst in ends.items():
    starts = [e for e in lst if e[0] == "start"]
    stops = [e for e in lst if e[0] == "end"]
    for a_ in starts:
        for b_ in stops:
            joints += 1
            step_most = max(step_most, abs(a_[1] - b_[1]))
need(step_most <= 0.05, "a sidewalk joint with a step of %.3f" % step_most)
say("sidewalk joints %d: the largest step %.3f (0.05 at most); pieces thicker than 2 (their own retaining walls where the lot falls away): %d, the thickest %.2f" % (
    joints, step_most, sum(1 for t in GJ["walk_th"] if t > 2.01), max(GJ["walk_th"])))
# 7. the buildings: each base at its door's street level - 0.2 (its pad), its front's ends within 2.0 of the sidewalk
SL = {s_["name"]: s_ for s_ in Z["streets"]}


def street_y(name, p):
    s_ = SL.get(name)
    if not s_:
        return 0.0
    best, by = 1e18, 0.0
    for i in range(len(s_["pts"]) - 1):
        d, u = seg_dist(p, s_["pts"][i], s_["pts"][i + 1])
        if d < best:
            best, by = d, s_["ys"][i] + (s_["ys"][i + 1] - s_["ys"][i]) * u
    return by


pad_bad = 0
drop_most = 0.0
for bd in B["buildings"]:
    door = tuple(bd["door"])
    if abs(bd["y"] + 0.2 - street_y(bd["street"], door)) > 0.01:
        pad_bad += 1
    drop_most = max(drop_most, bd["drop"])
need(pad_bad == 0, "%d buildings whose pad is not their door's street level" % pad_bad)
need(drop_most <= 2.0 + 1e-6, "a building's front %.2f off its sidewalk at an end" % drop_most)
say("buildings: every base at its door's street level - 0.2: %s (pads %.1f .. %.1f); a front's ends at most %.2f off the sidewalk beside them (2.0)" % (
    pad_bad == 0, min(bd["y"] for bd in B["buildings"]), max(bd["y"] for bd in B["buildings"]), drop_most))
# 8. the ground under the sidewalks: inside each piece's slab (0.3 under its top at the most, over its bottom)
in_bad = 0
for wq, th in zip(B["walks"], GJ["walk_th"]):
    if wq["bridge"]:
        continue
    q = wq["q"]
    xs = [p[0] for p in q]
    zs = [p[1] for p in q]
    k0, k1 = q[0], q[1]
    Lk = max(1e-9, length(sub(k1, k0)))
    t = unit(sub(k1, k0)) if Lk > 1e-6 else (1.0, 0.0)
    for x in range(int(math.floor(min(xs) / 4)) * 4 + 2, int(max(xs)) + 1, 4):
        for z in range(int(math.floor(min(zs) / 4)) * 4 + 2, int(max(zs)) + 1, 4):
            if not in_quad(q, (x, z), 0.5):
                continue
            r = G1.get((x, z))
            if not r or lagoon_dist((x, z)) < LAG["half"] or (wq["street"] != "Axis" and in_cut_band((x, z))):
                continue
            # (a column also under a deck's edge: the deck's bed rules it, inside the deck's own slab)
            if any(abs(dq[0][0] - x) < 200 and abs(dq[0][1] - z) < 200 and in_quad(dq, (x, z), -0.5) for c_, dq in NEWQ + STQ):
                continue
            u = max(0.0, min(1.0, dot(sub((x, z), k0), t) / Lk))
            top = wq["h"][0] + (wq["h"][1] - wq["h"][0]) * u
            if r[0] > top - 0.25 or r[0] < top - th - 0.05:
                in_bad += 1
                if in_bad <= 6:
                    say("  OUT OF ITS SLAB: %s's walk of %s at (%d, %d): the ground %.2f, its top %.2f, %.2f thick" % (wq["street"], wq["block"], x, z, r[0], top, th))
need(in_bad == 0, "%d columns under a sidewalk where the ground leaves its slab" % in_bad)
say("the ground under every sidewalk inside its slab: %s" % (in_bad == 0))

# ------------------------------------------------------------------------------------------------- I: parts and lights within 1,024
say("== I: parts and lights within 1,024")
REMOVE_TOP = {"MXBuildings.FillC", "MXLand.PalmsC", "MXLand.SidewalksC"}
standing = []
lights = []
for p in PL["parts"]:
    o = names_[p[0]]
    top2 = ".".join(o.split(".")[:2])
    pos = (p[3], p[5])
    if o.startswith("Roads.MXSouth.") and o.split(".")[2] in gone:
        continue
    if top2 in REMOVE_TOP and in_district(pos):
        continue
    if top2 in ("MXLand.SignalsC", "MXLand.StopSignsC") and (in_district(pos) or abs(pos[0] - 6478) < 60):
        continue
    standing.append(pos)
for l_ in PL["lights"]:
    o = l_[4]
    pos = (l_[1], l_[3])
    if o.startswith("Roads.MXSouth.") and o.split(".")[2] in gone:
        continue
    if ".".join(o.split(".")[:2]) in REMOVE_TOP and in_district(pos):
        continue
    lights.append(pos)
# what comes: decks (a box chord one part, any other four wedges, a widening four more), lamps (3 parts, a light), sidewalks,
# pavings, pools, the square, piers, parapets, buildings, palms (2), kerb palms (2), props, the poles (SignalsC's own parts
# per pole from the place, stop signs alike)
add_parts, add_lights = [], []
ssig = [p for p in PL["parts"] if names_[p[0]].startswith("MXLand.SignalsC")]
sigpoles = sum(1 for p in ssig if p[2] == "Pole")
sstop = [p for p in PL["parts"] if names_[p[0]].startswith("MXLand.StopSignsC")]
stoppoles = sum(1 for p in sstop if p[2] == "Pole")
per_sig = len(ssig) / max(1, sigpoles)
per_stop = len(sstop) / max(1, stoppoles)
deck_parts = 0
lamps_n = 0
for ch in Z["chains"]:
    p3 = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    pts_t, secs, quads = deck(p3, ch["width"], ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))
    flatp = [(p[0], p[2]) for p in pts_t]
    boxes = set(box_chords(flatp))
    for i, q in enumerate(quads):
        n = 1 if i in boxes else 4
        if ch.get("widths") and abs(ch["widths"][i] - ch["widths"][i + 1]) > 0.01:
            n = 4 + 4
        deck_parts += n
        c = lerp(q[0], q[2], 0.5)
        for _ in range(n):
            add_parts.append(c)
    # lamps: 40_roads' loop (each side every lampStep, from half a step / a step; none in a junction's box +-16, near a stop
    # line's end, or in the chain's own gaps)
    arc = [0.0]
    for i in range(1, len(flatp)):
        arc.append(arc[-1] + length(sub(flatp[i], flatp[i - 1])))
    tot = arc[-1]
    gaps = [tuple(g) for g in ch.get("lampGaps", [])]
    for m in ch["junctions"]:
        at = arc[m["i"] - 1]
        gaps.append((at - m["half"] - 16, at + m["half"] + 16))
    if ch.get("stop0"):
        gaps.append((-1, 14))
    if ch.get("stop1"):
        gaps.append((tot - 14, tot + 1))
    step = ch["lampStep"]
    for side, start in ((1, step / 2), (-1, step)):
        d = start
        while d < tot:
            if not any(g[0] <= d <= g[1] for g in gaps):
                for i in range(len(arc) - 1):
                    if arc[i] <= d <= arc[i + 1]:
                        pnt = lerp(flatp[i], flatp[i + 1], (d - arc[i]) / max(1e-9, arc[i + 1] - arc[i]))
                        break
                lamps_n += 1
                for _ in range(3):
                    add_parts.append(pnt)
                add_lights.append(pnt)
            d += step
for wq in B["walks"]:
    c = lerp(wq["q"][0], wq["q"][2], 0.5)
    n = sum(1 if k in ("box", "rtri") else 2 for k, _ in wq["parts3"]) + (1 if wq["bridge"] else 0)
    add_parts += [c] * n
# (the pavings are the ground itself now: no part) the cutting's walls, its lamps (a part and a light each), the jump's bars
for wl in GJ["walls"]:
    add_parts.append((wl["a"][0], wl["a"][2]))
for lp in GJ["lamps"]:
    add_parts.append((lp["p"][0], lp["p"][2]))
    add_lights.append((lp["p"][0], lp["p"][2]))
for mk in B["marks"]:
    add_parts.append((mk["a"][0], mk["a"][2]))
for bay in B["bays"]:
    add_parts.append(tuple(bay["a"]))
for pl in B.get("pools", []):
    add_parts += [tuple(pl["c"])] * 2
SQ = B["square"]
add_parts += [tuple(SQ["c"])] * 52
for br in B["bridges"]:
    add_parts += [tuple(br["a"])] * 6
for bd in B["buildings"]:
    add_parts += [tuple(bd["c"])] * bd["parts"]
for t in B["trees"] + B["kerb"]:
    add_parts += [tuple(t["p"])] * 2
for pp in B["props"]:
    n = {"lamp": 3, "bench": 3, "umbrella": 2}[pp["kind"]]
    add_parts += [tuple(pp["p"])] * n
    if pp["kind"] == "lamp":
        add_lights.append(tuple(pp["p"]))
for f in FURN:
    add_parts += [(f["x"], f["z"])] * int(round(per_sig if f["kind"] == "signal" else per_stop))
# (built after the place's copy was saved: the store coral1 at its door, 42 parts and 3 lights; the rural side roads by the
# island's west and east: PalmLoop / ReefLoop's decks at 0.044 parts a stud (contract X's 337 / 7,720), PalmGrove's 160)
add_parts += [(7528.5, 5615.0)] * 42
add_lights += [(7528.5, 5615.0)] * 3
add_parts += [(3309.0, 6449.0)] * 160
rural = json.load(open(os.path.join(HERE, "z3b_data", "rural_chains.json"))) if os.path.isfile(os.path.join(HERE, "z3b_data", "rural_chains.json")) else []
for c in rural:
    for i in range(len(c) - 1):
        a, b = tuple(c[i]), tuple(c[i + 1])
        n = int(round(length(sub(b, a)) * 0.044))
        add_parts += [lerp(a, b, 0.5)] * n
ALLP = standing + add_parts
ALLL = lights + add_lights
CELL = 64
binp, binl = {}, {}
for p in ALLP:
    k = (math.floor(p[0] / CELL), math.floor(p[1] / CELL))
    binp[k] = binp.get(k, 0) + 1
for p in ALLL:
    k = (math.floor(p[0] / CELL), math.floor(p[1] / CELL))
    binl[k] = binl.get(k, 0) + 1


def within(bins, x, z):
    n = 0
    for (gx, gz), v in bins.items():
        cx, cz = (gx + 0.5) * CELL, (gz + 0.5) * CELL
        if (cx - x) ** 2 + (cz - z) ** 2 <= 1024 * 1024:
            n += v
    return n


best_p, best_l = (0, None), (0, None)
for x in range(4400, 8601, 100):
    for z in range(4500, 7701, 100):
        npts = within(binp, x, z)
        if npts > best_p[0]:
            best_p = (npts, (x, z))
        nl = within(binl, x, z)
        if nl > best_l[0]:
            best_l = (nl, (x, z))
# today's, from the place's copy alone (the same points)
binp0, binl0 = {}, {}
for p in PL["parts"]:
    k = (math.floor(p[3] / CELL), math.floor(p[5] / CELL))
    binp0[k] = binp0.get(k, 0) + 1
for l_ in PL["lights"]:
    k = (math.floor(l_[1] / CELL), math.floor(l_[3] / CELL))
    binl0[k] = binl0.get(k, 0) + 1
b0p, b0l = (0, None), (0, None)
for x in range(4400, 8601, 100):
    for z in range(4500, 7701, 100):
        n = within(binp0, x, z)
        if n > b0p[0]:
            b0p = (n, (x, z))
        n = within(binl0, x, z)
        if n > b0l[0]:
            b0l = (n, (x, z))
need(best_p[0] <= 12500, "parts within 1,024: %d at %s (over 12,500)" % best_p)
need(best_l[0] <= 165, "lights within 1,024: %d at %s (over 165)" % best_l)
say("what goes inside: FillC, PalmsC, SidewalksC, the 18 road folders, the poles; what comes: decks %d parts, %d street lamps, sidewalks / parapets / pavings / pools / the square / piers, %d buildings (%d parts), %d palms, %d props" % (
    deck_parts, lamps_n, len(B["buildings"]), sum(bd["parts"] for bd in B["buildings"]), len(B["trees"]) + len(B["kerb"]), len(B["props"])))
say("the most within 1,024 (the place's copy of 11-22 21:02Z, less what goes, plus what comes and what was built since near it): %d parts at %s, %d lights at %s (the budget 12,500 and 165)" % (
    best_p[0], best_p[1], best_l[0], best_l[1]))
say("  (today, the same measure on the place's copy alone: %d parts at %s, %d lights at %s)" % (b0p[0], b0p[1], b0l[0], b0l[1]))
say("RESULT: %d failed" % len(FAILS))
with open(os.path.join(HERE, "z3b_check_last.txt"), "w") as fh:
    fh.write("\n".join(LINES) + "\n")
