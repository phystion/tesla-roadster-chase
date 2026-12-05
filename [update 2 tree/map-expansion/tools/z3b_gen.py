r"""tools/z3b_gen.py (contract Zb / Z3b, 2026-11-23): THE DESIGN of Coral Key's re-laid west, "SEA FAN": the one source
of its streets, junctions, chains and the lagoon. Reads the standing layout's offline dump (tools/z3b_layout_dump.luau of
layouts/south.lua as built) and writes z3b_district.json into <out_dir> (read by z3b_blocks.py, z3b_layout.py,
z3b_check.py, z3b_plan.py). Nothing in the place is read or written.

THE DISTRICT: the grid's west third, the 12 blocks between its west edge (avenue 0) and avenue 3 (the boulevard x 6,478,
which stays: the SEAM), and the verge between them and the ring road. Inside, every standing street goes (avenues 0, 1, 2
and the five streets' west pieces, the Strip's among them); in their place A SHORE FAN round the point F = (6428, 6050), 50
west of avenue 3's junction with the Strip:
  - the SPINE, a 52-wide crescent (radius 465 round F) that leaves avenue 3 on streets 1 and 3's old lines (36 wide there,
    as they met it) and bows west round the fan's square;
  - an outer crescent (radius 930) on streets 0 and 4's old lines, and a crescent lane (radius 700, 24 wide) between them;
  - short streets that FAN OUT toward the water, square to the crescents, each at its own angle (degrees from due west,
    + north): inside Ibis Way 62, Pelican Way 35, the axis 0, Heron Way -29, Egret Way -52; outside Sandpiper Way 40,
    Marlin Way 20.0, the axis, Tarpon Way -10.2, Plover Way -40. The two halves are NOT mirror images, so no block is its
    neighbour's twin across Lagoon Way. Sandpiper, Marlin and Plover bend onto the ring road's links 0, 10 and 1; the
    axis runs on to link 12; Tarpon Way ends on Beach Drive;
  - BEACH DRIVE, the district's outer edge on avenue 0's old line, its corners rounded with the ring road's (radius 280
    round the ring corners' own centres), bowing 30 west between links 12 and 14 (a bay, square to both links), Tarpon
    Way's T at its apex;
  - THE LAGOON (water by terrain), a crescent basin round F (radius 1,180, 150 across from bank top to bank top, +-31
    degrees) between the outer crescent and Beach Drive, crossed by three small bridges (the axis, Marlin Way, Tarpon Way).
Every standing node the district's edge needs stays where it stands: avenue 3's five, the ring road's five links' inner
ends (their slip sides unchanged).

    python -I tools/z3b_gen.py <south_dump.json> <out_dir>
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import (add, sub, mul, dot, cross, length, unit, lerp, right, fillet, polylen, seg_hit, seg_dist,  # noqa: E402
                      deck, joint, box_chords, polar, angle_of, arc_pts, line_pts, in_quad)

DUMP = sys.argv[1]
OUT = sys.argv[2]
D = json.load(open(DUMP))
os.makedirs(OUT, exist_ok=True)

STAND = {c["name"]: c for c in D["chains"]}
NODE_AT = {}
for c in D["chains"]:
    for p, nm in zip(c["pts"], c["nodes"]):
        NODE_AT.setdefault(nm, (p[0], p[2]))


def xz(nm):
    return NODE_AT[nm]


# ------------------------------------------------------------------------------------------------- the frame of the fan
F = (6428.0, 6050.0)  # the fan's centre: 50 west of avenue 3's line, on the Strip's line (every leg off avenue 3 runs 50 on its old
# street's line: 24 of deck past avenue 3's edge, room for the 14-wide sidewalk's corner)
R1, R2, RL = 465.0, 930.0, 700.0  # the spine, the outer crescent, the lane
LAG = {"r": 1180.0, "half": 75.0, "water": 55.0, "floor": 40.0, "span": 31.0, "bed": -6.0}  # the lagoon (see W.Z3b.lagoon)
A_RAD = [0.0]  # the axis
SEAM ={"n0": "MXC_6478_5120", "n1": "MXC_6478_5585", "n2": "MXC_6478_6050", "n3": "MXC_6478_6515", "n4": "MXC_6478_6980"}
LINKS = {"L0": "MXC_5506_5120", "L1": "MXC_5506_6980", "L10": "MXC_5020_5585", "L12": "MXC_5020_6050", "L14": "MXC_5020_6515"}
for nm in list(SEAM.values()) + list(LINKS.values()):
    assert nm in NODE_AT, "a standing node is not in the layout: " + nm
assert abs(xz(SEAM["n1"])[1] - (F[1] - R1)) < 1e-6 and abs(xz(SEAM["n0"])[1] - (F[1] - R2)) < 1e-6
# THE SHORT STREETS, each at its own angle (+ north, - south). Inside (spine to outer crescent):
INNER = [("Ibis", 62.0, "Ibis Way"), ("Pelican", 35.0, "Pelican Way"), ("Heron", -29.0, "Heron Way"), ("Egret", -52.0, "Egret Way")]
# (sectors 27 / 35 north of the axis, 29 / 23 south: no two blocks of the inner band alike, not even two apart)
LANE_ENDS = ("Ibis", "Egret")  # Pearl Lane runs between these two (T's on them), across the other two and the axis
# outside (outer crescent toward the water): rays from F, each meeting the line it bends onto a set way short of its end
T20 = math.degrees(math.atan2(465.0, F[0] - 5150.0))  # Marlin Way: meets z 5,585 at x 5,150 (130 east of link 10's node)
T40 = 40.0  # Sandpiper Way / Plover Way: meet x 5,506 at z 6,050 -+ 774 (156 short of links 0 / 1's nodes)
BAY = {"s": 30.0, "n": 12}  # Beach Drive's bay between links 12 and 14: x = 5,020 - 30 sin^2(pi u), square to both links
APEX = (5020.0 - BAY["s"], 6282.5)  # the bay's apex, halfway between links 12 and 14: Tarpon Way's T
T10 = math.degrees(math.atan2(APEX[1] - F[1], F[0] - 5130.0))  # Tarpon Way: meets the apex's line at x 5,130, bends west onto it
OUTER_DEF = [("Sandpiper", T40, "Sandpiper Way"), ("Marlin", T20, "Marlin Way"), ("Tarpon", -T10, "Tarpon Way"), ("Plover", -T40, "Plover Way")]
ANG = {n: a for n, a, _ in INNER + OUTER_DEF}
INNER_AT = {a: n for n, a, _ in INNER}
OUTER_AT = {a: n for n, a, _ in OUTER_DEF}

BOUL = {"width": 52, "lanes": 4, "speed": 55}
STREET = {"width": 36, "lanes": 2, "speed": 45}
LANE = {"width": 24, "lanes": 2, "speed": 30}
THROAT = 36  # the spine's width where it meets avenue 3 (streets 1 and 3 met it 36 wide: the junctions keep their boxes)

# standing chains that go (the grid's streets inside the district)
GONE = ["CAv0", "CAv1", "CAv2"] + ["CSt%d_%d" % (k, i) for k in range(5) for i in range(3)]
for g in GONE:
    assert g in STAND, g
SIGNALS_GONE = ["MXC_5506_6050", "MXC_5992_6050"]  # the Strip's two crossings inside (MXC_5020_6050 stays: Beach Drive / the axis / link 12)

# ------------------------------------------------------------------------------------------------- the streets
STREETS = []


def street(name, kind, pts, rank, label, a, b, traffic=False, widths=None):
    s = {"name": name, "kind": kind, "pts": [tuple(p) for p in pts], "rank": rank, "label": label, "a": a, "b": b, "traffic": traffic,
         "widths": widths}
    STREETS.append(s)
    return s


def dedup(pts):
    out = []
    for p in pts:
        if not out or length(sub(p, out[-1])) > 1e-6:
            out.append(p)
    return out


# END KINDS: {"t": "seam", node, trim} = square onto a standing road, on the old street's line (a stop line);
# {"t": "port", node, trim, half} = runs on over the junction's box to a standing link's deck start (no stop line, a
# junction mark at its end); {"t": "tee", "on": street} = starts / ends on another new street (tucked under its deck)
def seam_end(node, trim):
    return {"t": "seam", "node": node, "p": xz(node), "trim": trim}


# THE SPINE: avenue 3 at street 1's old node, 32 due west onto the circle, round it, 32 due east onto street 3's
SP_STOPS = sorted([a for _, a, _ in INNER] + [0.0], reverse=True)  # 62, 35, 0, -29, -52


def leg_mid(node):
    """the leg off avenue 3 (50 on the old street's line) in two chords: 30 from the node (past the 26 trim), then 20"""
    p = xz(node)
    return (p[0] - 30.0, p[1])


# (a vertex at -62 too, no street there: the last 28 degrees before each throat cut alike, the flare from 52 to 36 the same
# at both ends; its sidewalk corners clear the deck there, as tools/z3b_blocks.py proves)
spine_pts = [xz(SEAM["n1"]), leg_mid(SEAM["n1"])] + arc_pts(F, R1, 90, -90, 31, sorted(set(SP_STOPS + [62.0, -62.0]), reverse=True)) + [leg_mid(SEAM["n3"]), xz(SEAM["n3"])]
spine_pts = dedup(spine_pts)
_w = [float(BOUL["width"])] * len(spine_pts)
_w[0] = _w[1] = _w[2] = _w[-1] = _w[-2] = _w[-3] = float(THROAT)
_w[3] = _w[-4] = (THROAT + BOUL["width"]) / 2
SPINE = street("Spine", BOUL, spine_pts, 5, "Sea Fan Crescent", seam_end(SEAM["n1"], 26), seam_end(SEAM["n3"], 26), traffic=True, widths=_w)

# THE OUTER CRESCENT: avenue 3 at street 0's old node round to street 4's
C2_STOPS = sorted([a for _, a, _ in INNER + OUTER_DEF] + [0.0], reverse=True)  # 62, 40, 35, 20.0, 0, -10.2, -29, -40, -52
c2_pts = dedup([xz(SEAM["n0"]), leg_mid(SEAM["n0"])] + arc_pts(F, R2, 90, -90, 44, C2_STOPS) + [leg_mid(SEAM["n4"]), xz(SEAM["n4"])])
C2 = street("Outer", STREET, c2_pts, 4, "Coral Crescent", seam_end(SEAM["n0"], 26), seam_end(SEAM["n4"], 26), traffic=True)

# BEACH DRIVE: link 0's node, west, round the ring's NW corner (centre (5300, 5400)), down avenue 0's old line past links
# 10, 12, 14, round the SW corner (centre (5300, 6700)), east to link 1's node
def corner_arc(c, r, d0, d1, max_chord):
    """an arc round c (angles in the usual sense: 0 = +x, 90 = +z) from d0 to d1"""
    span = abs(math.radians(d1 - d0)) * r
    n = max(1, math.ceil(span / max_chord - 1e-9))
    return [(c[0] + r * math.cos(math.radians(d0 + (d1 - d0) * k / n)), c[1] + r * math.sin(math.radians(d0 + (d1 - d0) * k / n))) for k in range(n + 1)]


def bay_pts(a, b, s, n):
    """Beach Drive's bay from a (link 12's node) to b (link 14's): x = a.x - s sin^2(pi u), u = 0 .. 1; square to both links
    (no kink at either), its apex (u = 0.5) a vertex"""
    return [(a[0] - s * math.sin(math.pi * k / n) ** 2, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)]


CN, CS = (5300.0, 5400.0), (5300.0, 6700.0)
assert abs(xz(LINKS["L12"])[0] - 5020.0) < 1e-6 and abs(xz(LINKS["L14"])[0] - 5020.0) < 1e-6 and abs(xz(LINKS["L14"])[1] - xz(LINKS["L12"])[1] - 465.0) < 1e-6
frame_pts = dedup(line_pts(xz(LINKS["L0"]), (5300.0, 5120.0), 150) + corner_arc(CN, 280, 270, 180, 30) + line_pts((5020.0, 5400.0), xz(LINKS["L10"]), 150)
                  + line_pts(xz(LINKS["L10"]), xz(LINKS["L12"]), 160) + bay_pts(xz(LINKS["L12"]), xz(LINKS["L14"]), BAY["s"], BAY["n"])
                  + line_pts(xz(LINKS["L14"]), (5020.0, 6700.0), 150) + corner_arc(CS, 280, 180, 90, 30) + line_pts((5300.0, 6980.0), xz(LINKS["L1"]), 150))
assert any(length(sub(p, APEX)) < 1e-6 for p in frame_pts), "the bay's apex is not a vertex of Beach Drive"
FRAME = street("Beach", STREET, frame_pts, 4, "Beach Drive", {"t": "seamx", "node": LINKS["L0"], "p": xz(LINKS["L0"]), "trim": 18},
               {"t": "seamx", "node": LINKS["L1"], "p": xz(LINKS["L1"]), "trim": 18}, traffic=True)

# THE AXIS: from the spine due west across the lane, the outer crescent and the lagoon to Beach Drive at link 12's node
ax0 = polar(F, R1, 0)
axL = polar(F, RL, 0)
ax2 = polar(F, R2, 0)
ax_end = xz(LINKS["L12"])
axis_pts = dedup(line_pts(ax0, axL, 150) + line_pts(axL, ax2, 150) + line_pts(ax2, ax_end, 150))
AXIS = street("Axis", STREET, axis_pts, 3, "Lagoon Way", {"t": "tee", "on": "Spine"}, {"t": "seamx", "node": LINKS["L12"], "p": ax_end, "trim": 18}, traffic=True)

# THE INNER SHORT STREETS: from the spine out to the outer crescent, across (or onto) the lane
INNER_S = {}
for nm, d, lab in INNER:
    a, m, b = polar(F, R1, d), polar(F, RL, d), polar(F, R2, d)
    INNER_S[nm] = street(nm, STREET, dedup(line_pts(a, m, 130) + line_pts(m, b, 130)), 2, lab, {"t": "tee", "on": "Spine"}, {"t": "tee", "on": "Outer"})

# THE LANE: the crescent between, from Ibis Way (62) to Egret Way (-52), across Pelican Way, the axis and Heron Way
lane_pts = arc_pts(F, RL, ANG["Ibis"], ANG["Egret"], 40, [ANG["Pelican"], 0.0, ANG["Heron"]])
LANE_S = street("Lane", LANE, lane_pts, 1, "Pearl Lane", {"t": "tee", "on": "Ibis"}, {"t": "tee", "on": "Egret"})

# THE OUTER SHORT STREETS: from the outer crescent toward the water (the straights before a bend: chords at the lagoon's
# banks are put in below, so a bridge's span ends on vertices)
OUTER = {}
# Marlin Way: the ray at T20 to link 10's old street line (z 5,585), bending due west onto link 10's node
OUTER["Marlin"] = street("Marlin", STREET, fillet([polar(F, R2, ANG["Marlin"]), (5150.0, 5585.0), xz(LINKS["L10"])], 300, 150, 20), 2, "Marlin Way",
                         {"t": "tee", "on": "Outer"}, {"t": "seamx", "node": LINKS["L10"], "p": xz(LINKS["L10"]), "trim": 18})
# Tarpon Way: the ray at -T10 across the lagoon to the apex's line (z 6,282.5), bending due west onto Beach Drive (a T at the apex)
OUTER["Tarpon"] = street("Tarpon", STREET, fillet([polar(F, R2, ANG["Tarpon"]), (5130.0, APEX[1]), APEX], 300, 150, 20), 2, "Tarpon Way",
                         {"t": "tee", "on": "Outer"}, {"t": "tee", "on": "Beach"})
# Sandpiper Way / Plover Way: the ray at +-40 degrees to x 5,506, bending due north (south) onto link 0's (1's) node; the
# deck runs on over the junction's box to the link's deck (as avenue 1's did)
for nm, node in (("Sandpiper", LINKS["L0"]), ("Plover", LINKS["L1"])):
    d = ANG[nm]
    rv = (F[0] - 5506.0) / math.cos(math.radians(abs(d)))
    pts = fillet([polar(F, R2, d), polar(F, rv, d), xz(node)], 120, 150, 20)
    OUTER[nm] = street(nm, STREET, pts, 2, {"Sandpiper": "Sandpiper Way", "Plover": "Plover Way"}[nm], {"t": "tee", "on": "Outer"},
                       {"t": "port", "node": node, "p": xz(node), "trim": -18, "half": 18})

BY = {s["name"]: s for s in STREETS}


# ------------------------------------------------------------------------------------------------- the lagoon's bridges: vertices
# at its bank tops on the streets that cross it (so the deck pieces over the water start and end on a chord's end)
def lagoon_dist(p):
    """distance from p to the lagoon's middle line (the arc at LAG.r, +-span, its ends' caps round)"""
    t, r = angle_of(F, p)
    if abs(t) <= LAG["span"]:
        return abs(r - LAG["r"])
    e = polar(F, LAG["r"], math.copysign(LAG["span"], t))
    return length(sub(p, e))


def insert_bank_vertices(s):
    pts = s["pts"]
    out = [pts[0]]
    for i in range(1, len(pts)):
        a, b = pts[i - 1], pts[i]
        L = length(sub(b, a))
        cuts = []
        n = max(2, int(L / 0.5))
        prev = lagoon_dist(a) - LAG["half"]
        for k in range(1, n + 1):
            q = lerp(a, b, k / n)
            cur = lagoon_dist(q) - LAG["half"]
            if (prev > 0) != (cur > 0):
                lo, hi = (k - 1) / n, k / n
                for _ in range(40):
                    mid = (lo + hi) / 2
                    if (lagoon_dist(lerp(a, b, mid)) - LAG["half"] > 0) == (prev > 0):
                        lo = mid
                    else:
                        hi = mid
                cuts.append((lo + hi) / 2)
            prev = cur
        for u in cuts:
            q = lerp(a, b, u)
            if length(sub(q, out[-1])) > 8 and length(sub(b, q)) > 8:
                out.append(q)
        out.append(b)
    s["pts"] = out


for nm in ("Axis", "Marlin", "Tarpon"):
    insert_bank_vertices(BY[nm])

# ------------------------------------------------------------------------------------------------- junctions
JUNC = []


def new_junction(name, p, kind, on, lit=False):
    j = {"name": name, "p": p, "kind": kind, "on": on, "lit": lit}
    JUNC.append(j)
    return j


def index_near(s, p, tol=0.05):
    for i, q in enumerate(s["pts"]):
        if length(sub(p, q)) < tol:
            return i
    raise AssertionError("%s has no vertex at (%.2f, %.2f)" % (s["name"], p[0], p[1]))


JN = [0]


def jname():
    JN[0] += 1
    return "MXC_FJ%02d" % JN[0]


# the spine's T's (its five short streets start there), the axis's lit
for t in SP_STOPS:
    p = polar(F, R1, t)
    other = "Axis" if t == 0 else INNER_AT[t]
    new_junction(jname(), p, "tee", {"Spine": index_near(SPINE, p), other: 0}, lit=(t == 0))
# the lane: its two ends (T's on Ibis Way and Egret Way), its crossings (Pelican Way, Heron Way); NOT the axis: Lagoon Way
# passes UNDER Pearl Lane in its cutting (THE UNDERPASS, the relief rule's junction-free crossing: section HEIGHTS)
for t in SP_STOPS:
    if t == 0:
        continue
    p = polar(F, RL, t)
    other = "Axis" if t == 0 else INNER_AT[t]
    kind = "tee" if other in LANE_ENDS else "cross"
    new_junction(jname(), p, kind, {"Lane": index_near(LANE_S, p), other: index_near(BY[other], p)})
# the outer crescent: the inner streets' ends, the outer streets' starts, the axis's crossing (lit)
for t in C2_STOPS:
    p = polar(F, R2, t)
    if t in INNER_AT:
        other = INNER_AT[t]
        new_junction(jname(), p, "tee", {"Outer": index_near(C2, p), other: len(BY[other]["pts"]) - 1})
    elif t in OUTER_AT:
        other = OUTER_AT[t]
        new_junction(jname(), p, "tee", {"Outer": index_near(C2, p), other: 0})
    elif t == 0:
        new_junction(jname(), p, "cross", {"Outer": index_near(C2, p), "Axis": index_near(AXIS, p)}, lit=True)
    else:
        raise AssertionError("an outer crescent stop with no street: %r" % t)
# Tarpon Way's end: a T on Beach Drive at the bay's apex
new_junction(jname(), APEX, "tee", {"Beach": index_near(FRAME, APEX), "Tarpon": len(BY["Tarpon"]["pts"]) - 1})
# THE TWO LIT JUNCTIONS TAKE THE NAMES OF THE STRIP'S TWO LIT CROSSINGS THAT GO (each the nearest, both on the Strip's line):
# a junction's place in RoadNetwork.Signals sets its lights' offset, and 60_world's "net" keeps a standing name in its
# place but puts a new one at the list's end, so two new names would move the 50 lights after them (Coral Key's east, Neon
# Harbor's, Summit City's, Sky City's) two places, out of step with their poles until each region's 45_signals ran again.
# With the old names nothing moves in the list; the two nodes stand 8 and 29 studs from the old crossings.
REUSED = {}
for j in JUNC:
    if j["lit"]:
        best = min(SIGNALS_GONE, key=lambda nm: length(sub(j["p"], (float(nm.split("_")[1]), float(nm.split("_")[2])))))
        d = length(sub(j["p"], (float(best.split("_")[1]), float(best.split("_")[2]))))
        assert d < 40 and best not in REUSED.values(), "a lit junction with no gone lit crossing near: %s" % j["name"]
        REUSED[j["name"]] = best
        j["was"] = j["name"]
        j["name"] = best
assert sorted(REUSED.values()) == sorted(SIGNALS_GONE), "not every gone lit crossing's name is taken again"
JBY = {j["name"]: j for j in JUNC}


def through_of(j):
    ranks = sorted(((BY[n]["rank"], n) for n in j["on"]), reverse=True)
    if j["kind"] == "tee":
        for n, i in j["on"].items():
            if 0 < i < len(BY[n]["pts"]) - 1:
                return n
    assert ranks[0][0] > ranks[1][0], j["name"]
    return ranks[0][1]


for j in JUNC:
    j["through"] = through_of(j)

# ------------------------------------------------------------------------------------------------- chains
CHAINS = []
MID = [0]


KEEP_NODES = list(SEAM.values()) + list(LINKS.values())


def node_names(s):
    tag = {"Spine": "SP", "Outer": "OC", "Beach": "BD", "Axis": "AX", "Lane": "LN"}.get(s["name"], s["name"])
    out = []
    for i in range(len(s["pts"])):
        nm = None
        # (a vertex on a standing node is that node: avenue 3's five, the links' inner ends)
        for k in KEEP_NODES:
            if length(sub(s["pts"][i], xz(k))) < 0.05:
                nm = k
        for j in JUNC:
            if j["on"].get(s["name"]) == i:
                nm = j["name"]
        for e, ei in ((s["a"], 0), (s["b"], len(s["pts"]) - 1)):
            if ei == i and e["t"] in ("seam", "seamx", "port"):
                nm = e["node"]
        out.append(nm or "MXC_F%s_%02d" % (tag, i))
    return out


def make_chain(s, name, idx, start, end, names):
    pts = [s["pts"][i] for i in idx]
    ch = {"name": name, "street": s["name"], "label": s["label"], "width": s["kind"]["width"], "lanes": s["kind"]["lanes"],
          "speed": s["kind"]["speed"], "pts": pts, "ys": [s["ys"][i] for i in idx], "nodes": [names[i] for i in idx], "start": start,
          "end": end, "traffic": s["traffic"], "rank": s["rank"], "junctions": [], "idx": idx,
          "kinks": [idx.index(k) for k in s.get("kink_i", []) if k in idx]}
    if s.get("widths"):
        ch["widths"] = [s["widths"][i] for i in idx]
    CHAINS.append(ch)
    return ch


CHAIN_NAME = {"Spine": "CZSpine", "Outer": "CZOuter", "Beach": "CZBeach", "Axis": "CZAxis", "Lane": "CZLane"}


def cuts_of(s):
    n = len(s["pts"])
    cuts = {0: s["a"], n - 1: s["b"]}
    for j in JUNC:
        if s["name"] in j["on"] and j["through"] != s["name"]:
            i = j["on"][s["name"]]
            if 0 < i < n - 1:
                cuts[i] = {"t": "minor", "junction": j["name"]}
    return cuts


def insert_point(s, k, p):
    """a vertex into street s after index k (the junctions' indices on s move with it)"""
    s["pts"].insert(k + 1, p)
    if s.get("widths"):
        s["widths"].insert(k + 1, s["widths"][k])
    for j in JUNC:
        if s["name"] in j["on"] and j["on"][s["name"]] >= k + 1:
            j["on"][s["name"]] += 1
    for key in ("mids",):
        if key in s:
            s[key] = [m + 1 if m >= k + 1 else m for m in s[key]]


# PASS 1: every piece that gives way at both its ends gets its middle node (end to end joins of two chains, each starting
# under the road it gives way to): in the middle of its longest stretch between junctions, onto a vertex within 12 of it
for s in STREETS:
    s["mids"] = []
    while True:
        cuts = cuts_of(s)
        keys = sorted(cuts)
        todo = None
        for a_i, b_i in zip(keys[:-1], keys[1:]):
            if cuts[a_i]["t"] in ("minor", "tee") and cuts[b_i]["t"] in ("minor", "tee") and not any(a_i < m < b_i for m in s["mids"]):
                todo = (a_i, b_i)
                break
        if not todo:
            break
        a_i, b_i = todo
        jidx = set(j["on"][s["name"]] for j in JUNC if s["name"] in j["on"])
        stops = [a_i] + [i for i in range(a_i + 1, b_i) if i in jidx] + [b_i]
        best = max(zip(stops[:-1], stops[1:]), key=lambda st: polylen(s["pts"][st[0]:st[1] + 1]))
        seg = s["pts"][best[0]:best[1] + 1]
        # (the middle of the stretch's longest DRY run: never on a bridge, where the two chains would meet over the water;
        # a stretch with no water: its middle, as before)
        runs, cur, at = [], None, 0.0
        for j_ in range(len(seg) - 1):
            L = length(sub(seg[j_ + 1], seg[j_]))
            n_ = max(1, int(L))
            for q_ in range(n_ + (1 if j_ == len(seg) - 2 else 0)):
                u_ = at + L * q_ / n_
                q_pt = lerp(seg[j_], seg[j_ + 1], q_ / n_)
                # (nor on the lane's bridge over the cutting)
                dry = lagoon_dist(q_pt) > LAG["half"] + 12 and not (s["name"] == "Lane" and abs(angle_of(F, q_pt)[0]) < 8.0)
                if dry and cur is None:
                    cur = [u_, u_]
                elif dry:
                    cur[1] = u_
                elif cur is not None:
                    runs.append(cur)
                    cur = None
            at += L
        if cur is not None:
            runs.append(cur)
        assert runs, "%s: a stretch all over the water" % s["name"]
        r0, r1 = max(runs, key=lambda r_: r_[1] - r_[0])
        half_len, run, k, t = (r0 + r1) / 2, 0.0, best[0], 0.5
        for j_ in range(len(seg) - 1):
            L = length(sub(seg[j_ + 1], seg[j_]))
            if run + L >= half_len:
                t, k = (half_len - run) / L, best[0] + j_
                break
            run += L
        m = lerp(s["pts"][k], s["pts"][k + 1], t)
        if k > best[0] and length(sub(m, s["pts"][k])) < 12:
            s["mids"].append(k)
        elif k + 1 < best[1] and length(sub(m, s["pts"][k + 1])) < 12:
            s["mids"].append(k + 1)
        else:
            insert_point(s, k, m)
            s["mids"].append(k + 1)

# ------------------------------------------------------------------------------------------------- HEIGHTS (contract G1, the relief rule)
# The fan rises from the shore to a dune ridge. Beach Drive and every standing node the district joins stay at the sea's
# level (0; the first 46 studs off each level); the ridge runs along Pearl Lane (13 .. 17 at its junctions, 25 where it
# bridges Lagoon Way); Sea Fan Crescent climbs from avenue 3 (0) round the raised square to a crest of 12 at Lagoon Way;
# Coral Crescent rides the ridge's seaward shoulder (4 .. 8); the short streets climb over the ridge and run down to the
# water; Lagoon Way runs in a cutting UNDER Pearl Lane (no junction there) and over the lagoon on a high hump; Marlin Way's
# bridge is a sharp crest meant to lift a fast car; Tarpon Way's a smooth hump. Every junction is a level plateau (the
# crossing street's width and walks and 6 more each way), so no deck meets another on a slope; between plateaus a ramp
# whose grade changes at most 3 % per 16 studs (a vertical curve of 12-stud pieces) up to a held grade within the street's
# limit (the boulevard 6 %, streets 8 %, the lane 10 %).
GRADE_MAX = {5: 0.06, 4: 0.08, 3: 0.08, 2: 0.08, 1: 0.10}
VCK = 0.03 / 16.0
VC_CHORD = 12.0
EDGE_LEVEL = 52.0  # (past the 50-stud legs off avenue 3: every leg level, the rule asks 40)
JH = {("Spine", "Ibis"): 4.0, ("Spine", "Pelican"): 9.0, ("Spine", "Axis"): 12.0, ("Spine", "Heron"): 10.0, ("Spine", "Egret"): 6.0,
      ("Lane", "Ibis"): 13.0, ("Lane", "Pelican"): 17.0, ("Lane", "Heron"): 17.0, ("Lane", "Egret"): 14.0,
      ("Outer", "Ibis"): 5.0, ("Outer", "Sandpiper"): 8.0, ("Outer", "Pelican"): 8.0, ("Outer", "Marlin"): 6.0, ("Outer", "Axis"): 4.0,
      ("Outer", "Tarpon"): 5.0, ("Outer", "Heron"): 8.0, ("Outer", "Plover"): 8.0, ("Outer", "Egret"): 6.0, ("Beach", "Tarpon"): 0.0}
LANE_BRIDGE = {"y": 25.0, "half_deg": 4.0}            # Pearl Lane over the cutting: 25, level 4 degrees each way of the axis
AXIS_CUT = {"y": 4.0, "r0": 660.0}                     # Lagoon Way's floor in the cutting, from radius 660 to the crescent
AXIS_HUMP = {"y": 10.5, "r": 1180.0}                   # Lagoon Way's high bridge: its top over the lagoon's middle
TARPON_HUMP = {"y": 6.0, "r": 1180.0, "sag": 2.0, "sag_r": (1070.0, 1290.0)}
MARLIN_JUMP = {"sag": 3.5, "sag_r": 1105.0, "grade": 0.08, "run": 70.0}   # sag at the inner bank, 70 at 8 % to a sharp crest
WALKW = {52: 14, 36: 12, 24: 8}


def arcs(pts):
    a = [0.0]
    for i in range(1, len(pts)):
        a.append(a[-1] + length(sub(pts[i], pts[i - 1])))
    return a


def jheight(j):
    k = tuple(j["on"])
    k = k if k in JH else tuple(reversed(k))
    assert k in JH, "no height for junction %s %s" % (j["name"], list(j["on"]))
    return JH[k]


def ramp_g(D, H):
    """the held grade of a ramp D long rising H with zero grade at both ends (a vertical curve of VCK each end)"""
    if abs(H) < 1e-9:
        return 0.0
    disc = D * D - 4 * abs(H) / VCK
    assert disc >= 0, "a ramp too short: %.1f studs for %.2f" % (D, H)
    return VCK * (D - math.sqrt(disc)) / 2


class Profile:
    """a street's height along its plan length: level stretches, zero-end ramps between them, half-ramps at a sharp crest"""

    def __init__(self, name, L, rank):
        self.name, self.L, self.rank = name, L, rank
        self.flat, self.kinks = [], []

    def level(self, a, b, y):
        self.flat.append([max(0.0, a), min(self.L, b), y])

    def kink(self, s, g_in, g_out):
        self.kinks.append({"s": s, "g_in": g_in, "g_out": g_out})

    def build(self):
        fl = sorted(self.flat, key=lambda f: f[0])
        merged = []
        for f in fl:
            if merged and f[0] <= merged[-1][1] + 1e-6:
                assert abs(f[2] - merged[-1][2]) < 1e-6, "%s: two level stretches of other heights meet at %.1f" % (self.name, f[0])
                merged[-1][1] = max(merged[-1][1], f[1])
            else:
                merged.append(list(f))
        assert merged and merged[0][0] <= 1e-6 and merged[-1][1] >= self.L - 1e-6, "%s: its ends are not level stretches" % self.name
        self.pieces = []  # (s0, s1, kind, data)
        kinks = sorted(self.kinks, key=lambda k: k["s"])
        for i, f in enumerate(merged):
            self.pieces.append((f[0], f[1], "flat", {"y": f[2]}))
            if i + 1 < len(merged):
                e, y0 = f[1], f[2]
                s1, y1 = merged[i + 1][0], merged[i + 1][2]
                ks = [k for k in kinks if e < k["s"] < s1]
                if not ks:
                    g = ramp_g(s1 - e, y1 - y0)
                    self.pieces.append((e, s1, "ramp", {"y0": y0, "y1": y1, "g": g, "T": g / VCK if g else 0.0}))
                else:
                    assert len(ks) == 1, self.name
                    k = ks[0]
                    # into the crest: from level, accelerate to g_in, hold to the crest; out: hold g_out, ease to level
                    T1 = abs(k["g_in"]) / VCK
                    yk = y0 + k["g_in"] * ((k["s"] - e) - T1 / 2)
                    T2 = abs(k["g_out"]) / VCK
                    y_after = yk + k["g_out"] * ((s1 - k["s"]) - T2 / 2)
                    assert abs(y_after - y1) < 0.02, "%s: the crest's far side lands at %.2f, not %.2f" % (self.name, y_after, y1)
                    self.pieces.append((e, k["s"], "in", {"y0": y0, "g": k["g_in"], "T": T1}))
                    self.pieces.append((k["s"], s1, "out", {"y0": yk, "g": k["g_out"], "T": T2}))
                    k["y"] = yk
        for p in self.pieces:
            if p[2] in ("ramp", "in", "out"):
                assert abs(p[3]["g"]) <= GRADE_MAX[self.rank] + 1e-9, "%s: a grade of %.1f %% (its limit %.0f %%)" % (
                    self.name, 100 * abs(p[3]["g"]), 100 * GRADE_MAX[self.rank])
        return self

    def y(self, s):
        for s0, s1, kind, d in self.pieces:
            if s0 - 1e-9 <= s <= s1 + 1e-9:
                u, D = s - s0, s1 - s0
                if kind == "flat":
                    return d["y"]
                if kind == "ramp":
                    g, T, y0, y1 = d["g"], d["T"], d["y0"], d["y1"]
                    if g == 0:
                        return y0
                    sg = 1.0 if y1 >= y0 else -1.0
                    if u <= T:
                        return y0 + sg * VCK * u * u / 2
                    if u >= D - T:
                        return y1 - sg * VCK * (D - u) ** 2 / 2
                    return y0 + sg * (g * T / 2 + g * (u - T))
                if kind == "in":
                    g, T, y0 = d["g"], d["T"], d["y0"]
                    sg = 1.0 if g >= 0 else -1.0
                    if u <= T:
                        return y0 + sg * VCK * u * u / 2
                    return y0 + g * T / 2 + g * (u - T)
                if kind == "out":
                    g, T, y0 = d["g"], d["T"], d["y0"]
                    sg = 1.0 if g >= 0 else -1.0
                    if u <= D - T:
                        return y0 + g * u
                    return y0 + g * (D - T) + g * T / 2 - sg * VCK * (D - u) ** 2 / 2  # (eases to level)
        raise AssertionError("%s: no piece at %.2f" % (self.name, s))

    def breaks(self):
        """where a vertical curve starts or ends, the crests: a vertex goes at each"""
        out = []
        for s0, s1, kind, d in self.pieces:
            out += [s0, s1]
            if kind == "ramp" and d["g"]:
                out += [s0 + d["T"], s1 - d["T"]]
            elif kind == "in":
                out.append(s0 + d["T"])
            elif kind == "out":
                out.append(s1 - d["T"])
        return out

    def curved(self, s):
        """True where the profile is on a vertical curve (its grade changing)"""
        for s0, s1, kind, d in self.pieces:
            if s0 <= s <= s1:
                if kind == "ramp" and d["g"]:
                    return s - s0 < d["T"] or s1 - s < d["T"]
                if kind == "in":
                    return s - s0 < d["T"]
                if kind == "out":
                    return s1 - s < d["T"]
                return False
        return False


def s_of_angle(st, deg):
    S = arcs(st["pts"])
    best = min(range(len(st["pts"])), key=lambda i: abs(angle_of(F, st["pts"][i])[0] - deg))
    return S[best]


def s_at_radius(st, r):
    """the plan length along a street from F outward where it first reaches radius r (a ray from the crescents)"""
    S = arcs(st["pts"])
    for i in range(len(st["pts"]) - 1):
        r0, r1 = angle_of(F, st["pts"][i])[1], angle_of(F, st["pts"][i + 1])[1]
        if (r0 - r) * (r1 - r) <= 0 and abs(r1 - r0) > 1e-9:
            return S[i] + (S[i + 1] - S[i]) * (r - r0) / (r1 - r0)
    raise AssertionError("%s never reaches radius %.0f" % (st["name"], r))


PROF = {}
for st in STREETS:
    S = arcs(st["pts"])
    L = S[-1]
    P = Profile(st["name"], L, st["rank"])
    for end, at in ((st["a"], 0.0), (st["b"], L)):
        if end["t"] in ("seam", "seamx", "port"):
            P.level(at - EDGE_LEVEL, at + EDGE_LEVEL, 0.0)
    for j in JUNC:
        if st["name"] not in j["on"]:
            continue
        o = BY[[n for n in j["on"] if n != st["name"]][0]]
        h = o["kind"]["width"] / 2 + WALKW[o["kind"]["width"]] + 6
        sj = S[j["on"][st["name"]]]
        P.level(sj - h, sj + h, jheight(j))
    if st["name"] == "Lane":
        sb = s_of_angle(st, 0.0)
        hb = math.radians(LANE_BRIDGE["half_deg"]) * RL
        P.level(sb - hb, sb + hb, LANE_BRIDGE["y"])
    elif st["name"] == "Axis":
        P.level(AXIS_CUT["r0"] - R1, (R2 - R1) + 36.0, AXIS_CUT["y"])
        P.level(AXIS_HUMP["r"] - R1, AXIS_HUMP["r"] - R1, AXIS_HUMP["y"])
    elif st["name"] == "Tarpon":
        for r in TARPON_HUMP["sag_r"]:
            sr = s_at_radius(st, r)
            P.level(sr, sr, TARPON_HUMP["sag"])
        sr = s_at_radius(st, TARPON_HUMP["r"])
        P.level(sr, sr, TARPON_HUMP["y"])
    elif st["name"] == "Marlin":
        s0 = s_at_radius(st, MARLIN_JUMP["sag_r"])
        P.level(s0, s0, MARLIN_JUMP["sag"])
        sk = s0 + MARLIN_JUMP["run"]
        P.kink(sk, MARLIN_JUMP["grade"], -MARLIN_JUMP["grade"])
        P.level(sk + MARLIN_JUMP["run"], sk + MARLIN_JUMP["run"], MARLIN_JUMP["sag"])
    PROF[st["name"]] = P.build()

# the vertices: one at every vertical curve's ends, at the crest, and every 12 studs or less along a vertical curve (on the
# plan line between the existing vertices: the street's plan does not move)
for st in STREETS:
    P = PROF[st["name"]]
    for rnd in range(3):
        S = arcs(st["pts"])
        want = sorted(set(round(b, 3) for b in P.breaks() if 1e-6 < b < P.L - 1e-6))
        adds = []  # (k, s)
        for i in range(len(S) - 1):
            a, b = S[i], S[i + 1]
            cand = [x for x in want if a + 6.0 <= x <= b - 6.0]
            pts_ = [a] + cand + [b]
            fine = []
            for u0, u1 in zip(pts_[:-1], pts_[1:]):
                mid = (u0 + u1) / 2
                if P.curved(mid) and u1 - u0 > VC_CHORD:
                    n = math.ceil((u1 - u0) / VC_CHORD - 1e-9)
                    fine += [u0 + (u1 - u0) * k / n for k in range(1, n)]
            for x in sorted(cand + fine):
                adds.append((i, x))
        if not adds:
            break
        orig = list(st["pts"])
        for i, x in sorted(adds, key=lambda t: (t[0], t[1]), reverse=True):
            a, b = S[i], S[i + 1]
            insert_point(st, i, lerp(orig[i], orig[i + 1], (x - a) / (b - a)))
    S = arcs(st["pts"])
    st["ys"] = [P.y(x) for x in S]
    for k in P.kinks:
        st.setdefault("kink_i", []).append(min(range(len(S)), key=lambda i: abs(S[i] - k["s"])))
# the junction heights agree on both streets
for j in JUNC:
    ys = [BY[n]["ys"][i] for n, i in j["on"].items()]
    assert max(ys) - min(ys) < 1e-6, "junction %s at two heights %s" % (j["name"], ys)
    j["y"] = ys[0]

# PASS 2: the names, then the chains
for s in STREETS:
    names = node_names(s)
    for mi in sorted(s["mids"]):
        MID[0] += 1
        names[mi] = "MXC_FM%02d" % MID[0]
    s["names"] = names
    cuts = cuts_of(s)
    keys = sorted(cuts)
    base = CHAIN_NAME.get(s["name"], "CZ" + s["name"])
    pieces = list(zip(keys[:-1], keys[1:]))
    for pi, (a_i, b_i) in enumerate(pieces):
        ea, eb = cuts[a_i], cuts[b_i]
        sa = ea["t"] in ("minor", "tee")
        sb = eb["t"] in ("minor", "tee")
        nm = base + ("" if len(pieces) == 1 else chr(ord("a") + pi))
        if sa and sb:
            mi = next(m for m in s["mids"] if a_i < m < b_i)
            make_chain(s, nm + "1", list(range(a_i, mi + 1)), ea, {"t": "mid"}, names)
            make_chain(s, nm + "2", list(range(b_i, mi - 1, -1)), eb, {"t": "mid"}, names)
        elif sb and not sa:
            make_chain(s, nm, list(range(b_i, a_i - 1, -1)), eb, ea, names)
        else:
            make_chain(s, nm, list(range(a_i, b_i + 1)), ea, eb, names)

# ------------------------------------------------------------------------------------------------- trims, tucks, marks
def chain_deck(ch):
    pts = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    return deck(pts, ch["width"] if not ch.get("widths") else max(ch["widths"]), ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))[2]


def stand_deck(nm):
    c = STAND[nm]
    pts = [(p[0], 0.0, p[2]) for p in c["pts"]]
    return deck(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False), c.get("closed", False))[2]


def dir_at(pts, i):
    return unit(sub(pts[min(len(pts) - 1, i + 1)], pts[max(0, i - 1)]))


for ch in CHAINS:
    for end, key in ((ch["start"], "trim0"), (ch["end"], "trim1")):
        if end["t"] in ("seam", "seamx"):
            ch[key] = end["trim"]
            ch["stop0" if key == "trim0" else "stop1"] = True
        elif end["t"] == "port":
            ch[key] = end["trim"]
            ch["junctions"].append({"i": 1 if key == "trim0" else len(ch["pts"]), "half": end["half"]})

# junction marks on the through chains (no paint in the box, no lamp near it, a stop bar each way)
for ch in CHAINS:
    for i, nm in enumerate(ch["nodes"]):
        j = JBY.get(nm)
        if not j or not (0 < i < len(ch["nodes"]) - 1) or j["through"] != ch["street"]:
            continue
        t = dir_at(ch["pts"], i)
        H = (ch["widths"][i] if ch.get("widths") else ch["width"]) / 2
        half = 0
        for other, oi in j["on"].items():
            if other == ch["street"]:
                continue
            d = dir_at(BY[other]["pts"], oi)
            sn, cs = max(abs(cross(t, d)), 0.2), abs(dot(t, d))
            half = max(half, BY[other]["kind"]["width"] / 2 / sn + H * cs / sn)
        ch["junctions"].append({"i": i + 1, "half": round(half, 2)})
# Beach Drive's own marks at the three west links (the standing links and the streets ending there: the box is the wider of
# the two legs' half widths, as avenue 0's were)
for ch in CHAINS:
    if ch["street"] != "Beach":
        continue
    for i, nm in enumerate(ch["nodes"]):
        if nm in (LINKS["L10"], LINKS["L12"], LINKS["L14"]) and 0 < i < len(ch["nodes"]) - 1:
            half = 26 if nm == LINKS["L12"] else 18
            ch["junctions"].append({"i": i + 1, "half": half})

PROBLEMS = []
for ch in CHAINS:
    st = ch["start"]
    if st["t"] not in ("minor", "tee"):
        continue
    nm = ch["nodes"][0]
    j = JBY[nm]
    d = unit(sub(ch["pts"][1], ch["pts"][0]))
    quads = []
    for o in CHAINS:
        if o["street"] == j["through"] and nm in o["nodes"]:
            quads += chain_deck(o)
    r = joint(ch["pts"][0], d, ch["width"] / 2, quads)
    assert r, "%s: no joint at %s" % (ch["name"], nm)
    tuck, box = r
    if length(sub(ch["pts"][1], ch["pts"][0])) < tuck + 3:
        PROBLEMS.append("%s: its first chord (%.1f) is shorter than its tuck + 3 (%.1f)" % (ch["name"], length(sub(ch["pts"][1], ch["pts"][0])), tuck))
    ch["trim0"] = tuck
    ch["lowStart"] = True
    ch["junctions"].insert(0, {"i": 1, "half": round(box, 2)})
    ch["tuck"] = (round(tuck, 2), round(box, 2))


# lamp gaps over the lagoon (no lamp stands over water: the bridges carry none) and the lamp step
def deck_arc(ch):
    """studs along the chain's trimmed deck (as 40_roads measures lampGaps) for each point"""
    pts = [list(p) for p in ch["pts"]]
    if ch.get("trim0"):
        d = unit(sub(pts[1], pts[0]))
        pts[0] = list(add(pts[0], mul(d, ch["trim0"])))
    if ch.get("trim1"):
        d = unit(sub(pts[-2], pts[-1]))
        pts[-1] = list(add(pts[-1], mul(d, ch["trim1"])))
    arc = [0.0]
    for i in range(1, len(pts)):
        arc.append(arc[-1] + length(sub(tuple(pts[i]), tuple(pts[i - 1]))))
    return arc, pts


for ch in CHAINS:
    ch["lampStep"] = 240 if ch["width"] >= 52 or ch.get("widths") else 300
    arc, pts = deck_arc(ch)
    gaps = []
    inside = None
    for i in range(len(pts) - 1):
        a, b = tuple(pts[i]), tuple(pts[i + 1])
        L = length(sub(b, a))
        n = max(2, int(L / 1.0))
        for k in range(n + 1):
            q = lerp(a, b, k / n)
            # (over the lagoon, and Pearl Lane over the cutting: no lamp on a bridge)
            wet = lagoon_dist(q) < LAG["half"] + 6 or (ch["street"] == "Lane" and abs(angle_of(F, q)[0]) < LANE_BRIDGE["half_deg"] + 0.5)
            at = arc[i] + L * k / n
            if wet and inside is None:
                inside = at
            elif not wet and inside is not None:
                gaps.append([round(inside - 20, 2), round(at + 20, 2)])
                inside = None
    if inside is not None:
        gaps.append([round(inside - 20, 2), round(arc[-1] + 1, 2)])
    if gaps:
        ch["lampGaps"] = gaps
        ch["bridge"] = gaps

# THE BRIDGES' SPANS in each chain's own plan length (from its first point, untrimmed): over the lagoon (between the banks'
# tops) and Pearl Lane over the cutting (between the cutting's walls' backs: 37 off Lagoon Way's middle line): the ground is
# not graded to the deck there (the water, the cutting's floor below)
CUT_HALF = 18 + 12 + 7  # Lagoon Way's half, its walk, the wall's thickness and 1
for ch in CHAINS:
    S = arcs(ch["pts"])
    spans = []
    for kind, test in (("lagoon", lambda q: lagoon_dist(q) < LAG["half"]),
                       ("cutting", lambda q: ch["street"] == "Lane" and abs(q[1] - F[1]) < CUT_HALF and q[0] < F[0])):
        cur = None
        for i in range(len(S) - 1):
            L = S[i + 1] - S[i]
            n = max(2, int(L))
            for k in range(n + 1):
                at = S[i] + L * k / n
                if test(lerp(ch["pts"][i], ch["pts"][i + 1], k / n)):
                    cur = [at, at] if cur is None else [cur[0], at]
                elif cur is not None:
                    spans.append([round(cur[0], 3), round(cur[1], 3), kind])
                    cur = None
        if cur is not None:
            spans.append([round(cur[0], 3), round(cur[1], 3), kind])
    ch["spans"] = spans

# ------------------------------------------------------------------------------------------------- its own checks
seen = {}
for ch in CHAINS:
    pts = ch["pts"]
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        if not (6.0 <= L <= 160.01):
            PROBLEMS.append("%s: a chord of %.2f at %s" % (ch["name"], L, ch["nodes"][i]))
    assert len(set(ch["nodes"])) == len(ch["nodes"]), ch["name"] + ": a node twice"
    for nm, p in zip(ch["nodes"], pts):
        if nm in seen:
            assert length(sub(seen[nm], p)) < 1e-6, "node %s in two places" % nm
        seen[nm] = p
def turn_at(pts, i):
    """the turn (degrees) at vertex i of a polyline (0 at its ends)"""
    if i <= 0 or i >= len(pts) - 1:
        return 0.0
    a, b = unit(sub(pts[i], pts[i - 1])), unit(sub(pts[i + 1], pts[i]))
    return abs(math.degrees(math.atan2(cross(a, b), dot(a, b))))


# a bowed stretch (a chord that turns at both its ends) has chords of 44 or less, on every street
for s in STREETS:
    for i in range(len(s["pts"]) - 1):
        L = length(sub(s["pts"][i + 1], s["pts"][i]))
        if turn_at(s["pts"], i) > 0.3 and turn_at(s["pts"], i + 1) > 0.3 and L > 44.01:
            PROBLEMS.append("%s: a chord of %.1f on a bow" % (s["name"], L))
# HEIGHTS: every chord's grade within its street's limit; from one chord to the next the grade changes 3 % at most but at
# the crest meant as a jump; every standing node the district meets at the sea's level, the first 40 studs off it level
GRADES = {}
for ch in CHAINS:
    pts, ys = ch["pts"], ch["ys"]
    g = [(ys[i + 1] - ys[i]) / length(sub(pts[i + 1], pts[i])) for i in range(len(pts) - 1)]
    GRADES[ch["name"]] = g
    lim = GRADE_MAX[ch["rank"]]
    for i, gi in enumerate(g):
        if abs(gi) > lim + 1e-4:
            PROBLEMS.append("%s: a grade of %.2f %% at %s (its limit %.0f %%)" % (ch["name"], 100 * gi, ch["nodes"][i], 100 * lim))
    for i in range(1, len(g)):
        if abs(g[i] - g[i - 1]) > 0.03 + 1e-4 and i not in ch["kinks"]:
            PROBLEMS.append("%s: the grade changes %.2f %% at %s" % (ch["name"], 100 * (g[i] - g[i - 1]), ch["nodes"][i]))
    for i, nm in enumerate(ch["nodes"]):
        if nm in KEEP_NODES and abs(ys[i]) > 1e-9:
            PROBLEMS.append("%s: the standing node %s at %.2f" % (ch["name"], nm, ys[i]))
    for end, i0, step in (("start", 0, 1), ("end", len(pts) - 1, -1)):
        if ch["nodes"][i0] in KEEP_NODES:
            run, i = 0.0, i0
            while 0 <= i + step < len(pts):
                run += length(sub(pts[i + step], pts[i]))
                if abs(ys[i + step]) > 1e-9:
                    PROBLEMS.append("%s: not level within 40 of the standing node %s" % (ch["name"], ch["nodes"][i0]))
                    break
                i += step
                if run >= 40.0:
                    break
for nm, p in NODE_AT.items():
    # (the two gone lit crossings' names, taken by the district's lit junctions: their chains all go, so nothing standing
    # ends at them; REUSED above)
    if nm in seen and length(sub(seen[nm], p)) > 1e-6 and nm not in REUSED.values():
        PROBLEMS.append("standing node %s moved" % nm)
for nm in REUSED.values():
    for c in D["chains"]:
        if c["name"] not in GONE and nm in c["nodes"]:
            PROBLEMS.append("a standing chain that stays (%s) ends at %s, whose name a new junction takes" % (c["name"], nm))

summary = {"chains": len(CHAINS), "junctions": len(JUNC), "removed": len(GONE), "length": round(sum(polylen(c["pts"]) for c in CHAINS)),
           "streets": len(STREETS), "T20": T20, "T40": T40, "T10": T10}
out = {
    "F": F, "R1": R1, "R2": R2, "RL": RL, "lagoon": LAG, "seam_nodes": SEAM, "links": LINKS, "gone": GONE,
    # (the lights list: no name goes, none comes; the two lit junctions carry the gone crossings' names: REUSED above)
    "signals_gone": [n for n in SIGNALS_GONE if n not in REUSED.values()],
    "signals_new": [j["name"] for j in JUNC if j["lit"] and j["name"] not in D["signals"]],
    "signals_kept": [{"name": v, "was": k, "p": JBY[v]["p"], "moved": length(sub(JBY[v]["p"], (float(v.split("_")[1]), float(v.split("_")[2]))))}
                     for k, v in REUSED.items()],
    "corners": {"N": CN, "S": CS, "r": 280}, "angles": ANG, "inner": [n for n, _, _ in INNER], "outer": [n for n, _, _ in OUTER_DEF],
    "bay": {"s": BAY["s"], "n": BAY["n"], "apex": APEX},
    "streets": [{"name": s["name"], "label": s["label"], "rank": s["rank"], "width": s["kind"]["width"], "pts": s["pts"], "ys": s["ys"],
                 "widths": s.get("widths"), "traffic": s["traffic"], "a": s["a"], "b": s["b"], "length": polylen(s["pts"]), "names": s["names"]}
                for s in STREETS],
    "junctions": [{"name": j["name"], "p": j["p"], "y": j["y"], "kind": j["kind"], "through": j["through"], "on": j["on"], "lit": j["lit"]}
                  for j in JUNC],
    "chains": [{k: v for k, v in ch.items() if k not in ("idx",)} for ch in CHAINS], "summary": summary, "problems": PROBLEMS,
    "relief": {"grade_max": {str(k): v for k, v in GRADE_MAX.items()}, "vck": VCK, "vc_chord": VC_CHORD, "edge_level": EDGE_LEVEL,
               "jh": [[a, b, y] for (a, b), y in JH.items()], "lane_bridge": LANE_BRIDGE, "axis_cut": AXIS_CUT, "axis_hump": AXIS_HUMP,
               "tarpon_hump": TARPON_HUMP, "marlin_jump": MARLIN_JUMP, "cut_half": CUT_HALF},
}
with open(os.path.join(OUT, "z3b_district.json"), "w") as f:
    json.dump(out, f)

if __name__ == "__main__":
    for s in STREETS:
        print("%-7s %-18s %6.0f long  pts %3d  rank %d" % (s["name"], s["label"], polylen(s["pts"]), len(s["pts"]), s["rank"]))
    for ch in CHAINS:
        print("  %-11s %3d pts %6.0f  %s -> %s  t0 %s t1 %s  marks %s %s%s" % (
            ch["name"], len(ch["pts"]), polylen(ch["pts"]), ch["nodes"][0], ch["nodes"][-1], ch.get("trim0"), ch.get("trim1"),
            [(m["i"], m["half"]) for m in ch["junctions"]], ch.get("tuck", ""), " bridge %s" % ch["bridge"] if ch.get("bridge") else ""))
    for j in JUNC:
        print("  %s %-5s (%.1f, %.1f) through %-6s on %s%s" % (j["name"], j["kind"], j["p"][0], j["p"][1], j["through"], j["on"], " LIT" if j["lit"] else ""))
    print(summary)
    print("PROBLEMS", len(PROBLEMS))
    for p in PROBLEMS:
        print("  ", p)
