# P1 ROUND 3 (2026-11-24, PEDS EVERYWHERE 2026-11-24): crossing lines clear of the corner poles.
# A crossing's line runs Cross.Past outside the kerb of the widest road beside it; a traffic signal / lamp / sign pole at
# the corner can stand on it (the survey's body test: the pole's box grown 0.8 / 1.9 / 0.8 in its own frame). For every
# city crossing whose line (at the sideways offsets -Lateral, 0, +Lateral: tools/p1_data/segments.json "cross" pieces)
# meets an obstacle, the line is moved along its leg by the smallest shift in SHIFTS that clears all three, and written
# as data (PedWalks `xShift`, "node>other" -> studs, + = away from the junction). The room: toward the junction the
# kerb-walk pieces must stay on the sidewalk (the proof checks them again); away from it no more than +1.5, so a car
# waiting at the stop line (its centre StopLineClear + Stop.Back = 14.5 outside the widest kerb) stays outside the
# crossing's zone (Cross.Zone 9.5 from Past 3.5 + 1.5 = 5.0): the lights' walk window is not lost. None clears = the
# crossing is closed by the proof (noCross).
#   python -I p1_xshift.py            (reads segments.json, writes p1_data/xshift.json; prints counts)
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom
import p1_obstacles

HERE = os.path.dirname(os.path.abspath(__file__))
SHIFTS = [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, -2.0, -2.5, -3.0]


def main():
    net = p1_geom.load_net()
    nodes = net["nodes"]
    obs = p1_obstacles.load()
    grid = p1_obstacles.Grid(obs)
    segs = json.load(open(os.path.join(HERE, "p1_data", "segments.json"), encoding="utf-8"))
    p = os.path.join(HERE, "p1_data", "xshift.json")
    old = json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {}
    pieces = {}
    for s in segs:
        if s[0] == "cross":
            pieces.setdefault((s[8], s[7]), []).append(s)

    def clear(ps, dx, dz):
        for s in ps:
            _, x0, y0, z0, x1, y1, z1, tag, gid = s
            L = math.hypot(x1 - x0, z1 - z0)
            n = max(1, int(math.ceil(L / 0.5)))
            for i in range(n + 1):
                f = i / n
                x, y, z = x0 + (x1 - x0) * f + dx, y0 + (y1 - y0) * f, z0 + (z1 - z0) * f + dz
                for o in grid.at(x, z):
                    if o.body_hit(x, y, z):
                        return False
        return True

    out = dict(old)
    moved, closedNow, fine = 0, 0, 0
    only = set(x for x in os.environ.get("P1_ONLY_GROUPS", "").split(",") if x)  # (ROUND 6: frozen groups untouched)
    for (gid, tag), ps in sorted(pieces.items()):
        if only and str(gid) not in only:
            continue
        node, other = tag.split(">")
        J, O = nodes[node], nodes[other]
        L = math.hypot(O[0] - J[0], O[2] - J[2])
        ux, uz = (O[0] - J[0]) / L, (O[2] - J[2]) / L
        base = old.get(str(gid), {}).get(tag, 0.0)
        # (the pieces as dumped already carry the shift in force; try the others relative to it)
        if clear(ps, 0.0, 0.0):
            fine += 1
            continue
        found = None
        for sh in SHIFTS:
            d = sh - base
            if clear(ps, ux * d, uz * d):
                found = sh
                break
        if found is None:
            closedNow += 1
            continue
        out.setdefault(str(gid), {})[tag] = found
        moved += 1
    json.dump(out, open(p, "w", encoding="utf-8"), indent=0)
    print("crossings: %d clear as they are, %d moved along their leg, %d with no clear line (the proof closes them)" % (fine, moved, closedNow))


if __name__ == "__main__":
    main()
