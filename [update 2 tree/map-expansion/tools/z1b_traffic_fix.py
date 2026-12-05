r"""tools/z1b_traffic_fix.py (contract Z1b, the traffic follow-up, 2026-11-23): makes Bowline's traffic chains fit the
game's traffic planner (src/Shared/Traffic.lua). Its lanes are built only on traffic edges longer than 4 studs
(`e.traffic and e.len > 4`): a shorter chord on a traffic chain leaves a hole in the lane graph, the lanes on either side
turn round there, and the planner makes a little round-trip tour it cannot schedule (Quay Street's "turn at
MXWT_L9_18 / MXWT_L9_32", the 2 studs and 1.6 studs where a junction was put in next to a vertex). Here every chord of
a traffic chain under 6 studs is taken out: its plain vertex goes (never a junction, a seam node or an end-to-end join),
and where the chord that results would be longer than 44 a new vertex goes at the middle of the old line between its
ends (the line moves by hundredths of a stud: the deck is laid again over the same ground). The give-way roads that start
under a changed chain are measured again: each one's tuck as built must still lie wholly under the new deck.
Also the traffic data per variant: which chains carry traffic (W.Z1b.Traffic), their speeds.
Reads tools/z1b_data/z1b_district_built.json (the design as built; made from z1b_district.json the first run), writes
tools/z1b_data/z1b_district.json (what tools/z1b_layout.py writes the layout from).
    python -I tools/z1b_traffic_fix.py [broadway speed] [street speed]
"""
import json
import math
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import sub, unit, length, lerp, deck, joint, seg_dist  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1b_data")
BUILT = os.path.join(DATA, "z1b_district_built.json")
if not os.path.exists(BUILT):
    shutil.copyfile(os.path.join(DATA, "z1b_district.json"), BUILT)
Z = json.load(open(BUILT))
B_SPEED = int(sys.argv[1]) if len(sys.argv) > 1 else 55
S_SPEED = int(sys.argv[2]) if len(sys.argv) > 2 else 45
# "south": Chandler Avenue carries traffic only south of Broadway (TC1f: Broadway <-> Quay Street <-> link S3), its north
# part (to Mercer Court, across Mill Street) none: two fewer junctions where traffic crosses traffic
C1 = sys.argv[3] if len(sys.argv) > 3 else "all"
MIN = 6.0
if C1 == "south":
    for ch in Z["chains"]:
        if ch["street"] == "TC1" and ch["name"] != "TC1f":
            ch["traffic"] = False

JN = {j["name"] for j in Z["junctions"]}


def fixed(nm):
    return nm in JN or nm.startswith(("MXW_", "MXWX_", "MXWT_M", "MXWT_BM"))


def along(poly, frac):
    total = sum(length(sub(poly[i + 1], poly[i])) for i in range(len(poly) - 1))
    want, run = total * frac, 0.0
    for i in range(len(poly) - 1):
        L = length(sub(poly[i + 1], poly[i]))
        if run + L >= want:
            return lerp(poly[i], poly[i + 1], (want - run) / L)
        run += L
    return poly[-1]


def dist_to(poly, p):
    return min(seg_dist(p, poly[i], poly[i + 1])[0] for i in range(len(poly) - 1))


log = []
changed = {}
for ch in Z["chains"]:
    if not ch["traffic"]:
        continue
    old_pts, old_nodes = [tuple(p) for p in ch["pts"]], list(ch["nodes"])
    pts, nodes = list(old_pts), list(old_nodes)
    for _ in range(40):
        short = [i for i in range(len(pts) - 1) if length(sub(pts[i + 1], pts[i])) < MIN]
        if not short:
            break
        i = short[0]
        a, b = nodes[i], nodes[i + 1]
        if fixed(a) and fixed(b):
            log.append("%s: a chord of %.2f between %s and %s, both kept nodes: left" % (ch["name"], length(sub(pts[i + 1], pts[i])), a, b))
            break
        k = i + 1 if (fixed(a) or not fixed(b)) and i + 1 < len(pts) - 1 else i
        if fixed(nodes[k]) or k == 0 or k == len(pts) - 1:
            k = i if not fixed(nodes[i]) and i > 0 else i + 1
        prev, nxt = pts[k - 1], pts[k + 1]
        span = [prev, pts[k], nxt]
        name = nodes[k]
        del pts[k]
        del nodes[k]
        if length(sub(nxt, prev)) > 44:
            m = along(span, 0.5)
            pts.insert(k, m)
            nodes.insert(k, name)
            log.append("%s: %s moved to the middle of %s .. %s (the chords %.2f / %.2f)" % (ch["name"], name, nodes[k - 1], nodes[k + 1],
                                                                                          length(sub(m, prev)), length(sub(nxt, m))))
        else:
            log.append("%s: %s taken out (the chord %s .. %s %.2f)" % (ch["name"], name, nodes[k - 1], nodes[k], length(sub(nxt, prev))))
    if nodes != old_nodes or pts != old_pts:
        dev = max(max(dist_to(old_pts, p) for p in pts), max(dist_to(pts, p) for p in old_pts))
        # the junction marks by their nodes
        js = []
        for j in ch["junctions"]:
            nm = old_nodes[j["i"] - 1]
            js.append({"i": nodes.index(nm) + 1, "half": j["half"]})
        ch["junctions"] = js
        if ch.get("widths"):
            # (the widening's points are the chain's last two: never short here)
            assert len(ch["widths"]) == len(old_pts)
            ch["widths"] = ch["widths"][:1] * (len(pts) - 2) + ch["widths"][-2:]
        ch["pts"], ch["nodes"] = [list(p) for p in pts], nodes
        changed[ch["name"]] = dev
        log.append("%s: %d -> %d points; the line moved %.3f at most; chords %.2f .. %.2f" % (
            ch["name"], len(old_pts), len(pts), dev, min(length(sub(pts[i + 1], pts[i])) for i in range(len(pts) - 1)),
            max(length(sub(pts[i + 1], pts[i])) for i in range(len(pts) - 1))))

# the give-way roads that start under a changed chain: each built tuck still wholly under the new deck
by_name = {c["name"]: c for c in Z["chains"]}


def chain_quads(c):
    p3 = [(p[0], 0.0, p[1]) for p in c["pts"]]
    return deck(p3, c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False))[2]


bad = 0
THROUGH = {j["name"]: j["through"] for j in Z["junctions"]}
for name in changed:
    thr = by_name[name]
    for nm in thr["nodes"]:
        # (only the junctions this chain runs through: there the roads that give way start under its deck)
        if THROUGH.get(nm) != thr["street"]:
            continue
        for c in Z["chains"]:
            if c["nodes"][0] == nm and c.get("lowStart") and c["street"] != thr["street"]:
                d = unit(sub(c["pts"][1], c["pts"][0]))
                quads = []
                for o in Z["chains"]:
                    if o["street"] == thr["street"] and nm in o["nodes"]:
                        quads += chain_quads(o)
                r = joint(c["pts"][0], d, c["width"] / 2, quads)
                ok = r is not None and c["trim0"] <= r[0] + 1 + 1e-9
                if not ok:
                    bad += 1
                log.append("  %s starts at %s under %s: tuck as built %.2f, the farthest wholly under the new deck %.2f: %s" % (
                    c["name"], nm, name, c["trim0"], (r[0] + 1) if r else -1, "fine" if ok else "NOT UNDER"))

# the traffic data: speeds (the deck does not read them)
for ch in Z["chains"]:
    if ch["traffic"]:
        ch["speed"] = B_SPEED if ch["street"] == "Broadway" else S_SPEED
Z["traffic_fix"] = {"changed": changed, "log": log, "broadway_speed": B_SPEED, "street_speed": S_SPEED, "chandler": C1}
json.dump(Z, open(os.path.join(DATA, "z1b_district.json"), "w"))
for line in log:
    print(line)
print("chains changed:", ", ".join("%s (%.3f)" % kv for kv in changed.items()), "| tucks not under:", bad)
