# tools/f2_look_corner.py (contract F2, follow-up 2026-11-23): the barrier pieces and decks round one corner of the
# dump (a highway's edge barrier ending where a bay's / stop's slanted barrier starts), with each piece's ends, its
# traffic side, and which ends lie inside which other piece. Read only.
#   python -I tools/f2_look_corner.py <x> <z> [radius]
import sys, os, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_proof_lib import traffic_sign, flare_boxes

x0, z0 = float(sys.argv[1]), float(sys.argv[2])
R = float(sys.argv[3]) if len(sys.argv) > 3 else 40.0
B = G.boxes(S.rows)


def inside(b, q, pad=0.1):
    lq = b.to_local(q)
    return all(abs(lq[i]) <= b.s[i] / 2 + pad for i in range(3))


near = []
for b in B:
    if b.k in ("barrier", "bay", "deck", "slip"):
        a0, a1 = b.ends()
        d = min(np.linalg.norm(G.flat(b.p - [x0, 0, z0])), np.linalg.norm(G.flat(a0 - [x0, 0, z0])), np.linalg.norm(G.flat(a1 - [x0, 0, z0])))
        if d < R:
            near.append(b)
bars = [b for b in near if b.k == "barrier" or (b.k == "bay" and b.n == "Barrier")]
for b in near:
    if b in bars:
        continue
    print("%-6s %-10s %s/%s p (%.1f, %.2f, %.1f) s (%.1f, %.2f, %.1f) top %.2f" % (b.k, b.n, b.g, b.f, b.p[0], b.p[1], b.p[2], b.s[0], b.s[1], b.s[2], b.p[1] + b.s[1] / 2))
print()
for b in bars:
    look = G.unit(G.flat(b.back))
    ts = traffic_sign(b)
    right = G.unit(G.flat(b.right))
    print("BAR %s/%s %s p (%.2f, %.2f, %.2f) s (%.2f, %.2f, %.2f) axis (%.3f, %.3f) right (%.3f, %.3f) traffic side %d"
          % (b.g, b.f, b.n, b.p[0], b.p[1], b.p[2], b.s[0], b.s[1], b.s[2], look[0], look[2], right[0], right[2], ts))
    for sgn in (-1, 1):
        E = b.p + b.back * (sgn * b.s[2] / 2)
        holders = [q for q in bars if q is not b and inside(q, E)]
        # the end face's two corners (inner = traffic side, outer)
        c1 = b.to_world(np.array([b.s[0] / 2, 0, sgn * b.s[2] / 2]))
        c2 = b.to_world(np.array([-b.s[0] / 2, 0, sgn * b.s[2] / 2]))
        print("   end %+d at (%.2f, %.2f) face corners (%.2f, %.2f) [+x local] (%.2f, %.2f) [-x local]; inside: %s"
              % (sgn, E[0], E[2], c1[0], c1[2], c2[0], c2[2], ", ".join("%s/%s" % (q.g, q.f) for q in holders) or "-"))
