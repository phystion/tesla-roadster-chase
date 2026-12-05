# Z5 phase 2 (Halo City, "DOUBLE HELIX"): THE DISTRICT AS DATA, from the phase 1 design (tools/z5_data/design.json, which
# tools/z5_data/z5_design.py made; the user accepted its plan "Yes, build it") and what was measured in the place
# (tools/z5_data/measured.json from stage_readback/Z5_*.lua, by tools/z5_read.py). Writes tools/z5_data/gen.json, which
# tools/z5_layout.py writes into the layout block (layouts/main_z5.lua) and tools/z5_check.py checks.
#   python -I z5_gen.py
# Every number and name here that is not the design's or the place's is this phase's own: the report lists them.
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z5_geo as G   # noqa: E402

DATA = os.path.join(HERE, "z5_data")
D = json.load(open(os.path.join(DATA, "design.json"), encoding="utf-8"))
NET = json.load(open(os.path.join(DATA, "net.json"), encoding="utf-8"))
MEAS = json.load(open(os.path.join(DATA, "measured.json"), encoding="utf-8"))

# ------------------------------------------------------------------------------------------------ constants
TOP = 0.4          # a deck's top over its node (W.TOP)
WALK_RISE = 0.4    # a sidewalk's top over the deck's top (50_sidewalks' RISE)
WALK_T = 1.2       # a sidewalk's thickness (2.4 on a bridge)
BED = -1.4         # the ground under a deck, from its node
WALK_GROUND = -0.2 # the ground under a sidewalk, from its node (its top - 1.0)
BASE = -0.2        # the plain's ground (W.SURF): today's ground in the district (measured -1.41 .. -0.22)
SLOPE = 0.5        # banks 1 up for 2 across
MARGIN = 3.0       # flat ground beside a sidewalk before a bank starts
WALL_T = 8.0       # a retaining wall's thickness (two voxel steps; the ground's step 4 inside its back face)
WALL_NEED = 1.0    # a wall where the ground beside a sidewalk stands more than this over the sidewalk's ground
JOINT_L = 31.0     # half a straight junction stretch (a junction node in the middle of a straight chord)
TUCK = 1.25        # a give-way road's start this far under the road it meets (Z2b's joint rule)
VC = 0.25          # % of grade change a stud on a vertical curve (the design's and Bowline's)
SP_VC, SP_GRADE, SP_LANE = 12.0, 40.0, 24.0   # node spacing: on vertical curves, elsewhere, on the lanes
BRIDGE_ROWS = {"N1", "N2", "S1", "S2"}        # the strands' level rows at the four bridges: one chord each (phase 2)
SP_RUNG = 27.0                                 # the rungs' chords: at least this (phase 2: no trim swallows a point)

W_BLVD, W_ST, W_LANE = 52.0, 36.0, 24.0
WALKW = {"blvd": 14.0, "aero": 14.0, "rung": 12.0, "lane": 8.0}
CROSS = {"blvd": 52.0, "aero": 52.0, "rung": 36.0, "lane": 24.0}
LAMPS = {"blvd": 200, "aero": 170, "rung": 240, "lane": 300}
SPEED = {"blvd": 70, "aero": 70, "rung": 45, "lane": 30}
LANES = {"blvd": 4, "aero": 4, "rung": 2, "lane": 2}
PREFIX = "MXDH_"   # this district's own node names (45_signals' stop-sign pass for the district takes this prefix)

OX, OZ = D["O"]
RA = D["RA"]
KN = D["KN"]
UP, DOWN, RUNG_H = D["UP"], D["DOWN"], D["RUNG_H"]
NODES = NET["nodes"]


def node_xz(name):
    v = NODES[name]
    return (v[0], v[2])


# ------------------------------------------------------------------------------------------------ the two strands
STR = {}
for key in ("CY", "MG"):
    st = D[key]
    STR[key] = {"pts": [tuple(p) for p in st["pts"]], "s": st["s"], "arc": st["arc"]}
PROF = D["PROF"]


def arc_at(key, s):
    st = STR[key]
    ss = st["s"]
    lo, hi = 0, len(ss) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if ss[mid] <= s:
            lo = mid
        else:
            hi = mid
    f = (s - ss[lo]) / max(1e-9, ss[hi] - ss[lo])
    return st["arc"][lo] + (st["arc"][hi] - st["arc"][lo]) * f


def height_at(key, a):
    """the design's profile (z5_design.py height_at, the same formula on the same rows)"""
    rows, ramps = PROF[key]["rows"], PROF[key]["ramps"]
    if a <= rows[0]["a1"]:
        return rows[0]["h"]
    for p, q, r in zip(rows, rows[1:], ramps):
        if a <= p["a1"]:
            return p["h"]
        if a < q["a0"]:
            g = r["max"] / 100.0
            lv = r["max"] / VC
            x = a - p["a1"]
            run = r["run"]
            sign = 1 if r["rise"] >= 0 else -1
            if x < lv:
                d = g * x * x / (2 * lv)
            elif x > run - lv:
                y = run - x
                d = abs(r["rise"]) - g * y * y / (2 * lv)
            else:
                d = g * lv / 2 + g * (x - lv)
            return p["h"] + sign * d
    return rows[-1]["h"]


def vc_zones(key):
    """the vertical curves (arc intervals) of a strand's profile: chords there at most SP_VC"""
    rows, ramps = PROF[key]["rows"], PROF[key]["ramps"]
    out = []
    for p, q, r in zip(rows, rows[1:], ramps):
        lv = r["max"] / VC
        out.append((p["a1"], p["a1"] + lv))
        out.append((q["a0"] - lv, q["a0"]))
    return out


def level_rows(key):
    return [(r["name"], r["a0"], r["a1"], r["h"]) for r in PROF[key]["rows"]]


def point_at(key, a):
    st = STR[key]
    return G.at_arc(st["pts"], st["arc"], a)


# ------------------------------------------------------------------------------------------------ the junctions
# station of each junction along the middle line (the design's: z5_design.py's KN, RUNG_S, DOCK_S, GARDEN_S)
S_RUNG_N = (KN["N1"] + KN["N2"]) / 2
S_RUNG_S = (KN["S1"] + KN["S2"]) / 2
S_DOCK = KN["N2"] + 165.0
S_GARDEN = KN["S2"] - 160.0
J = {}  # name -> { xz, node name, kind }


def strand_xz_at_station(key, s):
    return point_at(key, arc_at(key, s))[0]


def joint_xz(key, ja, jl):
    """a junction node: the middle of the straight chord between the strand's points at ja - jl and ja + jl"""
    return G.lerp(point_at(key, ja - jl)[0], point_at(key, ja + jl)[0], 0.5)


def lit_arc(key):
    """the joint's arc near AeroEast whose chord middle lies on AeroEast's line z = OZ exactly"""
    a0, a1 = arc_at(key, -40.0), arc_at(key, 40.0)
    for _ in range(80):
        m = (a0 + a1) / 2
        z0 = joint_xz(key, a0, JOINT_L)[1] - OZ
        zm = joint_xz(key, m, JOINT_L)[1] - OZ
        if (z0 > 0) == (zm > 0):
            a0 = m
        else:
            a1 = m
    return (a0 + a1) / 2


JL_RUNG, JL_LAND = JOINT_L + 2, JOINT_L - 8
LIT = {k: lit_arc(k) for k in ("CY", "MG")}
X_MG = joint_xz("MG", LIT["MG"], JOINT_L)[0]
X_CY = joint_xz("CY", LIT["CY"], JOINT_L)[0]
J["FN"] = {"xz": (11674.0, -5670.0), "node": PREFIX + "FN", "what": "the north fork"}
J["FS"] = {"xz": (11674.0, -3418.0), "node": PREFIX + "FS", "what": "the south fork"}
J["XM"] = {"xz": (X_MG, OZ), "node": "C2G9800_576", "what": "Magenta Way x AeroEast (lit; its name and list place kept)"}
J["XC"] = {"xz": (X_CY, OZ), "node": "C2G10250_576", "what": "Cyan Way x AeroEast (lit; its name and list place kept)"}
J["RCN"] = {"xz": joint_xz("CY", arc_at("CY", S_RUNG_N), JL_RUNG), "node": PREFIX + "RCN", "what": "the North Rung and Lab Lane on Cyan Way"}
J["RMN"] = {"xz": joint_xz("MG", arc_at("MG", S_RUNG_N), JL_RUNG), "node": PREFIX + "RMN", "what": "the North Rung and Dock Lane on Magenta Way"}
J["RCS"] = {"xz": joint_xz("CY", arc_at("CY", S_RUNG_S), JL_RUNG), "node": PREFIX + "RCS", "what": "the South Rung and Garden Lane on Cyan Way"}
J["RMS"] = {"xz": joint_xz("MG", arc_at("MG", S_RUNG_S), JL_RUNG), "node": PREFIX + "RMS", "what": "the South Rung and Cape Lane on Magenta Way"}
J["DK"] = {"xz": joint_xz("CY", arc_at("CY", S_DOCK), JL_LAND), "node": PREFIX + "DKL", "what": "Dock Lane's landing on Cyan Way"}
J["GD"] = {"xz": joint_xz("MG", arc_at("MG", S_GARDEN), JL_LAND), "node": PREFIX + "GDL", "what": "Garden Lane's landing on Magenta Way"}
LAB_T = (X_MG - 190.0, OZ)
CAPE_T = (X_CY + 150.0, OZ)
J["LT"] = {"xz": LAB_T, "node": PREFIX + "LABT", "what": "Lab Lane's T on AeroEast"}
J["CT"] = {"xz": CAPE_T, "node": PREFIX + "CAPET", "what": "Cape Lane's T on AeroEast"}
GATE_N0, GATE_S0 = node_xz("C2G9430_m550"), node_xz("C2G9430_1702")
H3, JE = node_xz("C2H3"), node_xz("C2JE")

# the four bridges: the crossing point of the two strands and who is over
BRIDGES = [
    {"id": "DOCK", "name": "DOCK BRIDGE", "s": KN["N2"], "upper": "MG", "lower": "CY"},
    {"id": "LAB", "name": "LAB BRIDGE", "s": KN["N1"], "upper": "CY", "lower": "MG"},
    {"id": "CAPE", "name": "CAPE BRIDGE", "s": KN["S1"], "upper": "MG", "lower": "CY"},
    {"id": "GARDEN", "name": "GARDEN BRIDGE", "s": KN["S2"], "upper": "CY", "lower": "MG"},
]
for b in BRIDGES:
    b["xz"] = strand_xz_at_station("CY", b["s"])


# ------------------------------------------------------------------------------------------------ building a chain
class Chain:
    def __init__(self, name, cls, label, traffic_sets=""):
        self.name, self.cls, self.label = name, cls, label
        self.width = CROSS[cls]
        self.walk = WALKW[cls]
        self.lanes, self.speed, self.lampStep = LANES[cls], SPEED[cls], LAMPS[cls]
        self.pts = []     # (x, y, z)
        self.nodes = []
        self.widths = None
        self.trim0 = None
        self.trim1 = None
        self.lowStart = False
        self.stop0 = False
        self.stop1 = False
        self.junctions = []   # { i, half } (40_roads: no paint, no lamp, a stop line each way)
        self.noPaint = []     # studs along
        self.lampGaps = []
        self.traffic_sets = traffic_sets
        self.netOneLane = 0
        self.through = {}     # node -> True where this chain runs through a junction
        self.walk_end_clear = None   # (studs from its last node where its sidewalks stop)

    def add(self, name, xz, y):
        if self.pts:
            px, py, pz = self.pts[-1]
            assert math.hypot(xz[0] - px, xz[1] - pz) > 1.0, "%s: two points %.2f apart at %s" % (self.name, math.hypot(xz[0] - px, xz[1] - pz), name)
        self.pts.append((round(xz[0], 2), round(y, 2), round(xz[1], 2)))
        self.nodes.append(name)

    def flat(self):
        return [(p[0], p[2]) for p in self.pts]


def strand_nodes(key, a_from, a_to, joints, prefix):
    """node places along a strand between two arcs (either direction): every level stretch's ends, every vertical
    curve's ends, the junction stretches (joints: arc -> (name, half length): the node at the strand point, its two
    neighbours on the strand's tangent there, so the node sits in the middle of a straight chord), filled at SP_VC on
    vertical curves and SP_GRADE elsewhere. Returns [(name, (x, z), arc)] in travel order."""
    lo, hi = min(a_from, a_to), max(a_from, a_to)
    brk = {lo, hi}
    for _, a0, a1, _ in level_rows(key):
        for a in (a0, a1):
            if lo < a < hi:
                brk.add(a)
    zones = vc_zones(key)
    for a0, a1 in zones:
        for a in (a0, a1):
            if lo < a < hi:
                brk.add(a)
    jstr = []
    for ja, (jn, jl) in joints.items():
        jstr.append((ja - jl, ja + jl, ja, jn, jl))
        brk = {a for a in brk if not (ja - jl - 13 < a < ja + jl + 13)}
        for a in (ja - jl - 12, ja + jl + 12):   # a short arc chord each side: the joint turns 6 degrees or less
            if lo + 6 < a < hi - 6:
                brk.add(a)
    pts = []   # (arc, name or None, fixed xz or None)
    for (a0, a1, ja, jn, jl) in jstr:
        # the junction node in the middle of the straight chord between the strand's points at ja -+ jl
        if ja > lo + 1e-6:
            pts.append((ja - jl, None, None))
        pts.append((ja, jn, joint_xz(key, ja, jl)))
        if ja < hi - 1e-6:
            pts.append((ja + jl, None, None))
    for a in sorted(brk):
        if any(a0 - 1 < a < a1 + 1 for (a0, a1, *_r) in jstr):
            continue
        pts.append((a, None, None))
    pts.sort(key=lambda r: r[0])
    # fill the gaps (no fill inside a junction stretch; none on a bridge's level row either: phase 2, the planner's
    # slowing room: a lane needs 42 studs and more to have a middle it can slow, so each bridge row (100 long, where the
    # strand turns from one bow into the other and is nearly straight) is ONE straight chord: the bridge's own span)
    bridge_rows = [(a0, a1) for (nm_, a0, a1, _h) in level_rows(key) if nm_ in BRIDGE_ROWS]
    out = [pts[0]]
    for p, q in zip(pts, pts[1:]):
        inj = any((abs(p[0] - r[0]) < 1e-6 and abs(q[0] - r[2]) < 1e-6) or (abs(p[0] - r[2]) < 1e-6 and abs(q[0] - r[1]) < 1e-6) for r in jstr)
        if not inj:
            gap = q[0] - p[0]
            mid = (p[0] + q[0]) / 2
            sp = SP_VC if any(z0 - 1e-6 <= mid <= z1 + 1e-6 for z0, z1 in zones) else SP_GRADE
            n = max(1, math.ceil(gap / sp - 1e-9))
            if any(abs(p[0] - a0) < 1e-6 and abs(q[0] - a1) < 1e-6 for a0, a1 in bridge_rows):
                n = 1
            for k in range(1, n):
                out.append((p[0] + gap * k / n, None, None))
        out.append(q)
    res = []
    for a, nm, xz in out:
        if xz is None:
            xz = point_at(key, a)[0]
        res.append([nm, xz, a])
    if a_from > a_to:
        res.reverse()
    k = 0
    for r in res:
        if r[0] is None:
            k += 1
            r[0] = "%s%03d" % (prefix, k)
    # drop points nearer than 6 to a neighbour (a vertical curve's end beside a level stretch's end)
    clean = [res[0]]
    for r in res[1:]:
        if G.dist(r[1], clean[-1][1]) < 6.0:
            if r[0].startswith(PREFIX) and not clean[-1][0].startswith(prefix):
                clean[-1] = r
            elif clean[-1][0].startswith(prefix) and not r[0].startswith(prefix) and len(clean) > 1:
                clean[-1] = r
            continue
        clean.append(r)
    return clean


CHAINS = []
CH = {}


def new_chain(name, cls, label, sets):
    c = Chain(name, cls, label, sets)
    CHAINS.append(c)
    CH[name] = c
    return c


A_ZERO = {k: arc_at(k, 0.0) for k in ("CY", "MG")}
A_END = {k: STR[k]["arc"][-1] for k in ("CY", "MG")}   # (the strands run from the south fork to the north fork)


def boulevard(name, key, label, sets, a_from, a_to, joints, prefix, gate=None):
    """a boulevard half: optional gate (the Outer Avenue's first stretch from its standing junction to the fork), then
    the strand from a_from to a_to"""
    c = new_chain(name, "blvd", label, sets)
    if gate:
        # (phase 2: the gate is ONE chord from the standing junction to the fork, as wide as the boulevard: the planner
        # needs its two traffic lanes each way there in set A, and one long lane gives it slowing room)
        j0, fork = gate
        n0 = "C2G9430_m550" if j0 == GATE_N0 else "C2G9430_1702"
        c.add(n0, j0, 0.0)
    for nm, xz, a in strand_nodes(key, a_from, a_to, joints, prefix):
        c.add(nm, xz, height_at(key, a))
    return c


# THE STRANDS' JOINTS: the junction nodes in the middle of straight chords
JN_CY_N = {arc_at("CY", S_RUNG_N): (J["RCN"]["node"], JL_RUNG), arc_at("CY", S_DOCK): (J["DK"]["node"], JL_LAND), LIT["CY"]: (J["XC"]["node"], JOINT_L)}
JN_CY_S = {arc_at("CY", S_RUNG_S): (J["RCS"]["node"], JL_RUNG), LIT["CY"]: (J["XC"]["node"], JOINT_L)}
JN_MG_N = {arc_at("MG", S_RUNG_N): (J["RMN"]["node"], JL_RUNG), LIT["MG"]: (J["XM"]["node"], JOINT_L)}
JN_MG_S = {arc_at("MG", S_RUNG_S): (J["RMS"]["node"], JL_RUNG), arc_at("MG", S_GARDEN): (J["GD"]["node"], JL_LAND), LIT["MG"]: (J["XM"]["node"], JOINT_L)}


def split_half(joints, a_lo, a_hi):
    return {a: v for a, v in joints.items() if a_lo - 1e-6 <= a <= a_hi + 1e-6}


# Cyan Way: north half from the Outer Avenue's standing junction C2G9430_m550 by the north fork down to AeroEast; south
# half from C2G9430_1702 by the south fork up to AeroEast. They meet end to end at C2G10250_576 (a straight chord).
CYN = boulevard("HelixCyanN", "CY", "Cyan Way", "AB", A_END["CY"], LIT["CY"], JN_CY_N, PREFIX + "CN", gate=(GATE_N0, J["FN"]["xz"]))
CYS = boulevard("HelixCyanS", "CY", "Cyan Way", "AB", 0.0, LIT["CY"], JN_CY_S, PREFIX + "CS", gate=(GATE_S0, J["FS"]["xz"]))
# Magenta Way: from each fork (it gives way there) to AeroEast, meeting end to end at C2G9800_576
MGN = boulevard("HelixMagentaN", "MG", "Magenta Way", "A", A_END["MG"], LIT["MG"], JN_MG_N, PREFIX + "MN")
MGS = boulevard("HelixMagentaS", "MG", "Magenta Way", "A", 0.0, LIT["MG"], JN_MG_S, PREFIX + "MS")
# the forks are the strands' end points: name them
GATE_CHORDS = 1   # (Cyan's chords before its fork: the gate)
for c, fk in ((CYN, "FN"), (CYS, "FS"), (MGN, "FN"), (MGS, "FS")):
    i = GATE_CHORDS if c in (CYN, CYS) else 0
    assert G.dist((c.pts[i][0], c.pts[i][2]), J[fk]["xz"]) < 0.5, (c.name, c.pts[i], J[fk]["xz"])
    c.nodes[i] = J[fk]["node"]
    c.pts[i] = (J[fk]["xz"][0], 0.0, J[fk]["xz"][1])

# Cyan Way leaves each fork on one long chord (the level stretch: the avenue and Cyan Way read as one line in the
# road data, 24 degrees or less between them): drop Cyan's nodes inside the fork's level stretch
for c in (CYN, CYS):
    fk = c.pts[GATE_CHORDS]
    keep = []
    for i, (p, n) in enumerate(zip(c.pts, c.nodes)):
        if i > GATE_CHORDS and math.hypot(p[0] - fk[0], p[2] - fk[2]) < 58.0:
            continue
        keep.append((p, n))
    c.pts = [k[0] for k in keep]
    c.nodes = [k[1] for k in keep]
# Cyan's gate (phase 2: as wide as the boulevard, 52, not the avenue's 40: the AI cars' outer lane runs 19.5 off the
# middle, which a 40 deck cannot hold); in set A the boulevards' strands carry ONE traffic lane each way (their outer
# lane) and the gate two, so the forks balance (two lanes in from the gate, one on to each boulevard: no car has to
# turn back at a fork). The chain is written XC -> fork -> gate (out_json) so the strand's edges come first: city2's
# netOneLane marks a chain's FIRST edges.
for c in (CYN, CYS):
    c.widths = None
    c.junctions.append({"i": 1, "half": 28})   # the standing crossing (OuterN's own mark there was j = 28)
    c.through[c.nodes[0]] = True
    c.through[c.nodes[GATE_CHORDS]] = True
REVERSED = {"HelixCyanN", "HelixCyanS"}   # (written in the other direction: see out_json)
for c in (MGN, MGS):
    c.lowStart = True
    c.stop0 = True

# AeroEast: the same line and level, in four pieces (it gives way to both boulevards at the two lit crossings: each
# piece starts there, tucked under the boulevard's deck); the piece between the crossings meets end to end at THE RING
RING_X = (X_MG + X_CY) / 2
# (phase 2: AeroEast is straight and level, so its pieces are long chords between its junctions, and its last edges
# into Shore Drive (C2H3) and the beltway (C2JE) are today's own, 140 and 150: the planner's turn records reach 16
# studs past a node plus the junction's pull-back, and with nodes every 40 the last one stood inside the beltway's
# lanes (a beltway tour blocked at it in every seed) and no lane between the crossings had a middle to slow)
AEW = new_chain("HelixAeroW", "aero", "Aero East", "ABC")
for nm, x in ((J["XM"]["node"], X_MG), (J["LT"]["node"], LAB_T[0]), (PREFIX + "AW01", 11708.0), ("C2H3", H3[0])):
    AEW.add(nm, (x, OZ), 0.0)
AEW.lowStart, AEW.stop0 = True, True
AEW.trim1, AEW.stop1 = 18.0, True       # (AeroEast's own: Shore Drive's half width, a stop line)
AEW.walk_end_clear = AEW.trim1 + 8.0    # (its sidewalks stop clear of C2H3's light poles)
AEW.through[J["LT"]["node"]] = True

AEC1 = new_chain("HelixAeroC1", "aero", "Aero East", "ABC")
AEC2 = new_chain("HelixAeroC2", "aero", "Aero East", "ABC")
for c, x0 in ((AEC1, X_MG), (AEC2, X_CY)):
    c.add(J["XM"]["node"] if c is AEC1 else J["XC"]["node"], (x0, OZ), 0.0)
    c.add(PREFIX + "RINGM", (RING_X, OZ), 0.0)
    c.lowStart, c.stop0 = True, True

AEE = new_chain("HelixAeroE", "aero", "Aero East", "ABC")
for nm, x in ((J["XC"]["node"], X_CY), (J["CT"]["node"], CAPE_T[0]), (PREFIX + "AE01", 12748.0), ("C2JE", JE[0])):
    AEE.add(nm, (x, OZ), 0.0)
AEE.lowStart, AEE.stop0 = True, True
AEE.trim1, AEE.stop1 = 33.0, True       # (AeroEast's own: the beltway's half width, a stop line)
AEE.walk_end_clear = AEE.trim1 + 8.0    # (its sidewalks stop clear of the beltway's barrier ends and the stop sign)
AEE.through[J["CT"]["node"]] = True

# the boulevards' junction marks where the other roads give way to them
for c in (CYN, CYS, MGN, MGS):
    for jn in (J["RCN"]["node"], J["RMN"]["node"], J["RCS"]["node"], J["RMS"]["node"], J["DK"]["node"], J["GD"]["node"]):
        if jn in c.nodes:
            c.through[jn] = True
for c, jn in ((CYN, J["XC"]["node"]), (CYS, J["XC"]["node"]), (MGN, J["XM"]["node"]), (MGS, J["XM"]["node"])):
    c.junctions.append({"i": len(c.nodes), "half": 28})   # (the lit crossing at its end: a stop line on its own approach)


def straight(name, cls, label, a, b, nodes_ab, prefix, y0, y1, low=True, stop=True):
    """a straight chain from a (its start: it gives way there) to b"""
    c = new_chain(name, cls, label, "")
    L = G.dist(a, b)
    # (phase 2: chords of 27 and more, so the start's tuck (24.7) never swallows the first chord's far point: 40_roads
    # drops a point its trim passes, and the sidewalks and the ground are worked out on the chords as written)
    n = max(1, math.floor(L / SP_RUNG))
    for k in range(n + 1):
        f = k / n
        nm = nodes_ab[0] if k == 0 else (nodes_ab[1] if k == n else "%s%02d" % (prefix, k))
        c.add(nm, G.lerp(a, b, f), y0 + (y1 - y0) * f)
    c.lowStart, c.stop0 = low, stop
    return c


# the rungs: straight across their lens at +3, in two halves from either boulevard to the rung's middle
def rung(tag, label, ja, jb):
    a, b = J[ja]["xz"], J[jb]["xz"]
    m = G.lerp(a, b, 0.5)
    mid = PREFIX + "R%sM" % tag
    ca = straight("HelixRung%sa" % tag, "rung", label, a, m, (J[ja]["node"], mid), PREFIX + "R%sA" % tag, RUNG_H, RUNG_H)
    cb = straight("HelixRung%sb" % tag, "rung", label, b, m, (J[jb]["node"], mid), PREFIX + "R%sB" % tag, RUNG_H, RUNG_H)
    return ca, cb


RNa, RNb = rung("N", "North Rung", "RCN", "RMN")
RSa, RSb = rung("S", "South Rung", "RCS", "RMS")


# the lanes: round arcs (the design's: z5_design.py LANE_DEF) in two halves meeting in the middle of a straight chord
def lane(tag, label, ja, jb, bow, ha, hb):
    a, b = J[ja]["xz"], J[jb]["xz"]
    dense, r = G.arc3(a, bow, b, 256)
    arcs = G.polyline_arcs(dense)
    L = arcs[-1]
    # each end's first chord straight along the arc's chord direction for 50 (it leaves its junction square on)
    first = 50.0
    n_mid = max(2, math.ceil((L - 2 * first) / SP_LANE))
    places = [0.0, first] + [first + (L - 2 * first) * k / n_mid for k in range(1, n_mid)] + [L - first, L]
    pts = [G.at_arc(dense, arcs, a_)[0] for a_ in places]
    # the joint: the middle of the chord nearest the lane's middle
    mid_i = min(range(len(pts) - 1), key=lambda i: abs((places[i] + places[i + 1]) / 2 - L / 2))
    mp = G.lerp(pts[mid_i], pts[mid_i + 1], 0.5)
    hts = []
    for a_ in places:
        # level at both ends for the junction stretch (40), a straight grade between
        f = min(1.0, max(0.0, (a_ - 40.0) / max(1.0, L - 80.0)))
        hts.append(ha + (hb - ha) * f)
    hm = ha + (hb - ha) * min(1.0, max(0.0, ((places[mid_i] + places[mid_i + 1]) / 2 - 40.0) / max(1.0, L - 80.0)))
    mid = PREFIX + "L%sM" % tag
    ca = new_chain("HelixLane%sa" % tag, "lane", label, "")
    ca.add(J[ja]["node"], pts[0], hts[0])
    for k in range(1, mid_i + 1):
        ca.add("%sL%sA%02d" % (PREFIX, tag, k), pts[k], hts[k])
    ca.add(mid, mp, hm)
    cb = new_chain("HelixLane%sb" % tag, "lane", label, "")
    cb.add(J[jb]["node"], pts[-1], hts[-1])
    for k in range(len(pts) - 2, mid_i, -1):
        cb.add("%sL%sB%02d" % (PREFIX, tag, len(pts) - 1 - k), pts[k], hts[k])
    cb.add(mid, mp, hm)
    for c in (ca, cb):
        c.lowStart, c.stop0 = True, True
    return ca, cb, r, L


LANEDEF = D["LANES"]
DOCK_H = [r for r in PROF["CY"]["rows"] if r["name"] == "Dock Lane"][0]["h"]
GARDEN_H = [r for r in PROF["MG"]["rows"] if r["name"] == "Garden Lane"][0]["h"]
LAB = lane("Lab", "Lab Lane", "LT", "RCN", tuple(LANEDEF["Lab Lane"]["bow"]), 0.0, RUNG_H)
CAPE = lane("Cape", "Cape Lane", "CT", "RMS", tuple(LANEDEF["Cape Lane"]["bow"]), 0.0, RUNG_H)
DOCK = lane("Dock", "Dock Lane", "RMN", "DK", tuple(LANEDEF["Dock Lane"]["bow"]), RUNG_H, DOCK_H)
GARDEN = lane("Garden", "Garden Lane", "RCS", "GD", tuple(LANEDEF["Garden Lane"]["bow"]), RUNG_H, GARDEN_H)

# the junction nodes' heights are their through road's (every road level across a junction)
JH = {}
for c in CHAINS:
    for n, p in zip(c.nodes, c.pts):
        if c.through.get(n) or n in ("C2G9800_576", "C2G10250_576"):
            JH[n] = p[1]
for c in CHAINS:
    for i, n in enumerate(c.nodes):
        if n in JH and abs(c.pts[i][1] - JH[n]) > 1e-6:
            assert abs(c.pts[i][1] - JH[n]) < 0.6, (c.name, n, c.pts[i][1], JH[n])
            c.pts[i] = (c.pts[i][0], JH[n], c.pts[i][2])


# ================================================================================================ THE DECKS AS LAID
def laid_flat(c):
    """the chain's flat points after its trims (40_roads moves pts[1] by trim0 and pts[n] by trim1 along the chord)"""
    f = list(c.flat())
    if c.trim0:
        f[0] = G.add(f[0], G.mul(G.unit(G.sub(f[1], f[0])), c.trim0))
    if c.trim1:
        f[-1] = G.add(f[-1], G.mul(G.unit(G.sub(f[-2], f[-1])), c.trim1))
    return f


def laid_y(c):
    """node heights after the trims (40_roads moves the trimmed point along the 3D chord)"""
    ys = [p[1] for p in c.pts]
    f = c.flat()
    if c.trim0:
        L = G.dist(f[0], f[1])
        ys[0] = ys[0] + (ys[1] - ys[0]) * c.trim0 / L
    if c.trim1:
        L = G.dist(f[-1], f[-2])
        ys[-1] = ys[-1] + (ys[-2] - ys[-1]) * c.trim1 / L
    return ys


def widths_of(c):
    return c.widths or [c.width] * len(c.pts)


def deck_quads(c, extra=0.0):
    """per chord: the deck's outline (40_roads' sections), +extra each side; with the chord's two heights"""
    f = laid_flat(c)
    secs = G.sections(f)
    ws = widths_of(c)
    ys = laid_y(c)
    out = []
    for i in range(len(f) - 1):
        h1, h2 = ws[i] / 2 + extra, ws[i + 1] / 2 + extra
        q = [G.sec_point(secs[i], -h1), G.sec_point(secs[i], h1), G.sec_point(secs[i + 1], h2), G.sec_point(secs[i + 1], -h2)]
        out.append({"q": q, "y0": ys[i], "y1": ys[i + 1], "chain": c.name, "i": i, "a": f[i], "b": f[i + 1]})
    return out


def arcs_laid(c):
    return G.polyline_arcs(laid_flat(c))


# ------------------------------------------------------------------------------------------------ the tucks
def through_at(node):
    """the chains a give-way road tucks under at `node`: the one that runs through it, or (at an end-to-end joint)
    both halves that meet there"""
    out = [c for c in CHAINS if c.through.get(node)]
    if node in (J["XM"]["node"], J["XC"]["node"]):
        out = [c for c in CHAINS if c.cls == "blvd" and c.nodes[-1] == node]
    return out


def tuck(c):
    """the longest trim0 that keeps the chain's start face TUCK or more inside the deck it gives way to"""
    j0 = c.nodes[0]
    T = through_at(j0)
    assert T, "%s: nothing to tuck under at %s" % (c.name, j0)
    p0 = c.flat()[0]
    quads = [q for t in T for q in deck_quads(t) if min(G.dist(p0, q["a"]), G.dist(p0, q["b"])) < 120]
    d = G.unit(G.sub(c.flat()[1], p0))
    r = G.right_of(d)
    hw = widths_of(c)[0] / 2
    n = int(2 * hw) + 1

    def ok(t):
        for k in range(n + 1):
            s = -hw + 2 * hw * k / n
            p = G.add(G.add(p0, G.mul(d, t)), G.mul(r, s))
            for q in (p, G.add(p, G.mul(d, TUCK))):
                if not any(G.inside(qq["q"], q) for qq in quads):
                    return False
        return True
    t = 0.0
    if not ok(0.0):
        return None
    while ok(t + 0.05) and t < 80:
        t += 0.05
    return round(t, 2)


TUCKS = {}
for c in CHAINS:
    if c.lowStart:
        t = tuck(c)
        assert t is not None, "%s: its start face does not fit under the deck it gives way to" % c.name
        c.trim0 = t
        TUCKS[c.name] = t
# (40_roads drops a point a trim passes (its first / last chord shorter than the trim + 0.5): none may here, every
# sidewalk, ground and wall here is worked out on the chords as written)
for c in CHAINS:
    f = c.flat()
    if c.trim0:
        assert G.dist(f[0], f[1]) >= c.trim0 + 0.5, "%s: its trim0 %.2f swallows its first chord (%.2f)" % (c.name, c.trim0, G.dist(f[0], f[1]))
    if c.trim1:
        assert G.dist(f[-1], f[-2]) >= c.trim1 + 0.5, "%s: its trim1 %.2f swallows its last chord (%.2f)" % (c.name, c.trim1, G.dist(f[-1], f[-2]))


# ------------------------------------------------------------------------------------------------ the junction marks
def mark_through(c):
    """no paint and no lamp in the box of every junction this chain runs through (no stop line: the others give way)"""
    arcs = arcs_laid(c)
    f = c.flat()
    for i, n in enumerate(c.nodes):
        if not c.through.get(n) or i == 0:
            continue
        sides = [s for s in CHAINS if s is not c and s.nodes[0] == n]
        h = 0.0
        for s in sides:
            ds = G.unit(G.sub(s.flat()[1], s.flat()[0]))
            dc = G.unit(G.sub(f[min(i + 1, len(f) - 1)], f[max(i - 1, 0)]))
            sn = abs(G.cross(dc, ds))
            h = max(h, widths_of(s)[0] / 2 / max(0.3, sn) + 2.0)
        if h <= 0:
            continue
        at = arcs[i]
        c.noPaint.append([round(at - h - 1.5, 2), round(at + h + 1.5, 2)])
        c.lampGaps.append([round(at - h - 16, 2), round(at + h + 16, 2)])


for c in CHAINS:
    mark_through(c)


# ================================================================================================ THE BRIDGES
def chain_cross(a, b, near):
    """where the centre lines of chains a and b cross (flat) nearest `near`, with each one's arc there (laid arcs)"""
    fa, fb = laid_flat(a), laid_flat(b)
    aa, ab = G.polyline_arcs(fa), G.polyline_arcs(fb)
    found = []
    for i in range(len(fa) - 1):
        for k in range(len(fb) - 1):
            p, r = fa[i], G.sub(fa[i + 1], fa[i])
            q, s = fb[k], G.sub(fb[k + 1], fb[k])
            den = G.cross(r, s)
            if abs(den) < 1e-9:
                continue
            t = G.cross(G.sub(q, p), s) / den
            u = G.cross(G.sub(q, p), r) / den
            if 0 <= t <= 1 and 0 <= u <= 1:
                x = G.add(p, G.mul(r, t))
                found.append((G.dist(x, near), x, aa[i] + t * G.norm(r), ab[k] + u * G.norm(s), G.unit(r), G.unit(s)))
    if not found:
        return None
    found.sort(key=lambda f: f[0])
    return found[0][1:]


def y_at_arc(c, a):
    f = laid_flat(c)
    arcs = G.polyline_arcs(f)
    ys = laid_y(c)
    for i in range(1, len(arcs)):
        if a <= arcs[i] or i == len(arcs) - 1:
            t = (a - arcs[i - 1]) / max(1e-9, arcs[i] - arcs[i - 1])
            return ys[i - 1] + (ys[i] - ys[i - 1]) * max(0.0, min(1.0, t))


HALF = {}
for b in BRIDGES:
    pairs = {"DOCK": (MGN, CYN), "LAB": (CYN, MGN), "CAPE": (MGS, CYS), "GARDEN": (CYS, MGS)}
    up_c, lo_c = pairs[b["id"]]
    r = chain_cross(up_c, lo_c, b["xz"])
    assert r, b["id"]
    x, au, al, du, dl = r
    ang = math.degrees(math.acos(min(1.0, abs(G.dot(du, dl)))))
    b.update({"upper_chain": up_c.name, "lower_chain": lo_c.name, "x": x, "a_up": au, "a_lo": al, "angle": ang,
              "y_up": y_at_arc(up_c, au), "y_lo": y_at_arc(lo_c, al)})
    sn = math.sin(math.radians(ang))
    tn = math.tan(math.radians(ang))
    b["span"] = (W_BLVD / 2 + WALKW["blvd"]) / sn           # half the upper deck's span along it over the lower corridor
    b["zone"] = b["span"] + (W_BLVD / 2 + WALKW["blvd"]) / tn + 12   # (along the upper road: where its walks are bridge walks)
    b["clear"] = (b["y_up"] + TOP - 2.0) - (b["y_lo"] + TOP)
    # no lamp of the lower road under the upper road's corridor (both sides), none of the upper road over the span's ends
    lo_arcs = arcs_laid(lo_c)
    g = (W_BLVD / 2 + WALKW["blvd"]) / sn + (W_BLVD / 2 + WALKW["blvd"]) / tn + 20
    lo_c.lampGaps.append([round(al - g, 2), round(al + g, 2)])


# ================================================================================================ THE SIDEWALKS
def corridor_quads(c, with_walk=True):
    extra = WALKW[c.cls] if with_walk else 0.0
    out = []
    gate = c in (CYN, CYS)
    for q in deck_quads(c, extra):
        if gate and q["i"] < GATE_CHORDS:
            q = dict(q)
            q["q"] = deck_quads(c)[q["i"]]["q"]   # (the gate has no sidewalks, as today)
        out.append(q)
    return out


ALL_DECKS = [q for c in CHAINS for q in deck_quads(c)]


def qy(q, p):
    """a quad's height at p (its node heights along its chord)"""
    d = G.sub(q["b"], q["a"])
    L2 = G.dot(d, d)
    t = 0.0 if L2 <= 0 else max(0.0, min(1.0, G.dot(G.sub(p, q["a"]), d) / L2))
    return q["y0"] + (q["y1"] - q["y0"]) * t


def bbox(poly):
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    return min(xs), max(xs), min(zs), max(zs)


def bb_overlap(a, b, m=0.0):
    return not (a[1] + m < b[0] or b[1] + m < a[0] or a[3] + m < b[2] or b[3] + m < a[2])


def bridge_of(c, a):
    """the bridge whose span carries chain c at arc a (as the upper road), else None"""
    for b in BRIDGES:
        if b["upper_chain"] == c.name and abs(a - b["a_up"]) <= b["zone"]:
            return b
    return None


WALKS = []        # { poly = [(x, z)], hs = [top], thick, chain, side }
WALK_DROPS = 0
for c in CHAINS:
    f = laid_flat(c)
    secs = G.sections(f)
    ws = widths_of(c)
    ys = laid_y(c)
    arcs = G.polyline_arcs(f)
    wk = WALKW[c.cls]
    start_node = c.nodes[0]
    T = through_at(start_node) if c.lowStart else []
    tq = [q for t in T for q in corridor_quads(t)]
    for i in range(len(f) - 1):
        if c in (CYN, CYS) and i < GATE_CHORDS:
            continue   # (the gate: no sidewalk, as today)
        for side in (1, -1):
            k0 = G.sec_point(secs[i], side * ws[i] / 2)
            k1 = G.sec_point(secs[i + 1], side * ws[i + 1] / 2)
            l1 = G.sec_point(secs[i + 1], side * (ws[i + 1] / 2 + wk))
            l0 = G.sec_point(secs[i], side * (ws[i] / 2 + wk))
            poly = [k0, k1, l1, l0]
            pieces = [poly]
            y0, y1 = ys[i] + TOP + WALK_RISE, ys[i + 1] + TOP + WALK_RISE
            ym = (y0 + y1) / 2
            bb = bbox(poly)
            # (1) off every other chain's deck at about the same height
            for q in ALL_DECKS:
                if q["chain"] == c.name:
                    continue
                if not bb_overlap(bb, bbox(q["q"]), 1):
                    continue
                if abs((q["y0"] + q["y1"]) / 2 + TOP - (ym - WALK_RISE)) > 4:
                    continue
                nxt = []
                for pc in pieces:
                    if G.convex_overlap_area(pc, q["q"]) > 1e-4:
                        nxt.extend(G.convex_minus(pc, q["q"]))
                    else:
                        nxt.append(pc)
                pieces = nxt
            # (2) a give-way road's sidewalks start where the road it meets ends (its deck and sidewalks)
            if tq and arcs[i] < 120:
                for q in tq:
                    if not bb_overlap(bb, bbox(q["q"]), 1):
                        continue
                    nxt = []
                    for pc in pieces:
                        if G.convex_overlap_area(pc, q["q"]) > 1e-4:
                            nxt.extend(G.convex_minus(pc, q["q"]))
                        else:
                            nxt.append(pc)
                    pieces = nxt
            # (3) AeroEast's two ends at City 2's junctions (C2H3 on Shore Drive, C2JE on the beltway): the sidewalks stop 8
            # short of the deck's end, clear of the standing light poles (their bases 21.5 from C2H3), the beltway's
            # barrier ends (35 from C2JE) and AeroEast's stop sign there (37): phase 2, z5_overlap.py found them
            if c.walk_end_clear and i == len(f) - 2:
                endn = (c.pts[-1][0], c.pts[-1][2])
                dirn = G.unit(G.sub(f[i], endn))
                a_ = G.add(endn, G.mul(dirn, c.walk_end_clear))
                pieces = [q for q in (G.clip_half(pc, a_, dirn, True) for pc in pieces) if len(q) >= 3]
            br = bridge_of(c, (arcs[i] + arcs[i + 1]) / 2)
            thick = 2.4 if br else WALK_T
            d = G.sub(f[i + 1], f[i])
            L2 = G.dot(d, d)
            for pc in pieces:
                if abs(G.poly_area(pc)) < 0.5:
                    WALK_DROPS += 1
                    continue
                hs = []
                for p in pc:
                    t = max(0.0, min(1.0, G.dot(G.sub(p, f[i]), d) / L2))
                    hs.append(round(y0 + (y1 - y0) * t, 3))
                WALKS.append({"poly": [(round(p[0], 3), round(p[1], 3)) for p in pc], "hs": hs, "thick": thick, "chain": c.name,
                              "i": i, "side": side, "whole": len(pieces) == 1 and pc is poly, "bridge": br["id"] if br else None})

# THE PARAPETS: on the upper road's sidewalks' outer edges along each bridge's zone
PARAPETS = []
for b in BRIDGES:
    c = CH[b["upper_chain"]]
    f = laid_flat(c)
    secs = G.sections(f)
    ws = widths_of(c)
    ys = laid_y(c)
    arcs = G.polyline_arcs(f)
    for i in range(len(f) - 1):
        a0, a1 = arcs[i], arcs[i + 1]
        lo, hi = max(a0, b["a_up"] - b["zone"]), min(a1, b["a_up"] + b["zone"])
        if hi - lo < 1:
            continue
        for side in (1, -1):
            e0 = G.sec_point(secs[i], side * (ws[i] / 2 + WALKW["blvd"] - 0.6))
            e1 = G.sec_point(secs[i + 1], side * (ws[i + 1] / 2 + WALKW["blvd"] - 0.6))
            t0, t1 = (lo - a0) / (a1 - a0), (hi - a0) / (a1 - a0)
            pa, pb = G.lerp(e0, e1, t0), G.lerp(e0, e1, t1)
            ya = ys[i] + (ys[i + 1] - ys[i]) * t0 + TOP + WALK_RISE
            yb = ys[i] + (ys[i + 1] - ys[i]) * t1 + TOP + WALK_RISE
            PARAPETS.append({"a": pa, "b": pb, "ya": ya, "yb": yb, "bridge": b["id"]})


# ================================================================================================ THE GROUND (a raster)
import numpy as np   # noqa: E402

OUTLINE = [tuple(p) for p in D["OUTLINE"]]
BELT = [tuple(p) for p in D["BELT"]]
BELT_KEEP = 60.0          # the beltway's centre line: no ground written within this
GX0, GX1 = 4 * math.floor(min(p[0] for p in OUTLINE) / 4) - 8, 4 * math.ceil(max(p[0] for p in OUTLINE) / 4) + 8
GZ0, GZ1 = 4 * math.floor(min(p[1] for p in OUTLINE) / 4) - 8, 4 * math.ceil(max(p[1] for p in OUTLINE) / 4) + 8
NX, NZ = (GX1 - GX0) // 4, (GZ1 - GZ0) // 4
CXS = GX0 + 4 * np.arange(NX) + 2.0
CZS = GZ0 + 4 * np.arange(NZ) + 2.0
XX, ZZ = np.meshgrid(CXS, CZS)          # [k (z), i (x)]


def mask_of():
    m = np.zeros((NZ, NX), dtype=bool)
    poly = np.array(OUTLINE)
    # point in polygon (even-odd), vectorised over the raster
    inside_ = np.zeros((NZ, NX), dtype=bool)
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        cond = ((z1 > ZZ) != (z2 > ZZ))
        xi = x1 + (x2 - x1) * (ZZ - z1) / np.where(z2 - z1 == 0, 1e-12, z2 - z1)
        inside_ ^= cond & (XX < xi)
    m = inside_
    # off the beltway
    dmin = np.full((NZ, NX), 1e9)
    for a, b in zip(BELT, BELT[1:]):
        dmin = np.minimum(dmin, seg_dist_np(a, b)[0])
    return m & (dmin > BELT_KEEP)


def seg_dist_np(a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = np.clip(((XX - ax) * dx + (ZZ - az) * dz) / (L2 if L2 > 0 else 1e-12), 0.0, 1.0)
    px, pz = ax + dx * t, az + dz * t
    return np.hypot(XX - px, ZZ - pz), t


MASK = mask_of()


def window(a, b, reach):
    """the raster window (k0, k1, i0, i1) round a segment"""
    x0, x1 = min(a[0], b[0]) - reach, max(a[0], b[0]) + reach
    z0, z1 = min(a[1], b[1]) - reach, max(a[1], b[1]) + reach
    i0, i1 = max(0, int((x0 - GX0) // 4)), min(NX, int((x1 - GX0) // 4) + 2)
    k0, k1 = max(0, int((z0 - GZ0) // 4)), min(NZ, int((z1 - GZ0) // 4) + 2)
    return k0, k1, i0, i1


def road_layers():
    """per column: the lowest fixed ground of any corridor over it (deck bed, sidewalk, margin), the cut cones (min) and
    the fill cones (max) of every corridor, and which chain gave the fixed value"""
    fixed = np.full((NZ, NX), np.inf)
    fixed_ch = np.full((NZ, NX), -1, dtype=int)
    deck = np.zeros((NZ, NX), dtype=bool)
    cut = np.full((NZ, NX), np.inf)
    fill = np.full((NZ, NX), -np.inf)
    for ci, c in enumerate(CHAINS):
        f = laid_flat(c)
        ys = laid_y(c)
        ws = widths_of(c)
        gate = c in (CYN, CYS)
        for i in range(len(f) - 1):
            a, b = f[i], f[i + 1]
            wk = 0.0 if (gate and i < GATE_CHORDS) else WALKW[c.cls]
            reach = max(ws[i], ws[i + 1]) / 2 + wk + MARGIN + 40
            k0, k1, i0, i1 = window(a, b, reach)
            if k0 >= k1 or i0 >= i1:
                continue
            X, Z = XX[k0:k1, i0:i1], ZZ[k0:k1, i0:i1]
            dx, dz = b[0] - a[0], b[1] - a[1]
            L2 = dx * dx + dz * dz
            t = np.clip(((X - a[0]) * dx + (Z - a[1]) * dz) / L2, 0.0, 1.0)
            d = np.hypot(X - (a[0] + dx * t), Z - (a[1] + dz * t))
            y = ys[i] + (ys[i + 1] - ys[i]) * t
            hd = ws[i] / 2 + (ws[i + 1] - ws[i]) / 2 * t
            hw = hd + wk
            fv = np.where(d <= hd, y + BED, np.where(d <= hw + MARGIN, y + WALK_GROUND, np.inf))
            sub_f = fixed[k0:k1, i0:i1]
            better = fv < sub_f
            sub_f[better] = fv[better]
            fixed_ch[k0:k1, i0:i1][better] = ci
            deck[k0:k1, i0:i1] |= d <= hd
            beyond = np.maximum(0.0, d - hw - MARGIN)
            g0 = y + WALK_GROUND
            if ys[i] + WALK_GROUND < BASE - 0.05 or ys[i + 1] + WALK_GROUND < BASE - 0.05:
                cv = np.where(d > hw + MARGIN, g0 + beyond * SLOPE, np.inf)
                np.minimum(cut[k0:k1, i0:i1], cv, out=cut[k0:k1, i0:i1])
            if ys[i] + WALK_GROUND > BASE + 0.05 or ys[i + 1] + WALK_GROUND > BASE + 0.05:
                fl = np.where(d > hw + MARGIN, g0 - beyond * SLOPE, -np.inf)
                np.maximum(fill[k0:k1, i0:i1], fl, out=fill[k0:k1, i0:i1])
    return fixed, fixed_ch, deck, cut, fill


FIXED, FIXED_CH, DECK, CUT, FILL = road_layers()


def compose(fixed, cut, fill, pads=None):
    g = np.full((NZ, NX), BASE)
    g = np.minimum(g, cut)
    g = np.maximum(g, fill)
    if pads is not None:
        pv, pfill, pcut = pads
        g = np.minimum(g, pcut)
        g = np.maximum(g, pfill)
        g = np.where(np.isfinite(pv), pv, g)
    g = np.where(np.isfinite(fixed), fixed, g)
    return g


ROADS_ONLY = compose(FIXED, CUT, FILL)


def col_of(x, z):
    return int((z - GZ0) // 4), int((x - GX0) // 4)


def ground_at(g, x, z):
    k, i = col_of(x, z)
    if 0 <= k < NZ and 0 <= i < NX:
        return float(g[k, i])
    return BASE


# ================================================================================================ WHAT STANDS: the buildings
def rect_poly(cx, cz, ux, uz, hw, hd):
    u = (ux, uz)
    v = (-uz, ux)
    return [G.add((cx, cz), G.add(G.mul(u, a * hw), G.mul(v, b * hd))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


STANDING = []     # every City 2 building as measured: { name, folder, poly, inside, parts }
for r in MEAS["buildings"]:
    at = {}
    for kv in (r.get("attrs") or "").split(";"):
        if "=" in kv:
            k, v = kv.split("=", 1)
            at[k] = v
    rect = at.get("C2Rect")
    if not rect:
        continue
    v = [float(x) for x in rect.split(",")]
    STANDING.append({"name": r["name"], "folder": r["folder"], "poly": rect_poly(*v), "c": (v[0], v[1]), "inside": r["inside"] == "1",
                     "parts": int(float(r["parts"])), "rect": v, "scale": float(r["scale"]) if r["scale"] not in ("", "nil") else None})
CORRIDORS = [q for c in CHAINS for q in deck_quads(c, WALKW[c.cls] + MARGIN)]


def hits_corridor(poly, extra=0.0):
    big = poly if extra <= 0 else grow_poly(poly, extra)
    bb = bbox(big)
    for q in CORRIDORS:
        if bb_overlap(bb, bbox(q["q"])) and G.convex_overlap_area(big, q["q"]) > 0.01:
            return q["chain"]
    return None


def grow_poly(poly, by):
    c = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
    out = []
    n = len(poly)
    # (a rectangle grown along its own axes)
    u = G.unit(G.sub(poly[1], poly[0]))
    v = G.unit(G.sub(poly[3], poly[0]))
    for p, (a, b) in zip(poly, ((-1, -1), (1, -1), (1, 1), (-1, 1))):
        out.append(G.add(p, G.add(G.mul(u, a * by), G.mul(v, b * by))))
    return out


GOES = []      # the standing buildings this district takes (to its record)
STAYS_NEAR = []
for s in STANDING:
    if s["folder"] != "Outer":
        continue
    corner_in = any(G.inside(OUTLINE, p) for p in s["poly"])
    if s["inside"]:
        GOES.append(s)
    elif corner_in:
        why = hits_corridor(s["poly"], 4.0)
        s["straddles"] = True
        s["why"] = ("its lot meets %s" % why) if why else "nothing of the district needs its lot: it stays"
        if why:
            GOES.append(s)
        else:
            STAYS_NEAR.append(s)
GOES_NAMES = {s["name"] for s in GOES}
KEPT = [s for s in STANDING if s["name"] not in GOES_NAMES]


# ================================================================================================ THE DISTRICT'S BUILDINGS
STREET_CHAINS = {"Cyan Way": [CYN, CYS], "Magenta Way": [MGN, MGS], "AeroEast": [AEW, AEC1, AEC2, AEE], "Rung N": [RNa, RNb],
                 "Rung S": [RSa, RSb], "Lab Lane": list(LAB[:2]), "Cape Lane": list(CAPE[:2]), "Dock Lane": list(DOCK[:2]),
                 "Garden Lane": list(GARDEN[:2])}
GREEN_HALF = D["GREEN_HALF"]
RING = (RING_X, OZ)


def nearest_on(chains, p):
    """the nearest point of a set of chains' centre lines: (distance, point, y, chain)"""
    best = (1e18, None, 0.0, None)
    for c in chains:
        f = laid_flat(c)
        ys = laid_y(c)
        for i in range(len(f) - 1):
            d, t = G.seg_dist(p, f[i], f[i + 1])
            if d < best[0]:
                best = (d, G.lerp(f[i], f[i + 1], t), ys[i] + (ys[i + 1] - ys[i]) * t, c)
    return best


LOTS = []
for L_ in D["LOTS"]:
    r = L_["rect"]
    LOTS.append({"id": L_["id"], "name": L_["name"], "poly": rect_poly(r["x"], r["z"], r["ux"], r["uz"], r["w"] / 2, r["d"] / 2),
                 "front": tuple(L_["front"]), "door": (L_["x"], L_["z"]), "w": L_["w"], "d": L_["d"], "c": (r["x"], r["z"])})
COURTS = {c["name"]: c for c in D["courts"]}


def in_green(p):
    return abs(p[1] - OZ) < GREEN_HALF and X_MG + 40 < p[0] < X_CY - 40


SIZE = json.load(open(os.path.join(DATA, "buildings.json"), encoding="utf-8"))["size"]
PACK_SC = {"building_05": 0.66, "building_08": 0.66, "building_07": 0.70, "building_06": 0.62, "building_04": 0.66,
           "building_01": 0.70, "building_03": 0.66, "building_02": 0.66, "building_12": 0.62}   # (the design's: x0.62 .. 0.70)
FILL_OK, CUT_OK = 3.5, 2.5   # a building's pad may stand this far over / under the ground the roads leave under it


def pack(design):
    sc = PACK_SC[design]
    sx, sz, sy, door, parts = SIZE[design]
    return {"kind": "Pack", "model": design, "scale": sc, "w": sx * sc, "d": sz * sc, "h": sy * sc, "door": (door * sc if door else None), "parts": parts}


def kit(w, d, st):
    return {"kind": "Kit", "w": w, "d": d, "storeys": st, "h": 15 * st + 3}


TOWERS = [pack("building_05"), pack("building_08"), pack("building_04"), pack("building_07"), pack("building_06"), pack("building_01")]
MIDS = [pack("building_03"), pack("building_01"), pack("building_02"), pack("building_12"), pack("building_07"), pack("building_04")]
KITS = [kit(45, 45, 5), kit(37.5, 45, 4), kit(52.5, 45, 6), kit(45, 37.5, 4), kit(60, 45, 5)]
KITS_LOW = [kit(37.5, 37.5, 3), kit(45, 37.5, 4), kit(30, 37.5, 3), kit(52.5, 37.5, 4)]
SMALL = [pack("building_02"), pack("building_03"), pack("building_01")]

BUILDINGS = []
REFUSED = {}
CAP = {"Pack": 37, "Kit": 37}   # (the design's mix: 37 of the catalogue's Pack, 37 of the city kit)
COURT_PADS = []   # { id, poly, pad, name }


def footprint_ok(poly, pad, skip=()):
    """why a footprint cannot stand (None: it can)"""
    for p in grow_poly(poly, 6):
        k, i = col_of(*p)
        if not (0 <= k < NZ and 0 <= i < NX and MASK[k, i]):
            return "off the district's ground"
    hc = hits_corridor(poly, 4.0)
    if hc:
        return "meets " + hc
    cxz = G.mul(G.add(poly[0], poly[2]), 0.5)
    for o in BUILDINGS:
        if o["id"] in skip:
            continue
        if G.dist(cxz, o["c"]) < 260 and G.convex_overlap_area(grow_poly(poly, 4), o["poly"]) > 0.01:
            return "meets " + o["id"]
    for cp in COURT_PADS:
        if cp["id"] in skip:
            continue
        if G.convex_overlap_area(grow_poly(poly, 3), cp["poly"]) > 0.01:
            return "meets the court " + cp["name"]
    for s_ in KEPT:
        if G.dist(cxz, s_["c"]) < 300 and G.convex_overlap_area(grow_poly(poly, 14), s_["poly"]) > 0.01:
            return "meets the standing " + s_["name"]
    for L_ in LOTS:
        if G.convex_overlap_area(grow_poly(poly, 8), L_["poly"]) > 0.01:
            return "meets the lot " + L_["id"]
    if G.dist(cxz, RING) < 110 or any(in_green(p) for p in poly + [cxz]):
        return "in the green"
    gp = grow_poly(poly, 3)
    xs = [p[0] for p in gp]
    zs = [p[1] for p in gp]
    k0, i0 = col_of(min(xs), min(zs))
    k1, i1 = col_of(max(xs), max(zs))
    for k in range(max(0, k0), min(NZ, k1 + 1)):
        for i in range(max(0, i0), min(NX, i1 + 1)):
            if G.inside(gp, (CXS[i], CZS[k])):
                gv = ROADS_ONLY[k, i]
                if pad - gv > FILL_OK or gv - pad > CUT_OK:
                    return "on a bank"
    return None


def add_building(item, c, f, street, pad, group=None):
    f = G.unit(f)
    u = (-f[1], f[0])
    poly = rect_poly(c[0], c[1], u[0], u[1], item["w"] / 2, item["d"] / 2)
    rec = dict(item)
    rec.update({"id": "H%02d" % (len(BUILDINGS) + 1), "c": (round(c[0], 2), round(c[1], 2)), "f": (round(f[0], 5), round(f[1], 5)),
                "poly": poly, "street": street, "pad": pad, "group": group})
    BUILDINGS.append(rec)
    return rec


def foot(item, c, f):
    f = G.unit(f)
    u = (-f[1], f[0])
    return rect_poly(c[0], c[1], u[0], u[1], item["w"] / 2, item["d"] / 2)


# 1. THE SIX COURT GROUPS (the design's: three kit buildings in a U round a paved court that opens toward its street),
#    each tried where the design put it and then nudged along and across it
def court_group(ct):
    u = (ct["ux"], ct["uz"])
    out = (ct["uz"], -ct["ux"])
    cw, cd = ct["w"], ct["d"]
    last = "no try"
    for du, dv in ((0, 0), (0, 8), (0, -8), (12, 0), (-12, 0), (0, 16), (0, -16), (12, 8), (-12, 8), (12, -8), (-12, -8), (24, 0), (-24, 0),
                   (0, 24), (0, -24), (24, 16), (-24, 16), (24, -16), (-24, -16)):
        cc = G.add((ct["x"], ct["z"]), G.add(G.mul(u, du), G.mul(out, dv)))
        dn = nearest_on(CHAINS, G.add(cc, G.mul(out, cd / 2 + 30)))
        pad = round(dn[2] + WALK_GROUND, 2)
        if abs(pad - BASE) < 0.35:
            pad = BASE
        parts_ = [(kit(60, 37.5, 5), G.add(cc, G.mul(out, -(cd / 2 + 4 + 37.5 / 2))), out),
                  (kit(52.5, 37.5, 4), G.add(cc, G.mul(u, cw / 2 + 4 + 37.5 / 2)), G.mul(u, -1)),
                  (kit(52.5, 37.5, 3), G.add(cc, G.mul(u, -(cw / 2 + 4 + 37.5 / 2))), u)]
        court = rect_poly(cc[0], cc[1], u[0], u[1], cw / 2, cd / 2)
        why = None
        for item, c, f in parts_:
            w_ = footprint_ok(foot(item, c, f), pad)
            if w_:
                why = w_
                break
        if not why:
            hc = hits_corridor(court, 0.0)
            if hc:
                why = "the court meets " + hc
        if not why:
            pid = "C" + ct["name"].split()[0] + ("R" if "Rung" in ct["name"] else "")
            COURT_PADS.append({"id": pid, "name": ct["name"], "poly": court, "pad": pad, "c": cc, "out": out, "u": u, "street": dn[3].label})
            for item, c, f in parts_:
                add_building(item, c, f, ct["name"], pad, ct["name"])
            return None
        last = why
    return last


for name, ct in COURTS.items():
    w_ = court_group(ct)
    if w_:
        REFUSED["group " + name] = w_


# 2. ROWS ALONG THE STREETS (the design's: fronts to the street, the big ones on AeroEast and the boulevards)
def y_along(chain, a):
    f = laid_flat(chain)
    ys = laid_y(chain)
    arcs = G.polyline_arcs(f)
    for i in range(1, len(arcs)):
        if a <= arcs[i] or i == len(arcs) - 1:
            tt = (a - arcs[i - 1]) / max(1e-9, arcs[i] - arcs[i - 1])
            return ys[i - 1] + (ys[i] - ys[i - 1]) * max(0.0, min(1.0, tt))


def row(chain, side, items, setback, gap, start, end, limit=99):
    f = laid_flat(chain)
    arcs = G.polyline_arcs(f)
    total = arcs[-1]
    hd = widths_of(chain)[-1] / 2
    wk = WALKW[chain.cls]
    pos, k, n = start, 0, 0
    while pos < total - end and n < limit:
        done = False
        for tries in range(len(items)):
            it = items[(k + tries) % len(items)]
            if pos + it["w"] > total - end:
                continue
            if sum(1 for b_ in BUILDINGS if b_["kind"] == it["kind"]) >= CAP[it["kind"]]:
                continue
            c0, t = G.at_arc(f, arcs, pos + it["w"] / 2)
            nrm = G.mul(G.right_of(t), side)
            fdir = G.mul(nrm, -1)
            # its door at its street's level where the street is within a step of flat along its front (its pad the
            # street's sidewalk's ground); else it stands on the plain's ground beyond the street's bank, its front to
            # the street over the bank (Bowline's terraces behind a bank), set back as far as the bank needs
            ya = y_along(chain, pos + it["w"] / 2)
            ye = [y_along(chain, pos), y_along(chain, pos + it["w"])]
            tries_ = []
            if max(abs(y - ya) for y in ye) <= 1.5:
                pad = round(ya + WALK_GROUND, 2)
                tries_.append((BASE if abs(pad - BASE) < 0.35 else pad, setback, True))
            for extra in (0, 10, 20, 30, 40):
                tries_.append((BASE, setback + extra, False))
            why = None
            for pad, sb, at_level in tries_:
                c = G.add(c0, G.mul(nrm, hd + wk + sb + it["d"] / 2))
                why = footprint_ok(foot(it, c, fdir), pad)
                if why is None:
                    break
            if why is None:
                add_building(it, c, fdir, chain.label, pad)
                BUILDINGS[-1]["at_level"] = at_level
                pos += it["w"] + gap
                n += 1
                k += tries + 1
                done = True
                break
            REFUSED[why] = (REFUSED.get(why) or 0) + 1 if not isinstance(REFUSED.get(why), str) else 1
        if not done:
            pos += 12
    return n


ROWS = [
    (AEW, (TOWERS, 20, 20, 30, 40)), (AEE, (TOWERS[3:] + TOWERS[:3], 20, 20, 30, 40)),
    (CYN, (TOWERS + MIDS, 14, 26, 70, 40)), (CYS, (TOWERS + MIDS, 14, 26, 70, 40)),
    (MGN, (MIDS + TOWERS, 14, 26, 40, 40)), (MGS, (MIDS + TOWERS, 14, 26, 40, 40)),
]
COUNT = {}
for c, (items, setback, gap, st, en) in ROWS:
    for side in (1, -1):
        COUNT[c.name + (" right" if side > 0 else " left")] = row(c, side, items, setback, gap, st, en)
for c in (RNa, RNb, RSa, RSb):
    for side in (1, -1):
        COUNT[c.name + (" right" if side > 0 else " left")] = row(c, side, KITS + SMALL, 6, 14, 30, 8)
for c in (LAB[0], LAB[1], CAPE[0], CAPE[1], DOCK[0], DOCK[1], GARDEN[0], GARDEN[1]):
    for side in (1, -1):
        COUNT[c.name + (" right" if side > 0 else " left")] = row(c, side, SMALL + KITS_LOW, 8, 18, 50, 20, limit=3)


# ================================================================================================ THE GROUND WITH THE PADS
PAD_MARGIN = 4.0


def pad_layers():
    """every building's pad (its footprint + 4) and every court at its level, and their banks (1 up for 2 across)"""
    pv = np.full((NZ, NX), np.inf)
    pfill = np.full((NZ, NX), -np.inf)
    pcut = np.full((NZ, NX), np.inf)
    items = [(grow_poly(b["poly"], PAD_MARGIN), b["pad"]) for b in BUILDINGS] + [(cp["poly"], cp["pad"]) for cp in COURT_PADS]
    for poly, pad in items:
        xs = [p[0] for p in poly]
        zs = [p[1] for p in poly]
        reach = 40
        i0, i1 = max(0, int((min(xs) - reach - GX0) // 4)), min(NX, int((max(xs) + reach - GX0) // 4) + 2)
        k0, k1 = max(0, int((min(zs) - reach - GZ0) // 4)), min(NZ, int((max(zs) + reach - GZ0) // 4) + 2)
        X, Z = XX[k0:k1, i0:i1], ZZ[k0:k1, i0:i1]
        # distance to the (convex) pad outline; 0 inside
        dist = np.full(X.shape, np.inf)
        ins = np.ones(X.shape, dtype=bool)
        n = len(poly)
        cpoly = G.ccw(poly)
        for j in range(n):
            a, b = cpoly[j], cpoly[(j + 1) % n]
            dx, dz = b[0] - a[0], b[1] - a[1]
            L2 = dx * dx + dz * dz
            t = np.clip(((X - a[0]) * dx + (Z - a[1]) * dz) / L2, 0, 1)
            dist = np.minimum(dist, np.hypot(X - (a[0] + dx * t), Z - (a[1] + dz * t)))
            ins &= ((X - a[0]) * (-dz) + (Z - a[1]) * dx) >= 0    # (left of a ccw edge: inside)
        d = np.where(ins, 0.0, dist)
        inside_ = d <= 0
        pv[k0:k1, i0:i1] = np.where(inside_, pad, pv[k0:k1, i0:i1])
        if pad > BASE + 0.05:
            np.maximum(pfill[k0:k1, i0:i1], np.where(~inside_, pad - d * SLOPE, -np.inf), out=pfill[k0:k1, i0:i1])
        elif pad < BASE - 0.05:
            np.minimum(pcut[k0:k1, i0:i1], np.where(~inside_, pad + d * SLOPE, np.inf), out=pcut[k0:k1, i0:i1])
    return pv, pfill, pcut


PADS = pad_layers()
GROUND = compose(FIXED, CUT, FILL, PADS)


# ================================================================================================ THE RETAINING WALLS
def walls():
    """where the ground beside a sidewalk (or a gate deck's edge) stands more than WALL_NEED over both the plain and
    the sidewalk's own ground: a wall WALL_T thick on the sidewalk's outer edge, its foot 1.2 under the sidewalk's
    ground, its top 1 over the ground it holds (a parapet), under a bridge's deck or sidewalk up to their underside"""
    runs = []
    for c in CHAINS:
        f = laid_flat(c)
        secs = G.sections(f)
        ws = widths_of(c)
        ys = laid_y(c)
        gate = c in (CYN, CYS)
        for side in (1, -1):
            cur = None
            for i in range(len(f) - 1):
                wk = 0.0 if (gate and i < GATE_CHORDS) else WALKW[c.cls]
                e0 = G.sec_point(secs[i], side * (ws[i] / 2 + wk))
                e1 = G.sec_point(secs[i + 1], side * (ws[i + 1] / 2 + wk))
                L = G.dist(e0, e1)
                n = max(1, int(math.ceil(L / 2.0)))
                out_n = G.mul(G.right_of(G.unit(G.sub(f[i + 1], f[i]))), side)
                for k in range(n):
                    t0, t1 = k / n, (k + 1) / n
                    pa, pb = G.lerp(e0, e1, t0), G.lerp(e0, e1, t1)
                    pm = G.lerp(e0, e1, (t0 + t1) / 2)
                    low = ys[i] + (ys[i + 1] - ys[i]) * (t0 + t1) / 2 + WALK_GROUND
                    q = G.add(pm, G.mul(out_n, WALL_T + 2.0))
                    kk, ii = col_of(*q)
                    if not (0 <= kk < NZ and 0 <= ii < NX and MASK[kk, ii]):
                        v = BASE
                    else:
                        v = float(GROUND[kk, ii])
                    # (and the ground in the wall's own band: the highest of three probes across it)
                    for dd in (3.0, 6.0):
                        q2 = G.add(pm, G.mul(out_n, dd))
                        k2, i2 = col_of(*q2)
                        if 0 <= k2 < NZ and 0 <= i2 < NX and MASK[k2, i2] and FIXED_CH[k2, i2] != CHAINS.index(c):
                            v = max(v, float(GROUND[k2, i2]))
                    need = v > max(BASE, low) + WALL_NEED
                    if need:
                        if cur is None:
                            cur = {"chain": c.name, "side": side, "pts": [], "low": [], "held": [], "out": []}
                        cur["pts"].append((pa, pb))
                        cur["low"].append(low)
                        cur["held"].append(v)
                        cur["out"].append(out_n)
                    elif cur is not None:
                        runs.append(cur)
                        cur = None
            if cur is not None:
                runs.append(cur)
    return runs


RUNS = walls()


def under_cap(p, low):
    """the underside of a bridge's deck or sidewalk over p (another chain's, 4+ over `low`), else None"""
    best = None
    for c in CHAINS:
        for q in deck_quads(c, WALKW[c.cls]):
            if not bb_overlap(bbox([p]), bbox(q["q"]), 1):
                continue
            if G.inside(q["q"], p):
                y = qy(q, p)
                if y - low > 6:
                    und = y + TOP - 2.0 if any(G.inside(dq["q"], p) for dq in deck_quads(c) if dq["i"] == q["i"]) else y + TOP + WALK_RISE - 2.4
                    best = und if best is None else min(best, und)
    return best


WALLS = []    # { run, a, b (front face, flat), out (unit), thick, bottom, top0, top1 }
WALL_RUNS = []
for ri, r in enumerate(RUNS):
    # pieces of up to 6 samples (12 studs), straight from the first sample's start to the last one's end
    segs = r["pts"]
    pieces = []
    k = 0
    while k < len(segs):
        m = min(len(segs), k + 6)
        pieces.append((k, m))
        k = m
    tall = 0.0
    for (k, m) in pieces:
        a, b = segs[k][0], segs[m - 1][1]
        if G.dist(a, b) < 0.5:
            continue
        lows = r["low"][k:m]
        held = r["held"][k:m]
        out_n = G.unit(G.add(r["out"][k], r["out"][m - 1]))
        bottom = min(lows) - 1.2
        top0 = held[0] + 1.0
        top1 = held[-1] + 1.0
        mid = G.lerp(a, b, 0.5)
        cap = under_cap(G.add(mid, G.mul(out_n, WALL_T / 2)), min(lows))
        if cap is not None:
            top0 = min(top0, cap - 0.02)
            top1 = min(top1, cap - 0.02)
            if cap - 0.02 > max(top0, top1):
                top0 = top1 = cap - 0.02
        if max(top0, top1) - bottom < 1.5:
            continue
        WALLS.append({"run": ri, "a": a, "b": b, "out": out_n, "thick": WALL_T, "bottom": round(bottom, 2), "top0": round(top0, 2),
                      "top1": round(top1, 2), "chain": r["chain"], "side": r["side"], "capped": cap is not None})
        tall = max(tall, max(top0, top1) - bottom)
    WALL_RUNS.append({"chain": r["chain"], "side": r["side"], "pieces": len(pieces), "tall": round(tall, 1)})


# the wall's front half holds the sidewalk's ground, its back half the held ground (the 4-stud voxel step inside it)
def apply_walls(g):
    g = g.copy()
    for w in WALLS:
        a, b = w["a"], w["b"]
        k0, k1, i0, i1 = window(a, b, WALL_T + 6)
        for k in range(k0, k1):
            for i in range(i0, i1):
                p = (CXS[i], CZS[k])
                d, t = G.seg_dist(p, a, b)
                if t <= 0 or t >= 1:
                    continue
                side = G.dot(G.sub(p, a), w["out"])
                if 0 <= side <= 4.0:
                    g[k, i] = min(g[k, i], w["bottom"] + 1.2)
    return g


GROUND = apply_walls(GROUND)


# ================================================================================================ THE GREEN, THE RING, THE LOTS, THE PROPS
GREEN = {"x0": X_MG + 40, "x1": X_CY - 40, "zn": OZ - GREEN_HALF, "zs": OZ + GREEN_HALF}
PLAZA = {"c": ((GREEN["x0"] + GREEN["x1"]) / 2 + 58, OZ - 82), "r": 26.0}
FOUNTAIN = {"c": PLAZA["c"], "r": 10.0}
# the ring: an upright ring astride AeroEast (its plane square to the road), a cyan line round its rim
RINGD = {"x": RING_X, "z": OZ, "hc": 22.0, "rOut": 55.0, "rIn": 49.0, "depth": 8.0, "step": 10}
PATHS = []   # straight paved paths: { a, b, w }
PATHS.append({"a": (PLAZA["c"][0], PLAZA["c"][1] + PLAZA["r"] - 2), "b": (PLAZA["c"][0], OZ - W_BLVD / 2 - WALKW["aero"] + 0.5), "w": 8.0})
PATHS.append({"a": (PLAZA["c"][0] + PLAZA["r"] - 2, PLAZA["c"][1]), "b": (X_CY - W_BLVD / 2 - WALKW["blvd"] - 2.5, PLAZA["c"][1]), "w": 8.0})

PAVINGS = []  # { kind, poly (convex), top }
for cp in COURT_PADS:
    PAVINGS.append({"kind": "court", "poly": cp["poly"], "top": round(cp["pad"] + 1.0, 2), "name": cp["name"]})
for L_ in LOTS:
    PAVINGS.append({"kind": "lot", "poly": L_["poly"], "top": round(BASE + 1.0, 2), "name": L_["id"]})


def flat_at(x, z, tol=0.3):
    k, i = col_of(x, z)
    if not (1 <= k < NZ - 1 and 1 <= i < NX - 1):
        return None
    if not MASK[k - 1:k + 2, i - 1:i + 2].all():
        return None
    blk = GROUND[k - 1:k + 2, i - 1:i + 2]
    if float(blk.max() - blk.min()) > tol:
        return None
    return float(GROUND[k, i])


def clear_of_things(p, r_corr=6.0, r_bld=8.0):
    for q in CORRIDORS:
        if bb_overlap(bbox([p]), bbox(q["q"]), r_corr) and (G.inside(q["q"], p) or G.poly_dist(q["q"], p) < r_corr):
            return False
    for b in BUILDINGS:
        if G.dist(p, b["c"]) < 200 and (G.inside(b["poly"], p) or G.poly_dist(b["poly"], p) < r_bld):
            return False
    for pv_ in PAVINGS:
        if G.inside(pv_["poly"], p) or G.poly_dist(pv_["poly"], p) < 4:
            return False
    for s_ in KEPT:
        if G.dist(p, s_["c"]) < 250 and (G.inside(s_["poly"], p) or G.poly_dist(s_["poly"], p) < 10):
            return False
    for w in WALLS:
        d, _ = G.seg_dist(p, w["a"], w["b"])
        if d < WALL_T + 6:
            return False
    if G.dist(p, PLAZA["c"]) < PLAZA["r"] + 6:
        return False
    for pa in PATHS:
        d, _ = G.seg_dist(p, pa["a"], pa["b"])
        if d < pa["w"] / 2 + 4:
            return False
    if abs(p[0] - RINGD["x"]) < RINGD["depth"] / 2 + 8 and abs(p[1] - OZ) < RINGD["rOut"] + 8:
        return False
    return True


import random   # noqa: E402
RNG = random.Random(20261124)
cands = []
for k in range(0, NZ, 7):
    for i in range(0, NX, 7):
        x = CXS[i] + RNG.uniform(-8, 8)
        z = CZS[k] + RNG.uniform(-8, 8)
        cands.append((x, z))
RNG.shuffle(cands)
TREES = []    # { x, z, y, model }
for p in cands:
    if len(TREES) >= 90:
        break
    g = flat_at(*p)
    if g is None or abs(g - BASE) > 0.05 and not any(G.inside(cp["poly"], p) for cp in COURT_PADS):
        continue
    if not clear_of_things(p):
        continue
    if any(math.hypot(t["x"] - p[0], t["z"] - p[1]) < 26 for t in TREES):
        continue
    TREES.append({"x": round(p[0], 2), "z": round(p[1], 2), "y": round(g, 2), "model": "Tree1" if RNG.random() < 0.55 else "Tree3"})
# a few in each lot (finished small squares) and round the plaza: the green's own
for L_ in LOTS:
    c = L_["c"]
    u = G.unit(G.sub(L_["poly"][1], L_["poly"][0]))
    v = G.unit(G.sub(L_["poly"][3], L_["poly"][0]))
    for a, b_ in ((-0.3, -0.25), (0.3, -0.25)):
        p = G.add(c, G.add(G.mul(u, a * L_["w"]), G.mul(v, b_ * L_["d"])))
        TREES.append({"x": round(p[0], 2), "z": round(p[1], 2), "y": round(BASE + 1.0, 2), "model": "Tree3", "on": "lot " + L_["id"]})

BENCHES = []  # { x, z, y, fx, fz }
for k in range(8):
    a = 2 * math.pi * (k + 0.5) / 8
    p = G.add(PLAZA["c"], (math.cos(a) * (PLAZA["r"] - 4), math.sin(a) * (PLAZA["r"] - 4)))
    f = G.unit(G.sub(PLAZA["c"], p))
    BENCHES.append({"x": round(p[0], 2), "z": round(p[1], 2), "y": round(BASE + 1.0, 2), "fx": round(f[0], 4), "fz": round(f[1], 4), "on": "the plaza"})
for L_ in LOTS:
    c = L_["c"]
    u = G.unit(G.sub(L_["poly"][1], L_["poly"][0]))
    v = G.unit(G.sub(L_["poly"][3], L_["poly"][0]))
    for a in (-0.18, 0.18):
        p = G.add(c, G.add(G.mul(u, a * L_["w"]), G.mul(v, 0.15 * L_["d"])))
        f = G.mul(v, -1)
        BENCHES.append({"x": round(p[0], 2), "z": round(p[1], 2), "y": round(BASE + 1.0, 2), "fx": round(f[0], 4), "fz": round(f[1], 4), "on": "lot " + L_["id"]})
for cp in COURT_PADS:
    p = G.add(cp["c"], G.mul(cp["out"], -8))
    BENCHES.append({"x": round(p[0], 2), "z": round(p[1], 2), "y": round(cp["pad"] + 1.0, 2), "fx": round(cp["out"][0], 4), "fz": round(cp["out"][1], 4), "on": cp["name"]})


# ================================================================================================ WHAT THE BUILDER TAKES
# City 2's road folders and parts that go (the text step takes their chains out of the road data), the lights' poles of
# the two old crossings, the stop signs of the junctions that go, the grove trees and the standing buildings inside
GONE_CHAINS = ["AeroEast", "Av9800N", "Av9800S", "St0E", "St1152E"]
CUT_CHAINS = {"OuterN": "C2G9430_m550", "OuterS": "C2G9430_1702"}   # (cut after / before these nodes: their pieces east of x 11,478 go)
CUT_X = 11478.0
OLD_JUNCTIONS = {n: node_xz(n) for n in ("C2G9800_m550", "C2G9800_0", "C2G9800_576", "C2G9800_1152", "C2G9800_1702", "C2G10250_0", "C2G10250_576",
                                          "C2G10250_1152")}
GONE_SIGNALS = ["C2G9800_576", "C2G10250_576"]   # (their old poles; the junction names go on at the new crossings)
KEEP_STOP = (12861.0, -4515.0)                    # (AeroEast's stop sign at the beltway's east junction C2JE stays)


def mapdata_cut():
    """UI/MapData's City 2 footprints (the buildings line's --[[C2B]] .. --[[C2E]] piece) of the buildings that go"""
    src = open(os.path.join(HERE, "..", "..", "..", "src", "Client", "UI", "MapData.lua"), encoding="utf-8").read()
    line = [l for l in src.split("\n") if l.lstrip().startswith("buildings = {")][0]
    import re
    piece = re.search(r"--\[\[C2B\]\](.*?)--\[\[C2E\]\]", line).group(1)
    items = re.findall(r"\{[^{}]*\}", piece)
    cut, kept = [], []
    for it in items:
        v = [float(x) for x in it[1:-1].split(",")]
        hit = None
        for s_ in GOES:
            if abs(v[0] - s_["rect"][0]) < 0.15 and abs(v[1] - s_["rect"][1]) < 0.15:
                hit = s_
        (cut if hit else kept).append(it)
    return piece, items, cut


MAP_PIECE, MAP_ITEMS, MAP_CUT = mapdata_cut()


# ================================================================================================ THE GROUND, PACKED (Sea Fan's format)
ALPHA = "".join(chr(c) for c in range(33, 127) if chr(c) not in '"\\')
assert len(ALPHA) == 92


def pack_ground():
    """per column of x (i = 0 .. NX-1): its first z column k0 and count n of the district's columns between its first and
    last (any between that are not the district's hold the plain's ground: only inDistrict asks); heights in tenths"""
    Hq = np.round(GROUND * 10).astype(int)
    mats = np.where(np.isfinite(FIXED) | (GROUND < BASE - 1.0), "D", "G")
    k0s, ns, hs, ms = [], [], [], []
    for i in range(NX):
        ks = np.nonzero(MASK[:, i])[0]
        if len(ks) == 0:
            k0s.append(0)
            ns.append(0)
            continue
        k0, k1 = int(ks[0]), int(ks[-1])
        k0s.append(k0)
        ns.append(k1 - k0 + 1)
        vals = [int(Hq[k, i]) if MASK[k, i] else int(round(BASE * 10)) for k in range(k0, k1 + 1)]
        out = []
        v0 = vals[0] + 1000
        assert 0 <= v0 < 92 * 92
        out.append(ALPHA[82] + ALPHA[v0 // 92] + ALPHA[v0 % 92])
        prev = vals[0]
        j = 1
        while j < len(vals):
            d = vals[j] - prev
            if d == 0:
                r = 1
                while j + r < len(vals) and vals[j + r] == prev and r < 93:
                    r += 1
                if r >= 2:
                    out.append(ALPHA[81] + ALPHA[r - 2])
                else:
                    out.append(ALPHA[40])
                j += r
                continue
            if -40 <= d <= 40:
                out.append(ALPHA[d + 40])
            else:
                v = vals[j] + 1000
                assert 0 <= v < 92 * 92
                out.append(ALPHA[82] + ALPHA[v // 92] + ALPHA[v % 92])
            prev = vals[j]
            j += 1
        hs.append("".join(out))
        mcol = [str(mats[k, i]) if MASK[k, i] else "G" for k in range(k0, k1 + 1)]
        run = []
        j = 0
        while j < len(mcol):
            r = 1
            while j + r < len(mcol) and mcol[j + r] == mcol[j] and r < 92:
                r += 1
            run.append(mcol[j] + ALPHA[r - 1])
            j += r
        ms.append("".join(run))
    return {"x0": GX0, "z0": GZ0, "nx": NX, "nz": NZ, "k0": k0s, "n": ns, "h": "".join(hs), "m": "".join(ms)}


def kit_cap(w, d, st):
    return math.floor(24 + 0.22 * 2 * (w + d) * (1 + 0.45 * (st - 1)) + 0.5)


def chain_row(c):
    """a chain as the layout gets it. Cyan Way's two halves are written backwards, from the lit crossing over the fork to
    the gate's standing junction (city2's netOneLane marks a chain's FIRST edges: in set A the strand's, not the gate's);
    their no-paint / lamp gaps mirrored, their junction marks renumbered, and their last point (the standing junction,
    where the old avenue's deck ends and Radial / Link end at its edges) 0.05 lower, as a lowStart: the 52-wide gate's
    corners that reach over those decks' ends stand 0.043 and more under them (no flicker). The road data does not move:
    that node is City 2's own (W.Existing)."""
    nd, pts = list(c.nodes), [list(p) for p in c.pts]
    js, np_, lg = [dict(j) for j in c.junctions], [list(r) for r in c.noPaint], [list(r) for r in c.lampGaps]
    one = None
    if c.name in REVERSED:
        L = G.polyline_arcs(laid_flat(c))[-1]
        nd.reverse()
        pts.reverse()
        n = len(nd)
        for j in js:
            j["i"] = n + 1 - j["i"]
        np_ = [[round(L - b, 2), round(L - a, 2)] for a, b in np_]
        lg = [[round(L - b, 2), round(L - a, 2)] for a, b in lg]
        pts[-1][1] = round(pts[-1][1] - 0.05, 3)
        one = {"A": n - 1 - GATE_CHORDS}          # (set A: every strand edge one lane each way; the gate two)
    elif c in (MGN, MGS):
        one = {"A": len(nd) - 1}                    # (set A: one lane each way all along: the forks balance)
    assert not c.widths or c.name not in REVERSED
    return {"n": c.name, "cls": c.cls, "w": c.width, "l": c.lanes, "sp": c.speed, "tr": c.traffic_sets, "lab": c.label,
            "ls": c.lampStep, "t0": c.trim0, "t1": c.trim1, "low": c.lowStart, "s0": c.stop0, "s1": c.stop1,
            "j": js, "np": np_, "lg": lg, "ws": c.widths, "one": one, "nd": nd, "p": pts, "walk": WALKW[c.cls]}


def bridge_row(b):
    """a bridge as the layout gets it (its arcs along each chain as written: Cyan Way's mirrored)"""
    r = {k: (list(v) if isinstance(v, tuple) else v) for k, v in b.items()}
    for key, ch in (("a_up", b["upper_chain"]), ("a_lo", b["lower_chain"])):
        if ch in REVERSED:
            r[key] = G.polyline_arcs(laid_flat(CH[ch]))[-1] - b[key]
    return r


def out_json():
    chains = [chain_row(c) for c in CHAINS]
    walks = []
    for w in WALKS:
        walks.append({"poly": w["poly"], "hs": w["hs"], "t": w["thick"], "whole": w["whole"], "ch": w["chain"], "br": w["bridge"]})
    blds = []
    for k, b in enumerate(BUILDINGS):
        r = {"id": b["id"], "kind": b["kind"], "x": b["c"][0], "z": b["c"][1], "fx": b["f"][0], "fz": b["f"][1], "w": b["w"], "d": b["d"],
             "pad": b["pad"], "street": b["street"], "group": b["group"], "h": b["h"], "at_level": b.get("at_level", True)}
        if b["kind"] == "Pack":
            r.update({"model": b["model"], "scale": b["scale"], "door": b["door"], "parts": b["parts"]})
        else:
            cap = kit_cap(b["w"], b["d"], b["storeys"])
            r.update({"storeys": b["storeys"], "seed": 5101 + 7919 * (k + 1), "cap": cap, "maxParts": int(round(cap * 1.6))})
        blds.append(r)
    data = {
        "prefix": PREFIX, "outline": OUTLINE, "belt": BELT, "beltKeep": BELT_KEEP, "base": BASE,
        "junctions": {k: {"node": v["node"], "x": v["xz"][0], "z": v["xz"][1], "what": v["what"]} for k, v in J.items()},
        "chains": chains, "tucks": TUCKS,
        "bridges": [bridge_row(b) for b in BRIDGES],
        "walks": walks, "walls": WALLS, "wallRuns": WALL_RUNS, "parapets": PARAPETS, "pavings": PAVINGS,
        "buildings": blds, "refused": REFUSED, "courts": [{k: v for k, v in cp.items()} for cp in COURT_PADS],
        "lots": [{"id": L_["id"], "name": L_["name"], "poly": L_["poly"], "door": L_["door"], "front": L_["front"], "w": L_["w"], "d": L_["d"]} for L_ in LOTS],
        "trees": TREES, "benches": BENCHES, "plaza": PLAZA, "fountain": FOUNTAIN, "paths": PATHS, "ring": RINGD, "green": GREEN,
        "goneChains": GONE_CHAINS, "cutChains": CUT_CHAINS, "cutX": CUT_X, "oldJunctions": OLD_JUNCTIONS, "goneSignals": GONE_SIGNALS,
        "keepStop": KEEP_STOP,
        "goesBuildings": [{"name": s_["name"], "folder": s_["folder"], "c": s_["c"], "parts": s_["parts"], "straddles": bool(s_.get("straddles")),
                           "scale": s_["scale"]} for s_ in GOES],
        "straddlers": [{"name": s_["name"], "c": s_["c"], "why": s_.get("why")} for s_ in STANDING if s_.get("straddles")],
        "mapCut": MAP_CUT, "mapPieceCount": len(MAP_ITEMS),
        "ground": pack_ground(),
        "circles": [["THE RING", RING_X, OZ]] + [[b["name"], b["x"][0], b["x"][1]] for b in BRIDGES] + [["the north fork", J["FN"]["xz"][0], J["FN"]["xz"][1]],
                                                                                                    ["the south fork", J["FS"]["xz"][0], J["FS"]["xz"][1]]],
        "groundRange": [float(GROUND[MASK].min()), float(GROUND[MASK].max())],
    }
    json.dump(data, open(os.path.join(DATA, "gen.json"), "w", encoding="utf-8"))
    # the ground as a raster too (for the checks and the pictures)
    np.savez_compressed(os.path.join(DATA, "ground.npz"), ground=GROUND, mask=MASK, fixed=FIXED, deck=DECK, roads_only=ROADS_ONLY,
                        x0=GX0, z0=GZ0)
    return data


def summary():
    print("chains:", len(CHAINS))
    tot = 0
    for c in CHAINS:
        f = c.flat()
        L = sum(G.dist(a, b) for a, b in zip(f, f[1:]))
        tot += L
        ys = [p[1] for p in c.pts]
        grades = [abs(c.pts[i + 1][1] - c.pts[i][1]) / max(1e-9, G.dist(f[i], f[i + 1])) * 100 for i in range(len(f) - 1)]
        dg = [abs((c.pts[i + 2][1] - c.pts[i + 1][1]) / G.dist(f[i + 1], f[i + 2]) - (c.pts[i + 1][1] - c.pts[i][1]) / G.dist(f[i], f[i + 1])) * 100 for i in range(len(f) - 2)]
        short = min(G.dist(a, b) for a, b in zip(f, f[1:]))
        print("  %-16s %-5s %3d nodes %7.1f studs  y %6.2f .. %6.2f  steepest %.2f %%  grade change %.2f %%  shortest chord %.1f  %s .. %s" % (
            c.name, c.cls, len(c.nodes), L, min(ys), max(ys), max(grades), max(dg) if dg else 0, short, c.nodes[0], c.nodes[-1]))
    print("  in all %.0f studs" % tot)


def junction_report():
    """every junction node: its legs' directions (RoadNetwork.approachControl's rule: a leg with a partner within
    25.8 degrees of straight on goes on; else a stop)"""
    legs = {}
    for c in CHAINS:
        f = c.flat()
        for i, n in enumerate(c.nodes):
            for j in (i - 1, i + 1):
                if 0 <= j < len(f):
                    legs.setdefault(n, []).append((c.name, G.unit(G.sub(f[j], f[i]))))
    for n, ls in sorted(legs.items()):
        if len(ls) < 3:
            continue
        row = []
        for cn, d in ls:
            partner = any(G.dot(d, e) < -0.9 for cm, e in ls if e is not d)
            row.append("%s %s" % (cn, "on" if partner else "STOP"))
        print("  junction %-14s %d legs: %s" % (n, len(ls), "; ".join(row)))


if __name__ == "__main__":
    data = out_json()
    print("gen.json: %d chains, %d walks, %d walls, %d buildings, %d trees, %d benches; ground %d bytes packed; map footprints cut %d of %d" % (
        len(data["chains"]), len(data["walks"]), len(data["walls"]), len(data["buildings"]), len(data["trees"]), len(data["benches"]),
        len(data["ground"]["h"]) + len(data["ground"]["m"]), len(data["mapCut"]), data["mapPieceCount"]))
    summary()
    junction_report()
    for c in (CYN, CYS, MGN, MGS):
        f = c.flat()
        a, b, cc = f[-3], f[-2], f[-1]
        print("  %s ends at %s: its last two chords %.2f degrees apart; last chord %.1f" % (c.name, c.nodes[-1],
              math.degrees(math.acos(max(-1, min(1, G.dot(G.unit(G.sub(b, a)), G.unit(G.sub(cc, b))))))), G.dist(b, cc)))
    for c in (CYN, CYS):
        f = c.flat()
        g = GATE_CHORDS
        print("  %s: the gate %s -> %s (%.1f), then the fork's first chord %.1f long at %.1f degrees off east" % (c.name, c.nodes[0], c.nodes[g],
              G.dist(f[0], f[g]), G.dist(f[g], f[g + 1]), math.degrees(math.atan2(-(f[g + 1][1] - f[g][1]), f[g + 1][0] - f[g][0]))))
    for c in CHAINS:
        if c.traffic_sets:
            ls = [G.dist(a, b) for a, b in zip(c.flat(), c.flat()[1:])]
            print("  %-14s traffic %-3s edges %3d, under 46 studs %3d, 46 and over %3d (the longest %.0f)" % (c.name, c.traffic_sets, len(ls),
                  sum(1 for x in ls if x < 46), sum(1 for x in ls if x >= 46), max(ls)))
    print("tucks (trim0 of each give-way start):", ", ".join("%s %.2f" % kv for kv in TUCKS.items()))
    for b in BRIDGES:
        print("  %-14s %s over %s at (%.0f, %.0f): %.1f degrees, upper %.2f lower %.2f, clear %.2f, span +-%.1f, zone +-%.1f" % (
            b["name"], b["upper_chain"], b["lower_chain"], b["x"][0], b["x"][1], b["angle"], b["y_up"], b["y_lo"], b["clear"], b["span"], b["zone"]))
    nw = len(WALKS)
    whole = sum(1 for w in WALKS if w["whole"])
    print("sidewalk pieces %d (%d whole quads, %d cut), dropped slivers %d, on bridges %d; parapets %d" % (nw, whole, nw - whole, WALK_DROPS,
          sum(1 for w in WALKS if w["bridge"]), len(PARAPETS)))
