# The wing's cut (fourteenth version): the paint's hole and the lid's skin must have one and the same outline, on the two straight cuts (z = ZWING across the deck, y = YWING down the side).
# python -I hole_check.py v14.json [zcut] [ycut]
import json, os, sys
import numpy as np
from collections import Counter
HERE = os.path.dirname(os.path.abspath(__file__))
dump = sys.argv[1]
ZC = float(sys.argv[2]) if len(sys.argv) > 2 else 5.66
YC = float(sys.argv[3]) if len(sys.argv) > 3 else 2.73
d = json.load(open(os.path.join(HERE, "dump", dump), encoding="utf-8"))["groups"]

def boundary(g, keep=None):
    V = np.array(g["verts"], float).reshape(-1, 3); T = np.array(g["tris"], int).reshape(-1, 3)
    if keep is not None:
        T = T[keep(V[T])]
    key = lambda i: tuple(float(x) for x in np.round(V[i], 3))
    cnt = Counter()
    for t in T:
        for k in range(3):
            a, b = key(t[k]), key(t[(k + 1) % 3])
            cnt[(a, b) if a < b else (b, a)] += 1
    return {e for e, c in cnt.items() if c == 1}

paint = boundary(d["Paint"])
hole = {e for e in paint if min(e[0][2], e[1][2]) >= ZC - 0.002 and min(e[0][1], e[1][1]) >= YC - 0.002}
# the lid's skin: WingBlade's triangles whose normals are the paint's (not the thin edge walls): the skin is the part facing up / out, edges are 0.03 wide; take triangles with all corners on or outside the cut
def skin_only(tris):
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    a = np.linalg.norm(n, axis=1)
    # the edge walls run from the skin 0.03 down: their corners include points under the cut lines (y < YC or z...), so keep triangles whose corners are all on the skin side
    return np.all((tris[:, :, 2] >= ZC - 0.002) & (tris[:, :, 1] >= YC - 0.002), axis=1) & (a > 1e-9)
lid = boundary(d["WingBlade"], skin_only)
lidcut = {e for e in lid if all(abs(p[2] - ZC) < 0.0015 or abs(p[1] - YC) < 0.0015 for p in e)}
holecut = {e for e in hole if all(abs(p[2] - ZC) < 0.0015 or abs(p[1] - YC) < 0.0015 for p in e)}
off = [p for e in hole for p in e if not (abs(p[2] - ZC) < 0.0015 or abs(p[1] - YC) < 0.0015)]
print("paint hole edges", len(hole), "on the cuts", len(holecut), "points off the cuts", len(set(off)))
for p in sorted(set(off))[:10]: print("   off", p)
# an edge from one cut line to the other (a slant across the corner) is not on either line: both ends on the cut but one on each plane
slant = [e for e in holecut if not ((abs(e[0][2] - ZC) < 0.0015 and abs(e[1][2] - ZC) < 0.0015) or (abs(e[0][1] - YC) < 0.0015 and abs(e[1][1] - YC) < 0.0015))]
print("slanted edges across the corner", len(slant), slant[:4])
print("lid outline on the cuts", len(lidcut), "same as the hole's", lidcut == holecut, "only hole", len(holecut - lidcut), "only lid", len(lidcut - holecut))
