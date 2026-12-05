# P1 ROUND 3 (2026-11-24, PEDS EVERYWHERE 2026-11-24): tools/p1_route_survey.lua (the planning session's Studio survey)
# ported offline, sample for sample: every city ped's own steps (tools/p1_data/routes.json, from the staged Peds built in
# Lune), a sample every 5 studs along each walk / cross step, de-duplicated on a 2-stud grid per city; BAD when
#   BODY   a listed obstacle (stage_readback/P1_obstacles*.lua) meets the body (the survey's own box test, p1_obstacles), or
#          the survey's own bad row on a part the tables do not hold (a paving, a kit building's wall) is within 1.5
#   FLOOR  the floor a ray from 6 over the level meets is more than 1.6 off the level: the sidewalk part under the point
#          (its top, a tilted part's slope sign the one nearer the level) or a listed obstacle's top, the higher; a point on
#          no part, and every point of a crossing, has the road deck as its floor (0.0 .. -0.4 off: fine, not in the
#          tables; a sidewalk under a bridge's crossing lies under the deck the ray meets first)
# Prints the counts per city like stage_readback/P1_survey_sum.lua. python -I p1_survey_port.py
import json
import math
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom
import p1_obstacles

HERE = os.path.dirname(os.path.abspath(__file__))
STEP = 5


def main():
    routes = json.load(open(os.path.join(HERE, "p1_data", "routes.json"), encoding="utf-8"))
    names = {g["id"]: g["name"] for g in routes["groups"]}
    foots = [f for f in p1_geom.load_foots() if f.city]
    idx = p1_geom.Index(foots)
    obs = p1_obstacles.load()
    grid = p1_obstacles.Grid(obs)
    blockers = p1_obstacles.survey_blockers(grid)
    per = defaultdict(lambda: Counter())
    what = Counter()
    floorRows = []  # (ROUND 5: every floor-off sample, written to survey_port_last.txt)
    badPts = []  # (ROUND 5: every bad sample, p1_data/survey_port_bad.json, for p1_round5.py portclose)
    seen = set()
    for r in routes["routes"]:
        gid = r["id"] // 1000
        if gid == 0:
            continue
        gname = names.get(gid, "?")
        per[gname]["peds"] += 1
        pedBad = False
        for st in r["steps"]:
            kind, x0, y0, z0, x1, y1, z1 = st[0], st[1], st[2], st[3], st[4], st[5], st[6]
            if kind == "rest":
                continue
            L = math.sqrt((x1 - x0) ** 2 + (y1 - y0) ** 2 + (z1 - z0) ** 2)
            n = max(1, int(math.ceil(L / STEP)))
            for i in range(n + 1):
                f = i / n
                x, y, z = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, z0 + (z1 - z0) * f
                key = (gname, math.floor(x / 2), math.floor(z / 2), math.floor(y / 2))
                if key in seen:
                    continue
                seen.add(key)
                per[gname]["samples"] += 1
                bad = []
                for o in grid.at(x, z):
                    if o.body_hit(x, y, z):
                        bad.append("body")
                        what[gname + " | " + o.name + " (" + o.path.split(".")[-1] + ")"] += 1
                        break
                if not bad:
                    for bx, by_, bz, bname in blockers:
                        if abs(bx - x) <= 1.5 and abs(bz - z) <= 1.5 and math.hypot(bx - x, bz - z) <= 1.5 and abs(by_ - y) < 3:
                            bad.append("body")
                            what[gname + " | " + bname.split(".")[-1]] += 1
                            break
                # the floor
                top = None
                cand = []
                for ft in idx.near(x, z, 0.5):
                    if ft.dist(x, z) <= 0:
                        if ft.slope:
                            a, b = ft.local(x, z)
                            cand += [ft.top + ft.slope * b, ft.top - ft.slope * b]
                        else:
                            cand.append(ft.top)
                cand = [t for t in cand if t <= y + 6]
                if kind == "cross":
                    # (a crossing walks the road deck: the ray meets the deck before anything under it, e.g. a street
                    # in a cutting under a bridge)
                    cand = [t for t in cand if t >= y - 0.5]
                if cand:
                    top = min(cand, key=lambda t: abs(t - (y + 0.4)))
                src = "sidewalk"
                for o in grid.at(x, z):
                    t = o.top_under(x, z, y + 6)
                    if t is not None and (top is None or t > top):
                        top, src = t, o.name
                if top is not None and abs(top - y) > 1.6:
                    bad.append("floor")
                    floorRows.append("%s %s step %s (%.1f, %.1f, %.1f) floor %s at %.2f (%+.2f)" % (gname, r["id"], kind, x, y, z, src, top, top - y))
                if bad:
                    badPts.append((gname, kind, x, y, z, "+".join(bad)))
                if bad:
                    per[gname]["bad"] += 1
                    for b in bad:
                        per[gname][b] += 1
                    pedBad = True
        if pedBad:
            per[gname]["badPeds"] += 1
    tot = sum(p["bad"] for p in per.values())
    print("%d bad samples (the survey's own sampling, step %d studs)" % (tot, STEP))
    for g in sorted(per):
        p = per[g]
        print("%s: %d peds (%d with a bad sample), %d samples, %d bad: floor off %d, something in the body %d" % (g, p["peds"], p["badPeds"], p["samples"], p["bad"], p["floor"], p["body"]))
    for k, v in what.most_common(20):
        print("  " + k + ": " + str(v))
    with open(os.path.join(HERE, "p1_data", "survey_port_last.txt"), "w", encoding="utf-8") as f:
        f.write("%d bad samples\n" % tot)
        for g in sorted(per):
            f.write("%s %s\n" % (g, dict(per[g])))
        for fr in floorRows:
            f.write("floor off: " + fr + "\n")
    with open(os.path.join(HERE, "p1_data", "survey_port_bad.json"), "w", encoding="utf-8") as f:
        json.dump(badPts, f)


if __name__ == "__main__":
    main()
