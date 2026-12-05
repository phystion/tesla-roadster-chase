# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# The coverage + height + carriageway proof of every walk piece any city ped could take (tools/p1_data/segments.json,
# made by `lune run tools/p1_peds.luau segments` from the staged Shared/Peds itself), against the measured sidewalk
# parts (stage_readback/P1_sidewalks*.lua) and the road data. Every SAMPLE studs along each piece:
#   on a sidewalk : within TOL of a city sidewalk part's footprint whose top stands within VWIN of the ped's sidewalk
#                   height (its plan height + KERB, the kerb measured 0.4 in every city)
#   height        : that part's top at the point - (plan height + KERB); |err| <= HTOL
#   off the road  : no carriageway (any road edge, highways too, whose deck there is within 6 of the ped's height) has
#                   its centre line nearer than its half width + 1 (the original ped_check's rule)
# A LEG (chain edge side) with any along piece failing a rule goes to tools/p1_data/proof_off.json (p1_walks.py then
# leaves that side of that edge out). Pieces to / from a crossing's kerb and round a corner are reported (not legs).
#   python -I p1_proof.py [--write]
import json
import math
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom
import p1_obstacles

HERE = os.path.dirname(os.path.abspath(__file__))
SAMPLE = 1.0
TOL = 1.0
KERB = 0.4
VWIN = 2.0
HTOL = 1.2  # ROUND 3: so the sidewalk under a ped is within the survey's 1.6 of its level (0.4 kerb + 1.2)
ROAD_CLEAR = 1.0
BLOCK_R = 1.5  # ROUND 3: studs from a survey point blocker (a paving / building part the tables do not hold)


def main():
    write = "--write" in sys.argv
    net = p1_geom.load_net()
    nodes = net["nodes"]
    foots = [f for f in p1_geom.load_foots() if f.city]
    idx = p1_geom.Index(foots)
    # ROUND 3 (PEDS EVERYWHERE 2026-11-24): the Studio survey's two tests on every obstacle of the new land, and its own bad
    # rows on parts the tables do not hold (pavings, kit building walls) as point blockers
    # ROUND 4 (P1b): the trunks are their TRUE solids (p1_obstacles.TRUE_TRUNKS); --box = round 3's trunk boxes (to tell
    # which of round 3's closures only a trunk's box made); --pieces <file> = this run's failing corners / crossings, with
    # what failed, written without touching proof_off.json
    obs = p1_obstacles.load(False if "--box" in sys.argv else None)
    ogrid = p1_obstacles.Grid(obs)
    blockers = p1_obstacles.survey_blockers(ogrid)
    bgrid = {}
    for bx, by_, bz, bname in blockers:
        bgrid.setdefault((int(math.floor(bx / 16)), int(math.floor(bz / 16))), []).append((bx, by_, bz, bname))

    def obstacle_tests(x, y, z, floorKnown):
        out = []
        for o in ogrid.at(x, z):
            if o.body_hit(x, y, z):
                out.append("body:" + o.name)
                break
        # the floor a ray down from 6 over the level meets: the highest top under it among the sidewalk parts and the
        # obstacles (a wall's top); the survey's rule: more than 1.6 off the level is bad
        top, src = floorKnown, "sidewalk"
        for o in ogrid.at(x, z):
            t = o.top_under(x, z, y + 6)
            if t is not None and (top is None or t > top):
                top, src = t, o.name
        if top is not None and abs(top - y) > 1.6:
            out.append("floor:" + src)
        for gx in (int(math.floor(x / 16)) - 1, int(math.floor(x / 16)), int(math.floor(x / 16)) + 1):
            for gz in (int(math.floor(z / 16)) - 1, int(math.floor(z / 16)), int(math.floor(z / 16)) + 1):
                for bx, by_, bz, bname in bgrid.get((gx, gz), ()):
                    if math.hypot(bx - x, bz - z) <= BLOCK_R and abs(by_ - y) < 3:
                        out.append("blocker:" + bname.split(".")[-1])
                        return out
        return out
    # road edges indexed
    E = []
    grid = defaultdict(list)
    C = 64.0
    for e in net["edges"]:
        A, B = nodes[e["a"]], nodes[e["b"]]
        E.append((A, B, e["width"] / 2, e))
        k = len(E) - 1
        for gx in range(int(math.floor((min(A[0], B[0]) - 40) / C)), int(math.floor((max(A[0], B[0]) + 40) / C)) + 1):
            for gz in range(int(math.floor((min(A[2], B[2]) - 40) / C)), int(math.floor((max(A[2], B[2]) + 40) / C)) + 1):
                grid[(gx, gz)].append(k)

    def onRoad(x, y, z):
        for k in grid.get((int(math.floor(x / C)), int(math.floor(z / C))), ()):
            A, B, hw, e = E[k]
            dx, dz = B[0] - A[0], B[2] - A[2]
            L2 = dx * dx + dz * dz
            t = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((x - A[0]) * dx + (z - A[2]) * dz) / L2))
            px, pz = A[0] + dx * t, A[2] + dz * t
            d = math.hypot(x - px, z - pz)
            if d < hw + ROAD_CLEAR:
                ry = A[1] + (B[1] - A[1]) * t + 0.4
                if abs(ry - y) < 6:
                    return e, d - hw
        return None, None

    with open(os.path.join(HERE, "p1_data", "segments.json"), encoding="utf-8") as f:
        segs = json.load(f)
    legBad = defaultdict(lambda: Counter())
    badCorner = defaultdict(set)
    badCross = defaultdict(set)
    pieceWhy = defaultdict(set)
    legSamples = Counter()
    otherBad = Counter()
    otherN = Counter()
    herr = []
    worst = (0.0, None)
    worstCov = (0.0, None)
    nS = 0
    covFail = 0
    roadFail = 0
    hFail = 0
    obstFail = Counter()
    obstWhat = Counter()
    byCity = defaultdict(lambda: Counter())
    # ROUND 6 (P1b): P1_ONLY_GROUPS="9" = only those groups' failures close anything (and decide "clean"); the other
    # groups' pieces are still tested and their failures counted apart (frozen cities: reported, never changed)
    only = set(x for x in os.environ.get("P1_ONLY_GROUPS", "").split(",") if x)
    frozenBad = defaultdict(Counter)
    for s in segs:
        kind, x0, y0, z0, x1, y1, z1, tag, gid = s
        mine = (not only) or str(gid) in only
        L = math.sqrt((x1 - x0) ** 2 + (z1 - z0) ** 2)
        n = max(1, int(math.ceil(L / SAMPLE)))
        leg = tag
        for i in range(n + 1):
            f = i / n
            x, y, z = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, z0 + (z1 - z0) * f
            nS += 1
            want = y + KERB
            if kind == "cross":
                # (a crossing line is on the road: only the survey's two tests; the road deck is the floor)
                full = obstacle_tests(x, y, z, None)
                for b in full:
                    obstWhat["cross " + b] += 1
                bad = [b.split(":")[0] for b in full]
                if not mine:
                    for b in full:
                        frozenBad[str(gid)][kind + " " + b] += 1
                    continue
                for b in bad:
                    otherBad[(kind, b)] += 1
                    obstFail[b] += 1
                otherN[kind] += 1
                if bad:
                    badCross[str(gid)].add(tag)
                    pieceWhy[str(gid) + "|" + tag].update(full)
                continue
            best, bf = math.inf, None
            for ft in idx.near(x, z, TOL + 2):
                if abs(ft.top_at(x, z) - want) > VWIN + 2:
                    continue
                d = ft.dist(x, z)
                if d < best:
                    best, bf = d, ft
                    if d == 0:
                        break
            covered = best <= TOL
            lastErr = [0.0]
            bad = []
            if not covered:
                bad.append("cov")
                covFail += 1
                if best > worstCov[0] and best < math.inf:
                    worstCov = (best, (kind, leg, round(x, 1), round(z, 1)))
            else:
                # the height: the parts under the point (best first), the one nearest the plan's
                tops = []
                for ft in idx.near(x, z, TOL + 2):
                    if ft.dist(x, z) <= TOL:
                        tops.append(ft.top_at(x, z, None))
                # (a tilted part's slope sign: the one nearer the plan, the other recorded as well)
                cand = []
                for ft in idx.near(x, z, TOL + 2):
                    if ft.dist(x, z) <= TOL:
                        if ft.slope:
                            a, b = ft.local(x, z)
                            cand.append(ft.top + ft.slope * b)
                            cand.append(ft.top - ft.slope * b)
                        else:
                            cand.append(ft.top)
                err = min(cand, key=lambda t: abs(t - want)) - want
                lastErr[0] = err
                herr.append(err)
                if abs(err) > abs(worst[0]):
                    worst = (err, (kind, leg, round(x, 1), round(y, 1), round(z, 1)))
                if abs(err) > HTOL:
                    bad.append("height")
                    hFail += 1
            e, by = onRoad(x, y, z)
            if e is not None:
                bad.append("road")
                roadFail += 1
            # the sidewalk's own top as the floor the survey's ray meets: the top found by the height test (a tilted
            # part's slope sign taken as the one nearer the plan); none where the point is off the parts
            ftop = (want + lastErr[0]) if covered else None
            full = list(bad)
            for b in obstacle_tests(x, y, z, ftop):
                bb = b.split(":")[0]
                bad.append(bb)
                full.append(b)
                obstFail[bb] += 1
                obstWhat[kind + " " + b] += 1
            if not mine:
                for b in full:
                    frozenBad[str(gid)][kind + " " + b] += 1
                continue
            if bad and kind != "along":
                pieceWhy[str(gid) + "|" + tag].update(full)
            if kind == "along":
                legSamples[leg] += 1
                for b in bad:
                    legBad[leg][b] += 1
            else:
                otherN[kind] += 1
                for b in bad:
                    otherBad[(kind, b)] += 1
                if bad:
                    (badCorner if kind == "turn" else badCross)[str(gid)].add(tag)
    offs = defaultdict(set)
    for leg, cnt in legBad.items():
        chain, side, pos = leg.split("|")
        offs[chain + "|" + side].add(int(pos))
    if only:
        print("frozen groups (not changed by this run), failures by group: %s" % ({g: sum(c.values()) for g, c in sorted(frozenBad.items())}))
        for g, c in sorted(frozenBad.items()):
            print("   group %s: %s" % (g, dict(c.most_common(8))))
    print("samples %d; coverage failures %d, height %d, on a carriageway %d; survey tests: %s" % (nS, covFail, hFail, roadFail, dict(obstFail)))
    print("  what: %s" % dict(obstWhat.most_common(16)))
    print("along legs sampled %d, legs failing %d (%s)" % (len(legSamples), len(legBad), dict(sum((c for c in legBad.values()), Counter()))))
    print("other pieces (kerb walks, corner turns): samples %d; failures %s; corners failing %d, crossings failing %d" % (sum(otherN.values()), dict(otherBad), sum(len(v) for v in badCorner.values()), sum(len(v) for v in badCross.values())))
    herr.sort()
    if herr:
        q = lambda p: herr[min(len(herr) - 1, int(p * len(herr)))]
        print("height error (part top - plan - %.1f): n %d, min %.2f, 1%% %.2f, median %.2f, 99%% %.2f, max %.2f; |err| <= 0.25: %.1f %%, <= 0.5: %.1f %%" % (
            KERB, len(herr), herr[0], q(0.01), q(0.5), q(0.99), herr[-1], 100 * sum(1 for v in herr if abs(v) <= 0.25) / len(herr), 100 * sum(1 for v in herr if abs(v) <= 0.5) / len(herr)))
        print("worst height error", worst)
    print("worst coverage miss", worstCov)
    if "--pieces" in sys.argv:
        pp = sys.argv[sys.argv.index("--pieces") + 1]
        with open(pp, "w", encoding="utf-8") as f:
            json.dump({"noCorner": {k: sorted(v) for k, v in badCorner.items()}, "noCross": {k: sorted(v) for k, v in badCross.items()},
                       "why": {k: sorted(v) for k, v in pieceWhy.items()}, "legs": {k: dict(v) for k, v in legBad.items()}}, f, indent=0)
        print("wrote", pp)
    if write:
        p = os.path.join(HERE, "p1_data", "proof_off.json")
        old = {"legs": {}, "noCorner": {}, "noCross": {}}
        if os.path.exists(p):
            with open(p, encoding="utf-8") as f:
                old = json.load(f)
        for k, v in old["legs"].items():
            offs[k] |= set(v)
        for k, v in old["noCorner"].items():
            badCorner[k] |= set(v)
        for k, v in old["noCross"].items():
            badCross[k] |= set(v)
        why = dict(old.get("why", {}))
        for leg, cnt in legBad.items():
            why.setdefault(leg, cnt.most_common(1)[0][0])
        out = {"legs": {k: sorted(v) for k, v in sorted(offs.items())}, "noCorner": {k: sorted(v) for k, v in sorted(badCorner.items())}, "noCross": {k: sorted(v) for k, v in sorted(badCross.items())}, "why": why}
        with open(p, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=0)
        print("wrote", p, sum(len(v) for v in offs.values()), "leg offs,", sum(len(v) for v in badCorner.values()), "corners,", sum(len(v) for v in badCross.values()), "crossings (all passes)")
    # the worst legs
    top = sorted(legBad.items(), key=lambda kv: -sum(kv[1].values()))[:25]
    for leg, c in top:
        print("  ", leg, dict(c), "of", legSamples[leg])


if __name__ == "__main__":
    main()
