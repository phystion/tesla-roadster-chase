r"""tools/z2b_gen.py (contract Z2b, 2026-11-23: contracts/Zb_city_district.md): JACKPOT CITY'S SOUTH HALF RE-LAID AS A STAR,
"STARBURST". Its roads (chains with their nodes, trims, tucks, junction marks, widths, traffic sets), written to
tools/z2b_data/z2b_roads.json for tools/z2b_blocks.py (the blocks, sidewalks, lots, buildings) and tools/z2b_layout.py.

The district: the four south blocks of the Jackpot grid, inside the seams AvWest (x -300), the wide street (z -5,480),
AvEast (x 1,300) and street 0 (z -4,200); those four streets stay as they stand. In the middle, on the Strip's line, a
grand circus (radius 130, 40 wide) at the old crossing (400, -4,840); six avenues radiate from it: the Strip itself north
and south (52, the spine, straight under NEON MILE's four gates there) and four streets at 60, 120, 240 and 300 degrees
(36); two ring streets cross them, the Crown Ring (radius 320) and the Golden Ring (radius 500, the rim, 36); the rays
end on the rim; on the east side two lanes (24) carry the north-east and south-east avenues on past the rim and hook
round into the east leg; the old cross street's line z -4,840 comes in from each avenue as a leg to the rim.
    python -I tools/z2b_gen.py
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from z2b_geom import (add, sub, mul, dot, cross, length, dist, unit, lerp, right, deck_quads, deck_edge, joint, sat,  # noqa: E402
                      seg_dist, trimmed)

DATA = os.path.join(HERE, "z2b_data")
BUILT = json.load(open(os.path.join(DATA, "main_built.json")))
STAND = {c["name"]: c for c in BUILT["chains"]}

O = (400.0, -4840.0)  # the circus's centre: the old Strip crossing MXJ_400_m4840
R0, W0 = 130.0, 40  # the circus
R1, W1 = 320.0, 36  # the Crown Ring
R2, W2 = 500.0, 36  # the Golden Ring (the rim)
# the six avenues' azimuths (degrees clockwise from north, -z): the Strip north and south; the four others at unequal
# angles (sectors 56, 66, 58, 56, 66, 58: no two wedges side by side alike), turned half a turn into each other
RAYS = [0, 56, 122, 180, 236, 302]
LEGS = [90, 270]  # the old cross street's line (z -4,840) meets the rim here
LANE_W, LANE_SP = 24, 30


def polar(r, th):
    a = math.radians(th)
    return (O[0] + r * math.sin(a), O[1] - r * math.cos(a))


def P3(p):
    return [round(p[0], 2), 0, round(p[1], 2)]


CH = []  # the new chains, in laying order
NODE = {}  # node name -> (x, z)
for c in BUILT["chains"]:
    for i, n in enumerate(c["nodes"]):
        NODE.setdefault(n, (c["pts"][i][0], c["pts"][i][2]))
NEW_NODES = set()


def node(name, p):
    assert name not in NODE or name in NEW_NODES, name + " is a standing node"
    NODE[name] = (round(p[0], 2), round(p[1], 2))
    NEW_NODES.add(name)
    return name


def chain(name, label, width, lanes, speed, pts, nodes, tr=None, lamp=300, **kw):
    """tr: the traffic sets the chain belongs to ('A' the delivered, 'B' and 'C' the fallbacks)"""
    assert len(pts) == len(nodes), name
    c = {"name": name, "label": label, "kind": "road", "width": width, "lanes": lanes, "speed": speed,
         "pts": [P3(p) for p in pts], "nodes": list(nodes), "tr": tr or "", "lampStep": lamp, "junctions": [],
         "root": "MXMain", "district": "Jackpot"}
    c.update(kw)
    CH.append(c)
    return c


def mark(c, i, half):
    """a junction mark at point i (1-based, 40_roads'): no paint +- (half + 1.5), no lamp +- (half + 16)"""
    c["junctions"].append({"i": i, "half": round(half, 2)})


def ring(fixed, R, max_chord, odd=False):
    """a ring's vertices (azimuth, stretch, index in it, chords in it), clockwise from fixed[0], with a vertex on every
    fixed azimuth and even chords between two fixed ones, each at most max_chord (odd: an odd count of chords, so a
    joint can sit in the middle one)"""
    out = []
    step = math.degrees(2 * math.asin(max_chord / (2 * R)))
    for k in range(len(fixed)):
        a0 = fixed[k]
        a1 = fixed[(k + 1) % len(fixed)] + (360 if k == len(fixed) - 1 else 0)
        n = math.ceil((a1 - a0) / step - 1e-9)
        if odd and n % 2 == 0:
            n += 1
        for j in range(n):
            out.append((a0 + (a1 - a0) * j / n, k, j, n))
    return out


# ------------------------------------------------------------------------------------------------------------- nodes
CIRC = ring(RAYS, R0, 34)
SC = [node("MXJ_SC%02d" % k, polar(R0, a)) for k, (a, _, _, _) in enumerate(CIRC)]
SC_AT = {round(a, 6): SC[k] for k, (a, _, _, _) in enumerate(CIRC)}
INR = ring(RAYS, R1, 44, odd=True)
def even(pt):
    """a point on the 0.02 grid: the middle of two such points lies on the 0.01 grid the layout writes, so two chains
    meeting end to end there are exactly in line"""
    return (round(pt[0] / 0.02) * 0.02, round(pt[1] / 0.02) * 0.02)


SI = [node("MXJ_SI%02d" % k, even(polar(R1, a))) for k, (a, _, _, _) in enumerate(INR)]
SI_AT = {round(a, 6): SI[k] for k, (a, _, _, _) in enumerate(INR)}
# THE RIM: every junction on it (the six avenues, the two legs) sits in the middle of a straight chord: 64 long where
# the Strip crosses (the rim's own tuck under the Strip's 52 is 24: its first piece must be longer), 40 elsewhere; even
# chords of 40 or less between
JCHORD = {a: (64.0 if a in (0, 180) else 40.0) for a in RAYS + LEGS}


def ring_mid(fixed, R, max_chord):
    out = []  # (kind, azimuth): kind "J" a junction (its node on the chord's middle), "V" a vertex on the circle
    step = math.degrees(2 * math.asin(max_chord / (2 * R)))
    n = len(fixed)
    for k in range(n):
        a = fixed[k]
        b = fixed[(k + 1) % n] + (360 if k == n - 1 else 0)
        da = math.degrees(math.asin(JCHORD[a % 360] / 2 / R))
        db = math.degrees(math.asin(JCHORD[b % 360] / 2 / R))
        s0, s1 = a + da, b - db
        m = math.ceil((s1 - s0) / step - 1e-9)
        out.append(("J", a, da))
        for j in range(m + 1):
            out.append(("V", s0 + (s1 - s0) * j / m, 0))
    return out


RIM = ring_mid(sorted(RAYS + LEGS), R2, 40)
# (the Strip's crossings with the rim carry the grid's own names: MXJ_<x>_<z>; the south one is lit and takes the place in
# RoadNetwork.Signals of the old crossing it replaces, MXJ_400_m4840, so no other lit junction's offset moves)
STRIP_X = {0: "MXJ_400_m5340", 180: "MXJ_400_m4340"}
SO = []
_pos = [even(polar(R2, a)) if kind == "V" else None for (kind, a, da) in RIM]
for k, (kind, a, da) in enumerate(RIM):
    if kind == "J":
        # (exactly the middle of its straight chord's two ends)
        mid = lerp(_pos[k - 1], _pos[(k + 1) % len(RIM)], 0.5)
        assert abs(math.hypot(mid[0] - O[0], mid[1] - O[1]) - R2 * math.cos(math.radians(da))) < 0.05
        SO.append(node(STRIP_X.get(round(a % 360, 6), "MXJ_SOJ%03d" % round(a % 360)), mid))
    else:
        SO.append(node("MXJ_SO%02d" % k, _pos[k]))
SO_AT = {round(a % 360, 6): SO[k] for k, (kind, a, da) in enumerate(RIM) if kind == "J"}


def at(table, a):
    return table[round(a % 360, 6)]


def P(n):
    return NODE[n]


def subdiv(pts, names, tag, pieces, first=None):
    """the line pts / names with every segment k cut into pieces[k] equal pieces (a new node at each cut, named tag + a
    running number): a straight stretch in pieces short enough for its heights to follow the ground (contract G1).
    first: the first piece this long (a road that starts under another's deck keeps its tuck in its first piece)"""
    run = 0
    if first:
        q = add(pts[0], mul(unit(sub(pts[1], pts[0])), first))
        pts = [pts[0], q] + list(pts[1:])
        names = [names[0], node("%s%02d" % (tag, 0), q)] + list(names[1:])
        pieces = [1] + list(pieces)
    op, on = [pts[0]], [names[0]]
    for k in range(len(pts) - 1):
        n = pieces[k] if k < len(pieces) else 1
        for j in range(1, n):
            run += 1
            q = lerp(pts[k], pts[k + 1], j / n)
            op.append(q)
            on.append(node("%s%02d" % (tag, run), q))
        op.append(pts[k + 1])
        on.append(names[k + 1])
    return op, on


# the Strip's joint with its standing part north: 1,200 studs (5 lamp steps, 40 paint periods) north of where today's
# JStrip's deck begins (z -4,182), so every lamp and dash of it north of the district stays where it stands
SJN = node("MXJ_SJN", (400, -5382))
XE = node("MXJ_SXE", (1150, -4840))  # the east leg's crossing with the two hooks

# ------------------------------------------------------------------------------------------------------------- chains
# 1. THE CIRCUS: one closed chain, clockwise from the north; the six avenues give way to it
circ = chain("JStarCircus", "Jackpot Circus", W0, 2, 40, [P(n) for n in SC] + [P(SC[0])], SC + [SC[0]], tr="ABC", lamp=300, closed=True)

# 2. THE STRIP, north and south of the circus (the spine): straight on x 400 through both rings
north = chain("JStarN", "The Strip", 52, 4, 70, [P(SC[0]), P(at(SI_AT, 0)), P(at(SO_AT, 0)), P(SJN)], [SC[0], at(SI_AT, 0), at(SO_AT, 0), SJN],
              tr="ABC", lamp=240, lowStart=True)
s0 = at(SC_AT, 180)
south = chain("JStarS", "The Strip", 52, 4, 70, [P(s0), P(at(SI_AT, 180)), P(at(SO_AT, 180)), P("MXJ_400_m4200")],
              [s0, at(SI_AT, 180), at(SO_AT, 180), "MXJ_400_m4200"], tr="ABC", lamp=240, lowStart=True, trim1=-18)
# the standing Strip north of the joint, laid again from it (its own options; its first piece starts at the joint)
js = STAND["JStrip"]
k = js["nodes"].index("MXJ_400_m5480")
strip = {"name": "JStrip", "label": "The Strip", "kind": "road", "width": js["width"], "lanes": js["lanes"], "speed": js["speed"],
         "pts": [P3(P(SJN))] + [[p[0], p[1], p[2]] for p in js["pts"][k:]], "nodes": [SJN] + js["nodes"][k:], "tr": "standing",
         "lampStep": js["lampStep"], "junctions": [{"i": j["i"] - k + 1, "half": j["half"]} for j in js["junctions"] if j["i"] - 1 >= k],
         "root": js["root"], "district": js["district"], "trim1": js["trim1"], "again": True}
CH.append(strip)

# 3. THE FOUR DIAGONAL AVENUES (36): from the circus out through the Crown Ring to a joint (radius 410), and from the
# rim in to it (they give way at both ends)
DIAG = {1: ("Ace Avenue", "NE"), 2: ("King Avenue", "SE"), 4: ("Queen Avenue", "SW"), 5: ("Jack Avenue", "NW")}
rayA, rayB, SRM = {}, {}, {}
for m, (lab, tag) in DIAG.items():
    th = RAYS[m]
    SRM[m] = node("MXJ_SRM%d" % m, polar(410, th))
    trs = {1: "AB", 4: "A"}.get(m)
    pa, na_ = subdiv([P(at(SC_AT, th)), P(at(SI_AT, th)), P(SRM[m])], [at(SC_AT, th), at(SI_AT, th), SRM[m]], "MXJ_SR%da" % m, [8, 6], first=38)
    rayA[m] = chain("JStarRay%sa" % tag, lab, 36, 2, 45, pa, na_, tr=trs, lowStart=True)
    pb, nb_ = subdiv([P(at(SO_AT, th)), P(SRM[m])], [at(SO_AT, th), SRM[m]], "MXJ_SR%db" % m, [4], first=30)
    rayB[m] = chain("JStarRay%sb" % tag, lab, 36, 2, 45, pb, nb_, tr=trs, lowStart=True)

# 4. THE CROWN RING: each stretch between two avenues gives way at both ends: two chains meeting end to end in its
# middle chord (a: clockwise from avenue m, b: counter-clockwise from avenue m+1)
ina, inb, SIM = {}, {}, {}
for m in range(6):
    seg = [kk for kk, (a, s, j, n) in enumerate(INR) if s == m]
    n = INR[seg[0]][3]
    vs = [SI[kk] for kk in seg] + [SI[(seg[-1] + 1) % len(SI)]]  # ray m .. ray m+1
    h = (n - 1) // 2
    SIM[m] = node("MXJ_SIM%d" % m, lerp(P(vs[h]), P(vs[h + 1]), 0.5))
    na = vs[: h + 1] + [SIM[m]]
    nb = list(reversed(vs[h + 1:])) + [SIM[m]]
    ina[m] = chain("JStarIn%da" % m, "Crown Ring", W1, 2, 45, [P(x) for x in na], na, lowStart=True)
    inb[m] = chain("JStarIn%db" % m, "Crown Ring", W1, 2, 45, [P(x) for x in nb], nb, lowStart=True)


# 5. THE GOLDEN RING (the rim): runs on through where the diagonal avenues end and the lanes and legs begin; gives way
# to the Strip only. Six chains, each joint at a junction in the middle of its straight chord: east Ea (from the Strip
# north, clockwise to Ace Avenue), Emid (Ace Avenue to Spade Street: AI traffic in sets A and B), Eb (from the Strip south,
# counter-clockwise through King Avenue to Spade Street); west Wb (from the Strip south, clockwise to Queen Avenue), Wmid
# (Queen Avenue to Club Street: traffic in set A), Wa (from the Strip north, counter-clockwise through Jack Avenue to
# Club Street)
def rim_idx(a):
    return SO.index(at(SO_AT, a))


def rim_cw(a0, a1):
    """the rim's nodes clockwise from the junction at a0 to the one at a1"""
    i0, i1 = rim_idx(a0), rim_idx(a1)
    if i1 <= i0:
        i1 += len(SO)
    return [SO[k % len(SO)] for k in range(i0, i1 + 1)]


rims = {}
seqs = {
    "Ea": (rim_cw(0, RAYS[1]), "", True),
    "Emid": (rim_cw(RAYS[1], 90), "AB", False),
    "Eb": (list(reversed(rim_cw(90, 180))), "", True),
    "Wb": (rim_cw(180, RAYS[4]), "", True),
    "Wmid": (rim_cw(RAYS[4], 270), "A", False),
    "Wa": (list(reversed(rim_cw(270, 360))), "", True),
}
for key in ("Ea", "Emid", "Eb", "Wb", "Wmid", "Wa"):
    nn, trs, low = seqs[key]
    rims[key] = chain("JStarOut" + key, "Golden Ring", W2, 2, 45, [P(x) for x in nn], nn, tr=trs, lowStart=low)

# 6. THE LEGS: the old cross street's line from the rim's east and west points to the avenues' T's (as JSt1_1 / JSt1_0
# met them: square, 18 short of the node, a stop line)
LVE = node("MXJ_SLVE", (1242, -4840))  # (58 short of AvEast's node: the leg level from its trim on for 40, contract G1)
LVW = node("MXJ_SLVW", (-242, -4840))
pe, ne_ = subdiv([P(at(SO_AT, 90)), P(XE), P(LVE), P("MXJ_1300_m4840")], [at(SO_AT, 90), XE, LVE, "MXJ_1300_m4840"], "MXJ_SFE", [21, 4, 1], first=32)
feedE = chain("JStarFeedE", "Spade Street", 36, 2, 45, pe, ne_, tr="AB", lowStart=True, trim1=18, stop1=True)
pw, nw_ = subdiv([P(at(SO_AT, 270)), P(LVW), P("MXJ_m300_m4840")], [at(SO_AT, 270), LVW, "MXJ_m300_m4840"], "MXJ_SFW", [11, 1], first=32)
feedW = chain("JStarFeedW", "Club Street", 36, 2, 45, pw, nw_, tr="A", lowStart=True, trim1=18, stop1=True)

# 7. THE HOOKS (24, lanes): Ace Avenue and King Avenue go on past the rim as lanes that hook round into the east leg:
# 60 studs straight on, a turn (10 chords) till they head along x 1,150, then straight to the leg's crossing
L1 = 60.0


def rotv(v, ang):
    c, s = math.cos(ang), math.sin(ang)
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def hook(th, sign):
    """sign +1: from the rim at th clockwise round till it heads south; -1: counter-clockwise till it heads north"""
    S = P(at(SO_AT, th))  # (the rim's junction node, on its straight chord)
    d0 = (math.sin(math.radians(th)), -math.cos(math.radians(th)))
    turn = math.radians(180 - th) if sign > 0 else math.radians(th)
    P1 = add(S, mul(d0, L1))
    n0 = mul(right(d0), sign)  # from P1 toward the turn's centre
    e = rotv((-n0[0], -n0[1]), sign * turn)  # the turn's end from its centre, per unit radius
    Rh = (P(XE)[0] - P1[0]) / (n0[0] + e[0])
    Cc = add(P1, mul(n0, Rh))
    pts = [S, lerp(S, P1, 0.5), P1]  # (the straight on past the rim in two chords)
    n = 10
    for kk in range(1, n + 1):
        pts.append(add(Cc, mul(rotv((-n0[0], -n0[1]), sign * turn * kk / n), Rh)))
    return pts, Rh, Cc


hooks = {}
for m, sign, tag, lab in ((1, 1, "N", "Diamond Lane"), (2, -1, "S", "Heart Lane")):
    hp, Rh, Cc = hook(RAYS[m], sign)
    end = hp[-1]
    assert abs(end[0] - P(XE)[0]) < 0.05, ("hook end", end)
    assert dist(hp[0], hp[2]) > 44 and dist(hp[1], hp[2]) <= 44
    assert abs(end[1] - P(XE)[1]) > 40, ("hook end too near the leg", end)
    mid = node("MXJ_SHM" + tag, (P(XE)[0], (end[1] + P(XE)[1]) / 2))
    hp.append(lerp(end, P(mid), 0.5))  # (the straight down to the joint in two chords)
    names = [at(SO_AT, RAYS[m])] + [node("MXJ_SH%s%02d" % (tag, kk), hp[kk]) for kk in range(1, len(hp))] + [mid]
    hooks[tag + "a"] = chain("JStarHook%sa" % tag, lab, LANE_W, 2, LANE_SP, hp + [P(mid)], names, lowStart=True, lamp=300, radius=round(Rh, 2))
    pbh, nbh = subdiv([P(XE), P(mid)], [XE, mid], "MXJ_SHB%s" % tag, [2], first=32)
    hooks[tag + "b"] = chain("JStarHook%sb" % tag, lab, LANE_W, 2, LANE_SP, pbh, nbh, lowStart=True, lamp=300)

# 8. THE WEST LANES (24): Queen Avenue and Jack Avenue go on past the rim as lanes, each ending in a turning court
# (radius 22, flush with the decks, laid by 72_district_J.lua) short of AvWest
COURT_R = 22.0
lanes = {}
for m, tag, lab in ((5, "NW", "Chip Lane"), (4, "SW", "Token Lane")):
    end = polar(700, RAYS[m])
    nm = node("MXJ_SL" + tag, end)
    pl_, nl_ = subdiv([P(at(SO_AT, RAYS[m])), end], [at(SO_AT, RAYS[m]), nm], "MXJ_SL%s" % tag, [17], first=32)
    lanes[tag] = chain("JStarLane" + tag, lab, LANE_W, 2, LANE_SP, pl_, nl_, lowStart=True,
                       lamp=300, court={"r": COURT_R, "at": [round(end[0], 2), round(end[1], 2)]})

# ------------------------------------------------------------------------------------------------------------- tucks
# a road that gives way starts at its junction under the deck of the road that runs on there (lowStart; its trim0 the
# tuck by the joint rule; a junction mark at its first point over the junction's box)
THROUGH = {}  # node -> the chain names that run on through it there (or meet end to end there, square, on a straight)
for c in CH:
    for i, n in enumerate(c["nodes"]):
        if c.get("closed") or 0 < i < len(c["nodes"]) - 1 or not (i == 0 and c.get("lowStart")):
            if i == len(c["nodes"]) - 1 and not c.get("closed") and n not in SO_AT.values():
                continue  # (a chain's far end: no road runs on there but at the rim's own joints)
            THROUGH.setdefault(n, []).append(c["name"])
for c in BUILT["chains"]:
    if c["name"] in ("JStrip", "JSt1_0", "JSt1_1", "JDriveW2", "JCourtE2"):
        continue
    for i, n in enumerate(c["nodes"]):
        if 0 < i < len(c["nodes"]) - 1:
            THROUGH.setdefault(n, []).append(c["name"])
BYNAME = {c["name"]: c for c in CH}
for c in BUILT["chains"]:
    BYNAME.setdefault(c["name"], c)

TUCKS = {}
for c in CH:
    if not c.get("lowStart"):
        continue
    n0 = c["nodes"][0]
    runs = sorted(set(t for t in THROUGH.get(n0, []) if t != c["name"]))
    assert runs, c["name"] + ": nothing runs on through " + n0
    quads = []
    for t in runs:
        quads += deck_quads(BYNAME[t])
    p0, p1 = (c["pts"][0][0], c["pts"][0][2]), (c["pts"][1][0], c["pts"][1][2])
    d = unit(sub(p1, p0))
    h = (c["widths"][0] if c.get("widths") else c["width"]) / 2
    jt = joint(p0, d, h, quads)
    assert jt, c["name"] + ": its start is not under " + "/".join(runs)
    tuck, clear = jt
    assert dist(p0, p1) > tuck + 0.5, c["name"] + ": its first chord is shorter than its tuck"
    c["trim0"] = tuck
    c["junctions"].insert(0, {"i": 1, "half": round(clear - tuck - 1.5, 2)})
    TUCKS[c["name"]] = (runs, tuck, clear)

# junction marks wherever a road of another name meets this chain at one of its points (the other's half width there);
# a tucked start has its own (the box)
for c in CH:
    if c.get("again"):
        continue
    for i, n in enumerate(c["nodes"]):
        if i == 0 and c.get("lowStart"):
            continue
        others = [o for o in CH if o is not c and n in o["nodes"] and o["label"] != c["label"]]
        if others and not any(j["i"] == i + 1 for j in c["junctions"]):
            mark(c, i + 1, max(o["width"] / 2 for o in others))
# the south Strip's end over the seam crossing (as JStrip's first mark there: 36)
mark(south, 4, 36)
for c in CH:
    c["junctions"].sort(key=lambda j: j["i"])

# ------------------------------------------------------------------------------------------------------------- heights
import z2b_heights as HT  # noqa: E402

HEIGHT_NOTES = []


def lines_of():
    """the district's lines: chains meeting end to end joined (the Crown Ring's stretches, each diagonal avenue, each
    hook); the circus and the Strip are not lines (level at 0)"""
    out = []
    for m in range(6):
        out.append([(ina[m], False), (inb[m], True)])
    for m in rayA:
        out.append([(rayA[m], False), (rayB[m], True)])
    for k in ("N", "S"):
        out.append([(hooks[k + "a"], False), (hooks[k + "b"], True)])
    for key in rims:
        out.append([(rims[key], False)])
    out.append([(feedE, False)])
    out.append([(feedW, False)])
    for tag in lanes:
        out.append([(lanes[tag], False)])
    return out


LEVEL0 = {"JStarCircus", "JStarN", "JStarS", "JStrip"}
SEAM_NODES = {"MXJ_1300_m4840", "MXJ_m300_m4840", "MXJ_400_m4200", "MXJ_SJN"}
LEVEL_FROM = {"MXJ_SLVE", "MXJ_SLVW"}  # (the legs level from here to the seam: fixed at 0, no landing of their own)
KICK = {"lane": "JStarLaneNW", "at": 110.0, "up": 50.0, "down": 30.0, "h": 4.2}  # THE KICKER on Chip Lane (studs along it)
WELL = {"lane": "JStarLaneSW", "y": -12.0}  # THE WELL: Token Lane down into a sunken turning court
CLUB_T = -5.0  # (the rim's Club Street T: Club Street climbs from it to AvWest's level in 110 studs)


def node_target(n):
    """a node's height before the solver: the field; the causeway (the Crown Ring's west half) and the level things at 0"""
    x, z = NODE[n]
    if n in SEAM_NODES or n in LEVEL_FROM or n in set(SC):
        return 0.0
    if n == at(SO_AT, 270):
        return CLUB_T
    if n in SI or n.startswith("MXJ_SIM"):
        a = (math.degrees(math.atan2(x - O[0], -(z - O[1])))) % 360
        if a >= 180 - 1e-6 or a <= 1e-6:
            return 0.0  # (THE CAUSEWAY: the Crown Ring's west half, level across the wash)
    return HT.field(x, z)


def kicker(c, s):
    """THE KICKER's lift at s studs along Chip Lane: a ramp up (vertical curve in), the crest, a short fall"""
    d = s - KICK["at"]
    if -KICK["up"] <= d <= 0:
        return KICK["h"] * (1 + d / KICK["up"])
    if 0 < d <= KICK["down"]:
        return KICK["h"] * (1 - d / KICK["down"])
    return 0.0


# every node shared by two lines (or a line and a level chain) is a junction (or a seam's end): fixed at its target with
# its neighbours along every line (the landing: level across the junction's box)
LINES = lines_of()
inline = {}
for li, ln in enumerate(LINES):
    for c, rv in ln:
        for n in c["nodes"]:
            inline.setdefault(n, set()).add(li)
for c in CH:
    if c["name"] in LEVEL0:
        for n in c["nodes"]:
            inline.setdefault(n, set()).add(-1)
JUNCTION = {n for n, ls in inline.items() if len(ls) > 1} | SEAM_NODES
HEIGHT = {}
for c in CH:
    if c["name"] in LEVEL0:
        for n in c["nodes"]:
            HEIGHT[n] = 0.0
for n in JUNCTION:
    HEIGHT.setdefault(n, round(node_target(n), 2))
for li, ln in enumerate(LINES):
    names, pts, widths = [], [], []
    for c, rv in ln:
        nn = list(reversed(c["nodes"])) if rv else list(c["nodes"])
        pp = list(reversed(c["pts"])) if rv else list(c["pts"])
        if names and names[-1] == nn[0]:
            nn, pp = nn[1:], pp[1:]
        names += nn
        pts += [(p[0], p[2]) for p in pp]
    for c, rv in ln:
        widths_c = [c["width"]] * (len(c["nodes"]) - 1)
        widths += widths_c
    widths = widths[: len(pts) - 1]
    fixed = {}
    for i, n in enumerate(names):
        if n in LEVEL_FROM:
            fixed[i] = 0.0
        if n in JUNCTION:
            fixed[i] = HEIGHT[n]
            for j in (i - 1, i + 1):
                if 0 <= j < len(names) and names[j] not in JUNCTION:
                    fixed[j] = HEIGHT[n]
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + dist(pts[i - 1], pts[i]))
    target = [node_target(n) for n in names]
    exempt = ()
    if ln[0][0]["name"] == WELL["lane"]:
        # (THE WELL: from the rim down into its court, the court's own points level at the bottom)
        end = s[-1]
        h0 = HEIGHT[names[0]]
        target = [h0 + (WELL["y"] - h0) * HT.smooth(si / (end - 24)) for si in s]
        for i, si in enumerate(s):
            if si >= end - 24:
                fixed[i] = WELL["y"]
    if ln[0][0]["name"] == KICK["lane"]:
        target = [t + kicker(ln[0][0], si) for t, si in zip(target, s)]
        exempt = (min(range(len(s)), key=lambda i: abs(s[i] - KICK["at"])),)
    y = HT.solve(pts, fixed, target, widths, exempt)
    for i, n in enumerate(names):
        if n in HEIGHT and abs(HEIGHT[n] - y[i]) > 1e-6:
            raise AssertionError("height of %s: %s and %s" % (n, HEIGHT[n], y[i]))
        HEIGHT[n] = round(y[i], 2)
for c in CH:
    for i, n in enumerate(c["nodes"]):
        c["pts"][i][1] = HEIGHT.get(n, 0.0)

# ------------------------------------------------------------------------------------------------------------- report
if __name__ == "__main__":
    tot = 0
    for c in CH:
        pts = [(p[0], p[2]) for p in c["pts"]]
        L = sum(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
        tot += L if not c.get("again") else 0
        mx = max(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
        mn = min(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
        print("%-16s %-14s w%-3d n%-3d len %7.1f chords %5.1f .. %5.1f  t0 %-6s t1 %-6s tr %-3s marks %s" % (
            c["name"], c["label"], c["width"], len(pts), L, mn, mx, c.get("trim0"), c.get("trim1"), c["tr"],
            " ".join("%d:%g" % (j["i"], j["half"]) for j in c["junctions"])))
    print("new chains %d (+ JStrip laid again), %.0f studs, new nodes %d" % (len(CH) - 1, tot, len(NEW_NODES)))
    for nm, (runs, tuck, clear) in TUCKS.items():
        pass
    json.dump({"chains": CH, "nodes": {n: NODE[n] for n in sorted(NEW_NODES)}, "heights": HEIGHT, "kicker": KICK, "tucks": TUCKS,
               "constants": {"O": O, "R0": R0, "W0": W0, "R1": R1, "W1": W1, "R2": R2, "W2": W2, "rays": RAYS}},
              open(os.path.join(DATA, "z2b_roads.json"), "w"), indent=0)
