r"""tools/z1b_gen.py (contract Z1b, 2026-11-23): THE DESIGN of Neon Harbor's re-laid district "BOWLINE": the one source of
its streets, junctions and chains. Reads the standing layout's offline dump (tools/z1_layout_dump.luau of the BUILT
layouts/west.lua) and writes z1b_district.json into <out_dir> (read by z1b_blocks.py, z1b_layout.py, z1b_check.py,
z1b_plan.py). Nothing in the place is read or written.

THE DISTRICT: the grid's south-west, inside its SEAMS (standing streets that stay): avenue 1 (the grid's west edge) from
street 4 to 11, street 11 (its south edge) from avenue 1 to 5, avenue 5 up to street 8, street 8 to avenue 4, avenue 4
up to street 7, street 7 to avenue 3, avenue 3 up to street 4 and street 4 back to avenue 1: 21 blocks of the grid
(the bank's block, the market, OPAL's corner and the park stay outside). Inside, every standing street goes; in their
place a second grid turned to BROADWAY's own angle (28.86 degrees): long streets parallel to Broadway, each bowed, and
cross streets square to them. Every standing street that met the district goes on into it: it leaves the seam on its
own old line for a leg (the junction stays as it was built) and then BENDS onto the turned grid.

    python -I tools/z1b_gen.py <west_dump.json> <out_dir>
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import (add, sub, mul, dot, cross, length, unit, lerp, right, fillet, polylen, seg_hit, seg_dist,  # noqa: E402
                      deck, joint, box_chords)

DUMP = sys.argv[1]
OUT = sys.argv[2]
D = json.load(open(DUMP))
os.makedirs(OUT, exist_ok=True)

XS = [-14980, -14443, -13906, -13369, -12831, -12294, -11757, -11220]
ZS = [-3280, -2984, -2688, -2392, -2096, -1800, -1504, -1208, -912, -616, -320]


def at(i, k):
    return (float(XS[i - 1]), float(ZS[k - 1]))


def name_of(p):
    def n(v):
        return ("m%d" % -v) if v < 0 else ("%d" % v)
    return "MXW_" + n(int(round(p[0]))) + "_" + n(int(round(p[1])))


STAND = {c["name"]: c for c in D["chains"]}
NODE_AT = {}
for c in D["chains"]:
    for p, nm in zip(c["pts"], c["nodes"]):
        NODE_AT.setdefault(nm, (p[0], p[2]))

# ------------------------------------------------------------------------------------------------- the frame
A1 = NODE_AT["MXWX_A1"]  # Broadway's start on avenue 1 (stays)
A4 = NODE_AT["MXWX_A4"]  # its node on avenue 4 (stays)
U = unit(sub(A4, A1))  # along Broadway, south-west to north-east
N = (U[1], -U[0])  # across it, + = north-west
TURN = math.degrees(math.atan2(-U[1], U[0]))
WEST, EAST, SOUTH, NORTH = (-1.0, 0.0), (1.0, 0.0), (0.0, 1.0), (0.0, -1.0)


def PW(s, w):
    return add(add(A1, mul(U, s)), mul(N, w))


def SW(p):
    d = sub(p, A1)
    return dot(d, U), dot(d, N)


BOUL = {"width": 52, "lanes": 4, "speed": 55}
STREET = {"width": 36, "lanes": 2, "speed": 45}
LANE = {"width": 24, "lanes": 2, "speed": 30}

# ------------------------------------------------------------------------------------------------- the seams
SEAM = [at(1, 4), at(3, 4), at(3, 7), at(4, 7), at(4, 8), at(5, 8), at(5, 11), at(1, 11)]  # centre lines, clockwise
SEAM_HALF = [18, 26, 18, 18, 18, 18, 18, 18]  # each side's road half width (street 4, avenue 3, street 7, avenue 4 ...)
REMOVED = []
for c in D["chains"]:
    nm = c["name"]
    if nm.startswith("WSt"):
        k = int(nm[3:].split("_")[0])
        i = int(nm.split("_")[1].rstrip("WE"))
        if (5 <= k <= 10 and i <= 2) or (8 <= k <= 10 and i == 3) or (k in (9, 10) and i == 4):
            REMOVED.append(nm)
REMOVED += ["WDiag1E", "WDiag2W", "WDiag2E", "WDiag3W", "WDiag3E", "WDiag4W"]
Z1_REMOVED = ["ZLaneVA", "ZLaneVB"]  # contract Z1's V lane (Grove Lane) through two of the district's blocks
# standing chains cut short at a seam node (their part inside goes): chain -> (its new last node, junction half there)
CUT = {"WAv2": (name_of(at(2, 4)), 36), "WAv3": (name_of(at(3, 7)), 36), "WAv4": (name_of(at(4, 8)), 36)}
# W.Signals rows that go (junctions that no longer stand); the seam's own lit junctions stay
SIGNALS_GONE = [name_of(at(2, 6)), name_of(at(3, 8)), name_of(at(3, 9)), name_of(at(3, 10))]

# ------------------------------------------------------------------------------------------------- the streets
STREETS = []


def street(name, kind, ctrl, rank, label, a, b, radius=300, radii=None, traffic=False, widths_end=None):
    """a street: its control polygon (world), rank (4 Broadway, 3 long streets, 2 cross streets, 1 lanes), the map's
    name, its two ends (a = at ctrl[0], b = at ctrl[-1]); see END KINDS below"""
    pts = fillet(ctrl, radius, 44, 20, radii)
    s = {"name": name, "kind": kind, "ctrl": ctrl, "pts": pts, "rank": rank, "label": label, "a": a, "b": b,
         "traffic": traffic, "widths_end": widths_end}
    STREETS.append(s)
    return s


# END KINDS: {"t": "seam", node, trim} = square onto a seam road on its old street's line (a stop line), as the grid's
# streets; {"t": "port", node, trim, half} = ends on a south seam node covering its box as the cut avenue did (no stop
# line; a junction mark at its end); {"t": "tuck", node} = starts under the standing decks at a standing node at an
# angle (lowStart, tuck); {"t": "tee", "on"} = ends on another new street (a T: it starts there, tucked)
def seam(i, k, trim):
    return {"t": "seam", "node": name_of(at(i, k)), "p": at(i, k), "trim": trim}


def leg(p, d, n=110):
    return add(p, mul(d, n))


def bow_pts(a, b, bow, k=3, peak=0.5):
    """k points between a and b bowed `bow` toward +N, for a gentle arc after the fillet: a parabola (peak 0.5), or a
    cubic with its peak a third of the way from a (peak 1/3: it leaves a steeply and meets b flat) or from b (2/3)"""
    def f(t):
        if peak < 0.4:
            return 6.75 * t * (1 - t) ** 2
        if peak > 0.6:
            return 6.75 * t * t * (1 - t)
        return 4 * t * (1 - t)
    return [add(lerp(a, b, j / (k + 1)), mul(N, bow * f(j / (k + 1)))) for j in range(1, k + 1)]


# BROADWAY (the spine, 52, a painted median): from avenue 1 at its old node to avenue 4 at its old node; 150 on its old
# line at each end (both joints as built), then four straights turning 18, 12, 12, 12, 18 degrees: a bow of 160 to the
# north-west. Five chains WDiagT1 .. 5 (the quest BROADWAY puts a gate over each one's longest box deck)
_r = [0, 18, 6, -6, -18, 0]
_L1 = 360.0
_L2 = (SW(A4)[0] - 400 - 2 * _L1 * math.cos(math.radians(18))) / (2 * math.cos(math.radians(6)))
_lens = [200, _L1, _L2, _L2, _L1, 200]
_v = [(0.0, 0.0)]
for _a, _l in zip(_r, _lens):
    _v.append((_v[-1][0] + _l * math.cos(math.radians(_a)), _v[-1][1] + _l * math.sin(math.radians(_a))))
_v[-1] = SW(A4)
BROAD = street("Broadway", BOUL, [PW(*q) for q in _v], 4, "Broadway", {"t": "tuck", "node": "MXWX_A1", "p": A1},
               {"t": "tuck", "node": "MXWX_A4", "p": A4}, radius=700, traffic=True)


# THE LONG STREETS (36, through at the cross streets): each leaves the east seam due west on its old street's line,
# bends onto Broadway's angle, bows and comes back due west onto avenue 1 (or ends on a cross street)
def long_street(name, east, west, bow, label, traffic=False, west_tee=None, east_tee=None, radius=420, peak=1 / 3, west_leg=140):
    ctrl = []
    if east_tee:
        ctrl.append(east_tee[0])
        a = east_tee[0]
        ea = {"t": "tee", "on": east_tee[1]}
    else:
        ctrl += [east["p"], leg(east["p"], WEST)]
        a = ctrl[-1]
        ea = east
    if west_tee:
        b = west_tee[0]
        wb = {"t": "tee", "on": west_tee[1]}
        tail = [b]
    else:
        b = leg(west["p"], EAST, west_leg)
        wb = west
        tail = [b, west["p"]]
    ctrl += bow_pts(a, b, bow, 5, peak) + tail
    return street(name, STREET, ctrl, 3, label, ea, wb, radius=radius, traffic=traffic)


C2N_TOP = leg(at(2, 4), SOUTH)  # avenue 2's partner leaves street 4 due south
C2N_LOW = at(3, 7)
L5 = long_street("TL5", seam(3, 5, 26), seam(1, 7, 18), 150, "Linden Row")
L6 = long_street("TL6", seam(3, 6, 26), seam(1, 8, 18), 125, "Mill Street", traffic=True)
L7 = long_street("TL7", seam(3, 7, 26), seam(1, 9, 18), 170, "Cooper Street")
L4 = long_street("TL4", None, seam(1, 6, 18), 110, "Rigging Row", east_tee=(PW(SW(C2N_TOP)[0] + 60, 1235), "TC2N"))
L8 = long_street("TL8", seam(4, 8, 18), None, -150, "Wharf Street", west_tee=(PW(870, -230), "TC1"), peak=2 / 3)
L9 = long_street("TL9", seam(5, 9, 18), None, 110, "Quay Street", traffic=True, west_tee=(PW(860, -560), "TC1"))
# street 10's partner: west, then due south onto street 11 at avenue 4's old node (Garden Court goes on south)
_p10 = leg(at(5, 10), WEST)
_q10 = leg(at(4, 11), NORTH, 150)
L10 = street("TL10", STREET, [at(5, 10), _p10] + bow_pts(_p10, _q10, 40, 1) + [_q10, at(4, 11)], 3, "Net Street",
             seam(5, 10, 18), {"t": "port", "node": name_of(at(4, 11)), "p": at(4, 11), "trim": -18, "half": 36}, radius=260)

# THE CROSS STREETS (36, square to Broadway; they give way at every long street)
# C1, the west one: Mercer Court's partner from avenue 1 at street 5 east, then down across the district to street 11 at
# avenue 3's old node (link S3 goes on to the ring); its last leg widens to the link's 52
_c1a = leg(at(1, 5), EAST, 130)
_c1b = leg(at(3, 11), NORTH, 120)
_c1s = SW(_c1a)[0] + 30
C1 = street("TC1", STREET, [at(1, 5), _c1a, PW(_c1s + 40, 700), PW(_c1s + 60, 200), PW(SW(_c1b)[0] + 10, -380), _c1b, at(3, 11)],
            2, "Chandler Avenue", seam(1, 5, 18), {"t": "port", "node": name_of(at(3, 11)), "p": at(3, 11), "trim": 0, "half": 18},
            radius=240, radii={1: 92}, widths_end=52, traffic=True)
# C2: avenue 2's partner from street 4 down to the FIVE-WAY at avenue 3 / street 7 (it starts there, under the decks)
C2N = street("TC2N", STREET, [at(2, 4), C2N_TOP, PW(SW(C2N_LOW)[0] - 60, 520), C2N_LOW], 2, "Grove Avenue",
             seam(2, 4, 18), {"t": "tuck", "node": name_of(C2N_LOW), "p": C2N_LOW}, radius=260)
# avenue 3's partner on from the five-way due south, then down to Quay Street (a T)
_c2s = leg(at(3, 7), SOUTH)
C2S = street("TC2S", STREET, [at(3, 7), _c2s, PW(SW(_c2s)[0] - 20, -300), PW(SW(_c2s)[0] - 25, -600)], 2, "Grove Avenue",
             seam(3, 7, 18), {"t": "tee", "on": "TL9"}, radius=260)
# avenue 4's partner on from street 8 due south to Quay Street (a T)
_c4 = leg(at(4, 8), SOUTH)
C4 = street("TC4", STREET, [at(4, 8), _c4, PW(SW(_c4)[0] - 10, -700)], 2, "Pier Lane", seam(4, 8, 18), {"t": "tee", "on": "TL9"}, radius=220)
# link S2's partner on from street 11 due north up to Broadway (a T)
_c0 = leg(at(2, 11), NORTH)
C0 = street("TC0", STREET, [at(2, 11), _c0, PW(SW(_c0)[0] + 15, 180)], 2, "Tackle Street",
            {"t": "port", "node": name_of(at(2, 11)), "p": at(2, 11), "trim": -18, "half": 36}, {"t": "tee", "on": "Broadway"}, radius=220)
# Ash Crescent's south end goes on east as a lane and swings down into Broadway (a T; the corner it cuts off at A1 is a
# pocket park)
_ash = leg(at(1, 10), EAST, 70)
ASH = street("TAsh", LANE, [at(1, 10), _ash, PW(250, -60)], 1, "Ash Lane", seam(1, 10, 18), {"t": "tee", "on": "Broadway"}, radius=120)
# THE LANES (24) between the small blocks in the middle, staggered: Rope Lane in three pieces, Tar Lane, Net Lane
RA = street("TRopeA", LANE, [PW(1110, 1000), PW(1110, 1350)], 1, "Rope Lane", {"t": "tee", "on": "TL5"}, {"t": "tee", "on": "TL4"})
RB = street("TRopeB", LANE, [PW(1170, 700), PW(1170, 1150)], 1, "Rope Lane", {"t": "tee", "on": "TL6"}, {"t": "tee", "on": "TL5"})
RC = street("TRopeC", LANE, [PW(1080, 450), PW(1080, 900)], 1, "Rope Lane", {"t": "tee", "on": "TL7"}, {"t": "tee", "on": "TL6"})
TA = street("TTar", LANE, [PW(1150, -620), PW(1150, -150)], 1, "Tar Lane", {"t": "tee", "on": "TL9"}, {"t": "tee", "on": "TL8"})
NT = street("TNet", LANE, [PW(1640, -1000), PW(1640, -450)], 1, "Net Lane", {"t": "tee", "on": "TL10"}, {"t": "tee", "on": "TL9"})
BY = {s["name"]: s for s in STREETS}


# ------------------------------------------------------------------------------------------------- junctions
def first_hit(pts, other, from_end):
    """where polyline pts (walked from its end `from_end` = 0 or 1) first meets polyline other: (segment, t, point)"""
    idx = range(len(pts) - 1) if from_end == 0 else range(len(pts) - 2, -1, -1)
    for i in idx:
        best = None
        for j in range(len(other) - 1):
            h = seg_hit(pts[i], pts[i + 1], other[j], other[j + 1])
            if h and (best is None or (h[0] < best[0] if from_end == 0 else h[0] > best[0])):
                best = h
        if best:
            return i, best[0], best[2]
    return None


# the T ends: cut each at the first meeting with its street's middle line (from that end)
for s in STREETS:
    for end in ("a", "b"):
        e = s[end]
        if e["t"] != "tee":
            continue
        other = BY[e["on"]]["pts"]
        pts = s["pts"]
        hit = first_hit(pts, other, 0 if end == "a" else 1)
        if not hit:
            if end == "a":
                pts = [add(pts[0], mul(unit(sub(pts[0], pts[1])), 300))] + pts
            else:
                pts = pts + [add(pts[-1], mul(unit(sub(pts[-1], pts[-2])), 300))]
            hit = first_hit(pts, other, 0 if end == "a" else 1)
        assert hit, "%s: its %s end does not meet %s" % (s["name"], end, e["on"])
        i, t, p = hit
        pts = [p] + pts[i + 1:] if end == "a" else pts[:i + 1] + [p]
        if end == "a" and len(pts) > 2 and length(sub(pts[1], pts[0])) < 6:
            pts.pop(1)
        if end == "b" and len(pts) > 2 and length(sub(pts[-2], pts[-1])) < 6:
            pts.pop(-2)
        # no chord over 44 after the cut
        out = [pts[0]]
        for q in pts[1:]:
            L = length(sub(q, out[-1]))
            n = max(1, math.ceil(L / 44 - 1e-9))
            a0 = out[-1]
            for k in range(1, n + 1):
                out.append(lerp(a0, q, k / n))
        s["pts"] = out
        e["p"] = p

JUNC = []
JN = [0]


def new_junction(p, kind):
    JN[0] += 1
    j = {"name": "MXWT_J%02d" % JN[0], "p": p, "kind": kind, "on": {}}
    JUNC.append(j)
    return j


def is_end_point(s, p):
    return any(length(sub(p, s[e]["p"])) < 1 for e in ("a", "b"))


# every crossing of two streets' middle lines (meetings at the streets' own ends are their T's and seams)
events = {s["name"]: [] for s in STREETS}
for i1 in range(len(STREETS)):
    for i2 in range(i1 + 1, len(STREETS)):
        a, b = STREETS[i1], STREETS[i2]
        for i in range(len(a["pts"]) - 1):
            for j in range(len(b["pts"]) - 1):
                h = seg_hit(a["pts"][i], a["pts"][i + 1], b["pts"][j], b["pts"][j + 1])
                if not h:
                    continue
                p = h[2]
                if is_end_point(a, p) or is_end_point(b, p):
                    continue
                if any(length(sub(p, jj["p"])) < 1 for jj in JUNC):
                    continue
                jn = new_junction(p, "cross")
                events[a["name"]].append((i, h[0], jn))
                events[b["name"]].append((j, h[1], jn))


def put_on(s, p):
    """put point p (on s's line) into s's points: the index it has (a vertex within 3 of it moves onto it)"""
    pts = s["pts"]
    best = min(range(len(pts) - 1), key=lambda i: seg_dist(p, pts[i], pts[i + 1])[0])
    assert seg_dist(p, pts[best], pts[best + 1])[0] < 0.01, "%s: a junction off its line" % s["name"]
    for k in (best, best + 1):
        if length(sub(p, pts[k])) < 1e-6:
            return k
    for k in (best, best + 1):
        if 0 < k < len(pts) - 1 and length(sub(p, pts[k])) < 3 and max(length(sub(p, pts[k - 1])), length(sub(p, pts[k + 1]))) <= 44:
            pts[k] = p
            return k
    pts.insert(best + 1, p)
    for jj in JUNC:
        if s["name"] in jj["on"] and jj["on"][s["name"]] >= best + 1:
            jj["on"][s["name"]] += 1
    return best + 1


for s in STREETS:
    for seg, t, jn in sorted(events[s["name"]], key=lambda e: (e[0], e[1])):
        jn["on"][s["name"]] = put_on(s, jn["p"])

# the T ends: a junction at each (the end point is on the other street's line)
for s in STREETS:
    for end in ("a", "b"):
        e = s[end]
        if e["t"] != "tee":
            continue
        o = BY[e["on"]]
        jn = new_junction(e["p"], "tee")
        jn["on"][s["name"]] = 0 if end == "a" else len(s["pts"]) - 1
        jn["on"][o["name"]] = put_on(o, e["p"])
        e["junction"] = jn["name"]
for s in STREETS:
    for end in ("a", "b"):
        e = s[end]
        if e["t"] in ("seam", "port", "tuck"):
            e["idx"] = 0 if end == "a" else len(s["pts"]) - 1
# re-index the street ends after the insertions
for s in STREETS:
    s["b"]["idx"] = len(s["pts"]) - 1 if "idx" in s["b"] else None
    for jn in JUNC:
        if jn["kind"] == "tee" and s["name"] in jn["on"] and length(sub(s["pts"][-1], jn["p"])) < 1e-6:
            jn["on"][s["name"]] = len(s["pts"]) - 1

# ------------------------------------------------------------------------------------------------- chains
CHAINS = []
MID = [0]


def through_of(jn):
    if jn["kind"] == "tee":
        for n in jn["on"]:
            if 0 < jn["on"][n] < len(BY[n]["pts"]) - 1:
                return n
    ranks = sorted(((BY[n]["rank"], n) for n in jn["on"]), reverse=True)
    assert ranks[0][0] > ranks[1][0], "junction %s: two streets of one rank cross (%s)" % (jn["name"], ranks)
    return ranks[0][1]


for jn in JUNC:
    jn["through"] = through_of(jn)


def make_chain(s, name, pts, start, end, names):
    ch = {"name": name, "street": s["name"], "label": s["label"], "width": s["kind"]["width"], "lanes": s["kind"]["lanes"],
          "speed": s["kind"]["speed"], "pts": pts, "nodes": names, "start": start, "end": end,
          "traffic": s["traffic"], "rank": s["rank"], "junctions": []}
    CHAINS.append(ch)
    return ch


def node_names(s):
    out = []
    tag = s["name"][1:] if s["name"].startswith("T") else "BW"
    for i in range(len(s["pts"])):
        nm = None
        for jn in JUNC:
            if jn["on"].get(s["name"]) == i:
                nm = jn["name"]
        for e, ei in ((s["a"], 0), (s["b"], len(s["pts"]) - 1)):
            if ei == i and e["t"] in ("seam", "port", "tuck"):
                nm = e["node"]
        out.append(nm or "MXWT_%s_%02d" % (tag, i))
    return out


for s in STREETS:
    n = len(s["pts"])
    if s["name"] == "Broadway":
        # five chains, split in the middle of its straights 1 .. 4, each split 75+ from every junction
        jps = [jn["p"] for jn in JUNC if "Broadway" in jn["on"]]
        for r in range(1, 5):
            a0, b0 = PW(*_v[r]), PW(*_v[r + 1])
            m = lerp(a0, b0, 0.5)
            for off in (0, 40, -40, 80, -80, 120, -120):
                q = add(m, mul(unit(sub(b0, a0)), off))
                if all(length(sub(q, jp)) > 75 for jp in jps):
                    m = q
                    break
            put_on(s, m)
            s.setdefault("splits", []).append(m)
        names = node_names(s)
        pts = s["pts"]
        idx = sorted(next(i for i, q in enumerate(pts) if length(sub(q, m)) < 1e-6) for m in s["splits"])
        for k, i in enumerate(idx):
            names[i] = "MXWT_BM%d" % (k + 1)
        bounds = [0] + idx + [len(pts) - 1]
        for c in range(5):
            i0, i1 = bounds[c], bounds[c + 1]
            seg = list(range(i0, i1 + 1)) if c < 4 else list(range(i1, i0 - 1, -1))
            start = s["a"] if c == 0 else (s["b"] if c == 4 else {"t": "mid"})
            ch = make_chain(s, "WDiagT%d" % (c + 1), [pts[i] for i in seg], start, {"t": "mid"}, [names[i] for i in seg])
            # the quest BROADWAY rings the middle of each stretch's LONGEST box deck: the box chord nearest the stretch's
            # middle is made the one longest (every other box chord as long or nearly is halved: two boxes on one line)
            P_ = ch["pts"]
            n_ = len(P_)
            boxes = box_chords(P_)
            arc = [0.0]
            for i in range(n_ - 1):
                arc.append(arc[-1] + length(sub(P_[i + 1], P_[i])))
            # (the last box chord of stretches 1 .. 4, the first of stretch 5, the one at avenue 4: five gates ~370
            # apart; a stretch that starts under an avenue loses its tuck, ~5, off its first chord)
            def eff(i):
                return arc[i + 1] - arc[i] - (6 if (i == 0 and c in (0, 4)) else 0)
            half_ = arc[-1] / 2
            if c < 4:
                cands = [i for i in boxes if (arc[i] + arc[i + 1]) / 2 > half_] or boxes
            else:  # (on its leg off avenue 4, clear of the junction there: 45 .. 170 from the node)
                cands = [i for i in boxes if 45 <= (arc[i] + arc[i + 1]) / 2 <= 170] or boxes
            want = max(cands, key=eff)
            Lw = eff(want)
            for i in sorted((i for i in boxes if i != want and eff(i) > Lw - 1.0), reverse=True):
                ch["pts"].insert(i + 1, lerp(P_[i], P_[i + 1], 0.5))
                ch["nodes"].insert(i + 1, "MXWT_BW%d_h%02d" % (c + 1, i))
        continue
    cuts = {0: s["a"], n - 1: s["b"]}
    for jn in JUNC:
        if s["name"] in jn["on"] and jn["through"] != s["name"]:
            cuts[jn["on"][s["name"]]] = {"t": "minor", "junction": jn["name"]}
    keys = sorted(cuts)
    names = node_names(s)
    tag = s["name"][1:]
    for pi, (a_i, b_i) in enumerate(zip(keys[:-1], keys[1:])):
        ea, eb = cuts[a_i], cuts[b_i]
        sa = ea["t"] in ("minor", "tuck", "tee")
        sb = eb["t"] in ("minor", "tuck", "tee")
        piece = s["pts"][a_i:b_i + 1]
        pn = names[a_i:b_i + 1]
        base = "T" + tag + ("" if len(keys) == 2 else chr(ord("a") + pi))
        if sa and sb:
            # split half way along (inside one segment: both halves end on that segment's line)
            half_len, run = polylen(piece) / 2, 0.0
            for j in range(len(piece) - 1):
                L = length(sub(piece[j + 1], piece[j]))
                if run + L >= half_len:
                    t = min(0.9, max(0.1, (half_len - run) / L))
                    break
                run += L
            m = lerp(piece[j], piece[j + 1], t)
            MID[0] += 1
            mname = "MXWT_M%02d" % MID[0]
            make_chain(s, base + "1", piece[:j + 1] + [m], ea, {"t": "mid"}, pn[:j + 1] + [mname])
            make_chain(s, base + "2", piece[j + 1:][::-1] + [m], eb, {"t": "mid"}, pn[j + 1:][::-1] + [mname])
        elif sb and not sa:
            make_chain(s, base, piece[::-1], eb, ea, pn[::-1])
        else:
            make_chain(s, base, piece, ea, eb, pn)


# ------------------------------------------------------------------------------------------------- trims, tucks, marks
def stand_deck(nm, cut_at=None):
    c = STAND[nm]
    pts = [(p[0], 0.0, p[2]) for p in c["pts"]]
    t0, t1 = c.get("trim0"), c.get("trim1")
    if cut_at:
        k = c["nodes"].index(cut_at)
        pts = pts[:k + 1]
        t1 = -18
    return deck(pts, c["width"], t0, t1, c.get("lowStart", False), c.get("closed", False))[2]


def chain_deck(ch):
    pts = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    return deck(pts, ch["width"], ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))[2]


def dir_at(pts, i):
    return unit(sub(pts[min(len(pts) - 1, i + 1)], pts[max(0, i - 1)]))


for ch in CHAINS:
    for end, key in ((ch["start"], "trim0"), (ch["end"], "trim1")):
        if end["t"] == "seam":
            ch[key] = end["trim"]
            ch["stop0" if key == "trim0" else "stop1"] = True
        elif end["t"] == "port":
            if end["trim"]:
                ch[key] = end["trim"]
            ch["junctions"].append({"i": 1 if key == "trim0" else len(ch["pts"]), "half": end["half"]})

JBY = {j["name"]: j for j in JUNC}
for ch in CHAINS:
    for i, nm in enumerate(ch["nodes"]):
        jn = JBY.get(nm)
        if not jn or not (0 < i < len(ch["nodes"]) - 1) or jn["through"] != ch["street"]:
            continue
        t = dir_at(ch["pts"], i)
        H = ch["width"] / 2
        half = 0
        for other, oi in jn["on"].items():
            if other == ch["street"]:
                continue
            d = dir_at(BY[other]["pts"], oi)
            sn, cs = max(abs(cross(t, d)), 0.2), abs(dot(t, d))
            half = max(half, BY[other]["kind"]["width"] / 2 / sn + H * cs / sn)
        ch["junctions"].append({"i": i + 1, "half": round(half, 2)})

PROBLEMS_EARLY = []
STAND_AT = {
    "MXWX_A1": stand_deck("WAv1"),
    "MXWX_A4": stand_deck("WAv4", cut_at=name_of(at(4, 8))),
    name_of(at(3, 7)): stand_deck("WAv3", cut_at=name_of(at(3, 7))) + stand_deck("WSt7_3"),
}
for ch in CHAINS:
    st = ch["start"]
    if st["t"] not in ("minor", "tee", "tuck"):
        continue
    nm = ch["nodes"][0]
    d = unit(sub(ch["pts"][1], ch["pts"][0]))
    if st["t"] == "tuck":
        quads = list(STAND_AT[nm])
        for o in CHAINS:
            if o is not ch and o["nodes"][0] == nm and o["start"]["t"] == "seam":
                quads += chain_deck(o)
    else:
        jn = JBY[nm]
        quads = []
        for o in CHAINS:
            if o["street"] == jn["through"] and nm in o["nodes"]:
                quads += chain_deck(o)
    r = joint(ch["pts"][0], d, ch["width"] / 2, quads)
    assert r, "%s: no joint at %s" % (ch["name"], nm)
    tuck, box = r
    # its first chord must outrun the tuck (40_roads moves the first point `tuck` along it): a short first chord (a
    # junction put in next to a vertex) is re-chorded: one straight chord from the junction to the point tuck + 8 along
    # (at most 1.5 off the old line), the joint measured again along it
    for _ in range(3):
        if length(sub(ch["pts"][1], ch["pts"][0])) >= tuck + 3:
            break
        want = min(44.0, tuck + 8)
        run, k = 0.0, 0
        while k < len(ch["pts"]) - 1 and run + length(sub(ch["pts"][k + 1], ch["pts"][k])) < want:
            run += length(sub(ch["pts"][k + 1], ch["pts"][k]))
            k += 1
        if k >= len(ch["pts"]) - 1 or any(ch["nodes"][i] in JBY for i in range(1, k + 1)):
            PROBLEMS_EARLY.append("%s: its first chord is shorter than its tuck (%.1f)" % (ch["name"], tuck))
            break
        seg = length(sub(ch["pts"][k + 1], ch["pts"][k]))
        q = lerp(ch["pts"][k], ch["pts"][k + 1], (want - run) / seg)
        if length(sub(q, ch["pts"][k + 1])) < 2:
            q, drop = ch["pts"][k + 1], k + 1
        else:
            drop = k
        keep_name = ch["nodes"][1]
        ch["pts"] = [ch["pts"][0], q] + ch["pts"][drop + 1:]
        ch["nodes"] = [ch["nodes"][0], keep_name if drop == k else ch["nodes"][drop]] + ch["nodes"][drop + 1:]
        for j in ch["junctions"]:
            if j["i"] > 1:
                j["i"] -= drop - 1
        d = unit(sub(ch["pts"][1], ch["pts"][0]))
        r = joint(ch["pts"][0], d, ch["width"] / 2, quads)
        assert r, "%s: no joint at %s after re-chording" % (ch["name"], nm)
        tuck, box = r
    else:
        if length(sub(ch["pts"][1], ch["pts"][0])) < tuck + 3:
            PROBLEMS_EARLY.append("%s: its first chord is shorter than its tuck (%.1f)" % (ch["name"], tuck))
    ch["trim0"] = tuck
    ch["lowStart"] = True
    ch["junctions"].insert(0, {"i": 1, "half": round(box, 2)})
    ch["tuck"] = (round(tuck, 2), round(box, 2))

for ch in CHAINS:
    s = BY[ch["street"]]
    if s.get("widths_end") and ch["end"]["t"] == "port":
        w = [float(ch["width"])] * len(ch["pts"])
        w[-1] = float(s["widths_end"])
        w[-2] = (ch["width"] + s["widths_end"]) / 2
        ch["widths"] = w

# ------------------------------------------------------------------------------------------------- its own checks
PROBLEMS = list(PROBLEMS_EARLY)
seen = {}
for ch in CHAINS:
    pts = ch["pts"]
    for i in range(len(pts) - 1):
        L = length(sub(pts[i + 1], pts[i]))
        if not (0.5 <= L <= 44.01):
            PROBLEMS.append("%s: a chord of %.2f at %s" % (ch["name"], L, ch["nodes"][i]))
    assert len(set(ch["nodes"])) == len(ch["nodes"]), ch["name"] + ": a node twice"
    for nm, p in zip(ch["nodes"], pts):
        if nm in seen:
            assert length(sub(seen[nm], p)) < 1e-6, "node %s in two places" % nm
        seen[nm] = p
    if ch["start"]["t"] in ("minor", "tee"):
        L0 = polylen(pts)
        if L0 < ch["tuck"][0] + ch["tuck"][1] + 20:
            PROBLEMS.append("%s: shorter (%.0f) than its joint (%s)" % (ch["name"], L0, ch["nodes"][0]))


def drift(s):
    pts = s["pts"]
    a, b = pts[0], pts[-1]
    nrm = right(unit(sub(b, a)))
    ds = [dot(sub(p, a), nrm) for p in pts]
    return max(ds) - min(ds)


summary = {"turn": round(TURN, 2), "chains": len(CHAINS), "junctions": len(JUNC), "removed": len(REMOVED) + len(Z1_REMOVED),
           "length": round(sum(polylen(c["pts"]) for c in CHAINS))}
out = {
    "frame": {"A1": A1, "A4": A4, "U": U, "N": N, "turn": TURN},
    "seam": SEAM, "seam_half": SEAM_HALF, "removed": REMOVED, "z1_removed": Z1_REMOVED, "cut": CUT, "signals_gone": SIGNALS_GONE,
    "streets": [{"name": s["name"], "label": s["label"], "rank": s["rank"], "width": s["kind"]["width"], "pts": s["pts"],
                 "traffic": s["traffic"], "a": s["a"], "b": s["b"], "length": polylen(s["pts"]), "drift": drift(s)} for s in STREETS],
    "junctions": [{"name": j["name"], "p": j["p"], "kind": j["kind"], "through": j["through"], "on": j["on"]} for j in JUNC],
    "chains": CHAINS, "summary": summary, "problems": PROBLEMS,
}
with open(os.path.join(OUT, "z1b_district.json"), "w") as f:
    json.dump(out, f)

if __name__ == "__main__":
    for s in STREETS:
        print("%-9s %-16s %5.0f long  drift %4.0f  pts %3d" % (s["name"], s["label"], polylen(s["pts"]), drift(s), len(s["pts"])))
    for ch in CHAINS:
        print("  %-10s %3d pts %5.0f  %s -> %s  t0 %s t1 %s  junc %d %s" % (
            ch["name"], len(ch["pts"]), polylen(ch["pts"]), ch["nodes"][0], ch["nodes"][-1], ch.get("trim0"), ch.get("trim1"),
            len(ch["junctions"]), ch.get("tuck", "")))
    for j in JUNC:
        print("  %s %-5s (%.0f, %.0f) through %s on %s" % (j["name"], j["kind"], j["p"][0], j["p"][1], j["through"], j["on"]))
    print(summary)
    print("PROBLEMS", len(PROBLEMS))
    for p in PROBLEMS:
        print("  ", p)
