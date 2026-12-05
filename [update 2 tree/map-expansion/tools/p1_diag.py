# P1 (2026-11-24, PEDS EVERYWHERE 2026-11-24): a look at the proof's failures by kind: which road a piece comes near,
# where. python -I p1_diag.py [along|other] [road|cov] [n]
import json
import math
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom
import p1_proof

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    want_kind = sys.argv[1] if len(sys.argv) > 1 else "other"
    want_rule = sys.argv[2] if len(sys.argv) > 2 else "road"
    nshow = int(sys.argv[3]) if len(sys.argv) > 3 else 30
    net = p1_geom.load_net()
    nodes = net["nodes"]
    foots = [f for f in p1_geom.load_foots() if f.city]
    idx = p1_geom.Index(foots)
    E = []
    for e in net["edges"]:
        E.append((nodes[e["a"]], nodes[e["b"]], e["width"] / 2, e))
    with open(os.path.join(HERE, "p1_data", "segments.json"), encoding="utf-8") as f:
        segs = json.load(f)
    hits = Counter()
    shown = 0
    for s in segs:
        kind, x0, y0, z0, x1, y1, z1, chain, pos, side, gid, xid = s
        if kind != want_kind:
            continue
        L = math.hypot(x1 - x0, z1 - z0)
        n = max(1, int(math.ceil(L)))
        for i in range(n + 1):
            f = i / n
            x, y, z = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, z0 + (z1 - z0) * f
            if want_rule == "road":
                for A, B, hw, e in E:
                    if abs(A[0] - x) > 900 and abs(B[0] - x) > 900:
                        continue
                    dx, dz = B[0] - A[0], B[2] - A[2]
                    L2 = dx * dx + dz * dz
                    t = 0 if L2 < 1e-9 else max(0, min(1, ((x - A[0]) * dx + (z - A[2]) * dz) / L2))
                    d = math.hypot(x - (A[0] + dx * t), z - (A[2] + dz * t))
                    ry = A[1] + (B[1] - A[1]) * t + 0.4
                    if d < hw + 1 and abs(ry - y) < 6:
                        hits[(chain, e["road"], e["kind"])] += 1
                        if shown < nshow:
                            shown += 1
                            print("%s leg %s|%s|%d xid %d at (%.1f, %.1f, %.1f) near %s %s-%s (%s w%d) by %.2f t %.2f" % (kind, chain, side, pos, xid, x, y, z, e["road"], e["a"], e["b"], e["kind"], e["width"], d - hw, t))
                        break
            else:
                d, bf = idx.nearest(x, z, 8)
                if d > 1.0:
                    hits[(chain, side)] += 1
                    if shown < nshow:
                        shown += 1
                        print("%s leg %s|%s|%d xid %d at (%.1f, %.1f, %.1f) nearest part %.2f" % (kind, chain, side, pos, xid, x, y, z, d))
    print(hits.most_common(40))


if __name__ == "__main__":
    main()
