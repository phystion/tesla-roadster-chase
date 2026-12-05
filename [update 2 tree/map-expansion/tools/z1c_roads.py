r"""tools/z1c_roads.py (contract Z1c, 2026-11-23): BOWLINE's streets WITH THEIR HEIGHTS.

The plan is the flat Bowline's as built (tools/z1b_data/z1b_district.json, checked point for point against the built
layout's dump): every street keeps its line. What changes:
  * every junction is a level plateau at its own height (JH below); between plateaus a ramp whose grade changes at most
    VCK a stud (vertical curves of chords <= VC_CHORD) up to a held grade within its class (streets 8 %, lanes 10 %);
    every seam leg level for its first 60 studs at 0 (the standing streets keep their level);
  * BROADWAY keeps its line AND its level (0 all along): its chains' points are not touched (the quest BROADWAY's gates
    stand over its box decks as they are);
  * THE CHANDLER BRIDGE: Chandler Avenue no longer meets Broadway at MXWT_J01: it crosses OVER it, level at BRIDGE_Y for
    BRIDGE_HALF each way of the crossing (Broadway's deck, its walks and the abutments under it); Broadway passes under,
    junction-free (its node MXWT_J01 stays a plain node of its own chain). Chandler's three chains there (TC1e1, TC1e2,
    TC1f) become one, TC1e, from Cooper Street to link S3.
  * vertices are added on the plan line (never moving it) at every vertical curve's ends and every VC_CHORD along one,
    never within 6 of a standing vertex (no edge under 6) nor inside a chain end's trim.
Writes tools/z1c_data/z1c_roads.json.
    python -I tools/z1c_roads.py <built layout dump .json>
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import (Profile, arcs, point_at, ramp_g, h_max, VCK, VC_CHORD, GRADE_MAX, WALK, TOP, length, sub, lerp, r2,  # noqa: E402
                     box_chords)

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
os.makedirs(DATA, exist_ok=True)
Z = json.load(open(os.path.join(HERE, "z1b_data", "z1b_district.json")))
BUILT = json.load(open(sys.argv[1]))
BUILT_BY = {c["name"]: c for c in BUILT["chains"]}

# ------------------------------------------------------------------------------------------------- the heights
# THE BLUFF north-west of Broadway: the land rises from the seams (0) to a crest along Chandler Avenue (22 at Linden Row,
# 18.5 at Mill Street); Rigging Row, Linden Row, Mill Street, Cooper Street and Grove Avenue's north half are hill streets
# over it. THE BASIN south-east of Broadway: Wharf Street and Quay Street dip to -5 .. -5.5 where Grove Avenue meets them.
# Broadway, Tackle Street, Ash Lane and every seam stay at 0.
JH = {
    "MXWT_J10": 2.5, "MXWT_J04": 10.0, "MXWT_J06": 8.0, "MXWT_J18": 11.0, "MXWT_J08": 13.5, "MXWT_J17": 17.0, "MXWT_J20": 17.0,
    "MXWT_J19": 15.5, "MXWT_J22": 16.2, "MXWT_J03": 22.0, "MXWT_J05": 18.0, "MXWT_J21": 16.2, "MXWT_J07": 15.8,
    "MXWT_J02": 0.0, "MXWT_J15": 0.0, "MXWT_J16": 0.0,
    "MXWT_J11": 0.0, "MXWT_J12": 0.0, "MXWT_J24": -3.0, "MXWT_J09": -5.0, "MXWT_J23": -3.0, "MXWT_J13": -5.5, "MXWT_J26": -3.5,
    "MXWT_J14": -3.5, "MXWT_J25": -1.5,
}
BRIDGE_NODE = "MXWT_J01"          # the crossing that is no junction any more
BRIDGE_Y = 24.0                   # Chandler over Broadway: deck top 24.4, underside 22.4; Broadway's top 0.4: 22.0 clear
BRIDGE_HALF = 48.0                # level each way of the crossing: Broadway's 26 + walk 14 + the abutment 6 + 2
EDGE_LEVEL = 60.0                 # every seam leg level for its first 60 studs
SNAP = 8.0                        # a plateau's end moves out to a standing vertex within 8 (no short chord at its foot)
MIN_EDGE = 6.0                    # no chord under 6 (no traffic edge under 6: the planner's lanes)

STREETS = {s["name"]: s for s in Z["streets"]}
CHAINS = Z["chains"]
# (the built layout is the truth: two of Chandler's mid points were moved after the design file was written (the variant
# B traffic fix, every traffic edge 6 or longer); every chain takes its points from the built layout)
MOVED = []
for ch in CHAINS:
    b = BUILT_BY[ch["name"]]
    assert b["nodes"] == ch["nodes"], "%s: nodes differ from the built layout" % ch["name"]
    for i, (p, q) in enumerate(zip(ch["pts"], b["pts"])):
        assert abs(q[1]) < 1e-9, "%s: a built point is not at 0" % ch["name"]
        if abs(p[0] - q[0]) > 0.011 or abs(p[1] - q[2]) > 0.011:
            MOVED.append("%s point %d (%s): %.2f from the design file" % (ch["name"], i, ch["nodes"][i], math.hypot(p[0] - q[0], p[1] - q[2])))
    ch["pts"] = [[q[0], q[2]] for q in b["pts"]]

# ------------------------------------------------------------------------------------------------- each street's line
# from its chains as laid (a chain is a run of the street's line between two of its nodes): oriented along the street,
# joined end to end at their shared nodes
LINES = {}
for sname, st in STREETS.items():
    S0 = arcs([tuple(p) for p in st["pts"]])

    def at(p):
        best = (1e18, 0)
        for i in range(len(st["pts"]) - 1):
            a, b = tuple(st["pts"][i]), tuple(st["pts"][i + 1])
            d = sub(b, a)
            L2 = d[0] ** 2 + d[1] ** 2
            u = max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / L2)) if L2 > 0 else 0
            q = lerp(a, b, u)
            dd = length(sub(p, q))
            if dd < best[0]:
                best = (dd, S0[i] + u * (S0[i + 1] - S0[i]))
        return best[1]
    runs = []
    for ch in CHAINS:
        if ch["street"] != sname:
            continue
        pts = [tuple(p) for p in ch["pts"]]
        names = list(ch["nodes"])
        rev = at(pts[0]) > at(pts[-1])
        if rev:
            pts, names = pts[::-1], names[::-1]
        runs.append((at(pts[0]), ch["name"], pts, names, rev))
    runs.sort(key=lambda r: r[0])
    P, N = [], []
    owner = []  # per point: the chains it belongs to
    for k, (s0, cname, pts, names, rev) in enumerate(runs):
        if P:
            assert N[-1] == names[0], "%s: %s does not start where the run before ends (%s / %s)" % (sname, cname, N[-1], names[0])
            owner[-1].append(cname)
            pts, names = pts[1:], names[1:]
        for p, n in zip(pts, names):
            P.append(p)
            N.append(n)
            owner.append([cname])
    LINES[sname] = {"pts": P, "names": N, "runs": [(r[1], r[4]) for r in runs], "owner": owner}

# ------------------------------------------------------------------------------------------------- the profiles
JUNC = {j["name"]: j for j in Z["junctions"]}
PROF = {}
LEVELS = {}
for sname, ln in LINES.items():
    st = STREETS[sname]
    P, N = ln["pts"], ln["names"]
    S = arcs(P)
    L = S[-1]
    gmax = GRADE_MAX[st["width"]]
    prof = Profile(sname, L, gmax)
    vs = set(S)

    def snapped(a, b):
        """a plateau [a, b] with each end moved out to a standing vertex within SNAP"""
        for s in S:
            if a - SNAP <= s < a:
                a = s
                break
        for s in reversed(S):
            if b < s <= b + SNAP:
                b = s
                break
        return a, b
    if sname == "Broadway":
        prof.level(0, L, 0.0, "Broadway level all along")
    for end, at_ in ((st["a"], 0.0), (st["b"], L)):
        if end["t"] in ("seam", "port", "tuck"):
            a, b = snapped(at_ - EDGE_LEVEL, at_ + EDGE_LEVEL)
            prof.level(a, b, 0.0, "seam " + str(end.get("node")))
    for j in Z["junctions"]:
        if sname not in j["on"]:
            continue
        idx = N.index(j["name"]) if j["name"] in N else None
        assert idx is not None, "%s: junction %s is not a node of its line" % (sname, j["name"])
        sj = S[idx]
        if j["name"] == BRIDGE_NODE:
            if sname == "TC1":
                a, b = snapped(sj - BRIDGE_HALF, sj + BRIDGE_HALF)
                prof.level(a, b, BRIDGE_Y, "the bridge over Broadway")
            continue
        other = [n for n in j["on"] if n != sname][0]
        ow = STREETS[other]["width"]
        half = ow / 2 + WALK[ow] + 6
        # (the junction box's own half on a through chain, where the minor road meets askew, + 6)
        for ch in CHAINS:
            if ch["street"] == sname and j["name"] in ch["nodes"]:
                i = ch["nodes"].index(j["name"])
                for jm in ch.get("junctions", []):
                    if jm["i"] - 1 == i:
                        half = max(half, jm["half"] + 6)
        a, b = snapped(sj - half, sj + half)
        prof.level(a, b, JH[j["name"]], j["name"])
    PROF[sname] = prof.build()
    LEVELS[sname] = [[r2(f[0]), r2(f[1]), f[2], f[3]] for f in prof.levels]

# the junction heights agree on both streets
for j in Z["junctions"]:
    if j["name"] == BRIDGE_NODE:
        continue
    ys = []
    for sname in j["on"]:
        ln = LINES[sname]
        S = arcs(ln["pts"])
        ys.append(PROF[sname].y(S[ln["names"].index(j["name"])]))
    assert max(ys) - min(ys) < 1e-6, "junction %s at two heights %s" % (j["name"], ys)

# ------------------------------------------------------------------------------------------------- the vertices
# a candidate (arc s) is added where the profile bends (a vertical curve's ends, a plateau's ends) and every VC_CHORD along
# a vertical curve, on the plan line between the standing vertices, 6 or more from each, never inside a trimmed chain end
TRIMS = {}  # node name -> the longest trim of a chain end there
for ch in CHAINS:
    for key, idx in (("trim0", 0), ("trim1", -1)):
        t = ch.get(key)
        if t and t > 0:
            n = ch["nodes"][idx]
            TRIMS[n] = max(TRIMS.get(n, 0), t)
ADDED = {}
for sname, ln in LINES.items():
    if sname == "Broadway":
        ADDED[sname] = 0
        continue
    prof = PROF[sname]
    added = 0
    for rnd in range(4):
        P, N = ln["pts"], ln["names"]
        S = arcs(P)
        want = sorted(set(round(b, 3) for b in prof.breaks() if 1e-6 < b < prof.L - 1e-6))
        adds = []
        for i in range(len(S) - 1):
            a, b = S[i], S[i + 1]
            lo, hi = a + MIN_EDGE, b - MIN_EDGE
            # (a trimmed chain end: nothing inside its trim + 1)
            if N[i] in TRIMS:
                lo = max(lo, a + TRIMS[N[i]] + 1)
            if N[i + 1] in TRIMS:
                hi = min(hi, b - TRIMS[N[i + 1]] - 1)
            cand = [x for x in want if lo <= x <= hi]
            pts_ = [a] + cand + [b]
            fine = []
            for u0, u1 in zip(pts_[:-1], pts_[1:]):
                mid = (u0 + u1) / 2
                if prof.curved(mid) and u1 - u0 > VC_CHORD:
                    n = math.ceil((u1 - u0) / VC_CHORD - 1e-9)
                    while n > 1 and (u1 - u0) / n < MIN_EDGE:
                        n -= 1
                    fine += [u0 + (u1 - u0) * k / n for k in range(1, n) if lo <= u0 + (u1 - u0) * k / n <= hi]
            # (every new vertex 6 or more from the one before it and from the chord's far end: no edge under 6)
            kept, last = [], a
            for x in sorted(set(cand + fine)):
                if x - last >= MIN_EDGE and b - x >= MIN_EDGE:
                    kept.append(x)
                    last = x
            for x in kept:
                adds.append((i, x))
        if not adds:
            break
        newP, newN, newO = [], [], []
        byi = {}
        for i, x in adds:
            byi.setdefault(i, []).append(x)
        for i in range(len(P)):
            newP.append(P[i])
            newN.append(N[i])
            newO.append(ln["owner"][i])
            for x in sorted(byi.get(i, [])):
                a, b = S[i], S[i + 1]
                newP.append(lerp(P[i], P[i + 1], (x - a) / (b - a)))
                newN.append(None)
                newO.append([c for c in ln["owner"][i] if c in ln["owner"][i + 1]] or ln["owner"][i][-1:])
                added += 1
        ln["pts"], ln["names"], ln["owner"] = newP, newN, newO
    ADDED[sname] = added
    # names for the added vertices: MXWT_V<street>_<k>, k along the street
    code = sname.replace("TC", "C").replace("TL", "L").replace("TRope", "R").replace("TTar", "T").replace("TNet", "N").replace("TAsh", "A")
    k = 0
    for i, n in enumerate(ln["names"]):
        if n is None:
            k += 1
            ln["names"][i] = "MXWT_V%s_%02d" % (code, k)
for sname, ln in LINES.items():
    S = arcs(ln["pts"])
    ln["ys"] = [PROF[sname].y(s) for s in S]
    ln["S"] = S

# ------------------------------------------------------------------------------------------------- the chains
def slice_of(sname, a, b):
    """the street's points from node a to node b (either way along it)"""
    ln = LINES[sname]
    ia, ib = ln["names"].index(a), ln["names"].index(b)
    if ia <= ib:
        idx = list(range(ia, ib + 1))
    else:
        idx = list(range(ia, ib - 1, -1))
    return [ln["pts"][i] for i in idx], [ln["ys"][i] for i in idx], [ln["names"][i] for i in idx]


OUT_CHAINS = []
MERGED = {"TC1e1", "TC1e2", "TC1f"}
for ch in CHAINS:
    if ch["name"] in MERGED:
        continue
    b = BUILT_BY[ch["name"]]
    pts, ys, names = slice_of(ch["street"], ch["nodes"][0], ch["nodes"][-1])
    c = {"name": ch["name"], "street": ch["street"], "label": ch["label"], "width": ch["width"], "lanes": ch["lanes"], "speed": ch["speed"],
         "traffic": bool(b.get("traffic")), "pts": [[p[0], y, p[1]] for p, y in zip(pts, ys)], "nodes": names}
    for k in ("trim0", "trim1", "lowStart", "stop0", "stop1"):
        if ch.get(k) is not None:
            c[k] = ch[k]
    # junction marks by node (the indices move with the added vertices)
    js = []
    for jm in ch.get("junctions", []):
        node = ch["nodes"][jm["i"] - 1]
        if ch["name"] == "WDiagT3" and node == BRIDGE_NODE:
            continue  # (the bridge: no junction box, no stop lines: Broadway's paint runs on under it)
        js.append({"i": names.index(node) + 1, "half": jm["half"], "node": node})
    c["junctions"] = js
    if ch.get("widths"):
        c["widths"] = ch["widths"]
        assert len(ch["widths"]) == len(names), ch["name"]
    OUT_CHAINS.append(c)

# Chandler's one chain over Broadway: from Cooper Street (MXWT_J07, starting under its deck as TC1e1 did) to link S3
e1, f = next(c for c in CHAINS if c["name"] == "TC1e1"), next(c for c in CHAINS if c["name"] == "TC1f")
pts, ys, names = slice_of("TC1", "MXWT_J07", f["nodes"][-1])
k = names.index(BRIDGE_NODE)
pts, ys, names = pts[:k] + pts[k + 1:], ys[:k] + ys[k + 1:], names[:k] + names[k + 1:]
c = {"name": "TC1e", "street": "TC1", "label": "Chandler Avenue", "width": 36, "lanes": 2, "speed": 45,
     "traffic": bool(BUILT_BY["TC1f"].get("traffic")) and bool(BUILT_BY["TC1e1"].get("traffic")),
     "pts": [[p[0], y, p[1]] for p, y in zip(pts, ys)], "nodes": names, "trim0": e1["trim0"], "lowStart": True}
js = [{"i": 1, "half": e1["junctions"][0]["half"], "node": "MXWT_J07"}]
for jm in f["junctions"]:
    node = f["nodes"][jm["i"] - 1]
    if node == BRIDGE_NODE:
        continue
    js.append({"i": names.index(node) + 1, "half": jm["half"], "node": node})
c["junctions"] = js
# its widths: 36, widening as TC1f's last two points did (to link S3's 52)
wf = f["widths"]
c["widths"] = [36.0] * (len(names) - 2) + wf[-2:]
OUT_CHAINS.append(c)

# lamp gaps: none within 50 of the crossing on Broadway (under the bridge) or on Chandler (on the bridge)
jx = tuple(JUNC[BRIDGE_NODE]["p"])
for c in OUT_CHAINS:
    if c["name"] in ("WDiagT3", "TC1e"):
        P = [(p[0], p[2]) for p in c["pts"]]
        S = arcs(P)
        trim0 = c.get("trim0") or 0
        best = min(range(len(P)), key=lambda i: length(sub(P[i], jx)))
        # (the nearest point's arc, corrected along the chord to the crossing's own place)
        sx = S[best]
        if best + 1 < len(P):
            d = sub(P[best + 1], P[best])
            u = ((jx[0] - P[best][0]) * d[0] + (jx[1] - P[best][1]) * d[1]) / (d[0] ** 2 + d[1] ** 2)
            if 0 <= u <= 1:
                sx = S[best] + u * (S[best + 1] - S[best])
        if best > 0:
            d = sub(P[best], P[best - 1])
            u = ((jx[0] - P[best - 1][0]) * d[0] + (jx[1] - P[best - 1][1]) * d[1]) / (d[0] ** 2 + d[1] ** 2)
            if 0 <= u <= 1:
                sx = S[best - 1] + u * (S[best] - S[best - 1])
        c["lampGaps"] = [[r2(sx - trim0 - 50), r2(sx - trim0 + 50)]]
        c["bridgeAt"] = r2(sx)

# the order of the chains: the flat layout's, TC1e where TC1e1 stood
order = [ch["name"] for ch in CHAINS]
pos = {n: i for i, n in enumerate(order)}
pos["TC1e"] = pos["TC1e1"]
OUT_CHAINS.sort(key=lambda c: pos[c["name"]])

# ------------------------------------------------------------------------------------------------- checks of the roads
problems = []
chord_min, chord_min_t = 1e9, 1e9
steepest = (0.0, "")
joint_max = (0.0, "")
for c in OUT_CHAINS:
    P = c["pts"]
    gs = []
    for i in range(len(P) - 1):
        L2 = math.hypot(P[i + 1][0] - P[i][0], P[i + 1][2] - P[i][2])
        chord_min = min(chord_min, L2)
        if c["traffic"]:
            chord_min_t = min(chord_min_t, L2)
            if L2 < MIN_EDGE:
                problems.append("%s: a traffic edge %.2f long" % (c["name"], L2))
        g = (P[i + 1][1] - P[i][1]) / L2
        gs.append(g)
        lim = GRADE_MAX[c["width"] if c["width"] in GRADE_MAX else 36]
        if abs(g) > lim + 1e-9:
            problems.append("%s: chord %d at %.2f %%" % (c["name"], i, 100 * g))
        if abs(g) > steepest[0]:
            steepest = (abs(g), c["name"])
    for i in range(1, len(gs)):
        d = abs(gs[i] - gs[i - 1])
        if d > joint_max[0]:
            joint_max = (d, "%s at %s" % (c["name"], c["nodes"][i]))
        if d > 0.03 + 1e-9:
            problems.append("%s: the grade changes %.2f %% at %s" % (c["name"], 100 * d, c["nodes"][i]))
    # a level deck where a minor road starts under another (its first chord within its trim + 1 level)
    if c.get("lowStart"):
        if abs(P[1][1] - P[0][1]) > 1e-6:
            problems.append("%s: its first chord (the tuck under the road it meets) is not level" % c["name"])
    if c.get("trim1") and c["trim1"] > 0 and abs(P[-1][1] - P[-2][1]) > 1e-6:
        problems.append("%s: its last chord (into its seam) is not level" % c["name"])

# relief numbers: street length on a grade or a vertical curve, the span
tot_len, graded = 0.0, 0.0
for sname, ln in LINES.items():
    tot_len += PROF[sname].L
    graded += PROF[sname].graded(0, PROF[sname].L)
ys_all = [p[1] for c in OUT_CHAINS for p in c["pts"]]
nodes_new = set()
for c in OUT_CHAINS:
    for n in c["nodes"]:
        nodes_new.add(n)
# parts 40_roads lays for the decks: a box chord 1 part, any other 4 wedges (2 triangles), widening triangles 2 x 2
def deck_parts(c):
    P = [(p[0], p[2]) for p in c["pts"]]
    boxes = set(box_chords(P))
    n = 0
    w = c.get("widths")
    for i in range(len(P) - 1):
        if math.hypot(P[i + 1][0] - P[i][0], P[i + 1][1] - P[i][1]) < 0.05:
            continue
        n += 1 if i in boxes else 4
        if w and abs(w[i] - w[i + 1]) > 0.01:
            n += 8
    return n


def deck_parts_flat(ch):
    P = [tuple(p) for p in ch["pts"]]
    boxes = set(box_chords(P))
    n = 0
    w = ch.get("widths")
    for i in range(len(P) - 1):
        n += 1 if i in boxes else 4
        if w and abs(w[i] - w[i + 1]) > 0.01:
            n += 8
    return n


dp_new = sum(deck_parts(c) for c in OUT_CHAINS)
dp_old = sum(deck_parts_flat(ch) for ch in CHAINS)
summary = {
    "chains": len(OUT_CHAINS), "points": sum(len(c["pts"]) for c in OUT_CHAINS), "nodes": len(nodes_new),
    "added": ADDED, "length": round(tot_len), "graded": round(graded), "graded_share": round(graded / tot_len, 4),
    "y_min": min(ys_all), "y_max": max(ys_all), "span": round(max(ys_all) - min(ys_all), 2),
    "chord_min": round(chord_min, 2), "traffic_chord_min": round(chord_min_t, 2), "steepest": [round(100 * steepest[0], 2), steepest[1]],
    "joint_max": [round(100 * joint_max[0], 2), joint_max[1]], "deck_parts": dp_new, "deck_parts_flat": dp_old, "problems": problems,
}
res = {"JH": JH, "bridge": {"node": BRIDGE_NODE, "y": BRIDGE_Y, "half": BRIDGE_HALF, "p": JUNC[BRIDGE_NODE]["p"]},
       "edge_level": EDGE_LEVEL, "vck": VCK, "vc_chord": VC_CHORD, "grade_max": {str(k): v for k, v in GRADE_MAX.items()},
       "lines": {s: {"pts": ln["pts"], "ys": ln["ys"], "names": ln["names"], "S": ln["S"], "runs": ln["runs"]} for s, ln in LINES.items()},
       "levels": LEVELS, "chains": OUT_CHAINS, "summary": summary,
       "profiles": {s: [[p[0], p[1], p[2], p[3]] for p in PROF[s].pieces] for s in PROF}}
with open(os.path.join(DATA, "z1c_roads.json"), "w") as fh:
    json.dump(res, fh)
print(json.dumps(summary, indent=1))
for s in sorted(PROF):
    pr = PROF[s]
    print("  %-9s %5.0f long, graded %4.0f (%3.0f %%), y %6.2f .. %6.2f, added %d" % (s, pr.L, pr.graded(0, pr.L), 100 * pr.graded(0, pr.L) / pr.L,
          min(LINES[s]["ys"]), max(LINES[s]["ys"]), ADDED[s]))
print("PROBLEMS %d" % len(problems))
for p in problems[:30]:
    print("  " + p)
