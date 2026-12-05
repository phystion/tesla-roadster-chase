# Contract G2: try a site (offline): its frame on the road, how straight / level the road is there, and what a footprint
# rectangle in the frame (a0..a1 along the road, b0..b1 away from it) meets: conflicts, the ground's range, trees, rocks.
#   python -I tools/g2_sites.py   (the SITES table below)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from g2_conflicts import Conflicts
from g2_frame import Frame

K = Conflicts()
W = K.w

# id, road, near (x, z), side, footprint (a0, a1, b0, b1)
SITES = [a.split("|") for a in sys.argv[1:]]


def check(road, near, side, fp, label=""):
    F = Frame(W, road, near, side, label)
    a0, a1, b0, b1 = fp
    whys = {}
    hs = []
    n = 0
    tree_ct = 0
    for i in range(13):
        for j in range(13):
            a = a0 + (a1 - a0) * i / 12
            b = b0 + (b1 - b0) * j / 12
            x, z = F.xz(a, b)
            why = K.point(x, z, own_roads=(road,), own_margin=None if b > 2 else None) if b > 6 else None
            if why:
                whys[why] = whys.get(why, 0) + 1
            hs.append(W.ground(x, z))
            n += 1
    def inside(x, z):
        rel = (x - F.O[0], z - F.O[2])
        a = rel[0] * F.u[0] + rel[1] * F.u[2]
        b = rel[0] * F.n[0] + rel[1] * F.n[2]
        return a0 <= a <= a1 and b0 <= b <= b1
    tr, rk = K.trees_in(inside)
    st, gr = F.straightness(max(abs(a0), abs(a1), 30) if (a1 - a0) < 200 else 60)
    print("%-12s %-15s side %+d  O (%7.1f, %5.1f, %7.1f)  u (%+.3f, %+.3f)  straight %.2f grade %.3f  ground %.1f..%.1f  trees %d rocks %d  %s" % (
        label, road, side, F.O[0], F.O[1], F.O[2], F.u[0], F.u[2], st, gr, min(hs), max(hs), len(tr), len(rk),
        ("CLEAR" if not whys else "BLOCKED " + ", ".join("%s x%d" % (k, v) for k, v in sorted(whys.items(), key=lambda kv: -kv[1])[:4]))))
    return F


if __name__ == "__main__":
    for s in SITES:
        label, road, nx, nz, side, a0, a1, b0, b1 = s
        check(road, (float(nx), float(nz)), int(side), (float(a0), float(a1), float(b0), float(b1)), label)
