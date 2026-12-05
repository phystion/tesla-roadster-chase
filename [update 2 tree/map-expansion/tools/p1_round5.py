# P1 ROUND 5 (contract P1b CHANGES "ROUND 5", 2026-11-24, PEDS EVERYWHERE 2026-11-24): round 4 failed the Studio survey
# (137 samples in a body: Summit City's pines measured over the part's base instead of the ground, and bands moved beside
# building fronts that no table held). Round 5 starts again from ROUND 3's plan with the planning session's two new tables:
# stage_readback/P1_trunks2.lua (every tree from the ground beside it) and P1_near.lua (8,863 parts beside the sidewalks),
# and both surveys' rows as point blockers where the tables miss them (p1_obstacles.py).
#   python -I p1_round5.py prep     after `p1_bands.py --keep p1_data/round3/bands.json --nopin`: proof_off.json = round 3's
#                                   proof legs closed for coverage / carriageway / height (geometry the tables do not
#                                   change), less those on sides whose band moved; NOT its legs closed on the first survey's
#                                   point blockers, nor any corner / crossing: the proof judges all of those again with the
#                                   new tables
#   python -I p1_round5.py rows     every row of both surveys against the tables: inside its part's grown box by how much
#   python -I p1_round5.py report   people per city (first push / round 3 / round 4 / now), what was closed / reopened
import json
import math
import os
import re
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, "p1_data")
R3 = os.path.join(D, "round3")
R4 = os.path.join(D, "round4")
MX = os.path.normpath(os.path.join(HERE, ".."))


def rj(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def wj(p, v):
    with open(p, "w", encoding="utf-8") as f:
        json.dump(v, f, indent=0)


def prep():
    po3 = rj(os.path.join(R3, "proof_off.json"))
    rb = rj(os.path.join(D, "rebanded.json"))
    moved = set(rb["moved"])
    legs, why = {}, {}
    drop = Counter()
    for k, v in po3["legs"].items():
        for i in v:
            w = po3["why"].get(k + "|" + str(i), "?")
            if k in moved:
                drop["side's band moved"] += 1
            elif w == "blocker":
                drop["first-survey blocker (judged again)"] += 1
            else:
                legs.setdefault(k, []).append(i)
                why[k + "|" + str(i)] = w
    wj(os.path.join(D, "proof_off.json"), {"legs": legs, "noCorner": {}, "noCross": {}, "why": why})
    print("prep: round 3's proof legs kept %d (coverage / carriageway / height); dropped %s; corners / crossings: none (judged again)" % (
        sum(len(v) for v in legs.values()), dict(drop)))


def rows():
    import p1_obstacles as O
    obs = O.load()
    g = O.Grid(obs)
    worst = {}
    n = Counter()
    for fn in O.SURVEY_FILES:
        for ln in open(os.path.join(O.RB, fn), encoding="utf-8"):
            c = ln.rstrip("\n").rstrip("\r").split("\t")
            if len(c) < 19 or c[0] == "group" or c[17] == "-":
                continue
            x, y, z = float(c[11]), float(c[12]), float(c[13])
            leaf = c[17].split(".")[-1]
            # (how deep: the most the probe's sideways half 0.8 could shrink and still meet the part's grown prism, by
            # the same box-against-prism test the proof uses; reported negative = inside by that much)
            best = None
            P = (x, y + O.LIFT, z)
            for o in g.near(x, z, 25):
                if o.name != leaf:
                    continue
                if not o.sat(P, O.GROW):
                    ex = 0.01
                else:
                    lo_, hi_ = 0.0, O.GROW[0]
                    for _ in range(20):
                        m = (lo_ + hi_) / 2
                        if o.sat(P, (O.GROW[0] - m, O.GROW[1], O.GROW[2] - m)):
                            lo_ = m
                        else:
                            hi_ = m
                    ex = -lo_
                if best is None or ex < best:
                    best = ex
            k = c[0] + " " + (("Trunk(" + c[17].split(".")[-2] + ")") if leaf == "Trunk" else leaf)
            n[k] += 1
            if best is None:
                worst[k] = "NOT IN A TABLE"
            elif not isinstance(worst.get(k), str):
                worst[k] = max(worst.get(k, -99), best)
    print("both surveys' body rows by city | part: rows, the WORST row's depth inside its part's grown box (negative = inside by that much)")
    for k in sorted(n):
        w = worst[k]
        print("  %-55s %3d  %s" % (k, n[k], w if isinstance(w, str) else ("%.2f" % w)))


CITY_GID = {"Jackpot City": 1, "Neon Harbor": 2, "Coral Key": 3, "Summit City": 4, "Cloud Nine": 5, "West Town": 6, "North Town": 7, "East Town": 8, "Halo City": 9}


def portclose():
    # every bad sample of the ported survey (p1_data/survey_port_bad.json) closes the piece it lies on: the walk piece of
    # tools/p1_data/segments.json nearest it (within 1.0, at its level): an "along" piece's leg (proof_off legs), a
    # "kerb" / "cross" piece's crossing (noCross), a "turn" piece's corner (noCorner). Prints how many it closed.
    bad = rj(os.path.join(D, "survey_port_bad.json"))
    if not bad:
        print("portclose: nothing to close")
        return 0
    segs = rj(os.path.join(D, "segments.json"))
    po = rj(os.path.join(D, "proof_off.json"))
    closed = Counter()
    only = set(x for x in os.environ.get("P1_ONLY_GROUPS", "").split(",") if x)  # (ROUND 6: frozen groups untouched)
    skipped = Counter()
    for gname, kind, x, y, z, why in bad:
        if only and str(CITY_GID.get(gname)) not in only:
            skipped[gname] += 1
            continue
        best = None
        for s in segs:
            k, x0, y0, z0, x1, y1, z1, tag, gid = s
            dx, dz = x1 - x0, z1 - z0
            L2 = dx * dx + dz * dz
            t = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / L2))
            d = math.hypot(x0 + dx * t - x, z0 + dz * t - z)
            if abs(y0 + (y1 - y0) * t - y) < 1.0 and (best is None or d < best[0]):
                best = (d, k, tag, gid)
        if best is None or best[0] > 1.0:
            print("portclose: no piece found for", gname, kind, x, y, z)
            continue
        _, k, tag, gid = best
        if k == "along":
            ch, sd, pos = tag.split("|")
            lst = po["legs"].setdefault(ch + "|" + sd, [])
            if int(pos) not in lst:
                lst.append(int(pos))
                po["why"][tag] = "port-" + why
                closed["leg " + why] += 1
        elif k == "turn":
            lst = po["noCorner"].setdefault(str(gid), [])
            if tag not in lst:
                lst.append(tag)
                closed["corner " + why] += 1
        else:
            lst = po["noCross"].setdefault(str(gid), [])
            if tag not in lst:
                lst.append(tag)
                closed["crossing " + why] += 1
    wj(os.path.join(D, "proof_off.json"), po)
    print("portclose:", dict(closed), "(frozen cities' bad samples, not closed: %s)" % dict(skipped) if skipped else "")
    return sum(closed.values())


FIRST = {"Neon Harbor": 511, "Coral Key": 428, "Summit City": 393, "Jackpot City": 213, "North Town": 74, "Cloud Nine": 59, "East Town": 59, "West Town": 52}
R3COUNT = {"Neon Harbor": 477, "Coral Key": 346, "Summit City": 123, "Jackpot City": 191, "North Town": 64, "Cloud Nine": 57, "East Town": 55, "West Town": 52}
R4COUNT = {"Neon Harbor": 470, "Coral Key": 369, "Summit City": 210, "Jackpot City": 191, "North Town": 73, "Cloud Nine": 57, "East Town": 55, "West Town": 52}


def report():
    txt = open(os.path.join(MX, "fixes", "stage_peds", "src", "Shared", "PedWalks.lua"), encoding="utf-8").read()
    now = {m.group(1): int(m.group(2)) for m in re.finditer(r'name = "([^"]+)",\s*id = \d+,\s*seed = \d+,\s*count = (\d+)', txt)}
    print("%-13s %6s %6s %6s %6s" % ("city", "first", "r3", "r4", "now"))
    for c in FIRST:
        print("%-13s %6d %6d %6d %6d" % (c, FIRST[c], R3COUNT[c], R4COUNT[c], now.get(c, 0)))
    print("%-13s %6d %6d %6d %6d" % ("all", sum(FIRST.values()), sum(R3COUNT.values()), sum(R4COUNT.values()), sum(now.values())))
    b3, b5 = rj(os.path.join(R3, "bands.json")), rj(os.path.join(D, "bands.json"))
    print("band edge sides off: round 3 %d, now %d" % (sum(len(v["off"]) for v in b3.values()), sum(len(v["off"]) for v in b5.values())))
    po3, po5 = rj(os.path.join(R3, "proof_off.json")), rj(os.path.join(D, "proof_off.json"))
    for k in ("legs", "noCorner", "noCross"):
        o = {g + "|" + str(t) for g, ts in po3[k].items() for t in ts}
        nn = {g + "|" + str(t) for g, ts in po5[k].items() for t in ts}
        print("proof %s: round 3 %d, now %d (round 3's reopened %d, new %d)" % (k, len(o), len(nn), len(o - nn), len(nn - o)))
    print("why the legs now closed are closed:", dict(Counter(po5["why"].get(g + "|" + str(i), "?") for g, v in po5["legs"].items() for i in v)))


if __name__ == "__main__":
    r = {"prep": prep, "rows": rows, "report": report, "portclose": portclose}[sys.argv[1]]()
    if sys.argv[1] == "portclose":
        sys.exit(0 if r else 3)
